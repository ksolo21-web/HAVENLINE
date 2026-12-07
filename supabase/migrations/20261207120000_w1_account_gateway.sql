-- Adds the World 1 gateway independently of the existing account migrations.
-- No production prices or grants are implied by installing this migration.
BEGIN;

CREATE TABLE havenline_internal.w1_gateway_config (
  singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
  store_mode text NOT NULL DEFAULT 'test' CHECK (store_mode IN ('disabled', 'test')),
  enabled boolean NOT NULL DEFAULT false
);
INSERT INTO havenline_internal.w1_gateway_config DEFAULT VALUES;

CREATE TABLE havenline_internal.w1_plot_catalog (
  offer_id text PRIMARY KEY CHECK (offer_id ~ '^[a-zA-Z0-9_]{1,80}$'),
  level integer NOT NULL CHECK (level BETWEEN 1 AND 50),
  gems integer CHECK (gems > 0),
  active boolean NOT NULL DEFAULT false CHECK (NOT active OR gems IS NOT NULL)
);
CREATE TABLE havenline_internal.w1_level_catalog (
  level integer PRIMARY KEY CHECK (level BETWEEN 1 AND 50),
  class text NOT NULL CHECK (class IN ('ordinary','chapter_chest','pet_dog','pet_owl','pet_token')),
  exit_rule jsonb NOT NULL CHECK (jsonb_typeof(exit_rule) = 'object' AND exit_rule <> '{}'::jsonb),
  active boolean NOT NULL DEFAULT false
);
CREATE TABLE havenline_internal.w1_reward_catalog (
  reward_key text PRIMARY KEY CHECK (reward_key ~ '^[a-zA-Z0-9_-]{1,100}$'),
  level integer NOT NULL REFERENCES havenline_internal.w1_level_catalog,
  asset_key text REFERENCES public.owned_asset_catalog,
  quantity integer NOT NULL CHECK (quantity > 0),
  display jsonb NOT NULL CHECK (
    jsonb_typeof(display) = 'object' AND
    display ? 'kind' AND jsonb_typeof(display -> 'kind') = 'string' AND
    display ? 'label' AND jsonb_typeof(display -> 'label') = 'string'
  ),
  display_order integer NOT NULL DEFAULT 1 CHECK (display_order > 0)
);
CREATE TABLE havenline_internal.w1_plot_quotes (
  quote_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.players ON DELETE CASCADE,
  offer_id text NOT NULL REFERENCES havenline_internal.w1_plot_catalog,
  gems integer NOT NULL CHECK (gems > 0),
  expires_at timestamptz NOT NULL,
  UNIQUE (user_id, offer_id)
);
CREATE TABLE havenline_internal.w1_plot_receipts (
  user_id uuid NOT NULL REFERENCES public.players ON DELETE CASCADE,
  offer_id text NOT NULL REFERENCES havenline_internal.w1_plot_catalog,
  quote_id uuid NOT NULL UNIQUE,
  idempotency_key text NOT NULL UNIQUE,
  gems integer NOT NULL CHECK (gems > 0),
  response jsonb NOT NULL,
  PRIMARY KEY (user_id, offer_id)
);
CREATE TABLE havenline_internal.w1_level_receipts (
  user_id uuid NOT NULL REFERENCES public.players ON DELETE CASCADE,
  level integer NOT NULL REFERENCES havenline_internal.w1_level_catalog,
  exit_receipt_hash text NOT NULL,
  client_revision bigint NOT NULL,
  idempotency_key text NOT NULL UNIQUE,
  response jsonb NOT NULL,
  PRIMARY KEY (user_id, level)
);
CREATE TABLE havenline_internal.w1_reward_receipts (
  user_id uuid NOT NULL REFERENCES public.players ON DELETE CASCADE,
  level integer NOT NULL,
  reward_key text NOT NULL REFERENCES havenline_internal.w1_reward_catalog,
  PRIMARY KEY (user_id, reward_key),
  FOREIGN KEY (user_id, level)
    REFERENCES havenline_internal.w1_level_receipts (user_id, level) ON DELETE CASCADE
);
CREATE TABLE havenline_internal.w1_seen_classes (
  user_id uuid NOT NULL REFERENCES public.players ON DELETE CASCADE,
  class text NOT NULL CHECK (class IN ('ordinary','chapter_chest','pet_dog','pet_owl','pet_token')),
  PRIMARY KEY (user_id, class)
);
CREATE TABLE havenline_internal.w1_admission_receipts (
  user_id uuid NOT NULL,
  level integer NOT NULL,
  idempotency_key text NOT NULL UNIQUE,
  response jsonb NOT NULL,
  PRIMARY KEY (user_id, level),
  FOREIGN KEY (user_id, level)
    REFERENCES havenline_internal.w1_level_receipts (user_id, level) ON DELETE CASCADE
);

