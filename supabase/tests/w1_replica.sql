-- Run after w1_verified_authority.sql, only in the disposable fixture database.
CREATE SCHEMA auth;
CREATE TABLE auth.users(id uuid PRIMARY KEY);
CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql AS $$ SELECT current_setting('test.subject')::uuid $$;
\ir ../migrations/20261213090000_w1_replica.sql
\ir ../migrations/20261213090000_w1_replica.sql
DO $$
DECLARE
 u uuid := gen_random_uuid();
 other uuid := gen_random_uuid();
 body text := '{"version":18,"settlement":{}}';
 req jsonb := jsonb_build_object('revision',0,'payload',body,'checksum',encode(sha256(convert_to(body,'UTF8')),'hex'));
 response jsonb;
BEGIN
 INSERT INTO auth.users VALUES(u),(other);
 INSERT INTO public.players VALUES(u),(other);
 INSERT INTO public.cloud_saves VALUES(u,7,'verified');
 IF has_function_privilege('authenticated','public.write_replica(uuid,jsonb)','execute')
    OR has_function_privilege('anon','public.read_replica(uuid,jsonb)','execute')
    OR has_function_privilege('authenticated','public.prepare_account_deletion(uuid,jsonb)','execute') THEN RAISE EXCEPTION 'RPC exposed'; END IF;
 IF public.write_replica(u,req)->>'revision' IS DISTINCT FROM '1' THEN RAISE EXCEPTION 'create';END IF;
 IF public.read_replica(u,'{}')->>'payload' IS DISTINCT FROM body THEN RAISE EXCEPTION 'download';END IF;
 IF public.read_replica(other,'{}')->>'revision' IS DISTINCT FROM '0' THEN RAISE EXCEPTION 'isolation';END IF;
 IF public.write_replica(u,req||'{"revision":1}')->>'revision' IS DISTINCT FROM '2' THEN RAISE EXCEPTION 'update';END IF;
 response := public.write_replica(u,req||'{"revision":1}');
 IF response->>'status' IS DISTINCT FROM 'conflict' OR response->>'revision' IS DISTINCT FROM '2' OR response ? 'payload' THEN RAISE EXCEPTION 'stale';END IF;
 IF public.write_replica(u,req||'{"revision":2,"checksum":"bad"}')->>'status' IS DISTINCT FROM 'rejected' THEN RAISE EXCEPTION 'bad hash';END IF;
 IF NOT EXISTS(SELECT FROM public.cloud_saves WHERE user_id=u AND revision=7) THEN RAISE EXCEPTION 'authority';END IF;
 IF public.prepare_account_deletion(u,'{}')->>'status' IS DISTINCT FROM 'ready' THEN RAISE EXCEPTION 'trigger';END IF;
 DELETE FROM auth.users WHERE id=u;
 IF EXISTS(SELECT FROM public.players WHERE user_id=u) OR EXISTS(SELECT FROM public.cloud_saves WHERE user_id=u)
 OR EXISTS(SELECT FROM havenline_internal.w1_replica WHERE user_id=u)
 OR NOT EXISTS(SELECT FROM public.players WHERE user_id=other) THEN RAISE EXCEPTION 'account purge';END IF;
END $$;

-- Test policy isolation separately from the absence of client grants.
BEGIN;
GRANT USAGE ON SCHEMA havenline_internal,auth TO authenticated;
GRANT SELECT ON havenline_internal.w1_replica TO authenticated;
SET LOCAL test.subject = '00000000-0000-0000-0000-000000000010';
INSERT INTO auth.users VALUES (auth.uid()),('00000000-0000-0000-0000-000000000011');
INSERT INTO havenline_internal.w1_replica(user_id,revision,schema_version,payload,checksum)
  SELECT id,1,18,'{}',encode(sha256(convert_to('{}','UTF8')),'hex') FROM auth.users;
SET LOCAL ROLE authenticated;
DO $$
BEGIN
  IF (SELECT count(*) FROM havenline_internal.w1_replica) <> 1 OR
     NOT EXISTS (SELECT FROM havenline_internal.w1_replica WHERE user_id=auth.uid()) THEN
    RAISE EXCEPTION 'owner policy';
  END IF;
END $$;
ROLLBACK;
