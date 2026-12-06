\set ON_ERROR_STOP on
BEGIN;
SET LOCAL plpgsql.check_asserts = on;
SET LOCAL TIME ZONE 'Asia/Kathmandu';
\ir fixture.sql
INSERT INTO public.owned_asset_catalog VALUES('gems');
INSERT INTO havenline_internal.anonymized_asset_ledger(asset_key,decided_at)
VALUES('gems','2026-06-01 10:37:01.123456+00');
INSERT INTO havenline_internal.anonymized_store_receipts(sku,decided_at)
VALUES('backfill','2026-06-01 10:59:59.999999+00'),('on-hour','2026-06-01 10:00:00+00');
\ir ../migrations/20261206201406_w1_anonymized_retention_hour_round.sql
\ir ../migrations/20261206201406_w1_anonymized_retention_hour_round.sql
DO $$
BEGIN
  ASSERT (SELECT decided_at='2026-06-01 10:00:00+00' FROM havenline_internal.anonymized_asset_ledger);
  ASSERT (SELECT count(*)=2 AND bool_and(decided_at='2026-06-01 10:00:00+00') FROM havenline_internal.anonymized_store_receipts);
END $$;
TRUNCATE havenline_internal.anonymized_asset_ledger,havenline_internal.anonymized_store_receipts;
CREATE TEMP TABLE subjects AS SELECT i,gen_random_uuid() AS principal,gen_random_uuid() AS session_id,
  gen_random_uuid() AS device,gen_random_uuid() AS req,gen_random_uuid() AS source,gen_random_uuid() AS receipt,
  gen_random_uuid() AS once,gen_random_uuid()::text||'@invalid.example' AS contact FROM generate_series(1,2) AS i;
INSERT INTO auth.users SELECT principal,contact FROM subjects;
INSERT INTO auth.sessions SELECT session_id,principal FROM subjects;
INSERT INTO public.players SELECT principal FROM subjects;
INSERT INTO public.player_profiles SELECT principal FROM subjects;
INSERT INTO public.cloud_saves SELECT principal,10+i FROM subjects;
INSERT INTO public.cloud_save_receipts SELECT principal FROM subjects;
INSERT INTO havenline_internal.fixture_clock SELECT principal,100+i FROM subjects;
INSERT INTO public.owned_asset_ledger SELECT principal,req,'gems','store_spend',source::text,-i,17,'2026-06-01 10:37:01.123456+00' FROM subjects;
INSERT INTO havenline_internal.store_receipts SELECT principal,req,receipt,'item-'||i,once::text,
  jsonb_build_object('status','ok','billing_mode','stub','charge_minor',0,'currency','USD','gems_spent',i,'asset','gems','units',3,
                     'user_id',principal,'device_id',device,'contact',contact,'session',session_id),'2026-06-01 10:00:00+00' FROM subjects;
DO $$
BEGIN
  PERFORM set_config('fixture.principal',principal::text,true),set_config('fixture.session',session_id::text,true) FROM subjects WHERE i=1;
