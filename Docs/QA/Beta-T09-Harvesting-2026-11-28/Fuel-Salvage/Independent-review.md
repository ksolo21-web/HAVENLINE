# T09 motion review — 200abbda

**The player’s repaired pry passes the sampled grip, contact, clearance and stance checks. C5 remains open because the survivor’s axe and pick handles cut through the coat.** The inspected commit is 200abbda845bee78c63767b6e442a93dae1c2ff9, HavenlineLevel1 tree 39a7605160f466259ac98df5dbbe993d2b2006a0. Frozen-source.json independently ties the captured file digests to Git blob IDs, including the final player motion 46f3757b and fuel controller d407468d.

## Player pry

Pry-multiview.mp4 is seven diagnostic angles, 147 frames at 416×352 and 30 fps. SHA-256 42c31db1ba89158e36dcbbdf20d396c9e06285ed064ba14e5d4443a0b576a021. Each view follows an actual repeat from the parked stance. The painted pry stays in the working mitten, and the outer hook meets the crate face. Across 294 physics ticks, maximum mitten socket error was 0.000000060 m. The separately positioned eight compass stances at 1.42 m each earned exactly one unit on their first attempt. The largest registered tip-to-contact error was 0.00000214 m. Both soles stayed at floor height with under 0.015 mm sampled drift.

Complete-arm-clearance.json covers the first 42 physics poses and the next 42. All nine disjoint tool/forearm/hand/body comparisons had zero intersecting triangle pairs. The working right mitten maintained 212–246 intersecting pairs with the grip. The mesh scan uses high-confidence arm/hand weights and a separate body mask. Subframe motion, lightly weighted transition faces and the full set of playable bodies remain outside this particular clearance measurement.

## Autonomous survivor

The two jobs were performed by the autonomous survivor with the player parked in a prepared paid settlement. The two 1.55-second cycles have one transit cut between them. The six panels each show the same physics moment. The silent film is ../worker-posed/Autonomous-worker.mp4, 62 frames, 768×448, 20 fps, SHA-256 6eb89ff39dfd45a94dc1a7e50f674f0a3eaf211d287b7883580df993ab3be2b9. Both videos decoded through their final frame. This worker film predates the last player pry edit. All eight other inspected worker-capture dependencies match the frozen commit, including the survivor GLB and the active forester swing and gait scripts.

Both tools land actual swept hits, at axe tick 51 and pick tick 36. The hands stay attached within 0.0052 mm on both tools, and sampled sole drift stays within 0.0011 mm. The tool heads clear the worker’s head in all 186 sampled poses. The rear of the axe crosses pelvis/chest-weighted coat triangles in 82 of 93 poses, peaking at 459 intersecting pairs at tick 26. The pick crosses the same coat region in 93 of 93 poses, peaking at 1,053 pairs at tick 19. The local rear, working edge and coat extent are listed in ../worker-posed/Local-envelope.txt. The crossing data and actual struck positions are retained in that folder.

A full C5 pass requires both actual tool cycles to clear the coat while preserving grip, contact and stance. A fresh simultaneous native multi-angle capture and disjoint-mesh checks of both corrected cycles remain outstanding. The diagnostic angles and one lead rig also do not establish complete playable-character motion coverage. No whole-task score or device-performance result is assigned here.
