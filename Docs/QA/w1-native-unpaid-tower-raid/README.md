# Native first raid with an unpaid tower

On proposed PR #117 merge tree 5b05f3c58eff08c098fa0849c4b7849f1d84fb24, the raid clock ticks down from 1,200 s once final camp stage exposes the watchtower offer, even if the tower is unpaid. When the clock reaches zero, the first warning waits while the camp is attended. Leaving camp starts a warning with the full 300 s while the tower is still unpaid. The warning survives a cold restart. All five live checks and the cold check passed.

This is baseline behavior, not the Level 2 debug fixture or a new loader defect. The [pinned Level 1–10 rule](https://github.com/ksolo21-web/HAVENLINE/blob/b9f0d0fa193c31da07866762814622d1c93581bf/Docs/Design/L1-10-level-spec.md#L68) calls for arming after watchtower completion. Test the ownership gate separately from the unattended-camp rule and do not remove the latter by inference.

Reproduce with the adjacent probe on the exact native project, Godot 4.7.2 headless, fixed 60 FPS and Dummy audio, using separate write/read launches (`--t11-place-write` then `--t11-place-read`) in one fresh disposable profile. Test stages owned predecessor buildings, sets position, then advances the native raid clock, not 20 minutes of natural input. No code, plan, or PR modifications.
