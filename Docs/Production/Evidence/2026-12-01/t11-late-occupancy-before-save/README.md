# Camp Move: recheck a destination when it is submitted

The async Camp Move/dock candidate at `e1d5c3b9796770a0f3a7b996b2a88f7182e709b2` checks people when the player confirms, then queues a save. It did not repeat that check before capturing the replacement layout. In the reproduction, confirmation used normal Camp Move input. The fixture placed the live player actor at the destination after confirmation but before the save was submitted. The normal clearance function said “Someone is standing here,” yet the original candidate moved the cooker into that position and a fresh process reopened it there.

The one-file candidate repeats the normal clearance check just before requesting the placement save. It leaves the paid cooker where it was, keeps the preview and reason visible, and leaves durable save bytes unchanged. Repeated placement while occupied is denied. Once the destination clears, selecting the spot again allows normal confirmation and one durable move without a new purchase.

Reproduce with Godot 4.7.2, with an imported disposable copy of the documented async Camp Move/dock candidate:
- Baseline: `bash run.sh GAME --occupied --baseline`.
- Apply `candidate.patch` with `patch -p0` to that copy.
- Run `bash run.sh GAME --occupied`, `bash run.sh GAME --occupied --retry`, and `bash run.sh GAME`.

All runs use new guarded temporary save profiles and separate writer/reader processes. The actor injection is deterministic, not a playtest proving how often a player/survivor/wolf reaches the spot. The check labelled “live clearance message” means HUD text visible in the running test, not screen-reader metadata. Exit-time ObjectDB warnings are in the raw logs. A walker crossing after the save snapshot, dirty-write ordering, conveyor movement and physical device behavior are separate tests; the one-file patch is not a full concurrency guarantee. Dry-run application also succeeded against the later caption-independent patch; this is not a combined runtime validation. No PR, game data or protected Forge file was modified.
