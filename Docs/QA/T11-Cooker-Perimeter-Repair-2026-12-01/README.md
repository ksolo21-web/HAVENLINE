# T11: A legal cooker placement can put repair outside the camp

Evidence only on PR #117's exact game tree `98452ed03810338e1c18132a50ea97e09cb99bc2` (checked out through `461084002b78869c1d655f056ad278adc9cdf652`, identical game tree to `2d0dc4932bfaf3694cb1fc43d467539c094297b3`). This is distinct from stale repair visuals after a move.

## Reproduce

Import HavenlineLevel1 with Godot 4.7.2, then run `bash run.sh /path/to/HavenlineLevel1` and `bash run.sh /path/to/HavenlineLevel1 --loaded`. Each invocation uses a disposable profile. Ownership fixtures provide a cooked-food station and a paid survivor; the actual raid-damage call, placement, worker reservation, motion and repair paths are then used. Starting positions isolate the various tasks. The tests do not claim an end-to-end player walk or phone test.

## Observed

- The sampled southern rows contain 22 legal placements with an outside repair point. The initially suggested X/Z (4.75, 3.25) is not legal in this fixture; actual placement at (-8.25, 3.25) succeeds. Its repair point lands at Z 5.65, 0.25 m outside the south court. The funded player is still eligible from the chosen inside position (X -8.25, Z 5.12).
- An unassigned survivor does not reserve the job or withdraw any stock when the repair point is outside. A survivor who independently reserved 2 wood and 1 metal before placement continues toward the new point. After 600 approach ticks (10 simulated seconds), it has traveled 9.37 m from its starting point, remains assigned, and has neither paid nor returned the reserved stock. This proves a bounded stall, not an infinite one.
- The cold restart keeps the damaged cooker, exact store and pack balances and no repair spend. The recovered survivor no longer has a repair job and is in its normal bin-delivery phase. This does not itself prove a full unload.
- A patch should move the repair cues with the building and use an inside, reachable service point for both roles. Revalidate an in-flight job before walking; a canceled reservation must return each typed piece exactly once. No authored cost, price formula or production file is changed by this test.

## Recovery control

After the stalled reservation and a cold start, explicitly moving the cooker back to the inside anchor allowed the survivor to re-reserve the job without fresh stock, pay with exactly the two wood and one metal already in its pack, and reject a duplicate attempt. A second cold start confirmed full HP, an unchanged shelf, empty repair cargo and exactly one debit. All 29 scoped assertions passed across six launches.
