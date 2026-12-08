\set ON_ERROR_STOP on
\ir w1_gateway_fixture.sql
\ir ../migrations/20261207120000_w1_account_gateway.sql

CREATE FUNCTION pg_temp.assert_true(test_name text, result boolean) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF result IS DISTINCT FROM true THEN RAISE EXCEPTION 'failed: %', test_name; END IF;
  RAISE NOTICE 'passed: %', test_name;
END
$$;

CREATE FUNCTION pg_temp.plot_request(p_player uuid,p_quote jsonb) RETURNS jsonb LANGUAGE sql AS $$
  SELECT jsonb_build_object('offer_id',p_quote->>'offer_id','quote_id',p_quote->>'quote_id','gems',p_quote->'gems',
    'idempotency_key','plot_gems:'||p_player::text||':'||(p_quote->>'offer_id'))
$$;

DO $$
DECLARE
  fn text;
BEGIN
  FOREACH fn IN ARRAY ARRAY['quote_plot_gems','confirm_plot_gems','confirm_level_complete','admit_next_level'] LOOP
    PERFORM pg_temp.assert_true(fn || ' denies client roles', NOT has_function_privilege('anon',format('public.%I(uuid,jsonb)',fn),'EXECUTE')
      AND NOT has_function_privilege('authenticated',format('public.%I(uuid,jsonb)',fn),'EXECUTE')
      AND has_function_privilege('service_role',format('public.%I(uuid,jsonb)',fn),'EXECUTE'));
    PERFORM pg_temp.assert_true(fn || ' uses pinned path and definer', (
      SELECT prosecdef AND proconfig = ARRAY['search_path=""']
      FROM pg_proc WHERE oid=to_regprocedure(format('public.%I(uuid,jsonb)',fn))));
  END LOOP;
END
$$;

DO $$
DECLARE
  player uuid := '00000000-0000-4000-8000-000000000001';
  other_player uuid := '00000000-0000-4000-8000-000000000002';
  proof text := repeat('a',64);
  completion jsonb;
  admission jsonb;
  quote jsonb;
  spend jsonb;
  reply jsonb;
