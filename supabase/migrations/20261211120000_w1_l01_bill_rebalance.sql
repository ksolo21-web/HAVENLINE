-- L1 demand shift. The applied catalog seed stays the reviewed Class B snapshot.
-- These four starter receipts are authored in HavenlineLevel1/levels/data/w1_l01.json.
-- resources uses the same jsonb shape as generate_w1_gateway_catalog.py.
-- Wood, stone, and meat are bundles. The Level 1 total stays 157.

UPDATE havenline_internal.w1_plot_catalog AS plot
SET resources = correction.resources
FROM (VALUES
  ('expansion_1', '{"wood":6,"stone":12}'::jsonb),
  ('storage_stone', '{"wood":2,"stone":12}'::jsonb),
  ('storage_meat', '{"wood":4,"meat":8}'::jsonb),
  ('expansion_2', '{"wood":9,"stone":16}'::jsonb)
) AS correction(receipt_id, resources)
WHERE plot.receipt_id = correction.receipt_id;
