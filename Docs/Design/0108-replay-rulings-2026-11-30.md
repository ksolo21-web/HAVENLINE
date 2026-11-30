# 0.10.8 replay rulings: qa_field_run_input and qa_warehouse_controls

Owner: Compass (design). Applies to: Forge and Warden. Doc-only; no test or engine code is changed here.
Code base: `origin/alfred/t10-0108-save-regress-2026-11-30` @ `301f835a`, `HavenlineLevel1/` (all `file:line` refs below are at that SHA).
Input: Warden's FAIL report `/workspace/havenline-audit/0108-301f-cumulative-replay-2026-11-30.md` (G6 rows at :52-53).
Written: Mon 30 Nov 2026, about 3:10 PM EST.

| # | Suite | Ruling | Kaleb question? |
|---|---|---|---|
| 1 | `qa_field_run_input` "short drag runs" | **The 0.15 dead zone is right; the test is stale.** Move the test's short drag to 14 units and add a 12-unit "inside the dead zone stays idle" check. | No. The spec settles it. |
| 2 | `qa_warehouse_controls` "old earned cash remains in the storehouse" (+7 downstream) | **The reset is right; the fixture is stale.** Test the warehouse on a new v17 fixture with 7 banked notes; keep the v9 file only to prove it is moved aside and starts fresh with no cash. | No. |

---

## Ruling 1: stick dead zone vs `qa_field_run_input`

### Facts
- `caa2bfa4` (Forge, 30 Nov 09:33 EST, "Warden issue 3: deposits from any side, 0.15 stick dead-zone ...") did two things:
  - `field_context_director.gd:13` `MOVEMENT_CANCEL_THRESHOLD` 0.0 → `INTERACTION_STICK_DEAD_ZONE` (0.15, `field_progression.gd:49`, added in `7babbe96`).
  - `field_opening.gd:24` `RUN_STICK_DEAD_ZONE` 0.11 → the same 0.15 constant, with the comment "a resting thumb under this magnitude neither walks nor cancels an interaction (was 0.11 for walking, 0.0 for interactions)".
- What it fixed: Kaleb's Fold7 issue 3, "deposit only works on one exact spot" (`/workspace/havenline-audit/0107-issue-audit.md:120-132`). The audit found that "any stick input" cancelled payment, and "a touch stick ... rarely reads exactly zero" (:124, :131). Alfred's 8:29 AM brief to Forge, item 2, lists "add a joystick dead-zone". This is a drift/resting-thumb fix, not an accidental-run fix.
- Spec: `Docs/Design/0107-playground-fix-spec.md:144` (row e, "Stick dead-zone **0.15**"), :352 (`MOVEMENT_CANCEL_THRESHOLD := 0.15`, keep `STOP_SPEED 0.20`), and the acceptance test at :382: "approach and stop ... with the stick resting at magnitude ≤0.15. Payment starts within 0.3 s in all 8 cases."
- The context director treats the player as moving if `movement_input.length() > MOVEMENT_CANCEL_THRESHOLD or velocity.length() >= STOP_SPEED` (`field_context_director.gd:315`).
- Movement is binary. `field_opening.gd:149-150` gives `heading = input.normalized()` once the stick is past the dead zone, so any drag past it is a full 6.25 m/s run, and there is no walk band. This matches the accepted run review: "Character 1 starts running from either a short or full touch drag, reaches 6.25 m/s" (`Docs/QA/Grounded-Camp-2026-11-27/Run/Run-review.md:9`). `HavenlineLevel1/docs/Field-Loop.md:7` ("A short drag walks and a longer drag runs") is stale player copy.
- Touch mapping: the stick is `(touch_now - touch_origin) / 82.0` in 1280×720 viewport units (`opening.gd:317`; `project.godot:13-16`, canvas_items/expand). 0.15 = **12.3 units**. The test's "short drag" is 12 units = **0.146**, so it sits 0.3 units inside the new dead zone. It was sized to clear the old 0.11 (9.0 units).
- Reference video lock (`Docs/Design/ReferenceVideoLock/REFERENCE_VIDEO_LOCK.md`) has no stick or dead-zone rule.

