# Lane D → A and C: shared order snapshot for counter custody

**Status: integration request only.** No runtime changes, new purchase/grant, late-level activation, or change to L1–10. Keep Lane D fixture work independent while the shared order contract is reviewed.

## Reproduced on the native scene

Direct World 1 target: `d010cdb38d2d6857e9851cff9746bba1d5c68f1c`. A disposable profile reopened at earned L11, 34 completed orders. A player used the native shelf and counter with three meals and three planks; the counter took the meals and left the planks in hand (13 live checks, 5 cold). A separate survivor test staged the same stock from the shelf into the unlocked survivor's carry to exercise the native service and dock methods (14 live checks, 6 cold). The survivor's three meals arrived, the three planks went back to storage, and one **pre-existing** coin moved counter → survivor → depot exactly once. No late order was accepted or sold. These are scripted position/handoff tests, not autonomous routes, phone tests, or visual acceptance.

Pinned source blobs: settlement loop `3df2b7b349a8d1f7700a6750ff04ffb6bf8f8193`, survivor `2c6202441ec56ad579941015716dba4da70ec2db`, exchange `69e4ab0cacae1c86f7374e5e2b943a5ea4403cb0`. Settlement's meal-only `counter_accepts` governs both admission and survivor fallback banking. Survivor demand and source dispatch also use meal-only logic. The existing counter-landing fixture `93d512cda1085eedb8a6dbdd0fa927cadc7c033a` addresses visual supply readiness, not admission or checkout.

## Request and ownership

- **A:** Own the shared settlement/save seam. Expose a reviewed, versioned read-only projection of the one current order, scoped to world, level and order ID/revision, with eligible product/quantity rows and distinct staged/reserved/in-flight quantities. Use A's attainable-supply guard; do not treat a mock or displayed order as authorization. Define stale/reopened behavior and preserve existing L1–10 saves and meal routing. Confirm the owner and allowlist for the currently unassigned exchange path before any write.
- **C:** Own trusted quote, cash and receipt publication. Specify how the current accepted order and immutable custody/checkout receipts join at restart. A deposit is not a sale; a sale cannot substitute a local price, credit twice, or publish while required units are still in flight. Reject stale or mismatched order scope without debiting or duplicating custody. This request grants no permission to change prices, wallets, entitlements or save authority.
- **D:** After contract review, consume the same order projection in survivor sourcing, dispatch, counter admission and unrequested-stock fallback. Do not spawn a substitute helper. Keep the counter's goods and cash separate. Ask A/C to settle shared surplus policy (how much of a requested type may be staged beyond current order demand); do not invent cap, discard cargo or collect generated cash before settlement.

## Acceptance of the authorized integration

1. From a supported late-level save, verify requested planks and a mixed basket for player **and** unlocked survivor. Source-to-hand-to-counter and optional return-to-shelf conserve each product separately. A ready but unrequested product must never satisfy the current order.
2. Verify one ordered sale and one corresponding cash stack only once all required stock has landed. Replay at the same service point and retry after a cold restart before landing, after sale and after cash banking. Existing uncollected cash remains a separate balance.
3. Change or withdraw the visible order between assignment and arrival. An old dispatch may not fill the new order, lose surplus, or pay out. Test a second carrier competing for the same remaining quantity.
4. Prove the original L1–10 meal-only behavior is unchanged. Record exact build and order receipts; retain a normal-camera capture and independent motion review separately. No fixture substitutes for a genuine route or approval.
