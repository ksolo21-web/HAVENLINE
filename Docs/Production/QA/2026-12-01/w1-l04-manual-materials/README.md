# World 1 Level 4: manual plank/block supply witness

The [pinned draft](https://github.com/ksolo21-web/HAVENLINE/blob/7a0f652c0e97229f71c8395ed9a401d083df94d5/Data/levels/world1_l01_l10.json) bills one plank and one block on each of the first two Level 4 work orders. The saw is a prior Level 1 item and the drill is a prior Level 2 item. The draft has no paid supply conveyors at Level 4 entry.

Against the unchanged PR #117 engine (`2d0dc4932bfaf3694cb1fc43d467539c094297b3`, tracked game tree `98452ed03810338e1c18132a50ea97e09cb99bc2`), the test establishes prior machine ownership with balanced native purchase receipts, stages exactly two raw wood and two raw stone, and does not stage any processed inventory. The actor is placed outside each approach, then the virtual joystick moves them into range. Normal hopper transfers, both machine cycles, tray pickups and floor deposit put exactly two planks and two blocks in the storehouse. Both products survive a fresh process with identical save bytes and no additional purchase. No automation is required. Each machine's approached-to-collected interval is 3.45 fixed simulation seconds, not a route-time or device claim.

This is a supply-side acceptance witness, not an end-to-end Level 4 playtest. The raw resource harvest and walks between work areas are not exercised. Level 4's project pads, exact entering save, protection against double charging, and both work-order debits still need the live loader. Neither the game nor either PR was modified.

## Repeat

Use Godot 4.7.2 (`ed1daf0bf`) and an imported checkout of the pinned game. Copy the exact linked JSON into this folder as `levels.json`, then run:

```sh
bash run.sh /absolute/path/to/HavenlineLevel1
```

The runner verifies the input SHA-256 and uses a separate disposable profile; it runs the write and cold-read in distinct processes. Evidence: 6 checks per run, twice on fresh profiles, with identical normalized measurements and matching save bytes before and after cold read.