### Why the spec settles it (no feel trade-off for Kaleb)
1. Spec :382 requires a thumb resting at ≤0.15 to leave the player standing so payment can start. With a 0.11 walk dead zone, a thumb at 0.12-0.15 would start a full 6.25 m/s run. Velocity would then pass `STOP_SPEED 0.20` and cancel payment through the second half of `field_context_director.gd:315`, which brings back Kaleb's issue 3 by another route. So the walk dead zone must be ≥ the cancel threshold; Forge's shared constant is the correct reading.
2. The physical difference is tiny. On a Galaxy Z Fold7 (published panels: inner 8.0" 2184×1968, about 368 ppi; cover 6.5" 2520×1080, about 422 ppi), a viewport unit is about 0.05-0.12 mm, depending on screen and orientation. The dead zone moves from about 0.5-1.1 mm (0.11) to about 0.6-1.45 mm (0.15). That is at or below normal finger jitter, and well under what a player feels as "I dragged and nothing happened".
3. Spec intent for "short drag runs" is "a short, deliberate drag is not a dead input". 14 units (0.171, about 0.7-1.6 mm) still proves that.

### Exact movement rule (unchanged code, now recorded)
| Item | Value |
|---|---|
| Dead zone | **0.15** stick magnitude, one shared constant `INTERACTION_STICK_DEAD_ZONE` (`field_progression.gd:49`) for walking (`field_opening.gd:24`) and interaction cancel (`field_context_director.gd:13`). |
| Shape | **Radial**: magnitude test `input.length_squared() > 0.15²` (`field_opening.gd:149`). Not axial. |
| Boundary | Exactly 0.15 counts as resting (both comparisons are strict `>`). |
| Output rescale | **None needed.** Past the dead zone the heading is normalized (`:150`), so speed is the full 6.25 m/s run from the first unit past 12.3. No walk band and no rescale curve. The storehouse-aisle slowdown (`:160-163`) keeps using raw magnitude, as today. |
| Run threshold | Same as the dead zone: **> 0.15 = run**, ≤ 0.15 = idle. There is no separate walk/run threshold. |
| Gamepad | Unchanged: its own 0.18 radial gate at `field_opening.gd:140`, which is already ≥ 0.15. |
| Hysteresis | None. Not required for this build; revisit only if the Fold7 checks show stutter at the edge. |

### Test changes (Forge or Warden applies; `HavenlineLevel1/tests/qa_field_run_input.gd`)
1. **:27** `if displacement <= 3.:` → `if displacement / 82. <= 0.15:`
   This puts every drag at or inside the 0.15 dead zone (≤ 12.3 units) on the idle branch. The run branch at :29-30 is unchanged.
2. **:366** keep `await measure("touch jitter stays idle", 3.)` (0.037).
3. **New line after :366:** `await measure("resting thumb inside the 0.15 dead zone stays idle", 12.)` (0.146).
4. **:367** `await measure("short drag runs", 12.)` → `await measure("short drag runs", 14.)` (0.171). Keep the label, so receipts stay comparable.
5. **:368** unchanged (`"full drag runs", 82.`).

Pass/fail, each after 50 physics ticks (`measure`, :21-30):

| Check | Displacement | Magnitude | PASS if |
|---|---|---|---|
| touch jitter stays idle | 3 | 0.037 | speed < 0.01 and gait `idle` |
| resting thumb inside the 0.15 dead zone stays idle | 12 | 0.146 | speed < 0.01 and gait `idle` |
| short drag runs | 14 | 0.171 | \|speed − 6.25\| < 0.02, gait `run`, `gait_weight` = 1 |
| full drag runs | 82 | 1.0 | same as above |

Anything else is FAIL. This is a stricter test, not a looser one: it adds an idle check at the boundary and keeps every run assertion.

Optional source-contract check (recommended): in `Playtests/T10-Feedback/Playground-0.10.8/tests/test_deposits.gd`, after :96 add
`check(preload("res://field_opening.gd").RUN_STICK_DEAD_ZONE == Tuning.INTERACTION_STICK_DEAD_ZONE, "walking and interaction share the 0.15 dead zone")`.
This keeps the two from drifting apart again.

Doc follow-up (Forge, with the next code-side commit): `HavenlineLevel1/docs/Field-Loop.md:7` should say "Drag past a small dead zone to run" instead of "A short drag walks and a longer drag runs."

