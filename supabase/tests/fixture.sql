-- Minimal disposable stand-ins for out-of-repository dependencies.
CREATE ROLE anon;
CREATE ROLE authenticated;
CREATE ROLE service_role;
CREATE SCHEMA auth;
CREATE SCHEMA havenline_internal;
CREATE TABLE auth.users(id uuid PRIMARY KEY);
CREATE TABLE auth.sessions(id uuid PRIMARY KEY,user_id uuid REFERENCES auth.users ON DELETE CASCADE);
CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS
$$SELECT nullif(current_setting('fixture.principal',true),'')::uuid$$;
CREATE TABLE public.players(user_id uuid PRIMARY KEY REFERENCES auth.users ON DELETE RESTRICT);
CREATE TABLE public.player_profiles(user_id uuid PRIMARY KEY REFERENCES public.players ON DELETE CASCADE);
CREATE TABLE public.cloud_saves(user_id uuid PRIMARY KEY REFERENCES public.players,revision integer);
CREATE TABLE public.cloud_save_receipts(user_id uuid REFERENCES public.cloud_saves);
CREATE TABLE havenline_internal.fixture_clock(user_id uuid PRIMARY KEY REFERENCES public.players ON DELETE CASCADE, epoch integer);
CREATE TABLE public.owned_asset_catalog(asset_key text PRIMARY KEY);
CREATE TABLE public.owned_asset_ledger(user_id uuid REFERENCES public.players ON DELETE CASCADE,
  request_id uuid,asset_key text,reason text,source_ref text,delta integer,balance_after integer,decided_at timestamptz);
CREATE TABLE havenline_internal.store_receipts(user_id uuid REFERENCES public.players ON DELETE CASCADE,
  request_id uuid,receipt_id uuid,sku text,once_key text,outcome jsonb,decided_at timestamptz);
CREATE TABLE havenline_internal.anonymized_asset_ledger(audit_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  asset_key text REFERENCES public.owned_asset_catalog ON DELETE RESTRICT,reason text,direction text,delta integer,decided_at timestamptz);
CREATE TABLE havenline_internal.anonymized_store_receipts(audit_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  sku text,status text,billing_mode text,charge_minor integer,currency text,gems_spent integer,grant_asset text,grant_units integer,decided_at timestamptz);
ALTER TABLE havenline_internal.anonymized_asset_ledger ENABLE ROW LEVEL SECURITY;
ALTER TABLE havenline_internal.anonymized_store_receipts ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON ALL TABLES IN SCHEMA havenline_internal FROM PUBLIC,anon,authenticated,service_role;
-- Stand-in for the deployed guarded function. Migration must retain its body
-- outside the two audited SELECT-list edits and retain its caller ACL.
CREATE FUNCTION public.delete_my_havenline_account(p_confirm boolean) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $fn$
DECLARE who uuid := auth.uid();
BEGIN
  IF p_confirm IS NOT TRUE OR who IS NULL THEN RAISE insufficient_privilege; END IF;
  PERFORM 1 FROM auth.users WHERE id=who FOR UPDATE;
  IF NOT FOUND THEN RETURN '{"status":"already_absent"}'; END IF;
  IF NOT EXISTS (SELECT FROM auth.sessions WHERE user_id=who AND id=current_setting('fixture.session')::uuid) THEN
    RAISE insufficient_privilege;
  END IF;
  PERFORM 1 FROM public.players WHERE user_id=who FOR UPDATE;
  INSERT INTO havenline_internal.anonymized_asset_ledger(asset_key,reason,direction,delta,decided_at)
    SELECT l.asset_key,l.reason,CASE WHEN l.delta<0 THEN 'debit' ELSE 'credit' END,l.delta,l.decided_at
    FROM public.owned_asset_ledger AS l WHERE l.user_id=who ORDER BY random();
  INSERT INTO havenline_internal.anonymized_store_receipts(sku,status,billing_mode,charge_minor,currency,gems_spent,grant_asset,grant_units,decided_at)
    SELECT r.sku,r.outcome->>'status',r.outcome->>'billing_mode',(r.outcome->>'charge_minor')::integer,
      r.outcome->>'currency',(r.outcome->>'gems_spent')::integer,r.outcome->>'grant_asset',(r.outcome->>'grant_units')::integer,r.decided_at
    FROM havenline_internal.store_receipts r WHERE r.user_id=who ORDER BY random();
  DELETE FROM public.cloud_save_receipts WHERE user_id=who;
  DELETE FROM public.cloud_saves WHERE user_id=who;
  DELETE FROM public.players WHERE user_id=who;
  DELETE FROM auth.users WHERE id=who;
  RETURN '{"status":"deleted"}';
END
$fn$;
REVOKE ALL ON FUNCTION public.delete_my_havenline_account(boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.delete_my_havenline_account(boolean) TO authenticated,service_role;
-- Simulate the existing admission fence for both stale-principal write paths.
CREATE FUNCTION public.ensure_player_profile() RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  IF NOT EXISTS (SELECT FROM auth.sessions WHERE id=current_setting('fixture.session')::uuid AND user_id=auth.uid()) THEN
    RAISE insufficient_privilege;
  END IF;
  INSERT INTO public.players VALUES(auth.uid()) ON CONFLICT DO NOTHING;
END $$;
CREATE FUNCTION public.write_cloud_save() RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
  PERFORM public.ensure_player_profile();
  INSERT INTO public.cloud_saves VALUES(auth.uid(),1) ON CONFLICT(user_id) DO UPDATE SET revision=public.cloud_saves.revision+1;
END $$;
