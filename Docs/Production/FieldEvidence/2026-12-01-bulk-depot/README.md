# Native bulk stockhouse transfer: 64, 65 and 128 pieces

Evidence only for the Havenline field deposit/walk lane. Tested game tree: `98452ed03810338e1c18132a50ea97e09cb99bc2` from PR #117 at `2d0dc4932bfaf3694cb1fc43d467539c094297b3`; Godot 4.7.2 official `ed1daf0bf`. No runtime, current PR, CI workflow, or other branch changes.

Each case uses a fresh guarded save with the hearth, first expansion, and the first two storehouse tiers paid. The starting actor is staged outside the door, and inventory is preloaded using one typed collected receipt per piece. Native joystick movement approaches the real stockhouse, which autonomously unloads the cargo to its own shelves. The probe measures the normal Carry flight signal and checks that each flight issues a typed field presentation event, then reopens the resulting save from a second process and keeps it running for 45 steps without a duplicate. The lane's cupboard stock starts empty. The probe tests deposit, not harvesting or real device/render/audio perception.

## Results

First departure → final arrival isolates system transfer from walking. Time is elapsed 60 Hz **simulation** time, not wall time or device FPS. A flight may represent multiple items; count of actual stocked items is independent of the count of flights.

| Physical inventory pieces | Landing events | Peak simultaneous flights | First departure → last landing | First → last landing |
|---:|---:|---:|---:|---:|
| 64 (32 wood + 32 stone) | 64 | 24 | 0.983 s | 0.717 s |
| 65 (32 wood + 33 stone) | 12 | 6 | 0.867 s | 0.600 s |
| 128 (64 wood + 64 stone) | 12 | 6 | 0.867 s | 0.600 s |

Joystick start → first landing was 2.150 simulation seconds in all three cases, including the walk from the fixed outside approach.

Across the deposit → reopen paths, 27/27 checks passed. Grouping first appears **above 64**: 64 items each emit a separate landing; 65+ uses packets that still bank their full logical quantity. This records the animation event density and transfer timing, not whether the visual transition matches the reference footage or how the audio mix sounds.

## Reproduce

After importing the exact game revision and exposing the executable as `godot`, call `bash matrix-run /absolute/path/to/HavenlineLevel1` from a writable copy of this directory. It isolates each case with new XDG paths and creates its own /tmp sentinel profiles. Then run `python3 summarize.py .` to require all six writer/reader reports and check quantities against the event traces.
