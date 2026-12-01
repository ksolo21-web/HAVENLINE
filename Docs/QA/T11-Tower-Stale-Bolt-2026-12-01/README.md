# T11 tower recovery: Previous bolt survives destruction and hits after repair

Exact PR #117 game tree `98452ed03810338e1c18132a50ea97e09cb99bc2` at `2d0dc4932bfaf3694cb1fc43d467539c094297b3`. Evidence only; no runtime, approval, or economy change.

With imported Godot 4.7.2 game files, run `bash run.sh /path/to/HavenlineLevel1`, then repeat with `--legacy-repair`. Four disposable launches cover destruction and same-session repair with a cold read of each. To isolate projectile lifetime, the probe uses native tower ticking toward a fixed, living ambient alpha and damages the originating tower through the real raid handler. It does not run ambient AI or an entire live raid and does not purport to verify the appearance or quality of the shot. The current repair call is only a reproduction control, not valid evidence for the planned level-one repurchase.

The tower lost its collision and visual model, but its projectile stayed visible at the exact same coordinate with 1.983 seconds on its lifetime after three seconds of tower ticks while destroyed. In the repaired case it was the only shot fired when the alpha dropped from 8 HP to 5. Cold reopen correctly did not revive this outstanding visual either before or after repair. A clean recovery contract should explicitly let an already released shot finish while the tower is down or retire it on destruction, but never suspend it to hit after replacement. Require a new replacement shot to have its own identity and credit, and keep ordinary gameplay pause behavior independent.

18/18 scoped assertions across four launches. The frozen-bolt assertion reproduces the defect, not a passing release gate.
