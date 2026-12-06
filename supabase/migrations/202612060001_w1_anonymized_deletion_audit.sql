-- Additive against Forge's existing deletion RPC. Run in one transaction.
-- Only change the timestamp expression in each of its two audit projections.
DO $migration$
DECLARE
  definition text := pg_catalog.pg_get_functiondef('public.delete_my_havenline_account(boolean)'::regprocedure);
  part text[];
  match text[];
  pattern text;
  stamp constant text := $re$(?:[[:alpha:]_][[:alnum:]_]*\.)?\mdecided_at\M$re$;
  replacement text;
BEGIN
  FOREACH part SLICE 1 IN ARRAY ARRAY[
    ['anonymized_asset_ledger','public','owned_asset_ledger'],
    ['anonymized_store_receipts','havenline_internal','store_receipts']
  ] LOOP
    -- Delimit just the SELECT list. Refuse a new/ambiguous shape for review
    -- rather than replace the unknown production authentication or delete body.
    pattern := pg_catalog.format(
      $re$(\minsert\s+into\s+havenline_internal\.%s\s*\([^;()]*\)\s*select\s+)([^;]+?)(\s+from\s+%s\.%s\M)$re$,
      part[1],part[2],part[3]);
    IF pg_catalog.regexp_count(definition,pattern,1,'i') <> 1 THEN
      RAISE EXCEPTION 'Unrecognized deletion projection for %', part[1];
    END IF;
    match := pg_catalog.regexp_match(definition,pattern,'i');
    IF pg_catalog.regexp_count(match[2],stamp,1,'i') <> 1
       OR match[2] ~* 'date_trunc|\mfrom\M' THEN
      RAISE EXCEPTION 'Review existing audit timestamp expression for %',part[1];
    END IF;
    replacement := pg_catalog.regexp_replace(match[2],stamp,
      $expr$(pg_catalog.date_trunc('hour', \& AT TIME ZONE 'UTC') AT TIME ZONE 'UTC')$expr$,'i');
    definition := pg_catalog.replace(definition,match[1]||match[2]||match[3],match[1]||replacement||match[3]);
  END LOOP;
  -- pg_get_functiondef emits CREATE OR REPLACE, retaining the identity,
  -- arguments, owner, SECURITY DEFINER, original GUCs and grants.
  EXECUTE definition;
END
$migration$;
REVOKE ALL ON FUNCTION public.delete_my_havenline_account(boolean) FROM PUBLIC, anon;

UPDATE havenline_internal.anonymized_asset_ledger
SET decided_at = date_trunc('hour', decided_at AT TIME ZONE 'UTC') AT TIME ZONE 'UTC'
WHERE decided_at <> (date_trunc('hour', decided_at AT TIME ZONE 'UTC') AT TIME ZONE 'UTC');
UPDATE havenline_internal.anonymized_store_receipts
SET decided_at = date_trunc('hour', decided_at AT TIME ZONE 'UTC') AT TIME ZONE 'UTC'
WHERE decided_at <> (date_trunc('hour', decided_at AT TIME ZONE 'UTC') AT TIME ZONE 'UTC');

CREATE INDEX anonymized_ledger_prune_idx ON havenline_internal.anonymized_asset_ledger (decided_at,audit_id);
CREATE INDEX anonymized_receipts_prune_idx ON havenline_internal.anonymized_store_receipts (decided_at,audit_id);

CREATE FUNCTION havenline_internal.prune_anonymized_deletion_audit(p_batch integer DEFAULT 500)
RETURNS integer LANGUAGE plpgsql SECURITY INVOKER SET search_path = '' AS $prune$
DECLARE
  cutoff timestamptz := ((transaction_timestamp() AT TIME ZONE 'UTC') - interval '1 year') AT TIME ZONE 'UTC';
  removed integer;
BEGIN
  IF p_batch IS NULL OR p_batch NOT BETWEEN 1 AND 1000 THEN
    RAISE EXCEPTION 'batch must be 1..1000' USING ERRCODE='22023';
  END IF;
  WITH candidates AS (
    (SELECT 1 AS kind,audit_id,decided_at FROM havenline_internal.anonymized_asset_ledger
     WHERE decided_at < cutoff ORDER BY decided_at,audit_id LIMIT p_batch)
    UNION ALL
    (SELECT 2,audit_id,decided_at FROM havenline_internal.anonymized_store_receipts
     WHERE decided_at < cutoff ORDER BY decided_at,audit_id LIMIT p_batch)
  ), batch AS MATERIALIZED (
    SELECT * FROM candidates ORDER BY decided_at,kind,audit_id LIMIT p_batch
  ), ledger AS (
    DELETE FROM havenline_internal.anonymized_asset_ledger a USING batch b
    WHERE b.kind=1 AND a.audit_id=b.audit_id AND a.decided_at<cutoff RETURNING 1
  ), receipts AS (
    DELETE FROM havenline_internal.anonymized_store_receipts a USING batch b
    WHERE b.kind=2 AND a.audit_id=b.audit_id AND a.decided_at<cutoff RETURNING 1
  )
  SELECT (SELECT count(*) FROM ledger)+(SELECT count(*) FROM receipts) INTO removed;
  RETURN removed;
END
$prune$;
REVOKE ALL ON FUNCTION havenline_internal.prune_anonymized_deletion_audit(integer)
FROM PUBLIC, anon, authenticated, service_role;

CREATE EXTENSION IF NOT EXISTS pg_cron;
DO $schedule$
BEGIN
  IF coalesce(current_setting('cron.timezone',true),'GMT') NOT IN ('GMT','UTC','Etc/UTC','Etc/GMT') THEN
    RAISE EXCEPTION 'Daily audit schedule requires a UTC pg_cron scheduler';
  END IF;
  PERFORM cron.schedule('havenline-prune-anonymized-deletion-audit','17 3 * * *',
    'select havenline_internal.prune_anonymized_deletion_audit()');
END
$schedule$;
