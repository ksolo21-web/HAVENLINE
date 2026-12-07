-- Bind the gateway to the schema captured on 2026-12-07. Activation is separate.
BEGIN;

-- The server reviewer activates a version and sets its verified-time thresholds.
-- Encode L1 state predicates as explicit verifier-produced evidence keys.
INSERT INTO havenline_internal.w1_exit_rules
  (catalog_version,local_level,required_bills,eligible_orders,minimum_verified_active_seconds,approved)
SELECT 'w1_camp_20261207',c.level,
       (SELECT jsonb_object_agg(k,true) FROM jsonb_array_elements_text(
          coalesce(c.exit_rule->'paid',c.exit_rule->'paid_level_items','[]'::jsonb)
          ||coalesce(c.exit_rule->'state','[]'::jsonb)) AS required(k)),
       coalesce((c.exit_rule->>'fulfilled_eligible_demands')::integer,0),NULL,false
FROM havenline_internal.w1_level_catalog c;

CREATE FUNCTION havenline_internal.w1_authority_progress(p_user uuid)
RETURNS TABLE(level integer, revision bigint) LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT p.local_level, e.revision
  FROM havenline_internal.w1_player_progress p
  JOIN public.cloud_saves s USING (user_id)
  JOIN havenline_internal.w1_checkpoint_evidence e
    ON (e.user_id,e.revision,e.checksum) = (s.user_id,s.revision,s.checksum)
    AND (e.catalog_version,e.local_level) = (p.catalog_version,p.local_level)
  WHERE p.user_id=p_user AND NOT p.world_complete
$$;

CREATE FUNCTION havenline_internal.w1_authority_plot_open(p_user uuid,p_offer text)
RETURNS boolean LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT EXISTS (
    SELECT FROM havenline_internal.w1_authority_progress(p_user) p
    JOIN havenline_internal.w1_plot_catalog c ON c.level=p.level AND c.active
    JOIN havenline_internal.w1_checkpoint_evidence e ON e.user_id=p_user AND e.revision=p.revision
    WHERE c.offer_id=p_offer AND NOT (e.completed_paid_bills ? c.receipt_id)
      AND EXISTS (SELECT FROM havenline_internal.store_config WHERE singleton AND billing_mode='free_test')
      AND NOT EXISTS (SELECT FROM havenline_internal.w1_level_receipts
                      WHERE user_id=p_user AND level=c.level))
$$;

-- Trusted axe/exit writers link their spend in the same player-locked transaction.
CREATE TABLE havenline_internal.w1_nonplot_spends (
  user_id uuid NOT NULL, request_id uuid NOT NULL, level integer NOT NULL CHECK(level BETWEEN 1 AND 50),
  PRIMARY KEY(user_id,request_id),
  FOREIGN KEY(user_id,request_id) REFERENCES public.owned_asset_ledger(user_id,request_id) ON DELETE CASCADE
);
ALTER TABLE havenline_internal.w1_nonplot_spends ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON havenline_internal.w1_nonplot_spends FROM PUBLIC,anon,authenticated,service_role;

CREATE FUNCTION havenline_internal.w1_authority_non_plot_gem_receipt_count(p_user uuid,p_level integer)
RETURNS integer LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT count(*)::integer FROM havenline_internal.w1_nonplot_spends n
  JOIN public.owned_asset_ledger l USING(user_id,request_id)
  WHERE n.user_id=p_user AND n.level=p_level AND l.asset_key='gems' AND l.reason='store_spend' AND l.delta<0
$$;

CREATE FUNCTION havenline_internal.w1_authority_apply_delta(
  p_user uuid,p_request uuid,p_asset text,p_reason text,p_source text,p_units integer)
RETURNS boolean LANGUAGE sql VOLATILE SET search_path = '' AS $$
  SELECT public.apply_verified_asset_delta(p_user,p_request,p_asset,p_reason,
    havenline_internal.w1_ledger_id('source:'||p_source),p_units::bigint)->>'status' = 'accepted'
$$;

CREATE FUNCTION havenline_internal.w1_authority_verify_exit(
  p_user uuid,p_level integer,p_revision bigint,p_witness text,p_rule jsonb)
