# T12 | Interrupted legacy supply return preserves one unit

This extends the [T12 worker/shelf patch](../Worker-supply/T12-LEGACY-WORKER-SUPPLY.md). Same exact Level 1 baseline (`cec9ec89096b4e2bfb7494456f6b4a0c06da8980`), same one-file candidate overlay; no further runtime edit. Two separately copied inputs were tested: the organically earned native v6 Level 2 record and the v14 checkpoint previously forwarded from it.

For each profile, three fresh Godot launches ran against the disposable copy:

1. Hold the game's real save lock before the first simulation step. The real survivor controller attempts the shelf return. The native save path refuses to commit; pending cargo and all prior purchases remain, with the shelf at 20, no deposit cue/debit, no staging file, and the original save byte-for-byte unchanged. This is a controlled lock-denial test, not an OS crash during atomic rename.
2. Release the lock and reopen the same file normally. The native job credits precisely one wood (20 → 21) and clears the pending dispatch without altering the player's 41 wood, the one banked coin, or the old Level 2 preview. No saw purchase or hopper input.
3. Reopen again. The exact successful save is read, with 21 wood on the shelf, a clear dispatch, and no second deposit. Not a replay from reset state.

The copied v6 record was not rewritten by the failed operation; a successful retry updated it to the native format. The v14 seed likewise survived the failure unchanged. Assertions are scoped only to this saved one-unit wood load. Multi-unit and non-wood cases remain unverified. No live game or original save was changed.

Replay with `T12_LEVEL1_PROJECT` pointing at an isolated copy of the exact code with the linked patch applied and `T12_EARNED_PROFILE` set to a marked disposable v6/v14 earned input; run `bash run.sh`. The script creates another copy instead of changing the input.