Device confirmation: Kaleb's Fold7 check on Dec 11 should include "a light thumb rest at a deposit plot does not move the player; a small deliberate drag runs". No pre-build question is needed.

---

## Ruling 2: old-save reset vs `qa_warehouse_controls`

### Kaleb's reset rule: what the record actually says
There is **no verbatim Kaleb sentence** saying "reset old saves" in the repo or audit files. The record is:
- Kaleb's own words (Alfred's chat, 30 Nov, about 8:42 AM EST): **"yes"**. That answered Alfred's question, "did you install 0.10.7 over an older playground save, or was it a fresh install? If it was over an old save, that explains the axe jumping to 10."
- The decision was then relayed by Alfred, and is recorded at `Docs/Design/0107-playground-fix-spec.md:12`: "| 2026-11-30 | Alfred (Kaleb confirmed he installed over an old save) | Q3 old saves | **Reset** old playground saves. No migration. |"
- Spec row a2, `0107-playground-fix-spec.md:143`: "**Reset (decided):** `SAVE_VERSION` 16 → 17. Any save below 17 is backed up and the game starts fresh."
- Spec "Playground save reset (FINAL ...)", `0107-playground-fix-spec.md:192-200`: "rename the file to `field-inventory-v1.pre-v17.json` ... Then start a fresh game as if no file existed ... Nothing is migrated, and no `legacy_*` flag survives."
- Later, Alfred relayed that Kaleb "left [the save number] to the team; he only requires that old saves reset" (Alfred's chat, 30 Nov, early afternoon). Kaleb did not object.

Code: `SAVE_VERSION := 17` (`field_inventory.gd:21`); `_reset_stale` moves any v2-v16 primary aside to `PLAYGROUND_RESET_BACKUP` (`field_save.gd:84-97`, condition at :90; backup name at `field_progression.gd:23`). Warden's G4 confirms that v16, v14 and v8 saves reset cleanly.

### Ruling
The v9 fixture `tests/fixtures/storehouse-cash-build11.json` is a pre-17 playground profile, so under the rule it must start fresh with **0 cash**. 301f is right, and the test's premise ("old earned cash remains") is obsolete. `qa_warehouse_controls` is meant to prove the **warehouse controls**: the Storage tab, door and aisle walking, one-stop shelf cash pickup, the HUD, and character selection. So it must run on a **current v17 fixture** that carries the 7 banked notes, the same way `camp_hud_paid.json` was refreshed in `bb629194`. The v9 file stays in the repo unchanged, but only as the input to a separate check that it is moved aside and starts fresh.

### New fixture: `HavenlineLevel1/tests/fixtures/storehouse-cash-v17.json`
- **How to build it** (Forge): load the v9 payload with in-memory `Inventory.restore()`. That still runs the historical migrations; see the comment above `field_inventory.gd:21` and the version list near :381. Then write it with the 0.10.8 save writer, so the envelope and `sha256` are real, not hand-edited. Do not hand-edit JSON.
- **Envelope:** `format` 1, `sha256` = sha256 of `payload`, payload `version` **17**.
- **Camp (same as the v9 camp):**
  - `build_order` = the same 13 ids: center_hearth, expansion_1, storage_wood, storage_stone, storage_meat, expansion_2, watchtower, orbit_upgrade, camp_cooker, saw_bench, quarry_drill, meal_conveyor, supply_conveyors.
  - `paid` = the same full prices.
  - No `orbit_upgrade_5/7/9`, no `snow_garage` or `snow_truck`.
  - `collected` = the same receipt keys.
- **Flags:** `legacy_axes` false, `legacy_level2` false, `legacy_full_orbit` false, `legacy_prices` [].
- **Hand and storage:** `carried` all 0 for coal, crude_oil, fuel, meat, metal, slate, stone and wood (hand cash 0). `stored` = what the restore produces; the v9 values are all 0, plus crude_oil 0 and fuel 0.
- **Cash (what the test needs):** `settlement.house_cash` **7**, `settlement.pocket_cash` **0**, `settlement.withdrawn` **{}**. Keep the v9 history: `served` 7, `cooked` 7. `market.earned` 7, `market.sold.meal` 7, `market.counter_cash` 0, `market.worker_cash` 0.
- **Every other v17 settlement key** at its default, matching `camp_hud_paid.json`'s schema:
  - `hand_products` {blocks 0, planks 0}
  - `owl_hp` 12, `stag_health` 3, `survivor_hp` 18
  - `vehicle` {cargo {}, hp 0, lost {}, park [], purchases 0, salvage {}, spent {}, wreck ""}
  - `refinery` {batches 0, seconds 0.0}
  - `truck_quote` ""
  - `rescued` false
- **World:** the v9 `world` block (player at x −7.55, z −6.85, hp 30), rewritten by the writer.
- **Pre-flight asserts (one-off, before committing the fixture):**
  - It loads through `field_save.load_into()` with `playground_reset == false`.
  - `inventory.house_goods().money == 7`, `hand_goods().money == 0`, `equipped_axes() == 3`.
  - The writer reproduces the same `sha256`.

### Test changes (Forge or Warden applies; `HavenlineLevel1/tests/qa_warehouse_controls.gd`)
1. **:2** comment → `## Replay a current (v17) paid camp with seven banked notes; a pre-v17 copy of it must reset.`
2. **:7** `FIXTURE="res://tests/fixtures/storehouse-cash-build11.json"` → `FIXTURE="res://tests/fixtures/storehouse-cash-v17.json"`.
   Add `const LEGACY_FIXTURE="res://tests/fixtures/storehouse-cash-build11.json"` and `const Progress=preload("res://field_progression.gd")`.
3. **:71** keep the expression `book.house_goods().money==7 and book.hand_goods().money==0`. Relabel it `"earned cash in a current save remains in the storehouse"`, and add `and not field.field_save.playground_reset`.
4. **:72-106** unchanged. All 7 downstream checks (:77, :86, :88, :90, :92, :93, and the character checks) keep their exact values ($7, seven notes, HUD "7", withdrawn money 7).
5. **:54-63 (parent stage)** keep the v17 run as is. Then add a **second, separate stage**:
   - a. Use a new `Profile.make_directory()`. Write the **v9** `LEGACY_FIXTURE` bytes to `Save.PRIMARY` and run `Profile.child(SELF, dir2, "--warehouse-reset")`.
   - b. In the parent, before `Profile.remove_owned(dir2)`, check `"v9 save is moved aside byte-for-byte"`: `dir2/Progress.PLAYGROUND_RESET_BACKUP` exists and its bytes equal `LEGACY_FIXTURE`'s bytes.
   - c. `quit(maxi(code_v17, code_reset))`, so either stage failing fails the suite.
6. **New child branch for `--warehouse-reset`** (beside :64; same `Guard.configure`, instantiate `field_opening.tscn`, 5 physics frames). Check:
   - `"v9 save starts fresh"`: `field.field_save.playground_reset` is true, and `field.inventory` has an empty `build_order` and no `paid` entries.
   - `"no cash carried from the v9 save"`: `book.house_goods().money==0 and book.hand_goods().money==0 and int(book.settlement.house_cash)==0 and int(book.settlement.pocket_cash)==0`.
   - Print `CAMP_WAREHOUSE_RESET <json>`, then exit non-zero on any false.

Pass/fail:
- **PASS** when every v17 check is true (cash 7 in the storehouse, collected in one stop, HUD 7, and so on), every reset check is true, and both child exits are 0.
- **FAIL** otherwise.

Nothing is removed or loosened: the cash and control assertions are the same numbers, and the reset stage adds checks. `camp_hud_paid.json` and every other fixture are untouched.

### Note on Warden's version-1 flag (report :275)
Version 1 is the unstaged compact journal (`field_save.gd:86-87`), not a playground profile. No shipped 0.10.x build writes it to `field-inventory-v1.json`. Leaving it on the migrate path is consistent with the reset rule. No change.

---

## Hand-offs
- **Forge:**
  - Build `storehouse-cash-v17.json` by the route above.
  - Apply the test edits, or leave them to Warden.
  - `Field-Loop.md:7` copy fix.
  - No engine change: the 0.15 dead zone and the v17 reset stay as they are at 301f.
- **Warden:**
  - Re-gate G6 for these two suites against the pass/fail tables above. Both edits are stricter, not looser (G2).
  - `qa_surface_conveyor_layout` and the `qa_field_context` p95 are outside these rulings.