BEGIN
  PERFORM pg_temp.assert_true('default migration is disabled', public.quote_plot_gems(player,'{}') ->> 'status' = 'pending');
  INSERT INTO public.players VALUES (player), (other_player);
  INSERT INTO public.owned_asset_catalog VALUES ('gems'), ('fixture_title'), ('soft_currency');
  INSERT INTO havenline_internal.fixture_progress VALUES (player,1,7,proof,true,true),(other_player,1,7,NULL,true,true);
  INSERT INTO havenline_internal.fixture_balances VALUES (player,'gems',6),(player,'fixture_title',0),
    (other_player,'gems',10),(other_player,'fixture_title',0);
  INSERT INTO havenline_internal.w1_plot_catalog VALUES
    ('fixture_plot',1,'fixture_receipt_one','{"wood":8}',8,8,4,true),
    ('fixture_plot_two',1,'fixture_receipt_two','{"wood":8}',8,8,4,true);
  INSERT INTO havenline_internal.w1_level_catalog VALUES (1,'ordinary','{"fixture":true}',true),(2,'ordinary','{"fixture":true}',true);
  INSERT INTO havenline_internal.w1_reward_catalog (reward_key,level,asset_key,quantity,display) VALUES
    ('fixture-r1',1,'gems',2,'{"kind":"gems","label":"Fixture gems"}'),
    ('fixture-r2',1,'fixture_title',1,'{"kind":"title","label":"Fixture title"}');
  UPDATE havenline_internal.w1_gateway_config SET enabled=true, store_mode='disabled';
  PERFORM pg_temp.assert_true('store mode keeps tender off', public.quote_plot_gems(player,'{"offer_id":"fixture_plot"}') ->> 'status' = 'pending');
  UPDATE havenline_internal.w1_gateway_config SET store_mode='test';
  PERFORM pg_temp.assert_true('no quote for unknown plot', public.quote_plot_gems(player,'{"offer_id":"unknown"}') ->> 'status' = 'rejected');
  quote := public.quote_plot_gems(player,'{"offer_id":"fixture_plot"}');
  PERFORM pg_temp.assert_true('catalog sets price and expiry', (quote->>'gems')::integer=4 AND (quote->>'expires_at')::timestamptz > clock_timestamp());
  spend := pg_temp.plot_request(player,quote);
  PERFORM pg_temp.assert_true('forged quote id rejects', public.confirm_plot_gems(player,spend||'{"quote_id":"00000000-0000-4000-8000-000000000888"}') ->> 'status'='rejected');
  PERFORM pg_temp.assert_true('client cannot set price', public.confirm_plot_gems(player,spend||'{"gems":1}') ->> 'status'='rejected');
  PERFORM pg_temp.assert_true('cross-user quote rejects', public.confirm_plot_gems(other_player,
    spend||jsonb_build_object('idempotency_key','plot_gems:'||other_player::text||':fixture_plot')) ->> 'status'='rejected');
  UPDATE havenline_internal.w1_plot_catalog SET typ_minutes=10,base_gems=5 WHERE offer_id='fixture_plot';
  PERFORM pg_temp.assert_true('catalog change invalidates a valid unexpired quote',
    public.confirm_plot_gems(player,spend)->>'error'='quote_stale');
  quote := public.quote_plot_gems(player,'{"offer_id":"fixture_plot"}');
  PERFORM pg_temp.assert_true('new catalog inputs recompute price', quote->>'gems'='5' AND quote->>'quote_id'<>spend->>'quote_id');
  UPDATE havenline_internal.w1_plot_catalog SET base_gems=4 WHERE offer_id='fixture_plot';
  PERFORM pg_temp.assert_true('mismatched reviewed base fails closed',
    public.quote_plot_gems(player,'{"offer_id":"fixture_plot"}')->>'status'='pending');
  UPDATE havenline_internal.w1_plot_catalog SET typ_minutes=8 WHERE offer_id='fixture_plot';
  quote := public.quote_plot_gems(player,'{"offer_id":"fixture_plot"}');
  spend := pg_temp.plot_request(player,quote);
  UPDATE havenline_internal.w1_plot_quotes SET expires_at=clock_timestamp()-interval '1 second';
  PERFORM pg_temp.assert_true('expired quote rejects with no debit', public.confirm_plot_gems(player,spend) ->> 'status'='rejected'
    AND NOT EXISTS (SELECT FROM public.owned_asset_ledger));
  quote := public.quote_plot_gems(player,'{"offer_id":"fixture_plot"}');
  spend := spend||jsonb_build_object('quote_id',quote->>'quote_id');
  INSERT INTO havenline_internal.fixture_failure VALUES ('gems');
  PERFORM pg_temp.assert_true('plot mutation rolls back on helper failure', public.confirm_plot_gems(player,spend) ->> 'status'='rejected'
    AND NOT EXISTS (SELECT FROM public.owned_asset_ledger));
  DELETE FROM havenline_internal.fixture_failure;
  reply := public.confirm_plot_gems(player,spend);
  PERFORM pg_temp.assert_true('paid quote debits once and replays', reply->>'status'='ok' AND reply->>'receipt_id'='fixture_receipt_one'
    AND public.confirm_plot_gems(player,spend)=reply
    AND (SELECT count(*) FROM public.owned_asset_ledger WHERE user_id=player AND delta=-4 AND reason='store_spend')=1);
  quote := public.quote_plot_gems(player,'{"offer_id":"fixture_plot_two"}');
  PERFORM pg_temp.assert_true('insufficient balance at the new price cannot debit',
    quote->>'gems'='5' AND public.confirm_plot_gems(player,pg_temp.plot_request(player,quote))->>'error'='ledger_declined'
    AND (SELECT balance FROM havenline_internal.fixture_balances WHERE user_id=player AND asset_key='gems')=2);
  UPDATE havenline_internal.fixture_progress SET plot_open=false WHERE user_id=player;
  PERFORM pg_temp.assert_true('an equivalent resource payment closes previously quoted Gem tender',
    public.confirm_plot_gems(player,pg_temp.plot_request(player,quote))->>'error'='offer_unavailable');
  completion := jsonb_build_object('level',1,'exit_receipt_hash',proof,'client_revision',7,
    'idempotency_key','level_complete:'||player::text||':1:'||proof);
  admission := completion||jsonb_build_object('idempotency_key','admit_next_level:'||player::text||':1:'||proof);
  PERFORM pg_temp.assert_true('cannot admit before confirmed completion', public.admit_next_level(player,admission) ->> 'status'='rejected');
  PERFORM pg_temp.assert_true('forged exit rejects', public.confirm_level_complete(player,
    completion||jsonb_build_object('exit_receipt_hash',repeat('b',64),'idempotency_key','level_complete:'||player::text||':1:'||repeat('b',64))) ->> 'status'='rejected');
  PERFORM pg_temp.assert_true('stale progress rejects', public.confirm_level_complete(player,
    completion||'{"client_revision":6}') ->> 'status'='rejected');
  PERFORM pg_temp.assert_true('copied exit matches no other player', public.confirm_level_complete(other_player,
    completion||jsonb_build_object('idempotency_key','level_complete:'||other_player::text||':1:'||proof)) ->> 'status'='rejected');
  UPDATE havenline_internal.w1_reward_catalog SET asset_key=NULL WHERE reward_key='fixture-r2';
  PERFORM pg_temp.assert_true('unmapped catalog row is pending and ungranted', public.confirm_level_complete(player,completion) ->> 'status'='pending'
    AND NOT EXISTS (SELECT FROM public.owned_asset_ledger WHERE reason='level_reward'));
  UPDATE havenline_internal.w1_reward_catalog SET asset_key='fixture_title' WHERE reward_key='fixture-r2';
  INSERT INTO havenline_internal.fixture_failure VALUES ('fixture_title');
  PERFORM pg_temp.assert_true('partial grants and seen flags roll back', public.confirm_level_complete(player,completion) ->> 'status'='rejected'
    AND NOT EXISTS (SELECT FROM public.owned_asset_ledger WHERE reason='level_reward')
    AND NOT EXISTS (SELECT FROM havenline_internal.w1_level_receipts)
    AND NOT EXISTS (SELECT FROM havenline_internal.w1_seen_classes));
  DELETE FROM havenline_internal.fixture_failure;
  reply := public.confirm_level_complete(player,completion);
  PERFORM pg_temp.assert_true('confirmed rewards are exact and idempotent', reply ->> 'status'='ok'
    AND jsonb_array_length(reply->'grants')=2 AND public.confirm_level_complete(player,completion)=reply
    AND (SELECT count(*) FROM public.owned_asset_ledger WHERE user_id=player AND reason='level_reward')=2
    AND reply->'sequence_seen'='{"ordinary":true}' AND reply->'previously_seen'='false');
  PERFORM pg_temp.assert_true('completion never advances canonical level', (SELECT level FROM havenline_internal.fixture_progress WHERE user_id=player)=1);
  UPDATE havenline_internal.fixture_progress SET admit_ok=false WHERE user_id=player;
  PERFORM pg_temp.assert_true('admission helper failure rolls back current level', public.admit_next_level(player,admission) ->> 'status'='rejected'
    AND (SELECT level FROM havenline_internal.fixture_progress WHERE user_id=player)=1);
  UPDATE havenline_internal.fixture_progress SET admit_ok=true, revision=8 WHERE user_id=player;
  PERFORM pg_temp.assert_true('existing confirm can replay after another canonical save',
    public.confirm_level_complete(player,completion||'{"client_revision":8}')=reply);
  PERFORM pg_temp.assert_true('unrelated revision cannot admit a confirmed level',
    public.admit_next_level(player,admission||'{"client_revision":9}') ->> 'status'='rejected');
  reply := public.admit_next_level(player,admission||'{"client_revision":8}');
  PERFORM pg_temp.assert_true('admission advances only once', reply->>'status'='ok'
    AND public.admit_next_level(player,admission)=reply
    AND (SELECT level FROM havenline_internal.fixture_progress WHERE user_id=player)=2);
  PERFORM pg_temp.assert_true('other player balance untouched', (SELECT balance FROM havenline_internal.fixture_balances WHERE user_id=other_player AND asset_key='gems')=10);
