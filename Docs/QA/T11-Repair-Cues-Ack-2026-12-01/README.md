# T11: Move visible repair cues only after a durable Camp Move

Candidate patch for review only. This patch is deliberately layered onto the [combined async Camp Move candidate](https://github.com/ksolo21-web/HAVENLINE/commit/8a1553c4dcf40f04ce0e3689213807db20a4c1d2), not applied against #117's synchronous placement interface. Its five input hashes are in `base-files.sha256`. It modifies only `HavenlineLevel1/field_camp_layout.gd` and leaves protected raid, survivor, inventory and save files unchanged.

After the background save acknowledges a successful move, the existing damage marker and repair pad for the moved building translate with the building; the actual price and eligibility still come from the native repair system. Shift applies before layout change notifications. Cues are not moved while the write is pending or when it is rejected. The patch does not cover ordinary direct relocation calls or the distinct out-of-camp placement issue, for which a separate prevention patch is staged. It does not claim integration, independent critic approval, Android evidence, or that the shared save scheduler's other ordering issues are fixed.

## Reproduce

Assemble the documented async candidate from the linked combined candidate and verify the exact hashes. Import it using Godot 4.7.2. Run `bash run.sh /path/to/async-control --control`. Apply `candidate.patch` only in a disposable copy, then run `bash run.sh /path/to/with-cues` and `bash run.sh /path/to/with-cues --fault`. Each case uses a new save profile and cold launch. The test invokes native raid damage, starts a paid cooker move with the actual Camp Move overlay and touch gesture, and checks marker/plot node coordinates and identity. This is scene-state evidence, not a visual critique.

## Result

34/34 scoped assertions across six launches (asynchronous control, patched success, patched lock refusal, and each case reopened). The control confirms that merely using async placement does not move the stale cues. On success the existing node identities and damage/stock remain unchanged; on lock refusal both cue positions and the exact journal remain unchanged.
