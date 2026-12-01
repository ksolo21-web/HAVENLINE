# Camp Move: off-center alpha wolf clearance

This evidence extends the late-occupancy candidate at `5373afa2bf784b0958623021650001a99be62c6e`, applied on the combined Camp Move and dock candidate at `e1d5c3b9796770a0f3a7b996b2a88f7182e709b2`. Runtime setup uses Godot 4.7.2, disposable world profiles, the exact native cooker BoxShape3D, and a real alpha-wolf torso capsule registered as a live raid member.

The target is (4.75, 2.75). An engine shape query projects the cooker's guard to the target and checks the alpha collider's identity. The wolf at (7.15, 2.75) is clear. At (6.66, 2.75), the native alpha collider overlaps the projected guard despite the root being 0.50 m outside the box. The previous center-only placement rule allowed the move.

The added check is limited to the cooked-food machine and uses the native grounded, horizontal capsule, the known box footprint and vertical gap. It measures the distance between the capsule spine and the box perimeter without relying on physics-space queries from input callbacks. It retains the existing center-based guard. Native preview and submission both reuse the same placement check. This does not claim coverage for every other station, tilted/scaled content outside the native fixture assumptions, arbitrary wolf motion during a write, or performance on hardware.

Reproduce with the late-occupancy patch already applied in a disposable imported game copy:
1. `bash run.sh GAME --occupied --baseline`
2. Apply `candidate.patch` with `patch -p0` to that copy.
3. Run `bash run.sh GAME --occupied`, `bash run.sh GAME --occupied --retry`, and `bash run.sh GAME`.

Normal touch confirms the cooker move. The probe positions the wolf deterministically and explicitly syncs physics for the independent collider oracle; this is not a raid timing/playtest claim. The rejected move must leave the save hash and purchase receipt unchanged. When the alpha clears, a fresh preview and confirmation must result in one durable move. Writer/reader pairs have fresh process IDs. Raw logs retain teardown warnings. No engine PR, game data or protected Forge code was modified.
