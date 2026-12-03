# World 1: first L2 paid work and cold-reopen witness

**Open on [#137](https://github.com/ksolo21-web/HAVENLINE/pull/137) at `ea5c99e80261b8cebf7f584d787ccbc103bf5e80`.** Its native diagnostic reaches and reloads Level 2, but finds no receiver for `L2_project_1` and no payment receipt. That is evidence of a real save transition, not of a completed L2 build or ordinary manual gathering: its [driver](https://github.com/ksolo21-web/HAVENLINE/blob/ea5c99e80261b8cebf7f584d787ccbc103bf5e80/HavenlineLevel1/tests/qa_w1_l01_to_l10_chain.gd#L129-L221) places the actor and credits raw inputs through inventory calls. The [earned v18 L2 fixture](https://github.com/ksolo21-web/HAVENLINE/blob/ea5c99e80261b8cebf7f584d787ccbc103bf5e80/HavenlineLevel1/tests/fixtures/w1_l02_start_v18.json) starts with zero wood, stone and meat in carried, stored, and worker balances. It does not already fund the first 36 wood / 28 stone / 11 meat [order](https://github.com/ksolo21-web/HAVENLINE/blob/ea5c99e80261b8cebf7f584d787ccbc103bf5e80/HavenlineLevel1/levels/data/w1_l02.json).

## Independent preflight

- first authored bill is 36/28/11.
- specific visible completion item.
- production anchors are unspecified.
- fixture is save 18 at L2.
- zero available bill materials in earned fixture.
- no saved receipt for first work.
- native driver injects raw stock through inventory collection API.
- native driver places player directly.
- native driver exercises actual receiver tick.
- native driver exercises journal flush.

The [main scene](https://github.com/ksolo21-web/HAVENLINE/blob/ea5c99e80261b8cebf7f584d787ccbc103bf5e80/HavenlineLevel1/field_opening.gd#L184-L198) falls back to the old offer set when the [wider ledger shape](https://github.com/ksolo21-web/HAVENLINE/blob/ea5c99e80261b8cebf7f584d787ccbc103bf5e80/HavenlineLevel1/field_inventory.gd#L51-L73) is rejected. Do not treat removal of that exact-size check as sufficient: eligibility and restoring funded rows/build order also use the legacy prerequisites and schema. Keep the three starter camp transforms distinct from ordinary works. Use an explicitly disposable placement fixture if needed; production anchors stay TBD.

## Minimum acceptance sequence on one exact integrated revision

| Phase | Observation required |
|---|---|
| L1 negative | With a valid disposable profile, the L2 paid work is not available or payable. No stock, receipt, or visible piece changes. |
| Enter L2 | Finish existing normal Continue checks; fresh process reads actual L2 journal. No duplicate Continue. The first receiver is visible, reachable and accurately labeled before payment. |
| Partial | From the zero-stock L2 start, acquire and tender exactly 1 wood by the normal route. Remaining bill is **35 wood / 28 stone / 11 meat**. No completed order or log stack. Cold reopen sees the same balances, remaining bill and level. |
| Refused write | On a separate disposable retry checkpoint, refuse an in-flight write. Compare durable bytes before/after, verify no lost supply and no completion art. Reopen before retry. |
| Complete and replay | Gather the remaining raw inputs using ordinary gameplay. Complete exactly **36/28/11** total using the receiver, see exactly one `log_stack_storehouse`, and observe no duplicate debit or duplicate piece on extra tender or restart. |
| Returning-save control | Open a genuine pre-registry v18 save without replacing historical paid offers or balances. Then cold-open the newly paid L2 save again; layout, checkout and identity remain correct. |

A quick component witness may use explicitly labeled injected inventory first; the end-to-end pass must keep it separate from normal harvest, pickup and tender. Before calling L1–5 playable, repeat from earned saves for every level and include ordinary physical plank/block tender at L4+, not only raw goods. This receipt is acceptance prep, not a gameplay change, test pass, or selection of provisional coordinates.
