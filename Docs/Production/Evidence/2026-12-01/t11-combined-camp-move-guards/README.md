# Camp Move combined candidate regression

One imported Godot 4.7.2 candidate contains the dock gesture guard and paused async save baseline at `e1d5c3b9796770a0f3a7b996b2a88f7182e709b2`, plus the pre-save occupant check at `5373afa2bf784b0958623021650001a99be62c6e`, alpha torso check at `ffb8d4a9aeb3dddfbf896fcea80d6d804b3b684e`, acknowledgement patch at `5a78a8dee28ea7524a327b4cc6f4b70a18adc6cc`, and caption-independent error at `443290ed8086fd959eb05b7249729ebbd780306a`.

For a fresh copy of the imported baseline, this folder's consolidated `candidate.patch` layers the subsequent changes in just two Camp Move files. From its parent directory compare the candidate's Game file digests to `source.sha256` (paths assume a directory named game). The linked evidence commits provide the runner inputs; use isolated marked profiles. Reproduce:
- Alpha runner: `--occupied --retry`.
- Caption independence runner: `--fault`, `--fault --captions-on`, and no flags (durable success).
- Baseline-dock runner: `--expect-fixed`.
- Baseline-move runner: apply `pause-probe.patch` to its test probe, then run with no flags and with `--fault`. The unmodified test equated the retired overlay text with the persistent save error. The updated assertion checks the visible destination and unchanged save as before, plus the rejection reason and the exact error text on the new, polite status card. `old-pause-assert.log` preserves the initial mismatch; `pause-fault.log` is the corrected contract witness.
- `python3 audit_logs.py` verifies the included logs and distinct writer/reader within each pair.

The same source configuration handled an alpha overlap and retry, showed placement failure with and without captions, preserved dock input ownership in both emulated display shapes, and restored the expected state after fresh boot following pause/resize and a competing write. Dock does not assert a cold reopen. Checkout hashes identify source and do not certify an Android build. Some logs retain teardown warnings; parallel test execution and desktop timings are not evidence of device performance. This does not fix the separate native scheduler ordering findings, prove physical TalkBack, replace Forge/Warden review, or change PR #117.
