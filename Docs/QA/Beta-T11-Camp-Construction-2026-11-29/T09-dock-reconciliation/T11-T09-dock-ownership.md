# T11 → T09 dock gesture reconciliation
Source-bound, disposable Godot QA. Neither the T09 source branch nor the production build was changed.

## Cause and repair
T09's dock held a primary finger but returned unhandled for every other finger before checking the position. A second touch on Build during an active Pack touch entered the game input path. Releasing the primary and dragging that second finger could still steer. Direct baseline source: `43bb3ba45977c79d8ef5c45f04ae8574529125ba`, Level1 tree `ac8f59278809c34874e9b1e60195d45943e4034d`. Wayfinding evidence source: `9d2562455f38cacd1ecfdf8f9ce413d6586d43e8`.

The minimal patch was extracted selectively from T11 `b58e274a5240b127b37fd5af710974f2ce57cb41` (dock blob `be67a5990e59bf1aa512de6dc212ee025bc9b10c`); it did **not** wholesale replace the T09 dock. It consumes a later touch only when it started on a dock-owned surface (sheet, Pack, Build, tabs); suppresses that contact through drag, release, or cancel even after its primary releases; clears the suppression on interruption/disable. A one-line addition clears the new map when T09's existing gesture reset runs (including fold resize); it doesn't modify its camp-entry or return logic. Git index comparison found exactly these two runtime paths changed.

## Regression evidence
- `green-wayfinding.log`: 35 checks including exact T09 compass heading, gate fallback, live routes through both entrances, and readable, touch-through labels at three emulated Cover/Inner/landscape sizes.
- `green-camp-entry.log`: 20 checks including actual touch crossings through both entrance thresholds, synchronized orbit state and “IN CAMP” announcement/clear, conditional Pack return guidance and its threat suppression.
- `green-gate-routes.log`: 22 checks including loaded/unloaded worker entry/exit, opposed lane sharing, and legacy reopen placement/ledger.
- `green-touch-resume.log`: 9 checks including background cancellation, fold-release, and edge feedback.

The targeted test uses Godot-delivered synthetic ScreenTouch and ScreenDrag via Input.parse_input_event, not direct invocation of the dock handler. Cover window is 720×1596; Inner is 1092×984. Its baseline reproduces the movement/camera leak in both layouts. First Inner candidate run fixed the leak; its unrelated legitimate-field point turned out to be in the visible Pack sheet. These first runs are retained; the corrected field coordinates are tested separately below. The existing 37-per-side native graphical observations belong to the original T09 captures and are not transferred to this variant.

The newly targeted repro uses a fresh sandbox profile; it checks an unchanged settlement ledger and no second command, not a funded purchase. The wayfinding and gate suites use their own supplied disposable synthetic fixtures. Nothing here represents physical Android hardware, a visual/audible review, a released T09/T11 combination, or activity on a player's save.

## Corrected controlled A/B
- Baseline Cover and Inner: each **12/14** (exit 1), only failures were the second touch going to movement/camera while held and remaining there after primary release.
- Candidate Cover and Inner: each **14/14** (exit 0). The same touches entered neither movement nor pinch. Normal touch-anywhere steering, canceled and folded contact ID reuse, and ordinary two-finger pinch still worked. Switching the joystick preference moved the idle guide across the safe canvas without limiting control to that half. Settlement unchanged, Pack remained selected, then a clean later finger selected Build.
- Repro: `rerun-touch.sh` and `HavenlineLevel1/tests/qa_t09_second_pointer.gd`; original-coordinate failures kept alongside corrected logs. Regression driver: `run.sh`. Receipt: `T11-T09-dock-ownership-receipt.json`.

Independent review confirmed the two red/green failures are movement/camera **ownership** (not measured player displacement, device touch, or a funded purchase), and that suppressed secondary IDs cannot take over after primary release and are cleared on cancel and synthetic fold reset. The mounted vehicle handler and camp layout editor handoff are outside this specific unmounted Pack/Build repro. Merge consideration must rerun the patch against the actual integration head and keep both existing branches' visible guidance and shelter inspection behavior.
