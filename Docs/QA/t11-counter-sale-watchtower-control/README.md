# T11 counter interlock negative control: watchtower remains movable

Tested the same final local overlay as the [78-check receipt](../t11-counter-full-regression/README.md), on PR #117 base `2d0dc4932bfaf3694cb1fc43d467539c094297b3`. Use `bash run.sh /path/to/imported/HavenlineLevel1` against those exact overlay bytes. Godot 4.7.2 headless, fixed 60 simulation FPS, disposable profile, two independent game processes.

With a paid meal conveyor and one stocked meal, a held Place touch stayed armed on the watchtower as native delivery started an active customer sale. Releasing that original touch moved only the watchtower to (8, −3), without interrupting the active sale, shifting the counter, or changing the cooker construction bill. The trade finished once, produced one coin, and both the move and proceeds survived cold reopen. **10/10** assertions passed. The fixture seeds a single meal but does not manually advance delivery during the held touch.

This is a negative control for the counter-specific placement lock, not watchtower combat, device or visual acceptance. Evidence only; no overlay applied to PR #117.
