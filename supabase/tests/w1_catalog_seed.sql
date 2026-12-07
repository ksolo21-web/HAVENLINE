\set ON_ERROR_STOP on
\ir w1_gateway_fixture.sql
\ir ../migrations/20261207120000_w1_account_gateway.sql
INSERT INTO public.owned_asset_catalog VALUES ('gems');
\ir ../migrations/20261207120001_w1_account_catalog_seed.sql

DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM havenline_internal.w1_gateway_config WHERE NOT enabled AND store_mode='test') THEN
    RAISE EXCEPTION 'gateway did not default to disabled test mode';
  END IF;
  IF (SELECT count(*) FROM havenline_internal.w1_level_catalog WHERE NOT active) <> 50 THEN
    RAISE EXCEPTION 'incomplete dormant level catalog';
  END IF;
  IF (SELECT count(*) FROM havenline_internal.w1_plot_catalog WHERE NOT active AND base_gems > 0) <> 51
     OR (SELECT sum(base_gems) FROM havenline_internal.w1_plot_catalog) <> 122
     OR (SELECT count(DISTINCT receipt_id) FROM havenline_internal.w1_plot_catalog) <> 51 THEN
    RAISE EXCEPTION 'plot catalog contains unintended prices or active offers';
  END IF;
  IF EXISTS (SELECT FROM havenline_internal.w1_plot_catalog WHERE base_gems IS DISTINCT FROM
    havenline_internal.w1_plot_base_price(typ_minutes,bill_total_bundles,resources)) THEN
    RAISE EXCEPTION 'approved first-checkout price differs from the Class B formula';
  END IF;
  IF NOT EXISTS (
    SELECT FROM havenline_internal.w1_level_catalog
    WHERE level=1 AND exit_rule->'state' @> '["rescued","worker_deliveries>0","served>0","processed_wood>0"]'
  ) OR NOT EXISTS (
    SELECT FROM havenline_internal.w1_level_catalog WHERE level=50
      AND exit_rule->>'prior_level_complete'='W1-L49' AND exit_rule->>'fulfilled_eligible_demands'='22'
  ) THEN RAISE EXCEPTION 'seed lost the pinned L1 or L50 exit rules'; END IF;
  IF (
    SELECT array_agg(level ORDER BY level) FROM havenline_internal.w1_reward_catalog WHERE display->>'kind'='pet'
  ) IS DISTINCT FROM ARRAY[3,7] OR NOT EXISTS (
    SELECT FROM havenline_internal.w1_reward_catalog WHERE level=50 AND display @>
      '{"kind":"pet_token","world_one_redeemable":false}'
  ) THEN RAISE EXCEPTION 'pet schedule or final token differs from the reviewed reward source'; END IF;
  IF EXISTS (
    SELECT FROM havenline_internal.w1_reward_catalog
    WHERE (asset_key IS DISTINCT FROM 'gems' AND display->>'kind'='gems')
      OR (asset_key IS NOT NULL AND display->>'kind'<>'gems')
  ) THEN RAISE EXCEPTION 'seed guessed an asset mapping'; END IF;
  RAISE NOTICE 'passed: 50 inactive exit rows, 51 approved plots totaling 122 base Gems, reviewed pet and reward mappings';
END
$$;
