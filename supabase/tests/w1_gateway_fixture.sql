-- Disposable schema only. This does not model or replace the deployed migration chain.
DO $$
DECLARE
  role_name text;
BEGIN
  FOREACH role_name IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname=role_name) THEN
      EXECUTE format('CREATE ROLE %I',role_name);
    END IF;
  END LOOP;
END
$$;
CREATE SCHEMA havenline_internal;
CREATE TABLE public.players (user_id uuid PRIMARY KEY);
CREATE TABLE public.owned_asset_catalog (asset_key text PRIMARY KEY);
CREATE TABLE public.owned_asset_ledger (
  user_id uuid NOT NULL REFERENCES public.players, request_id uuid NOT NULL,
  asset_key text NOT NULL REFERENCES public.owned_asset_catalog,
  reason text NOT NULL, source_ref text NOT NULL, delta integer NOT NULL,
  balance_after integer NOT NULL, PRIMARY KEY (user_id,request_id)
);
CREATE TABLE havenline_internal.fixture_progress (
  user_id uuid PRIMARY KEY REFERENCES public.players,
  level integer NOT NULL, revision bigint NOT NULL, proof text,
  plot_open boolean NOT NULL DEFAULT true, admit_ok boolean NOT NULL DEFAULT true
);
CREATE TABLE havenline_internal.fixture_balances (
  user_id uuid REFERENCES public.players, asset_key text REFERENCES public.owned_asset_catalog,
  balance integer NOT NULL CHECK (balance >= 0), PRIMARY KEY (user_id,asset_key)
);
CREATE TABLE havenline_internal.fixture_failure (
  asset_key text PRIMARY KEY
);
CREATE TABLE havenline_internal.fixture_class_b_receipts (
  user_id uuid NOT NULL REFERENCES public.players,
  level integer NOT NULL,
  purchase_kind text NOT NULL CHECK (purchase_kind IN ('axe','exit','unrelated')),
  tender text NOT NULL CHECK (tender IN ('gems','resources','soft_currency')),
  receipt_id uuid NOT NULL,
  PRIMARY KEY (user_id, receipt_id)
);

CREATE FUNCTION havenline_internal.w1_authority_progress(p_user uuid)
RETURNS TABLE (level integer, revision bigint) LANGUAGE sql SET search_path = '' AS $$
  SELECT level, revision FROM havenline_internal.fixture_progress WHERE user_id = p_user
$$;
CREATE FUNCTION havenline_internal.w1_authority_plot_open(p_user uuid,p_offer text)
RETURNS boolean LANGUAGE sql SET search_path = '' AS $$
  SELECT plot_open AND p_offer IN ('fixture_plot','fixture_plot_two',
    'shore_approach','south_timber','east_logistics','north_lot')
  FROM havenline_internal.fixture_progress WHERE user_id = p_user
$$;
CREATE FUNCTION havenline_internal.w1_authority_non_plot_gem_receipt_count(p_user uuid,p_level integer)
RETURNS integer LANGUAGE sql SET search_path = '' AS $$
  SELECT count(*)::integer
  FROM havenline_internal.fixture_class_b_receipts AS r
  JOIN public.owned_asset_ledger AS l ON l.user_id = r.user_id AND l.request_id = r.receipt_id
  WHERE r.user_id = p_user AND r.level = p_level AND r.purchase_kind IN ('axe','exit')
    AND r.tender = 'gems' AND l.asset_key = 'gems' AND l.reason = 'store_spend' AND l.delta < 0
$$;
CREATE FUNCTION havenline_internal.w1_authority_verify_exit(p_user uuid,p_level integer,p_revision bigint,p_proof text,p_rule jsonb)
RETURNS boolean LANGUAGE sql SET search_path = '' AS $$
  SELECT EXISTS (
    SELECT FROM havenline_internal.fixture_progress
    WHERE user_id = p_user AND level = p_level AND revision = p_revision AND proof = p_proof
      AND p_rule = '{"fixture":true}'::jsonb
  )
$$;
CREATE FUNCTION havenline_internal.w1_authority_apply_delta(
  p_user uuid,p_id uuid,p_asset text,p_reason text,p_source text,p_delta integer
)
RETURNS boolean LANGUAGE plpgsql SET search_path = '' AS $$
DECLARE
  updated integer;
BEGIN
  IF EXISTS (SELECT FROM public.owned_asset_ledger WHERE user_id = p_user AND request_id = p_id) THEN
    RETURN false;
  END IF;
  UPDATE havenline_internal.fixture_balances SET balance = balance + p_delta
  WHERE user_id = p_user AND asset_key = p_asset AND balance + p_delta >= 0
  RETURNING balance INTO updated;
  IF NOT FOUND THEN RETURN false; END IF;
  INSERT INTO public.owned_asset_ledger VALUES (p_user,p_id,p_asset,p_reason,p_source,p_delta,updated);
  -- Exercising rollback when even a misbehaving bridge returns false
  -- after a tentative mutation.
  RETURN NOT EXISTS (SELECT FROM havenline_internal.fixture_failure WHERE asset_key = p_asset);
END
$$;
CREATE FUNCTION havenline_internal.w1_authority_admit(p_user uuid,p_level integer,p_key text)
RETURNS boolean LANGUAGE plpgsql SET search_path = '' AS $$
DECLARE
  allowed boolean;
BEGIN
  UPDATE havenline_internal.fixture_progress SET level = level + 1, revision = revision + 1
  WHERE user_id = p_user AND level = p_level
    AND p_key = 'admit_next_level:' || user_id::text || ':' || level || ':' || proof
  RETURNING admit_ok INTO allowed;
  RETURN COALESCE(allowed,false);
END
$$;
CREATE FUNCTION havenline_internal.fixture_gem_purchase(
  p_user uuid,p_level integer,p_kind text,p_receipt uuid,p_amount integer
)
RETURNS void LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
  PERFORM 1 FROM public.players WHERE user_id = p_user FOR UPDATE;
  IF havenline_internal.w1_authority_apply_delta(
    p_user,p_receipt,'gems','store_spend','fixture:' || p_kind,-p_amount
  ) THEN
    INSERT INTO havenline_internal.fixture_class_b_receipts VALUES (p_user,p_level,p_kind,'gems',p_receipt);
  END IF;
END
$$;
REVOKE ALL ON SCHEMA havenline_internal FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON ALL TABLES IN SCHEMA havenline_internal FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA havenline_internal FROM PUBLIC,anon,authenticated,service_role;