END $$;
SET LOCAL ROLE authenticated;
DO $$
BEGIN
  BEGIN PERFORM public.delete_my_havenline_account(false); RAISE EXCEPTION 'confirmation bypass'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  DECLARE live_session text := current_setting('fixture.session');
  BEGIN
    PERFORM set_config('fixture.session','invalid',true);
    BEGIN PERFORM public.delete_my_havenline_account(true); RAISE EXCEPTION 'malformed session accepted';
    EXCEPTION WHEN insufficient_privilege THEN NULL; END;
    PERFORM set_config('fixture.session',gen_random_uuid()::text,true);
    BEGIN PERFORM public.delete_my_havenline_account(true); RAISE EXCEPTION 'unknown session accepted';
    EXCEPTION WHEN insufficient_privilege THEN NULL; END;
    PERFORM set_config('fixture.session',live_session,true);
  END;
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
  ASSERT (SELECT count(*)=1 AND bool_and(sku='item-1' AND gems_spent=1 AND status='ok' AND grant_asset='gems' AND grant_units=3 AND charge_minor=0 AND billing_mode='stub' AND currency='USD' AND decided_at='2026-06-01 10:00:00+00') FROM havenline_internal.anonymized_store_receipts);
  FOR marker IN SELECT value FROM subjects s CROSS JOIN LATERAL jsonb_each_text(to_jsonb(s)-'i') WHERE i=1 LOOP
    ASSERT NOT EXISTS(SELECT FROM havenline_internal.anonymized_asset_ledger a WHERE strpos(to_jsonb(a)::text,marker)>0);
    ASSERT NOT EXISTS(SELECT FROM havenline_internal.anonymized_store_receipts a WHERE strpos(to_jsonb(a)::text,marker)>0);
  END LOOP;
  ASSERT (SELECT revision=12 FROM public.cloud_saves WHERE user_id=other);
  ASSERT (SELECT epoch=102 FROM havenline_internal.fixture_clock WHERE user_id=other);
  ASSERT (SELECT delta=-2 AND balance_after=17 FROM public.owned_asset_ledger WHERE user_id=other);
  ASSERT (SELECT sku='item-2' FROM havenline_internal.store_receipts WHERE user_id=other);
  FOREACH role_name IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
    ASSERT NOT has_function_privilege(role_name,'havenline_internal.prune_anonymized_records()','EXECUTE');
    ASSERT NOT has_table_privilege(role_name,'havenline_internal.anonymized_asset_ledger','SELECT');
    ASSERT NOT has_table_privilege(role_name,'havenline_internal.anonymized_store_receipts','SELECT');
  END LOOP;
  ASSERT has_function_privilege('authenticated','public.delete_my_havenline_account(boolean)','EXECUTE');
  ASSERT has_function_privilege('service_role','public.delete_my_havenline_account(boolean)','EXECUTE');
  ASSERT NOT has_function_privilege('anon','public.delete_my_havenline_account(boolean)','EXECUTE');
  ASSERT (SELECT count(*)=1 AND bool_and(jobname='w1_prune_anonymized_records'
    AND schedule='0 7 * * *' AND command='select havenline_internal.prune_anonymized_records();'
    AND active AND database=current_database()) FROM cron.job);
  ASSERT (SELECT prosecdef AND 'search_path=""'=ANY(proconfig)
    FROM pg_proc WHERE oid='havenline_internal.prune_anonymized_records()'::regprocedure);
END $$;
\echo PASS UTC rounding, backfill, deletion, idempotent absence, identity scrubbing, tenant isolation, ACLs and schedule after two applies

-- Give callers schema lookup in this transaction to exercise the function ACL.
GRANT USAGE ON SCHEMA havenline_internal TO anon,authenticated;
SET LOCAL ROLE anon;
DO $$ BEGIN
  BEGIN PERFORM havenline_internal.prune_anonymized_records(); RAISE EXCEPTION 'anon could prune';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
SELECT set_config('fixture.principal',principal::text,true) IS NOT NULL,
       set_config('fixture.session',session_id::text,true) IS NOT NULL FROM subjects WHERE i=2;
SET LOCAL ROLE authenticated;
DO $$ BEGIN
  BEGIN PERFORM havenline_internal.prune_anonymized_records(); RAISE EXCEPTION 'authenticated could prune';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM 1 FROM havenline_internal.anonymized_asset_ledger; RAISE EXCEPTION 'ledger readable';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  BEGIN PERFORM 1 FROM havenline_internal.anonymized_store_receipts; RAISE EXCEPTION 'receipts readable';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
-- Exercise deny-all RLS independently of the table ACLs that rejected SELECT.
GRANT SELECT ON havenline_internal.anonymized_asset_ledger,havenline_internal.anonymized_store_receipts TO authenticated;
SET LOCAL ROLE authenticated;
DO $$ BEGIN
  ASSERT NOT EXISTS(SELECT FROM havenline_internal.anonymized_asset_ledger);
  ASSERT NOT EXISTS(SELECT FROM havenline_internal.anonymized_store_receipts);
END $$;
RESET ROLE;
\echo PASS role calls denied and another authenticated account sees no audit rows under RLS

-- Model the same person returning with the same contact but a fresh auth ID.
CREATE TEMP TABLE audit_before AS
  SELECT to_jsonb(l) AS record FROM havenline_internal.anonymized_asset_ledger l
  UNION ALL SELECT to_jsonb(r) FROM havenline_internal.anonymized_store_receipts r;