DO $$
DECLARE
  tbl text;
BEGIN
  FOREACH tbl IN ARRAY ARRAY[
    'w1_gateway_config','w1_plot_catalog','w1_level_catalog','w1_reward_catalog','w1_plot_quotes',
    'w1_plot_receipts','w1_level_receipts','w1_reward_receipts','w1_seen_classes','w1_admission_receipts'
  ] LOOP
    EXECUTE format('ALTER TABLE havenline_internal.%I ENABLE ROW LEVEL SECURITY', tbl);
    EXECUTE format('REVOKE ALL ON havenline_internal.%I FROM PUBLIC, anon, authenticated, service_role', tbl);
  END LOOP;
END
$$;

CREATE FUNCTION havenline_internal.w1_gateway_ready(p_plot boolean)
RETURNS boolean LANGUAGE sql STABLE SET search_path = '' AS $$
  SELECT EXISTS (
    SELECT FROM havenline_internal.w1_gateway_config
    WHERE enabled AND (NOT p_plot OR store_mode = 'test')
  )
  AND pg_catalog.to_regprocedure('havenline_internal.w1_authority_progress(uuid)') IS NOT NULL
  AND pg_catalog.to_regprocedure('havenline_internal.w1_authority_plot_open(uuid,text)') IS NOT NULL
  AND pg_catalog.to_regprocedure('havenline_internal.w1_authority_verify_exit(uuid,integer,bigint,text,jsonb)') IS NOT NULL
  AND pg_catalog.to_regprocedure('havenline_internal.w1_authority_apply_delta(uuid,uuid,text,text,text,integer)') IS NOT NULL
  AND pg_catalog.to_regprocedure('havenline_internal.w1_authority_admit(uuid,integer,text)') IS NOT NULL
$$;
CREATE FUNCTION havenline_internal.w1_rejected(p_error text)
RETURNS jsonb LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
  SELECT jsonb_build_object('ok', false, 'status', 'rejected', 'error', p_error)
$$;
CREATE FUNCTION havenline_internal.w1_unavailable()
RETURNS jsonb LANGUAGE sql IMMUTABLE SET search_path = '' AS $$
  SELECT jsonb_build_object('ok', false, 'status', 'pending', 'error', 'service_unavailable')
$$;

CREATE FUNCTION havenline_internal.w1_ledger_id(p_key text)
RETURNS uuid LANGUAGE sql IMMUTABLE STRICT SET search_path = '' AS $$
  SELECT left(encode(sha256(convert_to('havenline:w1:' || p_key, 'UTF8')), 'hex'), 32)::uuid
$$;

