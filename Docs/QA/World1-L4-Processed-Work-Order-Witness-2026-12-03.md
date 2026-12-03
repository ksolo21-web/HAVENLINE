# World 1: Level 4 processed-material payment witness

Source: [draft #137](https://github.com/ksolo21-web/HAVENLINE/pull/137), exact head `ea5c99e80261b8cebf7f584d787ccbc103bf5e80`. This is a **source/contract check**, not a native playtest, code fix, or a claim that L4 starts today. Run after the earned L2/L3 checkpoints work.

## Why unlocking the receiver alone won't finish L4

Both [Level 4 works orders](https://github.com/ksolo21-web/HAVENLINE/blob/ea5c99e80261b8cebf7f584d787ccbc103bf5e80/HavenlineLevel1/levels/data/w1_l04.json#L12) cost **47 wood + 36 stone + 15 meat + 1 plank + 1 block** (exclude the separate axe purchase). After the raw materials are paid, each order still needs a plank and a block. The normal interaction must offer the pad when these are the only due materials, show the transfers, and save each debit/receipt.

- [Context selection](https://github.com/ksolo21-web/HAVENLINE/blob/ea5c99e80261b8cebf7f584d787ccbc103bf5e80/HavenlineLevel1/field_context.gd#L64) reads carried/shelf availability through [carry](https://github.com/ksolo21-web/HAVENLINE/blob/ea5c99e80261b8cebf7f584d787ccbc103bf5e80/HavenlineLevel1/field_carry.gd#L345), which directly indexes the raw dictionaries. Planks and blocks live in separate [product ledgers](https://github.com/ksolo21-web/HAVENLINE/blob/ea5c99e80261b8cebf7f584d787ccbc103bf5e80/HavenlineLevel1/field_resource_kinds.gd#L100). Changing only the scheduled list could still leave selection unable to see the goods; adding those keys globally would also touch paths using raw pickup, shelf, and art assumptions.
- Both [single contribution](https://github.com/ksolo21-web/HAVENLINE/blob/ea5c99e80261b8cebf7f584d787ccbc103bf5e80/HavenlineLevel1/field_carry.gd#L565) and [visit scheduling](https://github.com/ksolo21-web/HAVENLINE/blob/ea5c99e80261b8cebf7f584d787ccbc103bf5e80/HavenlineLevel1/field_carry.gd#L788) iterate `Inventory.KINDS`, excluding both products. The [payment ledger](https://github.com/ksolo21-web/HAVENLINE/blob/ea5c99e80261b8cebf7f584d787ccbc103bf5e80/HavenlineLevel1/field_inventory.gd#L194) already knows both origins and advances construction totals. A test calling it directly cannot prove a normal pad pays.
- The later [garage funding prompt](https://github.com/ksolo21-web/HAVENLINE/blob/ea5c99e80261b8cebf7f584d787ccbc103bf5e80/HavenlineLevel1/field_opening.gd#L1327) is a separate raw-only gate. Run its own processed-only remainder check on a reachable garage quote; do not infer a pass from L4, and do not move the garage earlier.

## Required native witness

1. Enter L4 by ordinary Continue from an earned L3 save. Pay the raw bills using normal interactions, then cold-reopen. Check both remaining bills, gate paths, and normal player positioning at untouched reference camera.
2. Give the player one **crafted** plank in hand and one **crafted** block in commissioned storage. With no due raw stock, approach order 1; assert the pad is selectable, a plank leaves the visible carry, and a block leaves storage. Use distinct resource labels/cues. One item from the wrong product or with storage unavailable must not count.
3. Withhold the second product and cold-reopen after the first arrival: plank is charged once, block still due, no completion piece yet. Provide the block; a single paid receipt and exactly one visible plank-stack piece survive restart. Repeat for order 2 with swapped origins if supported, and verify that the second piece is the block stack. A shared reserve must not supply both orders with one item.
4. On a disposable profile, force a failed save on a final arrival. Verify no durable debit, piece, receipt or success cue; restart and retry once. Confirm supply, remaining obligations and construction totals reconcile exactly. Repeat one test with raw and processed cargo arriving during the same pad visit.
5. Preserve an unaffected raw-only part-payment/reopen control. If runtime supports the older garage quote, test its all-processed final remainder separately without changing unlock level or legacy ownership.

## Executed read-only checks (14/14)

- L3 has no processed order
- L4 is first and both work orders require both products
- L5 increases product quantities
- raw inventory list excludes both
- products have separate held and store ledgers
- context eligibility depends on carry
- availability reads wrong ledger for products
- single-flight transfer excludes products
- batch transfer excludes products
- ledger branch supports both product origins
- product construction totals maintained by ledger
- normal transfer calls payment upon arrival
- vehicle context checks only raw carried and stored
- stock hand support is already used for unload

No prices, runtime, placement coordinates, workflows or PRs changed.
