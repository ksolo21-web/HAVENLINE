# Bulk stockhouse transfer interrupted by application pause

Evidence only, against PR #117 game tree `98452ed03810338e1c18132a50ea97e09cb99bc2` at `2d0dc4932bfaf3694cb1fc43d467539c094297b3`, Godot 4.7.2 official `ed1daf0bf`. No game, PR, workflow, or asset changes.

A disposable profile starts outside the paid stockhouse with 64 wood and 64 stone seeded as collected receipts. Normal joystick movement triggers the actual depot transfer. The probe sends the real application-pause notification after the first mixed wave has landed and while three 12-item packets are still in flight.

| Checkpoint | Wood banked | Stone banked | Wood held | Stone held |
|---|---:|---:|---:|---:|
| Paused; journal committed | 24 | 12 | 40 | 52 |
| Fresh process before any remaining landings | 24 | 12 | 40 | 52 |
| Natural visit resumed; third process confirmed final state | 64 | 64 | 0 | 0 |

A second process finds the exact split, with no replayed old flights, and native depot landings bank only the remaining 92 units. After another pause and fresh process, standing at the depot produces no duplicate deposit. All 10 live/resume/cold checks passed. This tests the application's pause handling and fresh process restore, not Android suspend timing, a forced kill before save, unusual storage errors, or physical frame rate.

## Reproduce
Import the exact game project, then from a writable copy of this evidence directory run `bash run /absolute/path/to/HavenlineLevel1` with the pinned Godot executable. It uses one fresh sentinel-guarded profile across three separate processes; the normal user save is never used. The three logs contain the exact checkpoints and all assertions.
