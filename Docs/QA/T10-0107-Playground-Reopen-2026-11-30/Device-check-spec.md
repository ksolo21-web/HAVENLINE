# Fold7 device-check spec — 0.10.7 playground issues 1–7

Headless desktop Godot cannot prove GPU frame time, folding, touch-stick jitter, or on-screen visuals. These checks are **UNVERIFIED** until they are run on the specified physical device. They must not be assumed passed. Bind every recording to the exact candidate SHA and the APK digest.

**Device:** Samsung Galaxy Z Fold7, native 4K / 60 Hz, **fresh install only this round** (0.10.7 uninstalled first). Candidate `301f835a2065b4cc3567e27859ebca6859205a04`, built and signed on the box by Forge with the new team key; bind every result to Forge's APK SHA-256.

**Not testable this round (revised 30 Nov 2026, 1:28 PM ET on coordinator Alfred's relay of Kaleb's plan):** upgrade over 0.10.7 and migration of a 0.10.x playground save. The new signing key cannot install over the old one and 0.10.7 is being uninstalled. These rows stay UNVERIFIED on device; the desktop evidence stands for them: `qa_field_save` and the `qa_ground_sweep` concurrent-write pending-pickup check pass on 301f835a (`/workspace/havenline-audit/0108-save-regress-301f835a-gate-2026-11-30.md`), plus the cumulative replay on 301f835a.  
**Frame budget for busy screens and steady play:** `Docs/Production/PERFORMANCE_BUDGETS.json` on `origin/main`, `frame_contract.frame_time_ms` **16.6667** at `target_fps` 60. Soft budgets `cpu_frame_ms` 10.0 and `gpu_frame_ms_where_measurable` 12.0 are headroom gates, not a second shipping cap.

**Startup hitch cap (not in PERFORMANCE_BUDGETS.json):** Coordinator Alfred, 30 Nov 2026, 8:59 AM ET (America/New_York, EST), directed that a loading screen is allowed, but once the player can move, no single frame may take over **50 ms**. That 50 ms cap is a coordinator rule. It does not appear in `PERFORMANCE_BUDGETS.json`, the reference acceptance standard, or the policy. It is not a substitute for the 16.6667 ms contract on busy screens and steady play. Cold-open *duration* samples (6–10.5 s desktop; `FIRST_PLAYABLE_US` 7,214,951) remain measurements, not a pass/fail cap.

## Issue 1 — frame time at startup and on busy screens

On the Fold7, capture GPU and CPU frame time from process start through first playable, and again in a fully built camp (hearth, both expansions, storehouses, cooker, meal conveyor, saw, quarry drill, garage, truck, a mixed transfer in flight). A loading screen is allowed and is not failed against either cap. Once the player can move, fail any single frame over 50 ms (Alfred's coordinator rule, 30 Nov 2026, 8:59 AM ET; not in `PERFORMANCE_BUDGETS.json`). On busy screens and in steady play, fail any frame over 16.6667 ms. Record hitch length, the screen, and whether a save or conveyor rebuild was in progress. Run on a fresh save. (Over-installed save: NOT TESTABLE this round, see above.)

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

Candidate SHA, APK SHA-256, install type (fresh only this round), Fold7 software version, captured frame-time traces, and the raw video for issues 4 and 7. A desktop headless log cannot close any row in this spec.
