# World 1 L14: Second counter lane purchase and arrival timing

Evidence on T85 rev 6 `dab2daa4f01222995bf5d2537ef71c0f877588e3` and draft PR #118 at `c6a9762c5a7735ae288234db6f108249043e7017`. No level data, authored bills, approvals, or game code changed.

Run `python3 probe.py /path/to/pinned-t85 /path/to/exact-pr118`. The script verifies the pinned source hashes against the draft, traces the original deterministic model through L15 (no raids or away sessions), then replays the exact arrival block with a wide order-release allowance to separate queue capacity from pacing gates.

- The first two L14 installments leave lane two off; the third turns it on. The simulated queue limit rises from three to five.
- The authored arrival multiplier is 0.60, i.e. a nominal reduction from 70 to 42 seconds. The model steps every 10 seconds, so unobstructed subsequent arrivals occur every **50** seconds in the control. The first arrival on entering L15 still waits **70** seconds despite entering with the upgrade. Live model trace retains additional delays where level/build order-release gates apply.
- PR #118 exports the 70-second base and a lane effect on the L14 purchase, but the L15 start-state summary has no lane flag. Treat the paid receipt as ownership; do not infer lane availability from level number. An actual runtime implementation still needs an explicit authority for the multiplier and the first-arrival rule. Do not hard-code the model's 50-second rounding into a real-time clock.

Runtime acceptance should test all three installments, reopen after each installment, carry the paid upgrade into L15, hold service until the queue fills, and measure first and subsequent arrival separately. The model does not establish that Godot can queue five customers, keep orders at the correct lane, or carry in-flight stock and cash through restart.
