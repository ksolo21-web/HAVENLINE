# T11 prospective save capture: one detached copy

Evidence only on the exact unmodified PR #117 engine (`2d0dc4932bfaf3694cb1fc43d467539c094297b3`, game tree `98452ed03810338e1c18132a50ea97e09cb99bc2`). No change to the normal save path, schema, UI, or pending placement behavior.

The pinned inventory snapshot already copies its scalar receipt map and stock, recursively copies paid, settlement and world data, and copies the arrays of scalar IDs. The external probe compares that snapshot against the native extra deep copy before prospective layout changes. Subsequent genuine stock/receipt changes and deliberate reversible nested state mutations did not alter the single-copy result. Staging the layout in the detached snapshot did not move the live cooker or mutate the live world snapshot. The real scheduler committed that candidate and a fresh process reopened at its exact position with the stock and original purchase. 30/30 functional checks across three writer and three cold processes.

The sibling JSON contains 12 measured samples for each method per cohort after discarding one warm-up, alternating order. These measurements are desktop, headless snapshot-capture costs only, with synthetic receipt histories. The largest cohort compares 60,120 receipts; single-copy cuts median capture by over half. This does not measure callback, worker validation/commit, route rebuilding, total frame, or Fold7 readiness.

Integration should use this narrower capture only for the placement operation, not change all native saves. Preserve the tested detachment contract when inventory schema changes. Combine with the overlapping-write proof and ensure a rejected commit, pause, or concurrent operation cannot publish a stale move. Keep the real freight and actor movement tests open.

Run the sibling `native_placement_capture_copy.gd` as an external script against the exact PR #117 project with a fresh disposable profile for each of `--history=5000`, `--history=20000`, and `--history=60000`. Use `--t11-place-write` followed by `--t11-place-read` in a distinct process with the same profile. Run headless with fixed 60 FPS.
