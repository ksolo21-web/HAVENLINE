# Typed workshop stock: shared contract request

Status: proposed integration handoff. Native offer admission was probed in isolation; all integrated scenarios below are NOT RUN. No loader, stock map, save format, recipe, billing, or gameplay change.

## Exact gap

On the A1 target revision `faa727d45d1f0af2ef4ee234cc59f960b133d5a0`, an isolated probe presented each normalized late-level bill as a synthetic non-staged offer to the existing inventory admission path. 427 of 979 were accepted; 552 were rejected (247 steel-only, 305 steel-and-frame). Each rejected offer was accepted in its control with the unsupported kinds removed. The first affected item was `quarry_addon_1` at L31. This proves a type-admission mismatch, not that any late offer or payment is live. Keep the original bills; deleting unsupported components or mapping them to existing currencies is not a fix.

## Requested ownership and order

1. **A (shared inventory and data)**: review exact typed identifiers in `field_resource_kinds.gd` and `field_inventory.gd`; define where the new counts may appear, how legacy snapshots omit them safely, and how scoped receipts bind paid station steps. No L1–10 changes or inferred unlocks. Keep the integration disabled until approved. Re-run all 979 offer admissions on the candidate and the legacy parity checks.
2. **C (accepted save and debit)**: agree the versioned save and retry boundary before wiring any outcome into shared `field_save.gd`. Persist the exact stock change and purchase identity together; rejected or unresolved writes must not expose a paid benefit, and replay must not double debit.
3. **D (workshop and custody)**: after A/C agree the contract, connect the reviewed producers to the typed stock path via their paid scoped receipts. Keep transport reservation, station input and credited output distinct. Unknown geometry or unfinished art does not authorize a nearby substitute machine.

## Acceptance routes to run on the same reviewed candidate

- **L31 from zero steel.** Pay the smelter prerequisite with attainable inputs, then consume 2 metal + 1 coal to produce exactly 1 steel after 4 active seconds. No early or offline output and no steel self-funding the smelter unlock. Spend the result at the legitimate L31 bill, not at a debug grant.
- **L41 from zero frames.** Produce 30 steel in total to fund a separate 28-steel bill component and 2 frames; the two frames consume 2 steel + 4 planks + 2 blocks, 6 active seconds each. Try the otherwise funded project with only one frame; checkout must refuse with no debit. Check both output balances after a cold restart.
- **Failed save and replay.** With the exact L41 bill funded, simulate one rejected write. Verify stock and purchase/benefit remain unchanged. Retry, cold-reopen, and replay the same identity: exactly one debit and one qualifying paid receipt. Exercise the known no-op duplicate in the actual entry point, not only inventory math.
- **Returning profile control.** Load a legacy profile with genuine paid items and no new fields. No typed stock or new purchase is created, old purchases remain paid, and pinned early bills/results are unchanged.

Evidence to record: exact common revision, station and level-scoped item IDs, pre/post snapshots, active versus offline times, failed-write and cold-read result, and reviewer verdict. The local A2 checkout witness passes all 45 fixture regressions; it does not replace any of these integrated checks. See [A1 draft PR #159](https://github.com/ksolo21-web/HAVENLINE/pull/159) for the pinned input.
