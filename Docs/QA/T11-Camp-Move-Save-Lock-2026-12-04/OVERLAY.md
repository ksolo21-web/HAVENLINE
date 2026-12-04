# Camp Move deferred-save overlay retest

Godot 4.7.2 (`ed1daf0bf`). Tested the proposed merge `5b05f3c58eff08c098fa0849c4b7849f1d84fb24` with only the three gameplay blobs from `cd112f33c266206a6035a2177eb1d6cf18687bdf` overlaid, matching their Git blob hashes. The proposed merge's save and map code remained intact. This is an isolated comparison, not a deployed patch or a new PR.

51 assertions passed across two independent guarded profiles and four launches. In both profiles a normal touch release queued the change without moving the cooker or input. With the lock held the cooker stayed at (0.55, -6.20), input did not move, route revision stayed steady, and the journal digest was unchanged. Without a lock the cooker and input moved together to (4.75, 2.75), and the route revision rose by exactly 1. The next flush did not republish or move again. Separate cold launches restored the expected position and the single original 12 wood / 8 stone receipt.

Use the command in README.md with `probe_overlay.gd` against the overlay. For the unlocked control, use a separate newly marked disposable profile and append `--no-lock-control` after the phase flag. For each, run write and then read using the same profile.

The forced flush is a deterministic checkpoint: real delayed poll, Android pause timing, TalkBack and formal Forge/Warden acceptance are not certified. No branch under review, gameplay, or workflow was changed.
