# T12: cooker pickup separation and first sale in a staged camp

This is a review candidate, not a production edit. It is a one-file
[patch](player-cooker-intake.patch) on the exact prospective Codex source
`cec9ec89096b4e2bfb7494456f6b4a0c06da8980`. No game save, campaign price,
player controls, assets, recipe, worker dispatch, or conveyor code was changed.
The checked project has 979 tracked files,
one deliberate source override, verified before the staged completion suite.

## What passed

- **24/24 focused assertions.** On unmodified source, the output visit consumed
  spare raw meat into the hopper even while collecting a finished meal, both
  before and after moving the cooker. The prototype leaves that spare in the
  pack while preserving output pickup and automatic feeding from the inlet. The
  gate follows the two installation-relative markers, not a fixed scene coordinate.
- Explicit manual Feed from a usable interaction position still worked. Leaving
  the inlet for the output while exactly one packet was scheduled cancelled the
  unfinished feed without double-debit or replacement. This carries forward the
  in-flight cancellation policy: it does not undo a packet that already landed.
- **14/14 staged sale assertions across three processes.** Prepared an actual meal,
  moved it into the counter, locked the verified journal before sale, and observed
  that an attempted checkout left the saved bytes and stocked meal unchanged.
  A cold retry spent one meal and credited one coin to the counter. The coin
  reached the player pocket once and persisted after a second cold reopen.
  These tests staged the earlier paid buildings and placed the actor at the
  relevant approach markers, so they prove the checkout flow, not the complete
  normal-input journey from a new camp. No banking was tested.

The existing, unmodified completion suite got past the former pickup failure
and passed its first 10 phases (145 assertions). It then stopped at its old
checkout-interruption phase rather than claiming an all-green result: that phase
advances the counter directly without visiting the counter to put held stock
on display. The separate three-process probe uses the actual automatic counter
visit and sale instead. It does not certify the unrun completion phases or the
Level 2 migration. Worker/conveyor contention, physical phone and visual/audio
quality remain outside this targeted result.

## Reproduce

Apply the diff to a disposable checkout of the named source, import the project in
Godot 4.7.2, and point `run_aprons.sh` to the original and modified project.
For `run_trade.sh`, place the modified Level 1 project at `./project`.
Both scripts create their own guarded temp profiles, never a personal save.
See [machine-readable evidence](cooker-and-trade-receipt.json). Prototype
`field_worksites.gd` SHA-256:
`3f1f5165982d9be051edbb0167a37cfa00195021f952e93cb338d91981f96ca9`.
