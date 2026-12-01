# T11 Camp Move native background-write proof

Evidence-only, on unmodified PR #117 runtime `2d0dc4932bfaf3694cb1fc43d467539c094297b3` / game tree `98452ed03810338e1c18132a50ea97e09cb99bc2`. This does not install a new button handler or promote the synchronous candidate.

After a real safe map preview, an external test hands an immutable prospective layout snapshot to the native save scheduler. Simulation is frozen in this proof. The old cooker and routes stay unchanged while the writer runs. On the success path the test checks that the committed snapshot contains the exact requested position, then applies it; a cold process reopens at that position without another purchase. On the busy-journal path the writer rejects and old bytes, position, routes, and stock remain unchanged. A cold process confirms them. 17/17 checks (7 success, 6 fault, 4 cold). One fault runtime printed an ObjectDB cleanup warning at exit; no leak conclusion or clean exit-soak claim.

With 60,119 synthetic receipts, the successful capture and queue step was 17.184 ms and the result arrived at 325.658 ms. Fault capture and queue took 15.617 ms, result at 73.544 ms. These are two desktop proof samples, not a comparable percentile or a Fold7 pass. Capture is still slightly over the 16.67 ms budget in the success sample. The game should not report the move as complete while the writer runs.

Integration risks still open: hold the authorized target safe while actors, raids, and freight continue; map the result to its exact pending operation; ensure a stale task cannot apply a later preview; handle pause, close, cancel and recovery without publishing an unsaved move. Retest on the combined build and physical device. This proof does not change protected save files or claim those cases pass.

Run the sibling `native_placement_async_writer_proof.gd` as an external script using the exact PR #117 game tree. Use a fresh disposable profile for each of `--ok` and `--fault`, with the usual `L1-DISPOSABLE` sentinel. Run with `--t11-place-write` then a distinct process with `--t11-place-read` on that same profile. Do not use a player save.
