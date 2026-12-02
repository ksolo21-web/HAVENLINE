# World 1 QA: raid warning and damage occur in the same simulator tick

PR #118's L11–50 spec, H3, requires 300 seconds of warning with no site HP loss before the attack. The pinned T85 rev 6 simulator at `dab2daa4f01222995bf5d2537ef71c0f877588e3` is an economy model, not the game implementation.

In a deterministic Level 11 failed-raid fixture, the previous tick has no damage or recovery queue. On the next tick (simulation time 1290), the model immediately marks the cooker, hearth and tower destroyed and queues their rebuy and the gate repair. The event record reports attack time 1590 and the phase variable is still quiet. The probe makes no change to the model or level data and uses the built-in failed-raid scenario to make the timing difference observable.

Run `python3 probe.py /path/to/pinned/sim`. Expected model hashes: `economy_sim.py` SHA-256 `386eee64a9b4df3d848c649bc13081a7e21479bda8d7f14ef93f47f128d5325e`; `economy_w1.json` SHA-256 `9b20e1a819012d1c301ac522fb6811d9a354b4fb84588ef735f59d1946885b8a`.

Do not use the simulator's reported timestamps as evidence of a working in-game warning. The engine acceptance check should observe unchanged site HP and no recovery bills throughout the warning window, including away/return, and only permit damage after the attack begins. This is not a finding that the native game attacks early. PRs #117, #118 and #119 were not changed.
