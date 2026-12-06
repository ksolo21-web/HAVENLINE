\set ON_ERROR_STOP on
BEGIN;
SET LOCAL plpgsql.check_asserts = on;
SET LOCAL TIME ZONE 'Asia/Kathmandu';
\ir fixture.sql
INSERT INTO public.owned_asset_catalog VALUES('gems');
INSERT INTO havenline_internal.anonymized_asset_ledger(asset_key,decided_at)
VALUES('gems','2026-06-01 10:37:01.123456+00');
INSERT INTO havenline_internal.anonymized_store_receipts(sku,decided_at)
VALUES('backfill','2026-06-01 10:00:00+00');
\ir ../migrations/202612060001_w1_anonymized_deletion_audit.sql
DO $$
BEGIN
  ASSERT (SELECT decided_at='2026-06-01 10:00:00+00' FROM havenline_internal.anonymized_asset_ledger);
  ASSERT (SELECT decided_at='2026-06-01 10:00:00+00' FROM havenline_internal.anonymized_store_receipts);
END $$;
TRUNCATE havenline_internal.anonymized_asset_ledger,havenline_internal.anonymized_store_receipts;
CREATE TEMP TABLE subjects AS SELECT i,gen_random_uuid() AS principal,gen_random_uuid() AS session_id,
  gen_random_uuid() AS device,gen_random_uuid() AS req,gen_random_uuid() AS source,gen_random_uuid() AS receipt,
  gen_random_uuid() AS once,gen_random_uuid()::text||'@invalid.example' AS contact FROM generate_series(1,2) AS i;
INSERT INTO auth.users SELECT principal FROM subjects;
INSERT INTO auth.sessions SELECT session_id,principal FROM subjects;
INSERT INTO public.players SELECT principal FROM subjects;
INSERT INTO public.player_profiles SELECT principal FROM subjects;
INSERT INTO public.cloud_saves SELECT principal,10+i FROM subjects;
INSERT INTO public.cloud_save_receipts SELECT principal FROM subjects;
INSERT INTO havenline_internal.fixture_clock SELECT principal,100+i FROM subjects;
INSERT INTO public.owned_asset_ledger SELECT principal,req,'gems','store_spend',source::text,-i,17,'2026-06-01 10:37:01.123456+00' FROM subjects;
INSERT INTO havenline_internal.store_receipts SELECT principal,req,receipt,'item-'||i,once::text,
  jsonb_build_object('status','ok','billing_mode','stub','charge_minor',0,'currency','USD','gems_spent',i,'grant_asset','gems','grant_units',3,
                     'user_id',principal,'device_id',device,'contact',contact,'session',session_id),'2026-06-01 10:00:00+00' FROM subjects;
DO $$
BEGIN
  PERFORM set_config('fixture.principal',principal::text,true),set_config('fixture.session',session_id::text,true) FROM subjects WHERE i=1;
END $$;
SET LOCAL ROLE authenticated;
DO $$
BEGIN
  BEGIN PERFORM public.delete_my_havenline_account(false); RAISE EXCEPTION 'confirmation bypass'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  ASSERT public.delete_my_havenline_account(true)='{"status":"deleted"}';
  ASSERT public.delete_my_havenline_account(true)='{"status":"already_absent"}';
  BEGIN PERFORM public.ensure_player_profile(); RAISE EXCEPTION 'stale profile'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM public.write_cloud_save(); RAISE EXCEPTION 'stale save'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
DO $$
DECLARE who uuid := (SELECT principal FROM subjects WHERE i=1);
  other uuid := (SELECT principal FROM subjects WHERE i=2);
  marker text;
  role_name text;
  t regclass;
