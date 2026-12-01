# World 1 Level 11 rev 6: energy supply and offline entitlement

This is evidence only. No revised prices, GitHub PR changes, or level loader edits.

## Source reconciliation

- Draft data: PR #118 at `c6a9762c5a7735ae288234db6f108249043e7017`, L01–10 SHA-256 `f12d9b0fe6c7de48d25c4941bb6675b89da20d2c76410e5c753c02db4e3bf851`, L11–50 `99499c9501e8ea2b7c5144a28e429fb161a1197857b059dd11fc009aa0f60a70`. L11 bills sum to **22 coal and 18 fuel**; `smokehouse_step1` takes one of each, in addition to other goods.
- Model: T85 rev 6 `dab2daa4f01222995bf5d2537ef71c0f877588e3`. Run `python3 audit.py PR_TREE T85_TREE` on those pinned trees. The simulator grants 52.8 raw crude over eight hours at L11 in all three tested states (no entitlement, owned, and marked destroyed). It grants zero crude at L10 and for a backward time gap. Its earned L21 upgrade changes a 13-hour gap from 52.8 to 79.2 raw crude. It does not model refined fuel as a separate away balance. No extractor/refinery-named purchased item was found in the joined item IDs. An inherited or automatic entitlement remains possible; the model output is not proof of that runtime binding.
- Runtime: HavenlineLevel1 tree `98452ed03810338e1c18132a50ea97e09cb99bc2` at `461084002b78869c1d655f056ad278adc9cdf652`. Native refinery is tied to the built storehouse and consumes one banked crude per cycle without consuming coal. The real well refills when simulation time passes after depletion. Neither path proves the L10→L11 loader's ownership mapping or grants away credit.

## Reproduction and boundary

Run `bash run_combined.sh IMPORTED_HAVENLINELEVEL1` (Godot 4.7.2). Stages only paid prerequisite plots; coal and crude use actual world drops, normal joystick waypoints, and native storehouse/refinery transactions. The three coal-bank return trips use the east gate. After exhausting the well, wait at the storehouse for its played-time refill before leaving again. If threats prevent extraction, back off and reapproach using normal input. Capture the four oil events locally on each trip, since a long run can wrap the engine's 1,024-entry event buffer. A fresh process checks exact receipts, with no duplicate fuel on subsequent idle ticks.

An early run from the well-side wait did not reacquire the extraction interaction after the well refilled; that run does not prove the full route. An earlier completed control harvested 18 actual fuel and passed restart with nine coal banked. The test is headless and on the current native map, not the proposed Level 11 layout. It cannot pay a smokehouse that is not implemented in this build.

To close the remaining integration gap, specify how the loader establishes a functional extractor and refinery at Level 11. Test a legitimate L10→L11 handoff with zero away credit and all inputs for the first smokehouse step; then repeat with the agreed eligibility and unavailable/station-down rules. A durable resume must not credit the same interval twice or give both crude and fuel for the same output. Do not reuse the model's calendar estimate as a live game result.

## Verified result

27/27 gameplay assertions across two Godot processes. Three coal banks yielded 27 physical coal; 18 physical crude drums became 18 fuel exactly once. The well refilled during 82.667 played seconds spent waiting at the storehouse after trip 10 (other refill time elapsed on the return). Both balances survived restart without a truck or offline credit. The same log independently preserves all 72 typed oil events in order. The route took roughly 155 seconds of coal travel/gathering/deposit and 335 seconds of oil work including the wait, on this map only. Verify the trace with `python3 check_route.py combined-final.log`.
