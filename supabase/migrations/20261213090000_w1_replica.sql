-- Untrusted inventory replicas must never update verified cloud_saves or grant authority.
BEGIN;
CREATE TABLE IF NOT EXISTS havenline_internal.w1_replica (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  revision bigint NOT NULL CHECK (revision BETWEEN 1 AND 9007199254740991),
  schema_version integer NOT NULL CHECK (schema_version = 18),
  payload text NOT NULL CHECK (octet_length(payload) BETWEEN 2 AND 1048576),
  checksum text NOT NULL CHECK (checksum = encode(sha256(convert_to(payload,'UTF8')), 'hex')),
  updated_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE havenline_internal.w1_replica ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON havenline_internal.w1_replica FROM PUBLIC, anon, authenticated;
DROP POLICY IF EXISTS own_replica ON havenline_internal.w1_replica;
CREATE POLICY own_replica ON havenline_internal.w1_replica FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));

CREATE OR REPLACE FUNCTION public.read_replica(p_user_id uuid, p_request jsonb)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
  SELECT jsonb_build_object('status','ok','owner',p_user_id) ||
    coalesce((SELECT to_jsonb(r) - 'user_id' - 'updated_at'
      FROM havenline_internal.w1_replica r WHERE user_id=p_user_id), '{"revision":0}'::jsonb)
$$;

CREATE OR REPLACE FUNCTION public.write_replica(p_user_id uuid, p_request jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE
  expected bigint := (p_request->>'revision')::bigint;
  body text := p_request->>'payload';
  hash text := p_request->>'checksum';
  saved bigint;
BEGIN
  IF (expected BETWEEN 0 AND 9007199254740990 AND octet_length(body) <= 1048576
      AND body::jsonb->'version' = '18'::jsonb
      AND jsonb_typeof(body::jsonb->'settlement') = 'object'
      AND hash = encode(sha256(convert_to(body,'UTF8')), 'hex')) IS NOT TRUE THEN
    RETURN '{"status":"rejected","error":"invalid_save"}';
  END IF;
  IF expected = 0 THEN
    INSERT INTO havenline_internal.w1_replica(user_id,revision,schema_version,payload,checksum)
      VALUES (p_user_id,1,18,body,hash) ON CONFLICT DO NOTHING RETURNING revision INTO saved;
  ELSE
    UPDATE havenline_internal.w1_replica SET revision=revision+1, payload=body, checksum=hash,
      updated_at=now() WHERE user_id=p_user_id AND revision=expected RETURNING revision INTO saved;
  END IF;
  IF saved IS NULL THEN
    RETURN (public.read_replica(p_user_id,'{}') - 'payload') || '{"status":"conflict"}'::jsonb;
  END IF;
  RETURN jsonb_build_object('status','ok','owner',p_user_id,'revision',saved,'checksum',hash);
END
$$;

-- Auth Admin hard deletion fires this inside its transaction. A failed cleanup
-- rolls back the identity deletion too. Player FK cascades remove W1 receipts.
CREATE OR REPLACE FUNCTION havenline_internal.erase_w1_account()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  DELETE FROM havenline_internal.w1_completion_receipts WHERE user_id=OLD.id;
  DELETE FROM havenline_internal.w1_checkpoint_evidence WHERE user_id=OLD.id;
  DELETE FROM havenline_internal.w1_player_progress WHERE user_id=OLD.id;
  DELETE FROM public.cloud_saves WHERE user_id=OLD.id;
  DELETE FROM public.owned_asset_ledger WHERE user_id=OLD.id;
  DELETE FROM public.players WHERE user_id=OLD.id;
  RETURN OLD;
END
$$;
REVOKE ALL ON FUNCTION havenline_internal.erase_w1_account() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS erase_w1_account ON auth.users;
CREATE TRIGGER erase_w1_account BEFORE DELETE ON auth.users
  FOR EACH ROW EXECUTE FUNCTION havenline_internal.erase_w1_account();

-- Fail closed if the edge function was released ahead of the cleanup trigger.
CREATE OR REPLACE FUNCTION public.prepare_account_deletion(p_user_id uuid, p_request jsonb)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $$
  SELECT jsonb_build_object('status','ready','owner',p_user_id)
  WHERE EXISTS (SELECT FROM pg_trigger WHERE tgrelid='auth.users'::regclass
    AND tgname='erase_w1_account' AND tgenabled IN ('O','A')
    AND tgfoid='havenline_internal.erase_w1_account()'::regprocedure)
$$;
REVOKE ALL ON FUNCTION public.read_replica(uuid,jsonb),public.write_replica(uuid,jsonb),
  public.prepare_account_deletion(uuid,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.read_replica(uuid,jsonb),public.write_replica(uuid,jsonb),
  public.prepare_account_deletion(uuid,jsonb) TO service_role;
COMMIT;
