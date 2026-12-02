# World 1 loader acceptance: existing conveyor purchases occur before the authored levels

Compared Compass PR #119 at b9f0d0fa193c31da07866762814622d1c93581bf (identical early-level JSON in draft #118 c6a9762c) with the native engine used for PR #117, source 461084002b78869c1d655f056ad278adc9cdf652 / Level1 tree 98452ed03810338e1c18132a50ea97e09cb99bc2. In the authored plan the meal conveyor is L7 (10 wood + 6 stone), and supply conveyors L9 (16 wood + 12 stone). Neither is meant to be granted for free.

In a disposable Level 1 session, stage prerequisite purchases, then navigate the actual Build menu with touch, including pagination, to each conveyor. Both controls and their physical payable plots are exposed at L1. Fund them through the native inventory payment API at the exact authored prices. This is deliberately not an end-to-end walking or tender-animation claim. A separate native process reloads Level 1 with both items owned, one receipt each and nothing left due. Ten assertions pass.

Add paired LevelBook acceptance: on a fresh campaign verify neither offer appears or accepts payment too early; the meal belt opens at L7 and supply belts at L9. A migrated early-purchase fixture should not silently lose the belts or charge twice. Where a valid carried receipt counts toward the scheduled milestone, check that recording the credit does not incorrectly skip its other work orders or fulfill customer obligations. This is a recommended migration acceptance test, not an enacted policy. No changes to L1–10 data, PRs, builds or loader.

Reproduce: bash run.sh IMPORTED_HAVENLINELEVEL1