CREATE FUNCTION public.quote_plot_gems(p_user_id uuid, p_request jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  offer text := p_request ->> 'offer_id';
  price havenline_internal.w1_plot_catalog%ROWTYPE;
  quote havenline_internal.w1_plot_quotes%ROWTYPE;
  previous havenline_internal.w1_plot_receipts%ROWTYPE;
  current_level integer;
  at_time timestamptz;
BEGIN
  IF NOT havenline_internal.w1_gateway_ready(true) THEN RETURN havenline_internal.w1_unavailable(); END IF;
  IF offer IS NULL OR offer !~ '^[a-zA-Z0-9_]{1,80}$' THEN RETURN havenline_internal.w1_rejected('invalid_request'); END IF;
  PERFORM 1 FROM public.players WHERE user_id = p_user_id FOR UPDATE;
  IF NOT FOUND THEN RETURN havenline_internal.w1_rejected('account_unavailable'); END IF;
  -- Recover a lost response after the client discarded its local quote.
  SELECT * INTO previous FROM havenline_internal.w1_plot_receipts WHERE user_id = p_user_id AND offer_id = offer;
  IF FOUND THEN
    RETURN jsonb_build_object('ok', true, 'status', 'ok', 'offer_id', offer, 'quote_id', previous.quote_id, 'gems', previous.gems);
  END IF;
  SELECT p.level INTO current_level FROM havenline_internal.w1_authority_progress(p_user_id) AS p;
  SELECT * INTO price FROM havenline_internal.w1_plot_catalog WHERE offer_id = offer AND active;
  IF NOT FOUND OR current_level IS DISTINCT FROM price.level OR
      havenline_internal.w1_authority_plot_open(p_user_id, offer) IS DISTINCT FROM true THEN
    RETURN havenline_internal.w1_rejected('offer_unavailable');
  END IF;
  at_time := pg_catalog.clock_timestamp();
  SELECT * INTO quote FROM havenline_internal.w1_plot_quotes WHERE user_id = p_user_id AND offer_id = offer;
  IF NOT FOUND OR quote.expires_at <= at_time OR quote.gems <> price.gems THEN
    INSERT INTO havenline_internal.w1_plot_quotes (user_id, offer_id, gems, expires_at)
    VALUES (p_user_id, offer, price.gems, at_time + interval '10 minutes')
    ON CONFLICT (user_id, offer_id) DO UPDATE
      SET quote_id = EXCLUDED.quote_id, gems = EXCLUDED.gems, expires_at = EXCLUDED.expires_at
    RETURNING * INTO quote;
  END IF;
  RETURN jsonb_build_object('ok', true, 'status', 'ok', 'offer_id', offer,
    'quote_id', quote.quote_id, 'gems', quote.gems, 'expires_at', quote.expires_at,
    'server_time', floor(extract(epoch FROM at_time))::bigint);
END
$$;

CREATE FUNCTION public.confirm_plot_gems(p_user_id uuid, p_request jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  offer text := p_request ->> 'offer_id';
  request_key text := p_request ->> 'idempotency_key';
  quote havenline_internal.w1_plot_quotes%ROWTYPE;
  previous havenline_internal.w1_plot_receipts%ROWTYPE;
  expected_quote uuid;
  amount integer;
  current_level integer;
  quote_level integer;
  result jsonb;
BEGIN
  IF NOT havenline_internal.w1_gateway_ready(true) THEN RETURN havenline_internal.w1_unavailable(); END IF;
  IF offer IS NULL OR offer !~ '^[a-zA-Z0-9_]{1,80}$'
      OR request_key IS DISTINCT FROM ('plot_gems:' || p_user_id::text || ':' || offer)
      OR COALESCE(p_request ->> 'quote_id', '') !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
      OR COALESCE(p_request ->> 'gems', '') !~ '^[1-9][0-9]{0,9}$' THEN
    RETURN havenline_internal.w1_rejected('invalid_request');
  END IF;
  IF (p_request ->> 'gems')::bigint > 2147483647 THEN RETURN havenline_internal.w1_rejected('invalid_request'); END IF;
  expected_quote := (p_request ->> 'quote_id')::uuid;
  amount := (p_request ->> 'gems')::integer;
  PERFORM 1 FROM public.players WHERE user_id = p_user_id FOR UPDATE;
  IF NOT FOUND THEN RETURN havenline_internal.w1_rejected('account_unavailable'); END IF;
  SELECT * INTO previous FROM havenline_internal.w1_plot_receipts WHERE user_id = p_user_id AND offer_id = offer;
  IF FOUND THEN
    IF previous.quote_id IS DISTINCT FROM expected_quote OR previous.gems IS DISTINCT FROM amount THEN
      RETURN havenline_internal.w1_rejected('request_conflict');
    END IF;
    RETURN previous.response;
  END IF;
  SELECT * INTO quote FROM havenline_internal.w1_plot_quotes
  WHERE user_id = p_user_id AND offer_id = offer AND quote_id = expected_quote;
  IF NOT FOUND OR quote.expires_at <= pg_catalog.clock_timestamp() OR quote.gems <> amount THEN
    RETURN havenline_internal.w1_rejected('quote_invalid');
  END IF;
  SELECT p.level INTO current_level FROM havenline_internal.w1_authority_progress(p_user_id) AS p;
  SELECT level INTO quote_level FROM havenline_internal.w1_plot_catalog WHERE offer_id = offer AND active;
  IF NOT FOUND OR current_level IS DISTINCT FROM quote_level OR
      havenline_internal.w1_authority_plot_open(p_user_id, offer) IS DISTINCT FROM true THEN
    RETURN havenline_internal.w1_rejected('offer_unavailable');
  END IF;
  BEGIN
    IF havenline_internal.w1_authority_apply_delta(
      p_user_id, havenline_internal.w1_ledger_id(request_key),
      'gems', 'store_spend', request_key, -quote.gems
    ) IS DISTINCT FROM true THEN
      RAISE SQLSTATE 'P0H01';
    END IF;
    result := jsonb_build_object('ok', true, 'status', 'ok', 'offer_id', offer, 'gems', quote.gems,
      'idempotency_key', request_key, 'receipt', gen_random_uuid(),
      'server_time', floor(extract(epoch FROM pg_catalog.clock_timestamp()))::bigint);
    INSERT INTO havenline_internal.w1_plot_receipts (user_id, offer_id, quote_id, idempotency_key, gems, response)
    VALUES (p_user_id, offer, quote.quote_id, request_key, quote.gems, result);
    DELETE FROM havenline_internal.w1_plot_quotes WHERE user_id = p_user_id AND offer_id = offer;
  EXCEPTION WHEN SQLSTATE 'P0H01' THEN
    RETURN havenline_internal.w1_rejected('ledger_declined');
  END;
  RETURN result;
END
$$;

CREATE FUNCTION public.confirm_level_complete(p_user_id uuid, p_request jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  request_key text := p_request ->> 'idempotency_key';
  witness text := p_request ->> 'exit_receipt_hash';
  completed_level integer;
  revision bigint;
  progress record;
  previous havenline_internal.w1_level_receipts%ROWTYPE;
  catalog havenline_internal.w1_level_catalog%ROWTYPE;
  reward havenline_internal.w1_reward_catalog%ROWTYPE;
  seen_before boolean;
  seen jsonb;
  grants jsonb := '[]'::jsonb;
  result jsonb;
BEGIN
  IF NOT havenline_internal.w1_gateway_ready(false) THEN RETURN havenline_internal.w1_unavailable(); END IF;
  IF COALESCE(p_request ->> 'level', '') !~ '^([1-9]|[1-4][0-9]|50)$'
    OR COALESCE(p_request ->> 'client_revision', '') !~ '^(0|[1-9][0-9]{0,15})$'
    OR COALESCE(witness, '') !~ '^[0-9a-f]{64}$' THEN
    RETURN havenline_internal.w1_rejected('invalid_request');
  END IF;
  completed_level := (p_request ->> 'level')::integer;
  revision := (p_request ->> 'client_revision')::bigint;
  IF request_key IS DISTINCT FROM ('level_complete:' || p_user_id::text || ':' || completed_level || ':' || witness) THEN
    RETURN havenline_internal.w1_rejected('invalid_request');
  END IF;
  PERFORM 1 FROM public.players WHERE user_id = p_user_id FOR UPDATE;
  IF NOT FOUND THEN RETURN havenline_internal.w1_rejected('account_unavailable'); END IF;
  SELECT * INTO previous FROM havenline_internal.w1_level_receipts WHERE user_id = p_user_id AND level = completed_level;
  IF FOUND THEN
    IF previous.idempotency_key IS DISTINCT FROM request_key THEN RETURN havenline_internal.w1_rejected('request_conflict'); END IF;
    RETURN previous.response;
  END IF;
  SELECT * INTO progress FROM havenline_internal.w1_authority_progress(p_user_id);
  IF progress.level IS DISTINCT FROM completed_level OR progress.revision IS DISTINCT FROM revision THEN
    RETURN havenline_internal.w1_rejected('stale_revision');
  END IF;
  SELECT * INTO catalog FROM havenline_internal.w1_level_catalog WHERE level = completed_level AND active;
  IF NOT FOUND OR havenline_internal.w1_authority_verify_exit(
    p_user_id, completed_level, revision, witness, catalog.exit_rule
  ) IS DISTINCT FROM true THEN
    RETURN havenline_internal.w1_rejected('exit_not_met');
  END IF;
  IF EXISTS (
    SELECT FROM havenline_internal.w1_reward_catalog WHERE level = completed_level AND asset_key IS NULL
  ) THEN RETURN havenline_internal.w1_unavailable(); END IF;
  SELECT EXISTS (
    SELECT FROM havenline_internal.w1_seen_classes WHERE user_id = p_user_id AND class = catalog.class
  ) INTO seen_before;

  -- A PL/pgSQL exception subtransaction rolls back every ledger row, receipt
  -- and seen flag together when the ledger rejects any item in the grant set.
  BEGIN
    INSERT INTO havenline_internal.w1_level_receipts
      (user_id, level, exit_receipt_hash, client_revision, idempotency_key, response)
    VALUES (p_user_id, completed_level, witness, revision, request_key, '{}'::jsonb);
    FOR reward IN
      SELECT * FROM havenline_internal.w1_reward_catalog WHERE level = completed_level ORDER BY display_order, reward_key
    LOOP
      IF havenline_internal.w1_authority_apply_delta(
        p_user_id, havenline_internal.w1_ledger_id(request_key || ':' || reward.reward_key),
        reward.asset_key, 'level_reward', request_key || ':' || reward.reward_key, reward.quantity
      ) IS DISTINCT FROM true THEN
        RAISE SQLSTATE 'P0H01';
      END IF;
      INSERT INTO havenline_internal.w1_reward_receipts (user_id, level, reward_key)
      VALUES (p_user_id, completed_level, reward.reward_key);
      grants := grants || jsonb_build_array(reward.display ||
        jsonb_build_object('id', reward.reward_key, 'qty', reward.quantity));
    END LOOP;
    INSERT INTO havenline_internal.w1_seen_classes (user_id, class)
    VALUES (p_user_id, catalog.class) ON CONFLICT DO NOTHING;
    SELECT jsonb_object_agg(class, true) INTO seen FROM havenline_internal.w1_seen_classes WHERE user_id = p_user_id;
    result := jsonb_build_object('ok', true, 'status', 'ok', 'receipt', request_key, 'grants', grants,
      'sequence_seen', seen, 'previously_seen', seen_before, 'next_level_admitted', false,
      'server_time', floor(extract(epoch FROM pg_catalog.clock_timestamp()))::bigint);
    UPDATE havenline_internal.w1_level_receipts SET response = result
    WHERE user_id = p_user_id AND level = completed_level;
  EXCEPTION WHEN SQLSTATE 'P0H01' THEN
    RETURN havenline_internal.w1_rejected('ledger_declined');
  END;
  RETURN result;
END
$$;

CREATE FUNCTION public.admit_next_level(p_user_id uuid, p_request jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  request_key text := p_request ->> 'idempotency_key';
  witness text := p_request ->> 'exit_receipt_hash';
  completed_level integer;
  revision bigint;
  previous havenline_internal.w1_admission_receipts%ROWTYPE;
  confirmed havenline_internal.w1_level_receipts%ROWTYPE;
  progress record;
  result jsonb;
BEGIN
  IF NOT havenline_internal.w1_gateway_ready(false) THEN RETURN havenline_internal.w1_unavailable(); END IF;
  IF COALESCE(p_request ->> 'level', '') !~ '^([1-9]|[1-4][0-9]|50)$'
    OR COALESCE(p_request ->> 'client_revision', '') !~ '^(0|[1-9][0-9]{0,15})$'
    OR COALESCE(witness, '') !~ '^[0-9a-f]{64}$' THEN
    RETURN havenline_internal.w1_rejected('invalid_request');
  END IF;
  completed_level := (p_request ->> 'level')::integer;
  revision := (p_request ->> 'client_revision')::bigint;
  IF request_key IS DISTINCT FROM ('admit_next_level:' || p_user_id::text || ':' || completed_level || ':' || witness) THEN
    RETURN havenline_internal.w1_rejected('invalid_request');
  END IF;
  PERFORM 1 FROM public.players WHERE user_id = p_user_id FOR UPDATE;
  IF NOT FOUND THEN RETURN havenline_internal.w1_rejected('account_unavailable'); END IF;
  SELECT * INTO previous FROM havenline_internal.w1_admission_receipts WHERE user_id = p_user_id AND level = completed_level;
  IF FOUND THEN
    IF previous.idempotency_key IS DISTINCT FROM request_key THEN RETURN havenline_internal.w1_rejected('request_conflict'); END IF;
    RETURN previous.response;
  END IF;
  SELECT * INTO confirmed FROM havenline_internal.w1_level_receipts WHERE user_id = p_user_id AND level = completed_level;
  IF NOT FOUND OR confirmed.exit_receipt_hash IS DISTINCT FROM witness THEN
    RETURN havenline_internal.w1_rejected('confirmation_required');
  END IF;
  SELECT * INTO progress FROM havenline_internal.w1_authority_progress(p_user_id);
  IF progress.level IS DISTINCT FROM completed_level OR completed_level >= 50 THEN
    RETURN havenline_internal.w1_rejected('admission_unavailable');
  END IF;
  -- A replay may use the current canonical revision after a saved restart.
  IF revision IS DISTINCT FROM confirmed.client_revision AND revision IS DISTINCT FROM progress.revision THEN
    RETURN havenline_internal.w1_rejected('stale_revision');
  END IF;
  -- Canonical advancement belongs solely to the owner-controlled adapter.
  -- It must use the existing canonical progression writer in this transaction.
  BEGIN
    IF havenline_internal.w1_authority_admit(p_user_id, completed_level, request_key) IS DISTINCT FROM true THEN
      RAISE SQLSTATE 'P0H02';
    END IF;
    result := jsonb_build_object('ok', true, 'status', 'ok', 'receipt', request_key, 'next_level_admitted', true,
      'next_level', completed_level + 1, 'server_time', floor(extract(epoch FROM pg_catalog.clock_timestamp()))::bigint);
    INSERT INTO havenline_internal.w1_admission_receipts (user_id, level, idempotency_key, response)
    VALUES (p_user_id, completed_level, request_key, result);
  EXCEPTION WHEN SQLSTATE 'P0H02' THEN
    RETURN havenline_internal.w1_rejected('admission_unavailable');
  END;
  RETURN result;
END
$$;

REVOKE ALL ON FUNCTION havenline_internal.w1_gateway_ready(boolean),
  havenline_internal.w1_rejected(text), havenline_internal.w1_unavailable(), havenline_internal.w1_ledger_id(text)
  FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.quote_plot_gems(uuid,jsonb), public.confirm_plot_gems(uuid,jsonb),
  public.confirm_level_complete(uuid,jsonb), public.admit_next_level(uuid,jsonb)
  FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.quote_plot_gems(uuid,jsonb), public.confirm_plot_gems(uuid,jsonb),
  public.confirm_level_complete(uuid,jsonb), public.admit_next_level(uuid,jsonb)
  TO service_role;

COMMIT;
