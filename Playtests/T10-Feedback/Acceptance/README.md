# 0.10.7 playground acceptance tests

Headless Godot 4.7.2 tests for Kaleb's Fold7 issues, written in the same `SceneTree` style as `Crude-Oil-and-Blades/test_truck.gd` and `test_oil.gd`. They overlay the 0.10.7 patch sources onto a disposable copy of `HavenlineLevel1`. They do not change shipping game code.

Failing results are expected on the unrepaired 0.10.7 tip (`7b6d3c82`). Visual smoothness, Fold7 GPU frame time, and touch-stick docking must still be run from [the device-check spec](../../../Docs/QA/T10-0107-Playground-Reopen-2026-11-30/Device-check-spec.md). Those rows stay UNVERIFIED until a physical Fold7 run is bound to the candidate SHA.

Frame-time limits for busy screens and steady play are taken from `Docs/Production/PERFORMANCE_BUDGETS.json` on `origin/main`: `frame_contract.frame_time_ms` = 16.6667 (60 FPS). At startup a loading screen is allowed, but once the player can move, no single frame may take over 50 ms. That 50 ms cap comes from coordinator Alfred, 30 Nov 2026, 8:59 AM ET (America/New_York, EST). It is not in `PERFORMANCE_BUDGETS.json`.

| Test | Audit issue | File |
|---|---|---|
| Frame-time limits at startup and on busy screens | 1 | `qa_0107_issue01_frametime.gd` |
| Deposits / payments accepted from any side of the plot | 3 | `qa_0107_issue03_deposit_sides.gd` |
| Truck re-docks from 8 approach angles (every 45°) | 5 (truck) | `qa_0107_issue05_truck_redock.gd` |
| Player can escape fences and conveyors | 5 (aisle) | `qa_0107_issue05_fence_escape.gd` |
| Rocks visibly break into stones | 4 | `qa_0107_issue04_rock_break.gd` |
| Survivor helps from the first frame | 7 (survivor) | `qa_0107_issue07_survivor_first_frame.gd` |
| Machines spawn smoothly; transfer speed unchanged; no glitches | 7 (spawn) and 6 (transfer) | `qa_0107_issue07_machine_spawn.gd` |

```sh
python3 Playtests/T10-Feedback/Acceptance/run_headless.py
```


## Runtime pack

The 0.10.7 playground compiled runtime is not the GitHub `HavenlineLevel1/` tree (see `Playtests/T10-Feedback/Verification/Combined-readback.md`: 24 changed and 10 new scripts versus the earlier export). Scene-level tests therefore need the desktop validation pack used by `test_truck.gd` / `purchase.gd`:

```sh
T10_OVERLAY=/path/to/desktop-validation.pck python3 Playtests/T10-Feedback/Acceptance/run_headless.py
```

That pack (SHA-256 `c78a1bce921c763fbfd1db8103be1f8dfff8f762017efa1d568e0df29f76e9e3` in the 0.10.2 readback; later 0.10.6/0.10.7 packs supersede it) is not in the git tree. Without it, `qa_0107_source_contracts.gd` still runs against the overlaid scripts, and the scene suites record `BOOT_FAIL` rather than a gameplay pass.
