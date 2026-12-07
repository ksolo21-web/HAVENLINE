-- Disposable contract fixture for the tables and return envelopes read by migration 15+.
-- The outer gateway transactions, role checks and contention are exercised by w1_gateway.sql.
CREATE SCHEMA havenline_internal;
CREATE TABLE public.players(user_id uuid PRIMARY KEY);
CREATE TABLE public.owned_asset_catalog(asset_key text PRIMARY KEY CHECK(asset_key ~ '^[a-z][a-z0-9_]{1,63}$'),
  asset_kind text NOT NULL CHECK(asset_kind IN ('currency','stackable','entitlement')),enabled boolean DEFAULT true);
CREATE TABLE public.owned_asset_ledger(user_id uuid,request_id uuid,asset_key text,reason text,source_ref uuid,
  delta bigint,balance_after bigint,decided_at timestamptz,PRIMARY KEY(user_id,request_id));
CREATE TABLE public.cloud_saves(user_id uuid PRIMARY KEY,revision bigint,checksum text);
CREATE TABLE havenline_internal.store_config(singleton boolean PRIMARY KEY,billing_mode text);
CREATE TABLE havenline_internal.w1_player_progress(user_id uuid PRIMARY KEY,catalog_version text,local_level integer,world_complete boolean);
CREATE TABLE havenline_internal.w1_checkpoint_evidence(user_id uuid,revision bigint,checksum text,catalog_version text,local_level integer,
  completed_paid_bills jsonb,eligible_orders integer,verified_active_seconds bigint,PRIMARY KEY(user_id,revision));
CREATE TABLE havenline_internal.w1_exit_rules(catalog_version text,local_level integer,required_bills jsonb,eligible_orders integer,
  minimum_verified_active_seconds bigint,approved boolean DEFAULT false, PRIMARY KEY(catalog_version,local_level));
CREATE TABLE havenline_internal.w1_completion_receipts(user_id uuid,local_level integer,PRIMARY KEY(user_id,local_level));
CREATE FUNCTION public.apply_verified_asset_delta(uuid,uuid,text,text,uuid,bigint) RETURNS jsonb
LANGUAGE sql AS $$SELECT jsonb_build_object('status','asset_unavailable')$$;
CREATE FUNCTION public.complete_verified_w1_level(uuid,uuid,bigint,integer) RETURNS jsonb
LANGUAGE sql AS $$SELECT jsonb_build_object('status','progress_unverified')$$;
\ir ../migrations/20261207120000_w1_account_gateway.sql
\ir ../migrations/20261207120001_w1_account_catalog_seed.sql
\ir ../migrations/20261207120002_w1_verified_authority.sql
DO $$
DECLARE u uuid := gen_random_uuid(); w text:=repeat('a',64); rule jsonb;
BEGIN
  INSERT INTO public.players VALUES(u);
  INSERT INTO public.cloud_saves VALUES(u,1,w);
  INSERT INTO havenline_internal.w1_player_progress VALUES(u,'fixture',1,false);
  UPDATE havenline_internal.w1_level_catalog SET active=true WHERE level=1 RETURNING exit_rule INTO rule;
  INSERT INTO havenline_internal.w1_exit_rules VALUES('fixture',1,'{"station":true}',1,12,true);
  IF havenline_internal.w1_authority_verify_exit(u,1,1,w,rule) THEN RAISE EXCEPTION 'save alone admitted'; END IF;
  INSERT INTO havenline_internal.w1_checkpoint_evidence VALUES(u,1,w,'fixture',1,'{}',1,12);
  IF havenline_internal.w1_authority_verify_exit(u,1,1,w,rule) THEN RAISE EXCEPTION 'missing paid station admitted'; END IF;
  UPDATE havenline_internal.w1_checkpoint_evidence SET completed_paid_bills='{"station":true}';
  IF NOT havenline_internal.w1_authority_verify_exit(u,1,1,w,rule) THEN RAISE EXCEPTION 'verified evidence denied'; END IF;
  IF havenline_internal.w1_authority_verify_exit(gen_random_uuid(),1,1,w,rule) THEN RAISE EXCEPTION 'wrong user admitted'; END IF;
  UPDATE public.cloud_saves SET checksum=repeat('b',64);
  IF havenline_internal.w1_authority_verify_exit(u,1,1,w,rule) THEN RAISE EXCEPTION 'stale evidence admitted'; END IF;
  IF havenline_internal.w1_authority_apply_delta(u,gen_random_uuid(),'gems','level_reward','fixture',3)
    THEN RAISE EXCEPTION 'ledger rejection lost'; END IF;
  IF EXISTS(SELECT FROM havenline_internal.w1_reward_catalog WHERE asset_key IS NULL) THEN RAISE EXCEPTION 'unmapped reward'; END IF;
END $$;