END
$$;

DO $$
DECLARE
  player uuid := '00000000-0000-4000-8000-000000000004';
  other_player uuid := '00000000-0000-4000-8000-000000000005';
  axe_receipt uuid := '00000000-0000-4000-8000-000000000090';
  exit_receipt uuid := '00000000-0000-4000-8000-000000000091';
  first_quote jsonb;
  second_quote jsonb;
  second_request jsonb;
  original_request jsonb;
  original_reply jsonb;
  second_reply jsonb;
BEGIN
  INSERT INTO public.players VALUES (player),(other_player);
  INSERT INTO havenline_internal.fixture_progress VALUES (player,8,0,NULL,true,true),(other_player,9,0,NULL,true,true);
  INSERT INTO havenline_internal.fixture_balances VALUES (player,'gems',30),(player,'soft_currency',20),(other_player,'gems',30);
  INSERT INTO havenline_internal.w1_plot_catalog VALUES
    ('shore_approach',8,'L8_project_1','{"wood":60,"stone":46,"meat":20,"planks":9,"blocks":6}',17.7,297,4,true),
    ('south_timber',8,'L8_project_2','{"wood":60,"stone":45,"meat":20,"planks":8,"blocks":5}',17.7,297,4,true),
    ('east_logistics',9,'L9_project_1','{"wood":59,"stone":45,"meat":21,"planks":10,"blocks":7}',18.7,310,4,true),
    ('north_lot',9,'L9_project_2','{"wood":59,"stone":44,"meat":20,"planks":10,"blocks":7}',18.7,310,4,true);

  first_quote := public.quote_plot_gems(player,'{"offer_id":"shore_approach"}');
  second_quote := public.quote_plot_gems(player,'{"offer_id":"south_timber"}');
  PERFORM pg_temp.assert_true('L8 unspent offers quote 4 after applying the first-price ratio floor',
    first_quote->>'gems'='4' AND second_quote->>'gems'='4' AND first_quote->>'receipt_id'='L8_project_1');
  original_request := pg_temp.plot_request(player,first_quote);
  original_reply := public.confirm_plot_gems(player,original_request);
  PERFORM pg_temp.assert_true('L8 first committed Gem checkout debits 4', original_reply->>'gems'='4'
    AND (SELECT balance FROM havenline_internal.fixture_balances WHERE user_id=player AND asset_key='gems')=26);
  PERFORM pg_temp.assert_true('L8 second preexisting 4-Gem quote is stale',
    public.confirm_plot_gems(player,pg_temp.plot_request(player,second_quote))->>'error'='quote_stale');
  second_quote := public.quote_plot_gems(player,'{"offer_id":"south_timber"}');
  second_reply := public.confirm_plot_gems(player,pg_temp.plot_request(player,second_quote));
  PERFORM pg_temp.assert_true('L8 second Gem checkout rounds 4 * 1.15 to 5', second_reply->>'gems'='5'
    AND (SELECT balance FROM havenline_internal.fixture_balances WHERE user_id=player AND asset_key='gems')=21);
  UPDATE havenline_internal.fixture_progress SET level=9 WHERE user_id=player;
  PERFORM pg_temp.assert_true('prior committed checkout replays after count and level change',
    public.confirm_plot_gems(player,original_request)=original_reply
    AND public.quote_plot_gems(player,'{"offer_id":"shore_approach"}')->>'quote_id'=first_quote->>'quote_id');
  first_quote := public.quote_plot_gems(player,'{"offer_id":"east_logistics"}');
  PERFORM pg_temp.assert_true('L9 starts from 4 after L8 Gem checkouts', first_quote->>'gems'='4');

  first_quote := public.quote_plot_gems(other_player,'{"offer_id":"east_logistics"}');
  PERFORM pg_temp.assert_true('L9 first committed Gem checkout debits 4',
    public.confirm_plot_gems(other_player,pg_temp.plot_request(other_player,first_quote))->>'gems'='4');
  second_quote := public.quote_plot_gems(other_player,'{"offer_id":"north_lot"}');
  PERFORM pg_temp.assert_true('L9 second Gem checkout rounds 4 * 1.15 to 5',
    public.confirm_plot_gems(other_player,pg_temp.plot_request(other_player,second_quote))->>'gems'='5');

  INSERT INTO havenline_internal.fixture_class_b_receipts VALUES
    (player,9,'exit','resources','00000000-0000-4000-8000-000000000080'),
    (player,9,'exit','gems','00000000-0000-4000-8000-000000000081');
  PERFORM havenline_internal.fixture_gem_purchase(player,9,'unrelated','00000000-0000-4000-8000-000000000082',1);
  PERFORM pg_temp.assert_true('other users, resource exits, unrelated gems and unbacked receipts do not count',
    havenline_internal.w1_class_b_count(player,9)=0
    AND public.quote_plot_gems(player,'{"offer_id":"north_lot"}')->>'gems'='4');
  PERFORM havenline_internal.fixture_gem_purchase(player,9,'axe',axe_receipt,1);
  PERFORM havenline_internal.fixture_gem_purchase(player,9,'axe',axe_receipt,1);
  second_quote := public.quote_plot_gems(player,'{"offer_id":"north_lot"}');
  second_request := pg_temp.plot_request(player,second_quote);
  PERFORM pg_temp.assert_true('verified Gem axe counts once and raises the next quote to 5',
    havenline_internal.w1_class_b_count(player,9)=1 AND second_quote->>'gems'='5'
    AND (SELECT count(*) FROM public.owned_asset_ledger WHERE user_id=player AND request_id=axe_receipt)=1);
  PERFORM havenline_internal.fixture_gem_purchase(player,9,'exit',exit_receipt,1);
  PERFORM pg_temp.assert_true('verified Gem exit invalidates the quote even when the rounded price is unchanged',
    havenline_internal.w1_class_b_count(player,9)=2
    AND public.confirm_plot_gems(player,second_request)->>'error'='quote_stale');
  second_quote := public.quote_plot_gems(player,'{"offer_id":"north_lot"}');
  PERFORM pg_temp.assert_true('fresh third Class B checkout prices from both non-plot receipts',
    second_quote->>'gems'='5' AND second_quote->>'quote_id'<>second_request->>'quote_id'
    AND public.confirm_plot_gems(player,pg_temp.plot_request(player,second_quote))->>'gems'='5');
  PERFORM pg_temp.assert_true('plot and non-plot Gem debits preserve soft currency',
    (SELECT balance FROM havenline_internal.fixture_balances WHERE user_id=player AND asset_key='soft_currency')=20
    AND (SELECT balance FROM havenline_internal.fixture_balances WHERE user_id=player AND asset_key='gems')=13);
  PERFORM pg_temp.assert_true('positive escalated half ties round upward',
    havenline_internal.w1_plot_gem_price(10,1)=12);
END
$$;

BEGIN;
DROP FUNCTION havenline_internal.w1_authority_non_plot_gem_receipt_count(uuid,integer);
SELECT pg_temp.assert_true('absent Class B bridge fails closed for plot checkout',
  public.quote_plot_gems('00000000-0000-4000-8000-000000000004','{"offer_id":"east_logistics"}')->>'status'='pending');
ROLLBACK;

BEGIN;
DROP FUNCTION havenline_internal.w1_authority_progress(uuid);
SELECT pg_temp.assert_true('absent legacy bridge fails closed',
  public.quote_plot_gems('00000000-0000-4000-8000-000000000001','{}')->>'status'='pending');
ROLLBACK;
