-- w1_anonymized_retention_hour_round
-- Kaleb ruling 2026-12-05 10:09 ET: keep anonymized ledger and store-receipt
-- rows for 365 days; round decided_at to the UTC hour; daily pg_cron prune.

create extension if not exists pg_cron;

create or replace function havenline_internal.prune_anonymized_records()
returns integer
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  n integer;
  deleted integer := 0;
begin
  delete from havenline_internal.anonymized_asset_ledger as l
   where l.decided_at < pg_catalog.now() - interval '365 days';
  get diagnostics n = row_count;
  deleted := deleted + n;

  delete from havenline_internal.anonymized_store_receipts as r
   where r.decided_at < pg_catalog.now() - interval '365 days';
  get diagnostics n = row_count;
  deleted := deleted + n;

  return deleted;
end;
$fn$;

revoke all on function havenline_internal.prune_anonymized_records()
  from public, anon, authenticated, service_role;

-- CREATE OR REPLACE keeps existing grants on the deletion RPC.
create or replace function public.delete_my_havenline_account(p_confirm boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  caller uuid := auth.uid();
  session_claim text := auth.jwt()->>'session_id';
begin
  if p_confirm is distinct from true or caller is null then
    raise exception using errcode = '42501', message = 'Signed-in confirmation required.';
  end if;

  perform 1 from auth.users as u where u.id = caller for update;
  if not found then
    return pg_catalog.jsonb_build_object('status', 'already_absent');
  end if;

  if session_claim is null or session_claim !~*
      '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    raise exception using errcode = '42501', message = 'Live session required.';
  end if;
  if not exists (
    select 1 from auth.sessions as s
    where s.id = session_claim::uuid and s.user_id = caller
  ) then
    raise exception using errcode = '42501', message = 'Live session required.';
  end if;

  perform 1 from public.players as p where p.user_id = caller for update;

  -- Anonymized audit copies: no user_id, request_id, source_ref, receipt_id,
  -- once_key, balance_after or raw outcome JSON; fresh random audit ids.
  -- decided_at is rounded to the UTC hour (Kaleb, 2026-12-05).
  insert into havenline_internal.anonymized_asset_ledger
    (asset_key, reason, direction, delta, decided_at)
  select l.asset_key, l.reason,
         case when l.delta > 0 then 'credit' else 'debit' end,
         l.delta, pg_catalog.date_trunc('hour', l.decided_at, 'UTC')
    from public.owned_asset_ledger as l
   where l.user_id = caller
   order by pg_catalog.random();

  insert into havenline_internal.anonymized_store_receipts
    (sku, status, billing_mode, charge_minor, currency, gems_spent,
     grant_asset, grant_units, decided_at)
  select r.sku,
         coalesce(r.outcome->>'status', 'unknown'),
         r.outcome->>'billing_mode',
         case when r.outcome->>'charge_minor' ~ '^-?[0-9]{1,18}$' then (r.outcome->>'charge_minor')::bigint end,
         r.outcome->>'currency',
         case when r.outcome->>'gems_spent' ~ '^-?[0-9]{1,18}$' then (r.outcome->>'gems_spent')::bigint end,
         r.outcome->>'asset',
         case when r.outcome->>'units' ~ '^-?[0-9]{1,18}$' then (r.outcome->>'units')::bigint end,
         pg_catalog.date_trunc('hour', r.decided_at, 'UTC')
    from havenline_internal.store_receipts as r
   where r.user_id = caller
   order by pg_catalog.random();

  delete from public.cloud_save_receipts where user_id = caller;
  delete from public.cloud_saves where user_id = caller;
  delete from public.players where user_id = caller; -- cascades profiles, assets, ledger, store receipts, etc.
  delete from auth.users where id = caller; -- last; preserve ON DELETE RESTRICT
  if not found then
    raise exception 'Auth deletion did not complete';
  end if;
  return pg_catalog.jsonb_build_object('status', 'deleted');
end;
$function$;

revoke all on function public.delete_my_havenline_account(boolean) from public, anon;

update havenline_internal.anonymized_asset_ledger
   set decided_at = pg_catalog.date_trunc('hour', decided_at, 'UTC')
 where decided_at is distinct from pg_catalog.date_trunc('hour', decided_at, 'UTC');

update havenline_internal.anonymized_store_receipts
   set decided_at = pg_catalog.date_trunc('hour', decided_at, 'UTC')
 where decided_at is distinct from pg_catalog.date_trunc('hour', decided_at, 'UTC');

-- 07:00 UTC daily = 2:00 AM America/New_York (EST), off-peak for US East.
select cron.unschedule(j.jobid)
  from cron.job as j
 where j.jobname = 'w1_prune_anonymized_records';

select cron.schedule(
  'w1_prune_anonymized_records',
  '0 7 * * *',
  $cmd$select havenline_internal.prune_anonymized_records();$cmd$
);

revoke usage on schema cron from public, anon, authenticated;