BEGIN
  ASSERT NOT EXISTS(SELECT FROM auth.users WHERE id=who) AND NOT EXISTS(SELECT FROM auth.sessions WHERE user_id=who);
  FOREACH t IN ARRAY ARRAY['public.players'::regclass,'public.player_profiles','public.cloud_saves','public.cloud_save_receipts','public.owned_asset_ledger','havenline_internal.store_receipts','havenline_internal.fixture_clock'] LOOP
    EXECUTE format('SELECT 1 FROM %s WHERE user_id=$1',t) INTO marker USING who;
    ASSERT marker IS NULL;
  END LOOP;
  ASSERT (SELECT count(*)=1 AND bool_and(asset_key='gems' AND reason='store_spend' AND delta=-1 AND direction='debit' AND decided_at='2026-06-01 10:00:00+00') FROM havenline_internal.anonymized_asset_ledger);
  ASSERT (SELECT count(*)=1 AND bool_and(sku='item-1' AND gems_spent=1 AND status='ok' AND grant_units=3 AND charge_minor=0 AND decided_at='2026-06-01 10:00:00+00') FROM havenline_internal.anonymized_store_receipts);
  FOR marker IN SELECT value FROM subjects s CROSS JOIN LATERAL jsonb_each_text(to_jsonb(s)-'i') WHERE i=1 LOOP
    ASSERT NOT EXISTS(SELECT FROM havenline_internal.anonymized_asset_ledger a WHERE strpos(to_jsonb(a)::text,marker)>0);
    ASSERT NOT EXISTS(SELECT FROM havenline_internal.anonymized_store_receipts a WHERE strpos(to_jsonb(a)::text,marker)>0);
  END LOOP;
  ASSERT (SELECT revision=12 FROM public.cloud_saves WHERE user_id=other);
  ASSERT (SELECT epoch=102 FROM havenline_internal.fixture_clock WHERE user_id=other);
  ASSERT (SELECT delta=-2 AND balance_after=17 FROM public.owned_asset_ledger WHERE user_id=other);
  ASSERT (SELECT sku='item-2' FROM havenline_internal.store_receipts WHERE user_id=other);
  FOREACH role_name IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
    ASSERT NOT has_function_privilege(role_name,'havenline_internal.prune_anonymized_deletion_audit(integer)','EXECUTE');
    ASSERT NOT has_table_privilege(role_name,'havenline_internal.anonymized_asset_ledger','SELECT');
    ASSERT NOT has_table_privilege(role_name,'havenline_internal.anonymized_store_receipts','SELECT');
  END LOOP;
  ASSERT has_function_privilege('authenticated','public.delete_my_havenline_account(boolean)','EXECUTE');
  ASSERT has_function_privilege('service_role','public.delete_my_havenline_account(boolean)','EXECUTE');
  ASSERT NOT has_function_privilege('anon','public.delete_my_havenline_account(boolean)','EXECUTE');
  ASSERT (SELECT count(*)=1 AND bool_and(schedule='17 3 * * *' AND command='select havenline_internal.prune_anonymized_deletion_audit()') FROM cron.job);
END $$;
-- Strict boundary and UTC calendar year even in a non-UTC session. Use a
-- one-second precision sentinel here solely to exercise the prune predicate.
TRUNCATE havenline_internal.anonymized_asset_ledger,havenline_internal.anonymized_store_receipts;
DO $$
DECLARE cutoff timestamptz := ((now() AT TIME ZONE 'UTC') - interval '1 year') AT TIME ZONE 'UTC';
  n integer;
BEGIN
  INSERT INTO havenline_internal.anonymized_asset_ledger(asset_key,decided_at)
  VALUES('gems',date_trunc('hour',cutoff-interval '1 hour','UTC')),('gems',cutoff);
  INSERT INTO havenline_internal.anonymized_store_receipts(sku,decided_at)
  VALUES('expired',date_trunc('hour',cutoff-interval '2 hours','UTC')),('retained',cutoff+interval '1 second');
  FOREACH n IN ARRAY ARRAY[0,1001,NULL::integer] LOOP
    BEGIN PERFORM havenline_internal.prune_anonymized_deletion_audit(n); RAISE EXCEPTION 'invalid batch accepted'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  END LOOP;
  ASSERT havenline_internal.prune_anonymized_deletion_audit(1)=1;
  ASSERT havenline_internal.prune_anonymized_deletion_audit(1000)=1;
  ASSERT havenline_internal.prune_anonymized_deletion_audit()=0;
  ASSERT (SELECT count(*)=1 AND bool_and(decided_at=cutoff) FROM havenline_internal.anonymized_asset_ledger);
  ASSERT (SELECT count(*)=1 AND bool_and(sku='retained') FROM havenline_internal.anonymized_store_receipts);
  ASSERT (SELECT count(*)=1 FROM public.players);
END $$;
ROLLBACK;
DO $$ BEGIN
  ASSERT to_regclass('havenline_internal.anonymized_asset_ledger') IS NULL AND to_regclass('auth.users') IS NULL;
  ASSERT to_regclass('pg_temp.subjects') IS NULL AND to_regclass('cron.job') IS NULL;
END $$;
\echo A-G passed; rolled back; zero fixture rows or scheduled jobs remain.
