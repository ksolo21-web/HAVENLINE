# World 1 Level 27: refinery ledger preflight

Source-only verification. The data and engine revisions are separate. No runtime, save format, prices, or PRs were changed. This is not a native Level 27 playtest or an assertion that the current Level 1 build should offer rubber.

- Data: [#118 pinned JSON](https://github.com/ksolo21-web/HAVENLINE/blob/2a94f59d1989a36f433c3e9a11d10bee1da7f0dc/Data/levels/world1_l11_l50.json)
- Runtime: [#132 refinery update](https://github.com/ksolo21-web/HAVENLINE/blob/a8d69f468b7672ad108a5ff9df12b0925efebdab/HavenlineLevel1/field_depot.gd#L239-L263), [inventory restore](https://github.com/ksolo21-web/HAVENLINE/blob/a8d69f468b7672ad108a5ff9df12b0925efebdab/HavenlineLevel1/field_inventory.gd#L528-L559), [settlement schema](https://github.com/ksolo21-web/HAVENLINE/blob/a8d69f468b7672ad108a5ff9df12b0925efebdab/HavenlineLevel1/field_settlement.gd#L11-L13)

## Verified (11 source and arithmetic assertions)
- L27 truck cost shape.
- No mandatory rubber bill before L27.
- L27 starts without truck and ends with truck.
- Source fuel recipe is one crude and 2 s.
- Source rubber recipe is one crude and 3 s active only.
- No native rubber inventory kind.
- Native debit and credit only crude to fuel.
- Native receipt only fuel.
- Native refinery state is fixed to batches/seconds.
- Native legacy 1.65s differs from plan.
- 48 crude and 120 seconds of planned serial load from zero output (truck alone).

The **truck alone** needs 32 metal, 24 fuel, 24 rubber and 12 coal. If starting with neither fuel nor rubber and manufacturing both batches, that is 48 crude and 120 seconds of serial refinery recipe time, excluding gathering, handling, and other Level 27 bills. The garage is a separate prerequisite. A data verifier passing does not prove this stock can be produced and retained in-game.

## Suggested loader and save acceptance checks

1. On a disposable profile with an actually played fuel-only save, record existing batch count, receipts, remaining crude, and partial work. Open twice on the candidate. Preserve historical fuel receipts and balances, create no rubber, and do not replay any debit. Do not assume the current 1.65-second duration can be used as the new fuel or rubber progress scale without deciding how to preserve work.
2. At L27 with zero finished fuel and rubber, gather crude and obtain the truck's 24 + 24 through the normal refinery. Use a recipe switch while a batch is active and restart. Recommended invariant: a completed receipt identifies the actual output once; changing selection must not turn progress from one recipe into credit for the other. Reject invalid output/recipe or replay; one failed save must not lose crude or award product.
3. Confirm no rubber accrues offline; no double-claim after cold reopen. On the active route, place and pay for the garage before the truck; pay all four truck materials once and confirm paid ownership survives a cold reopen. Permit returning players' already-owned truck to carry forward without charging again. This receipt/save work belongs to runtime integration, not a data-only change.
