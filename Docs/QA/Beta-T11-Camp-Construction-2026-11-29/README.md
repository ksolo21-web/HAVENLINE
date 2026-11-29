# T11 beta start: safe camp placement

**Status: isolated first repair; T11 is not approved.** Continue the current Codex Level 1 project, not the historical Godot project from [PR #93](https://github.com/ksolo21-web/HAVENLINE/pull/93). The older T11 sign-off remains evidence only for its reviewed source.

## Source and ownership

- Current beta publication used as the branch parent: [eed0c820](https://github.com/ksolo21-web/HAVENLINE/commit/eed0c820f8dcdd5539f24d80a345909e7997d18c). Its playable project tree is `ada64caed25efd4c801e0a3c30904e2830ae9f36`, identical to [e94f396f](https://github.com/ksolo21-web/HAVENLINE/commit/e94f396f307e71d5e681772a6c2368f97391882a). Entry point: `HavenlineLevel1/project.godot` → `res://field_opening.tscn`.
- Plan readback: [main a4e643ae](https://github.com/ksolo21-web/HAVENLINE/blob/a4e643aeb563b6f9cfda8b840c0651d13326eec8/Docs/Production/T11/FROZEN_SCOPE.md) and [draft planning PR #109](https://github.com/ksolo21-web/HAVENLINE/pull/109), checked at `4bce3d6f5faeb9258e26f0fc810bc85773d47d36`.
- Dependencies: T05 station/prop kit and T10 world transformation; consume the existing T08/T09 resource path. The Codex T09 repair and the T01–T10 combined app are separate. This candidate does not supersede their results or claim their integration gates are cleared.
- Reference anchors for the wider visual queue: [locked sequences](https://github.com/ksolo21-web/HAVENLINE/blob/eed0c820f8dcdd5539f24d80a345909e7997d18c/Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/README.md), Reference B camp purchase 5.40–6.60 s (`140eedc57630289a93ebb6d18187802ac5c64ec206e2efee15d3f02116ebc760`) and axe upgrade 13.00–14.20 s (`23e9bccc761ec627aa05d0d46849db51c27701842cf8b7ac987255472235af4e`). The snippets were hash-checked, not used to issue a visual score for this input repair.

## First repair

The player could press Place here and move an owned building before the touch was released. A canceled touch, release outside the button or a late release after focus loss must not move it. Arm on press, commit only when the same pointer releases on the visible control, and disarm on cancellation, viewport resize, pause or focus loss. Enter remains a deliberate keyboard confirmation when no pointer gesture is in flight. The existing placement rules and persistence still own the commit. No recipe, price, material ledger, route algorithm, asset, save schema or workflow changed.

The regression enters **Camp → Move** through viewport input, selects the cooker's actual artwork and tests preview, interruption, unrelated finger, release outside and successful placement. It uses a disposable already-paid fixture so it measures moving an owned cooker, not buying one. It checks that the construction ledger stays unchanged and a separate process restores the deliberate move.

## Evidence and next work

See [headless results](First-slice-results.json). Local Godot 4.7.2 headless at 60 fixed ticks per second; use `res://tests/qa_camp_layout.gd` with `--layout-interrupt` and `--layout-interrupt-cold` in the same correctly marked disposable profile, then `--layout-tier` in a separate one. `res://tests/qa_surface_conveyor_layout.gd` provisions its own disposable paid camp. No player save or installed build was used.

The older end-to-end layout route does not fund the cooker on this beta, even before the patch. Its touch approach produces zero paid wood and stone. The subsequent cooker, workshop and meal checks cannot close T11. Next, re-record the normal live cooker payment from the current receiver and context rules; establish whether the old approach is stale or cannot reach a valid payment position. Then repeat purchase, partial payment/cancel, reveal, storage/machine/gate access, relocation under load and cold reopen on the combined source. Review wider shelter and upgrade presentation against locked art; hold any price or progression change outside T11's approval boundary.

This is a scoped headless input and functional retest, not independent C2/C3/C4/C6 approval, whole-task accessibility or representative device/frame-time evidence. Use the current reference policy, not the obsolete threshold in the historical packet. No integration, Android release, or progression unlock was performed.
