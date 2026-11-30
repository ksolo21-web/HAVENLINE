# T12 | World 1 fuel access without a vehicle

**A fresh character can collect a salvage can before building the camp or purchasing a truck.** On native Level 1 source `cec9ec89096b4e2bfb7494456f6b4a0c06da8980` (project tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`), a new empty disposable profile walked from the normal spawn to the salvage donor using native touch events, with no state staging or teleport. On the successful approach, native pry contact and ejection produced one actual fuel pickup, donor stock went from 10 to 9, and a fresh process restored 1 carried fuel, 0 stored fuel, and 9 donor stock. Camp and truck remained unowned throughout.

Two independent fresh runs passed the four gameplay checks and one cold-restore check each. The final writer-exit save hash matched the next process before and after load. Pry and drop events occurred at 6.75 and 7.05 seconds of simulation.

The approach matters. An earlier touch run reached the donor too close and at an oblique heading. It made no fuel contact, and a live wolf took priority; it gained no fuel and the donor remained at 10. The successful approach took a straight final leg from the east and released before closing too far. This is a reachable route, not an assertion that arbitrary headings or hostile conditions cannot interrupt it.

This qualifies the donor as a possible **on-foot supply source** for World 1 design, not as a truck recovery system. The truck still has no tank or transfer action on this baseline. Do not assign it an unlock tier or count fuel burn, stranded recovery, or a refinery loop as complete. Playtest messaging for the approach and the future pack-to-tank action remain separate.

Reproduce with `T12_LEVEL1_PROJECT` pointing at the exact Level 1 project, then `bash run.sh`. The script runs headlessly with fixed simulation steps, copies no owner saves, and opens a separate process for cold restore. It does not certify visuals, audio, controller behavior, or physical device performance.
