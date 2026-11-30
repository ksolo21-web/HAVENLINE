# T11 | Keep built conveyors clear of the shelter

This isolated test fixes the oversight exposed by the [mount handoff](../Shelter-mount-handoff/T11-SHELTER-MOUNT-HANDOFF.md): a registered shelter now participates in the conveyor cache key, route-planner obstacles, and pedestrian aisle grid. It tests the reinforced location at (-3.50, 2.325), 2.78 × 2.54 m. The nonempty footprint is supplied by the QA runner, not by a real paid shelter receipt.

- Source: exact Codex Level 1 `cec9ec89096b4e2bfb7494456f6b4a0c06da8980` (tree `a47b0d91aa80277e4fa1c35cafd237aa2d980082`), two-file candidate patch; 979 tracked files accounted for.
- Profile: separate, synthetic v14 paid-layout fixture with all eight conveyor lanes. It is not the earned camp or the user's save.
- A native network rebuild retained eight routes and the same six public service points. Every measured route centerline stayed outside the footprint with an additional 0.20 m margin, and the center cell became nonpublic and solid. A repeat with the same registered footprint reused the current grid.
- An intentionally oversized obstruction returned no viable lanes. Removing the test registration rebuilt the exact original network and service points. The inventory snapshot and save bytes stayed unchanged throughout.

**Not yet a purchase integration.** The QA scene holds simulation and runs the real rebuild in a disposable field. The deliberately invalid case briefly rebuilds and clears lanes inside that test only. Real admission must plan in staging before any debit or mutation of the live transport. An invalid result must leave the old transport intact, including cargo in flight. Before shipping, run the combined receipt/collision/walking/route handoff with live traffic, verify cancellation/recovery and restore, and review the normal-view build. There is no live activation and no device performance claim.

Replay with the patch applied to a disposable copy of the exact source, `T11_LEVEL1_PROJECT` set to that copy and `T11_PAID_FIXTURE` set to the existing v14 QA fixture (SHA `dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e`); use `bash run.sh`.