RETURNS boolean LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT EXISTS (
    SELECT FROM havenline_internal.w1_authority_progress(p_user) p
    JOIN havenline_internal.w1_checkpoint_evidence e ON e.user_id=p_user AND e.revision=p.revision
    JOIN havenline_internal.w1_exit_rules r USING(catalog_version,local_level)
    WHERE (p.level,p.revision)=(p_level,p_revision) AND r.approved
      AND e.eligible_orders>=r.eligible_orders AND e.verified_active_seconds>=r.minimum_verified_active_seconds
      AND NOT EXISTS (SELECT FROM pg_catalog.jsonb_each(r.required_bills) b
                      WHERE e.completed_paid_bills->b.key IS DISTINCT FROM b.value)
      AND (p_level=1 OR EXISTS (SELECT FROM havenline_internal.w1_completion_receipts
                                WHERE user_id=p_user AND local_level=p_level-1))
      AND p_witness ~ '^[0-9a-f]{64}$'
      AND EXISTS (SELECT FROM havenline_internal.w1_level_catalog c
                  WHERE c.level=p_level AND c.active AND c.exit_rule=p_rule))
$$;

CREATE FUNCTION havenline_internal.w1_authority_admit(p_user uuid,p_level integer,p_key text)
RETURNS boolean LANGUAGE sql VOLATILE SET search_path = '' AS $$
  SELECT public.complete_verified_w1_level(p_user,havenline_internal.w1_ledger_id(p_key),p.revision,p_level)
    ->>'status' = 'completed'
  FROM havenline_internal.w1_level_receipts c
  JOIN havenline_internal.w1_authority_progress(p_user) p ON p.level=c.level
  WHERE c.user_id=p_user AND c.level=p_level
$$;

-- The finale has no next-level admission. Close W1 in the reward transaction.
CREATE FUNCTION havenline_internal.w1_close_finale()
RETURNS trigger LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  IF havenline_internal.w1_authority_admit(NEW.user_id,50,NEW.idempotency_key) IS DISTINCT FROM true THEN
    RAISE EXCEPTION USING ERRCODE='P0H01', MESSAGE='Finale checkpoint unavailable';
  END IF;
  RETURN NEW;
END
$$;
CREATE TRIGGER w1_close_finale AFTER UPDATE OF response ON havenline_internal.w1_level_receipts
FOR EACH ROW WHEN (NEW.level=50 AND OLD.response='{}'::jsonb AND NEW.response->>'ok'='true')
EXECUTE FUNCTION havenline_internal.w1_close_finale();

REVOKE ALL ON FUNCTION havenline_internal.w1_authority_progress(uuid),
  havenline_internal.w1_authority_plot_open(uuid,text),
  havenline_internal.w1_authority_non_plot_gem_receipt_count(uuid,integer),
  havenline_internal.w1_authority_apply_delta(uuid,uuid,text,text,text,integer),
  havenline_internal.w1_authority_verify_exit(uuid,integer,bigint,text,jsonb),
  havenline_internal.w1_authority_admit(uuid,integer,text),
  havenline_internal.w1_close_finale() FROM PUBLIC,anon,authenticated,service_role;

-- Approved grants use their reviewed item key. Shared stackable tokens use their duration.
WITH mappings AS (
  SELECT DISTINCT CASE display->>'kind'
    WHEN 'gems' THEN 'gems'
    WHEN 'skip_token' THEN 'skip_token_'||(display->>'minutes')||'m'
    ELSE replace(reward_key,'-','_') END AS asset_key,
    CASE display->>'kind' WHEN 'gems' THEN 'currency' WHEN 'skip_token' THEN 'stackable'
      ELSE 'entitlement' END AS asset_kind
  FROM havenline_internal.w1_reward_catalog
)
INSERT INTO public.owned_asset_catalog(asset_key,asset_kind)
SELECT asset_key,asset_kind FROM mappings ON CONFLICT(asset_key) DO NOTHING;
UPDATE havenline_internal.w1_reward_catalog SET asset_key=CASE display->>'kind'
  WHEN 'gems' THEN 'gems' WHEN 'skip_token' THEN 'skip_token_'||(display->>'minutes')||'m'
  ELSE replace(reward_key,'-','_') END;
COMMIT;
