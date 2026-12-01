# T11 Camp Move commit candidate

Base: exact PR #117 head `2d0dc4932bfaf3694cb1fc43d467539c094297b3`. This is a staging candidate, not a merge, release, device-performance result, or replacement-policy change.

Camp Move now checks for an active carrying transfer and an active journal worker before moving anything. Those temporary cases keep the preview and give a retry notice. When clear, the confirmation uses the native save writer and resolves its result before returning to the input loop. On save rejection, the cooker and live input are restored, the route revision is unchanged, and no new charge is made. This uses the native journal and does not change schema, workflows, or the protected save implementation.

## Verification on Godot 4.7.2 (Linux headless)

- 12/12 focused checks: real same-pointer confirmation under a busy writer, unchanged journal, preview not consumed, restored cooker and input, no routing mutation, cold reopen, one clean retry with gameplay physics enabled, third-process confirmation. Transfer guard branch is exercised via an injected Carry flight type, not a real transfer replay.
- 29/29 existing placement and cold checks, plus 44/44 existing surface/conveyor checks.
- One desktop confirmation measured 9.141 ms including input dispatch and native write. This is a single desktop sample on a small profile, not a frametime budget pass. The synchronous native flush can be slower on a large profile or phone; benchmark an established camp and compare against the target before approval. Check eventual retries under continuous carrying/autosave, and actual pending freight, before release.

Run the preceding staging evidence's disposable setup from [NATIVE_PLACEMENT_SAVE_FAILURE.md](https://github.com/ksolo21-web/HAVENLINE/blob/96f2b7c8324700107cb7d81072b6c202ac3fc54f/Docs/Production/T11/NATIVE_PLACEMENT_SAVE_FAILURE.md), substituting this branch's `native_placement_commit_candidate.gd` for the baseline diagnostic. Then run the two unchanged suites `tests/qa_t11_basic_placement.gd` and `tests/qa_surface_conveyor_layout.gd` with Godot headless. Never run the fault case against an existing player profile.
