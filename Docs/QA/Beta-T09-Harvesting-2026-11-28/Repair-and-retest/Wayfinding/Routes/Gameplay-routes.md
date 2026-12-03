# Havenline Level 1 gathering routes

Commit `43bb3ba45977c79d8ef5c45f04ae8574529125ba`, scene `res://field_opening.tscn`. Verified 979 tracked project files against Git before and after each take.

## South gate

[Play South-forest-to-warehouse.mp4](south/South-forest-to-warehouse.mp4) · [Viewer board](south/Journey-board.jpg) · [Route checks](south/Route-checks.json) · [Native frame index](south/Keyframes.json)

791 consecutive 1280×720 gameplay frames over 26.37 s at 30 fps, with the game's original stereo mix. Distance walked 37.8 m. The lead harvested a pine and the starter quarry while an alpha wolf attacked. While still in the field the lead opens Pack, continues to the quarry, then returns through the open south gate.

Warehouse receipts from this trip (game objects): stone +6, wood +27. Wood, stone and metal display ten units per physical bundle. Each fuel can displays as one.

| Movie time | Event |
|---:|---|
| 0:00.00 | Approach pine@-10800,10400 |
| 0:00.80 | Work pine@-10800,10400 |
| 0:02.40 | Collect wood from pine@-10800,10400 |
| 0:03.26 | Watch the empty pine@-10800,10400 return |
| 0:07.40 | Read Pack before continuing to the quarry |
| 0:08.93 | Approach starter-stone |
| 0:10.50 | Work starter-stone |
| 0:10.53 | Collect stone from starter-stone |
| 0:10.83 | Watch the empty starter-stone return |
| 0:15.53 | Carry the earned load toward south gate |
| 0:16.36 | Read Pack quantities |
| 0:17.86 | Reach outer gate leaf |
| 0:18.23 | Cross open gate-south into camp |
| 0:18.63 | Walk from gate to warehouse with carried supplies |
| 0:19.33 | Warehouse entry and physical shelf receipts |
| 0:22.96 | Walk inside the settled stockhouse |
| 0:24.36 | Read Storage quantities |

Full original MJPEG camera frames and PCM stereo, including setup: [south/Native-originals](south/Native-originals). Every packet and audio sample was verified after lossless segmentation. [Audio/video verification](south/AV-and-native-originals.json).

## East gate

[Play East-ore-to-warehouse.mp4](east/East-ore-to-warehouse.mp4) · [Viewer board](east/Journey-board.jpg) · [Route checks](east/Route-checks.json) · [Native frame index](east/Keyframes.json)

1,235 consecutive 1280×720 gameplay frames over 41.17 s at 30 fps, with the game's original stereo mix. Distance walked 162.8 m. The lead mined a naturally streamed eastern metal bank and salvaged one fuel can from the field crate before opening Pack and returning directly through the open east gate.

Warehouse receipts from this trip (game objects): fuel +1, metal +8, stone +6. Wood, stone and metal display ten units per physical bundle. Each fuel can displays as one.

| Movie time | Event |
|---:|---|
| 0:00.00 | Walk into the streamed eastern ore district |
| 0:00.70 | Approach world1/4/-1/metal/0 |
| 0:01.03 | Work world1/4/-1/metal/0 |
| 0:01.53 | Collect metal from world1/4/-1/metal/0 |
| 0:01.83 | Watch the empty world1/4/-1/metal/0 return |
| 0:06.53 | Travel from the ore district to fuel salvage |
| 0:27.23 | Approach real salvage and stop to pry |
| 0:28.50 | Carry metal and fuel from salvage toward the eastern gate |
| 0:30.46 | Read Pack quantities |
| 0:31.96 | Reach outer gate leaf |
| 0:32.23 | Cross open gate-east into camp |
| 0:32.63 | Walk from gate to warehouse with carried supplies |
| 0:34.46 | Warehouse entry and physical shelf receipts |
| 0:37.83 | Walk inside the settled stockhouse |
| 0:39.16 | Read Storage quantities |

Full original MJPEG camera frames and PCM stereo, including setup: [east/Native-originals](east/Native-originals). Every packet and audio sample was verified after lossless segmentation. [Audio/video verification](east/AV-and-native-originals.json).

## Playback conditions

Each route begins on a private copy of the same player-earned paid-camp save. During setup the lead unloads previously earned goods, starts at the named exterior location with an empty backpack, and, on the south route, encounters a staged live alpha. The paid camp provides working gates and a reinforced storehouse. Each movie follows a different inward crossing. The supplemental four-crossing episode records both exits and entries, including the physical orbit state on the threshold tick. From the first approach through the last shelf receipt the controller uses the ordinary touch joystick and HUD. There are no jumps in position or edits within either interval. Ambient new packs were disabled for repeatability.

Godot MovieWriter renders at a fixed 30 fps with 60 game physics ticks per second on a software renderer. These recordings verify gameplay and synchronization. Physical-device frame rate was not measured. Each movie begins after setup and ends after the real Storage tab and physical shelf readback. The native recordings include both sides of those trims.

The pine and two separate mineral banks returned 300 physics ticks after depletion. The east trip takes one can from a ten-can cache, leaving nine. The return timer for a fully empty fuel cache was not exercised on this trip.

The records distinguish a selected source’s three credited hits from incidental contacts made by the lead’s upgraded orbit. Per-render intervals, actual positions, source events, transfer receipts, shelf counts, and displayed quantities are included as compressed JSON in each route folder.

[Controller and reproduction scripts](Reproduction/) · [Copy of the private test input](Reproduction/earned-input.save.json)
