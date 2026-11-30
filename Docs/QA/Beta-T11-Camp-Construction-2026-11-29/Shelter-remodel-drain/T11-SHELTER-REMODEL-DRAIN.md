# T11 conveyor remodel drain: finish committed cargo, hold new dispatch

**Status:** Isolated candidate. No production integration, prices, paid placement, shelters mounted, or saved remodel state. This extends the [route admission witness](../Shelter-route-admission/T11-SHELTER-ROUTE-ADMISSION.md).

## Behavior under test

- Start an in-memory hold only against the exact installed route signature. A repeated request does not extend the hold. While held, the regular conveyor tick advances and delivers freight already aboard, but does not dispatch any new freight.
- Empty belts mean **ready to recheck**, not permission to charge or mount. Explicit cancel, focus interruption and stale route signature release the hold. A blocked destination cannot hold the system indefinitely in active simulation: the QA deadline is four simulated seconds, not a shipped tuning value.
- No route swap or transaction is added. The [prototype patch](remodel-drain.patch) is based on the [prior two-file footprint candidate](../Shelter-paid-belt-rebuild/T11-SHELTER-PAID-BELT-REBUILD.md), over native Level 1 source `cec9ec89096b4e2bfb7494456f6b4a0c06da8980` (tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`).

## Evidence
 
**19/19 checks passed.**

Start a fresh disposable copy of the all-eight paid lanes profile (`dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e`). Two tagged input tokens were deposited through native accounting; while they moved, two additional inputs were deposited. The first wood and meat loads arrived once, after roughly 1.92 simulated seconds of hold, with the second pair still on warehouse shelves. Triggering the native focus notification released the hold, allowing the second pair to dispatch normally.

A separate phase of the same run freezes unrelated settlement processing and temporarily fills the two hoppers to exercise the existing arrival back-pressure path. This is a controlled, non-persisted pressure fixture, not a claim that a player reached that exact state. The second pair reached its destinations and stayed on the belts at full progress. The hold expired without crediting or removing either piece. After restoring original hopper stock, both pieces arrived once. The test also checks explicit cancel and stale-signature invalidation.

[Machine-readable result](result.json) · [Harness](traffic.gd) · [Runner](run.sh)

## Next gate

Add normal-zoom, noncolor status wording for waiting, timed out, canceled and ready to recheck. Before any real transaction, revalidate actual footprint/navigation, receipt signature, warehouse eligibility and sibling layout changes. Test a true app pause/reopen with waiting cargo and pressure caused by gameplay, and keep physical Fold7/assistive behavior and combined performance open.
