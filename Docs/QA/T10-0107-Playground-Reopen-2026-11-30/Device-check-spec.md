# Fold7 device-check spec — 0.10.7 playground issues 1–7

Headless desktop Godot cannot prove GPU frame time, folding, touch-stick jitter, or on-screen visuals. These checks are **UNVERIFIED** until they are run on the specified physical device. They must not be assumed passed. Bind every recording to the exact candidate SHA and the APK digest.

**Device:** Samsung Galaxy Z Fold7, native 4K / 60 Hz, the same installation style Kaleb used for 0.10.7 (fresh install and over-install of the previous playground save).  
**Frame budget (do not invent another number):** `Docs/Production/PERFORMANCE_BUDGETS.json` on `origin/main`, `frame_contract.frame_time_ms` **16.6667** at `target_fps` 60. Soft budgets `cpu_frame_ms` 10.0 and `gpu_frame_ms_where_measurable` 12.0 are headroom gates, not a second shipping cap. **No separate startup frame-time limit exists** in the standard, the policy, or the performance budgets. Apply the same 16.6667 ms contract to startup and to busy screens. Cold-open *duration* samples (6–10.5 s desktop; `FIRST_PLAYABLE_US` 7,214,951) are measurements, not a pass/fail cap.

## Issue 1 — frame time at startup and on busy screens

On the Fold7, capture GPU and CPU frame time from process start through first playable, and again in a fully built camp (hearth, both expansions, storehouses, cooker, meal conveyor, saw, quarry drill, garage, truck, a mixed transfer in flight). Fail any frame over 16.6667 ms. Record hitch length, the screen, and whether a save or conveyor rebuild was in progress. Repeat on a fresh save and an over-installed 0.10.x save.

## Issue 3 — deposits / payments from every side of the plot

In a **fully built** camp, walk the player to all four sides and all four corners of: a storehouse deposit, at least one machine or conveyor payment pad, and the truck plot with the garage already built. Finish the deposit or payment from each approach, including a light stick deflection (the context director's `MOVEMENT_CANCEL_THRESHOLD` is 0.0). The vehicle plot must remain reachable and must not sit under the garage.

## Issue 5 / truck — re-dock from eight headings

Mount the truck outside the garage. Approach and dock from headings 0°, 45°, 90°, 135°, 180°, 225°, 270° and 315° (every 45°), using the on-screen stick, not a scripted perfect vector. The truck must enter, park fully, and transfer cargo once. Repeat after buying conveyors and machines so the approach is cluttered.

## Issue 5 / fence — player is not trapped

After each conveyor or machine purchase, walk the narrow aisle between the belt (or receiver) and the fence, including angled crossings and the boundary band. The player must be able to leave the pocket and reach a public walkway / gate. Record any resume or rebuild that leaves the capsule in an unconnected cell.

## Issue 4 — rocks visibly break into stones

On foot, break a quarry from the outer orbit edge and stay put. The rock must visibly fracture into shards, and six stone bundles must be readable on the ground before pickup (shard burst longer than a single hidden frame). Repeat with the truck blades. Confirm the fracture assets are actually in the APK. Capture video from the gameplay camera.

## Issue 7 — survivor helps from the first frame

Buy a survivor from an outside edge and do not walk closer. On the first frame after payment, the survivor must start a nearby useful camp duty (carry, feed, or a tree within a short distance), not remain in `waiting_rescue` and not disappear on a long outbound to a far field pine with no visible help.

## Issue 7 / 6 — machine spawn is smooth; transfer speed unchanged; no glitches

Buy a machine or conveyor in a busy camp. The building must not pop in on a hitch; the rise animation must cover the rebuild. No frame may exceed 16.6667 ms. Then transfer a large mixed load: visual hopper cadence must remain `HOPPER_SPACING` (2/60 s, i.e. 1/30 s) and final quantities must be exact, with no save stutter or double-credit.

## Evidence to keep

Candidate SHA, APK SHA-256, install type (fresh / over-install), Fold7 software version, captured frame-time traces, and the raw video for issues 4 and 7. A desktop headless log cannot close any row in this spec.