INSERT INTO subjects SELECT 3,gen_random_uuid(),gen_random_uuid(),device,gen_random_uuid(),
  gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),contact FROM subjects WHERE i=1;
INSERT INTO auth.users SELECT principal,contact FROM subjects WHERE i=3;
INSERT INTO auth.sessions SELECT session_id,principal FROM subjects WHERE i=3;
SELECT set_config('fixture.principal',principal::text,true) IS NOT NULL,
       set_config('fixture.session',session_id::text,true) IS NOT NULL FROM subjects WHERE i=3;
SET LOCAL ROLE authenticated;
SELECT public.ensure_player_profile();
SELECT public.write_cloud_save();
RESET ROLE;
DO $$
DECLARE fresh uuid := (SELECT principal FROM subjects WHERE i=3);
BEGIN
  ASSERT fresh<>(SELECT principal FROM subjects WHERE i=1);
  ASSERT (SELECT count(*)=1 FROM public.players WHERE user_id=fresh);
  ASSERT (SELECT revision=1 FROM public.cloud_saves WHERE user_id=fresh);
  ASSERT NOT EXISTS(SELECT FROM public.owned_asset_ledger WHERE user_id=fresh);
  ASSERT NOT EXISTS(SELECT FROM havenline_internal.store_receipts WHERE user_id=fresh);
  ASSERT (SELECT count(*)=1 FROM havenline_internal.anonymized_asset_ledger);
  ASSERT (SELECT count(*)=1 FROM havenline_internal.anonymized_store_receipts);
  ASSERT NOT EXISTS(SELECT record FROM audit_before EXCEPT ALL (
    SELECT to_jsonb(l) FROM havenline_internal.anonymized_asset_ledger l
    UNION ALL SELECT to_jsonb(r) FROM havenline_internal.anonymized_store_receipts r));
END $$;
\echo PASS fresh signup starts empty and original audit copies remain identical

TRUNCATE havenline_internal.anonymized_asset_ledger,havenline_internal.anonymized_store_receipts;
DO $$
DECLARE cutoff timestamptz := now() - interval '365 days';
BEGIN
  INSERT INTO havenline_internal.anonymized_asset_ledger(asset_key,decided_at)
    SELECT 'gems',date_trunc('hour',cutoff-interval '2 hours','UTC') FROM generate_series(1,501);
  INSERT INTO havenline_internal.anonymized_store_receipts(sku,decided_at)
    SELECT 'expired',date_trunc('hour',cutoff-interval '1 hour','UTC') FROM generate_series(1,501);
  -- Precision sentinels distinguish strict < from <= at the transaction clock.
  INSERT INTO havenline_internal.anonymized_asset_ledger(asset_key,decided_at) VALUES('gems',cutoff);
  INSERT INTO havenline_internal.anonymized_store_receipts(sku,decided_at) VALUES
    ('barely expired',cutoff-interval '1 second'),('retained',cutoff+interval '1 second'),
    ('recent',date_trunc('hour',now(),'UTC'));
  ASSERT havenline_internal.prune_anonymized_records()=1003;
  ASSERT havenline_internal.prune_anonymized_records()=0;
  ASSERT (SELECT count(*)=1 AND bool_and(decided_at=cutoff) FROM havenline_internal.anonymized_asset_ledger);
  ASSERT (SELECT array_agg(sku ORDER BY sku)=ARRAY['recent','retained'] FROM havenline_internal.anonymized_store_receipts);
  ASSERT (SELECT count(*)=2 FROM public.players);
END $$;
\echo PASS D05 strict 365-day cutoff, 1003 deleted in one call, recent and boundary rows retained, second call zero
ROLLBACK;
DO $$ BEGIN
  ASSERT to_regclass('havenline_internal.anonymized_asset_ledger') IS NULL AND to_regclass('auth.users') IS NULL;
  ASSERT to_regclass('pg_temp.subjects') IS NULL AND to_regclass('cron.job') IS NULL;
END $$;
\echo PASS rollback leaves no fixture rows or scheduled jobs.
