# Havenline 0.10.7 playground: fix spec for Forge (design values)

Owner: Compass (design). Implementer: Forge. Gate: Warden.
Status: v2, decisions folded in (see the log below). Path: `Docs/Design/0107-playground-fix-spec.md` on `alfred/t10-0107-fixes-2026-11-30` (never `main`).
Scope: ONLY the 0.10.7 playground issues Kaleb approved at 8:29 AM ET on 30 Nov 2026. The playground is a test bed, not the real opening, so nothing here sets real-opening balance.
Written: Mon 30 Nov 2026, about 08:45 ET; v2 about 08:55 ET. Anything not already in code is marked **PROPOSED**. Decided items are marked **FINAL**. Nothing is pending.

## Decisions log

| Date | Via | Item | Decision |
|---|---|---|---|
| 2026-11-30 | Alfred (Kaleb confirmed he installed over an old save) | Q3 old saves | **Reset** old playground saves. No migration. See "Playground save reset" in (a). |
| 2026-11-30 | Alfred | Q4 truck-felled tree wood | **Final:** the wood goes into the truck bed (U1). |
| 2026-11-30 | Alfred | Q5 shelf withdrawal | **No 0.4 s stand.** Taking from a shelf stays instant (rule e-4). |
| 2026-11-30 | Alfred | Q6 survivor count | Compass checked the code: **one survivor**. See "Survivor count in 0.10.7" in (d). |
| 2026-11-30 | Alfred | Blade vs enemies | **Approved at 6.** The truck must be clearly stronger than any character (table in (b)). |
| 2026-11-30 08:50 ET | Kaleb, via Alfred | Q1 ladder ending | **FINAL: 1 → 3 → 5 → 7 → 9.** `orbit_upgrade_10` is removed, and so is the `KEY_U` jump to 10. |
| 2026-11-30 08:50 ET | Kaleb, via Alfred | Q2 tower number | **FINAL: `BOLT_DAMAGE 3` every `RELOAD 1.65` s.** |

## Sources

| Item | Value |
|---|---|
| Fix branch `alfred/t10-0107-fixes-2026-11-30` | Not on GitHub as of 30 Nov, about 08:52 ET. It exists locally in Forge's clone at **d505411b57beeaeb6ca8184af8d9125a2d36b788** ("Seed the 0.10.8 playground overlay with the effective 0.10.7 sources", parent 7b6d3c82). All values in this spec were read on the review branch below. Forge's seed copies the same 0.10.7 files into `Playtests/T10-Feedback/Playground-0.10.8/Source/`. |
| Branch read | `review/t10-playground-feedback-2026-11-30` @ **7b6d3c82e341547224e135ea30f597dc1e9937bf** (the 0.10.7 build, unchanged) |
| `main` (reference only) | a4e643aeb563b6f9cfda8b840c0651d13326eec8 |
| Audit | `/workspace/havenline-audit/0107-issue-audit.md` (30 Nov, read-only) |
| Effective source rule | The APK is built in this overlay order: `HavenlineLevel1/` → `Playtests/T10-Feedback/Source/` → `Playtests/T10-Feedback/Checkpoint-Update/` → `Playtests/T10-Feedback/Crude-Oil-and-Blades/Source/`. I byte-compared each file below with the audit's assembled tree (`/workspace/havenline-audit/eff`). Every cited file matched the path listed. |

Abbreviations used in citations: **CO** = `Playtests/T10-Feedback/Crude-Oil-and-Blades/Source/`, **FB** = `Playtests/T10-Feedback/Source/`, **CU** = `Playtests/T10-Feedback/Checkpoint-Update/`, **L1** = `HavenlineLevel1/`.

| File (effective copy) | Blob @7b6d3c82 |
|---|---|
| CO/field_snow_truck.gd | b07589596b |
| CO/field_opening.gd | ba18c66559 |
| CO/field_inventory.gd | d4c82784c5 |
| CO/field_lifecycle.gd | 71cefd512c |
| CO/resource_rock.gd | bae874ec93 |
| CO/resource_tree.gd | 536c014dbc |
| CO/field_context.gd | c0b9940174 |
| CO/field_depot.gd | 2864b0641a |
| CO/field_carry.gd | 3338f7b43f |
| FB/field_progression.gd | 140ba32340 |
| FB/weapon_orbit.gd | 4df9c33913 |
| FB/field_survivor.gd | 3a85e9fee0 |
| FB/field_reach.gd | 9bb26372f1 |
| FB/field_camp_layout.gd | d5c3a10fcd |
| FB/field_worksites.gd | c850603409 |
| FB/field_settlement_loop.gd | 9b72a9ec6d |
| CU/field_defense_tower.gd | 44caf4c0e8 |
| L1/field_enemy.gd | 99990bbb7d |
| L1/field_encounters.gd | c27f399192 |
| L1/field_harvest_yields.gd | 2bf5b14fe6 |
| L1/field_context_director.gd | 5e7395adf1 |
| L1/orbit_opening.gd | c480011ff6 |
| L1/mining_resources.gd | 4fdb2db0c1 |
| L1/field_wildlife.gd | ca3dc1c2e0 |
| L1/layout.json | 3d3b6778b7 |

Caveat, carried over from the audit: files never patched (the L1 ones) are the closest available source to the 0.10.1 compiled base. They are not decompiled from the APK.

---

## URGENT ANSWERS FOR FORGE (replace the TODO(Compass) constants)

### U1. Truck blade against trees and rocks: one hit fells or breaks, and the truck drives through
- **Rule:** one blade contact fully fells a rooted tree or breaks a seated rock. The truck **does not stop**. It keeps its speed and passes through the spot.
- **Damage per hit:** `TRUCK_RESOURCE_STRENGTH := 3`. This is a new named constant that replaces the literal `3` at CO/field_opening.gd:570. Trees and rocks both need 3 strikes (CO/resource_tree.gd:102,110; CO/resource_rock.gd:87,90), so 3 is already "one hit". The value stays the same; it just gets a name.
- **Pass-through (behaviour change):**
  1. While `mounted` and outside camp, every **seated** rock's `bank_body` is a collision exception for the truck body (`body.add_collision_exception_with(rock.bank_body)`), so `move_and_slide` (CO/field_snow_truck.gd:550) never stops on a rock. Remove the exception on dismount. Rock bank bodies are on layer 1 (CO/resource_rock.gd:30) and the truck mask is `1 | VEHICLE_STOP_LAYER` (CO/field_snow_truck.gd:83).
  2. Trees have **no physics collider** in any source file. Only rocks get `attach_bank_body()` (CO/field_opening.gd:422). Trees are therefore not what stops the truck. If something tree-shaped still stops it on device, that is a base-APK difference for Forge to confirm.
  3. Run `_sweep_blades()` **before** `body.move_and_slide()` in the same physics tick (today it runs after, at :567-569 versus :550). A target is then felled before the chassis can touch it.
  4. Widen the cutting line to the full chassis: `BLADE_HALF_SPAN := 1.18` (= `HALF_WIDTH`; currently `.55`, CO/field_snow_truck.gd:21). Keep `BLADE_RADIUS .59` (:24) and `BLADE_HIT_INTERVAL .28` (:7).
  5. Blades stay **off inside camp**, as today (`_touches_camp`, :567, :572-577). Camp has no harvestables, and this protects the player's buildings.
- **Yield and pickup:**
  - **Rock:** unchanged. 6 stone bundles (L1/field_harvest_yields.gd:4) go straight into the truck cargo in the same tick (CO/field_lifecycle.gd:68-72). Keep the 5 s regrow (L1/mining_resources.gd:4).
  - **Tree (FINAL, decided 2026-11-30):** today a tree the truck fells drops its 3 wood bundles **on the ground** about 0.84 s later (`FALL_SECONDS .72` + `SETTLE_SECONDS .12`, CO/resource_tree.gd:12-13). The credit path is `step_tree` → `_credit_tree` → `finish_harvest(tree)` without `into_truck` (CO/field_opening.gd:576-589). At 8.2 m/s (`MAX_SPEED`, :26) the truck is about 7 m away by then, so the wood is left behind. Spec: tag a truck-felled tree (`set_meta("truck_felled", true)` at contact) and credit it with `finish_harvest(tree, Vector3.INF, true)` the moment it reaches `ready_to_credit`. The wood then goes into the truck, the same as rocks. The fall animation plays unchanged.
  - If the truck is wrecked (`hp<=0`, CO/field_inventory.gd:98), `vehicle_collect` fails and the drops stay on the ground as normal. That is the existing behaviour, and nothing is lost. The same fallback applies if the player dismounts before the tree reaches `ready_to_credit`.
  - Keep the 5 s tree regrow (CO/resource_tree.gd:14).
- **Visuals:** never delete drops for being over the visual cap. Batch them instead. `MAX_BLADE_LOAD_VISUALS 9` currently deletes (:663-665); Forge and Loom own this, as in the audit.

### U2. Survivor first job: starts on the same frame as recruitment, picks the nearest camp task, never waits
Hook point: FB/field_survivor.gd:852-862 (`"waiting_rescue"`). In the frame where `recruit_paid_survivor()` returns true (FB/field_settlement_loop.gd:135-138), call `_begin_first_job()` (**PROPOSED** new function) **instead of** `if not _begin_outbound(): _start_field_job()` (:862). On that same frame the survivor must end in a moving phase with a non-empty `route`, and the "Got it!" bark plays.

`_begin_first_job()` works like this:
1. **Safety override (existing):** if `_defend()` engages (FB/field_survivor.gd:709, called from `advance` at :629), defending wins. The first job starts on the first frame defending ends.
2. **Build the candidate list without side effects.** Each candidate is `{duty, target: Vector3}`, where `target` is the first point the survivor would walk to. Use read-only probe versions of the existing duty checks (factor out the parts of each function that check availability; do not call the mutating versions yet).

| Order | Duty (name) | Available when (existing check) | `target` point |
|---|---|---|---|
| 1 | `repair` | `_prepare_repair()` conditions (:374) | repair position |
| 2 | `assist` (fund a plot from the shelf) | `_prepare_assistance()` conditions (:1610-1646). Excludes `snow_garage` and `snow_truck` (:1621). | `_shelf_apron()` |
| 3 | `feed` (machine hopper) | `_next_supply()` non-empty (:284-289) | `_supply_apron(kind)` |
| 4 | `collect` (machine output) | `_begin_output_pickup()` conditions (:359-372) | `_supply_apron(raw)` |
| 5 | `serve` | `_can_deliver_counter()` (:523) or `_can_fetch_meal()` (:1081) | counter or meal apron |
| 6 | `wood` (nearest tree) | a rooted tree within `SURVIVOR_FIRST_JOB_TREE_RADIUS` of the survivor's feet. Selection reuses `_choose_tree(actor.global_position)` (:1293), including the existing `survivor-work-pine` bias (:1301). | the tree stance |

3. **Selection:** pick the candidate with the smallest **planar distance** from the survivor's feet to `target`.
   - **Tie-break:** when two candidates are within `SURVIVOR_FIRST_JOB_TIE_METRES` of each other, the lower Order number wins.
   - Then commit by calling the real (mutating) function for that duty.
   - If the commit fails (stock changed this frame), drop that candidate and pick again **in the same frame**.
4. **No camp task:** if the candidate list is empty, call `_start_field_job()` (:1107). That is wood, mining, forage or hunt by field cursor, all productive.
5. **Nothing at all:** if `_start_field_job()` would fall through to `waiting=.65; phase="waiting_storage"` (:1136-1137), enter **PROPOSED** phase `assist_follow` instead.
   - Walk to `SURVIVOR_ASSIST_FOLLOW_DISTANCE` behind the player.
   - Re-run `_begin_first_job()` every `SURVIVOR_RETARGET_SECONDS`.
   - The survivor is never idle in place.
6. **Retarget rules (first job only):**
   - Once committed, the survivor keeps its target. A nearer task appearing does not cause a switch (no dithering).
   - It re-selects **in the same frame** when the target becomes invalid: the plot completes or closes, the shelf runs empty, the hopper is full or the line goes live, the tree is no longer `rooted`, or the route is empty.
   - When the first job completes, hand over to the existing rotation (`_leave_shelf` / `CAMP_DUTIES`, :49, :313-357). `FIELD_SHIFT_SECONDS 38` and `WORK_WAIT_BUNDLES 12` (:71-72) stay unchanged for later shifts.
7. **Replacement survivor (PROPOSED):** when a fallen survivor is re-bought and returns at `READY` (FB/field_survivor.gd:12, :621-622, :689-707), run `_begin_first_job()` instead of the fixed hand-off chain in `_return_replacement()`. A re-bought survivor is "bought" too.
8. **Persistence:** `rescued` is already saved. On load, a survivor whose `rescued` is true and whose phase is `waiting_rescue` runs `_begin_first_job()` on its first advance.

Constants (all **PROPOSED**, place them in FB/field_survivor.gd next to `CAMP_DUTIES`):
```gdscript
const SURVIVOR_FIRST_JOB_ORDER := ["repair","assist","feed","collect","serve","wood"]
const SURVIVOR_FIRST_JOB_TREE_RADIUS := 6.0   # m, planar, from survivor feet
const SURVIVOR_FIRST_JOB_TIE_METRES := 0.5    # m
const SURVIVOR_ASSIST_FOLLOW_DISTANCE := 2.0  # m behind the player
const SURVIVOR_RETARGET_SECONDS := 0.5
```
Existing names to reuse: `CAMP_DUTIES` (:49), `FIELD_DUTIES` (:50), `EMPTY_SPEED 3.6` (:13), `PICKUP_REACH 1.22` (:69), `FIELD_SHIFT_SECONDS` (:71), `WORK_WAIT_BUNDLES` (:72).

Expected first job in practice: the rescue point `RESCUE (-5.10, 0, 9.90)` (:6) is outside the starter camp (`camp_rect_xz [-5,-4,5,4]`, L1/layout.json:2). Before a storehouse exists, no camp task can qualify, so the first job is the `survivor-work-pine` at `PINE (-3.60, 9.10)` (:7), **1.70 m** away. That takes about 0.5 s of walking at 3.6 m/s. Once the camp has a storehouse with stock and an open plot, `assist` or `feed` usually wins.

**Acceptance test (Warden):**
- (a) Fresh save: fund `survivor_plot`. On the recruit frame, the survivor phase is not in `waiting_rescue`, `waiting_storage` or `idle`. `route` is non-empty, or the phase is a work phase. The survivor's position changes by >0.05 m within 0.25 s.
- (b) Full camp with stocked shelf plus an open plot: the chosen duty equals the minimum-distance candidate (log candidates and distances).
- (c) Empty world (all trees cooling, no stock): phase = `assist_follow` within 1 frame. The survivor is never stationary for >0.5 s.
- (d) Over 120 s after recruit, the summed time in `waiting_*` phases is 0.

---

## Summary: current versus proposed

| # | Item | Current (citation) | Proposed |
|---|---|---|---|
| a | Axe ladder | 1 → 3 → 5 → 7 → 9 → **10** (`equipped_axes`, CO/field_inventory.gd:254-261). A legacy save gives **10** at once (:256, :581). Each step costs 6 stone + 4 meat bundles (FB/field_progression.gd:52-53, :58). | **FINAL: 1 → 3 → 5 → 7 → 9**, every step +2. `orbit_upgrade_10` and the `KEY_U` 1↔10 toggle are removed. Costs 6s+4m, 12s+4m, 12s+6m, 18s+8m bundles (prices **PROPOSED**) |
| a2 | Old playground saves | v<15 saves migrate as `legacy_full_orbit` = 10 axes (CO/field_inventory.gd:581) | **Reset (decided):** `SAVE_VERSION` 16 → 17. Any save below 17 is backed up and the game starts fresh |
| b1 | Truck vs tree or rock | strength 3 = one-hit (CO/field_opening.gd:570), but the truck stops on rock banks and the tree's wood is left on the ground | Same strength, now `TRUCK_RESOURCE_STRENGTH := 3`. Drive-through, `BLADE_HALF_SPAN 1.18`, tree wood goes into the truck |
| b2 | Blade vs enemies | `BLADE_DAMAGE 5` (CO/field_snow_truck.gd:25): wolf 1 hit, boss 2 hits, boss re-hit after 0.28 s | **`BLADE_DAMAGE 6` (approved)**: wolf 1 hit, boss 2 hits, 6× the best character hit. **PROPOSED** `BLADE_BOSS_HIT_INTERVAL 0.90` s |
| c | Guard tower | `BOLT_DAMAGE 2`, `RELOAD 1.65` s, 1.21 DPS (CU/field_defense_tower.gd:6,8) | **FINAL: `BOLT_DAMAGE 3`, `RELOAD 1.65` s, 1.82 DPS.** Wolf 1 bolt, boss 3 bolts |
| d | Survivor first job | `_begin_outbound()` / `_start_field_job()`, can fall back to `waiting_storage` (FB/field_survivor.gd:862, :1136-1137) | Nearest camp task on the same frame. Fallback is a field job, then `assist_follow`. Never waits |
| e | Plot payment reach | capsule edge ≤ `NEAR 0.72` m from the **Brackets** rect (FB/field_reach.gd:4,9-26), with any stick input cancelling (`MOVEMENT_CANCEL_THRESHOLD 0.0`, L1/field_context_director.gd:11) | capsule edge ≤ 0.72 m from the **union of the painted floor and Brackets** rects. Stick dead-zone **0.15**. Carried-kind-first sink priority. Shelf withdrawal stays instant. Fallback slot for the vehicle plot |

---

## (a) Axe upgrade ladder, in steps of 2

### Current
- Offers: `AXES="orbit_upgrade"` and `ADDITIONAL_AXES=["orbit_upgrade_5","_7","_9","_10"]` (FB/field_progression.gd:7-8).
  - Prerequisites form a chain (:17-18, :21). `orbit_upgrade` needs `expansion_2`.
  - Every offer costs `{"stone":6,"meat":4}` bundles, which is 60 stone and 40 meat units (`UNITS_PER_BUNDLE 10`, :47, :52-53, :58).
- Count: `equipped_axes()` (CO/field_inventory.gd:254-261) gives 1, 3, 5, 7, 9, then `mini(+2,10)` = 10.
  - It returns **10** whenever `legacy_full_orbit` is true (:256).
  - That flag is set for any save older than v15 that had `orbit_upgrade` paid (:581, :587).
- Debug path: `KEY_U` toggles 1↔10 (L1/orbit_opening.gd:125-126, `set_upgraded` → `MAX_TOOLS`, FB/weapon_orbit.gd:110-111).
- Each tool is a spoke on the orbit. A target takes **at most 1 hit per lap** (`hit_this_turn`, L1/orbit_opening.gd:234-241; FB/weapon_orbit.gd:305-309). Kaleb's 2026-12-09 phone playtest changed the original one-damage rule. The player now deals the damage and strike strength below on each contact. The original lap timings and price history remain in the ladder below.
  - More axes speed up the lap: `PERIOD .89` s at 1 tool, down to `MAX_TOOLS_PERIOD .60` s at `MAX_TOOLS 10` (FB/weapon_orbit.gd:10-12, :113-122).
  - More axes also cover more of the circle, so the first hit lands sooner and several targets get hit per lap.

| Equipped axes | Enemy damage per hit | Tree or rock strikes per contact |
|---:|---:|---:|
| 1 | 1 | 1 |
| 3 | 2 | 1 |
| 5 | 3 | 2 |
| 7 | 4 | 2 |
| 9 | 5 | 3 |

### FINAL ladder (decided 2026-11-30 08:50 ET; prices are **PROPOSED**)

| Offer id | Count after | Lap (s) | Tree, rock or wolf (3 hits) ≤ s | Alpha (8 hits) ≤ s | Cost (bundles) | Roughly equals | Estimated time from zero stock* |
|---|---|---|---|---|---|---|---|
| (start) | 1 | 0.890 | 2.67 | 7.12 | — | — | — |
| `orbit_upgrade` | 3 | 0.804 | 2.41 | 6.43 | stone 6, meat 4 | 1 rock, 2 wolves | ≈ 1 wolf wave, about 25-30 s |
| `orbit_upgrade_5` | 5 | 0.733 | 2.20 | 5.86 | stone 12, meat 4 | 2 rocks, 2 wolves | ≈ 30 s (rock regrow 5 s runs alongside the wave) |
| `orbit_upgrade_7` | 7 | 0.673 | 2.02 | 5.38 | stone 12, meat 6 | 2 rocks, 3 wolves | ≈ 1 full wave, about 30 s |
| `orbit_upgrade_9` | 9 | 0.623 | 1.87 | 4.98 | stone 18, meat 8 | 3 rocks, 4 wolves (or 1 alpha + 2 wolves) | ≈ 2 waves, about 50 s |
| **Total** | | | | | stone 48, meat 22 | 8 rocks, 11 wolves | ≈ 2.5 min focused play |

\*How the time estimate was built:
- Rock: 6 stone per rock (L1/field_harvest_yields.gd:4), regrows in 5 s (L1/mining_resources.gd:4), takes ≤3 laps.
- Meat: a wolf gives 2, an alpha 5 and a stag 4 (L1/field_harvest_yields.gd:5-7).
- Waves bring 2-4 wolves (mean 3) every `WAVE_SECONDS 24` with an 18 % boss chance (L1/field_encounters.gd:8-10, :106). That is about 6.5 meat bundles per wave cleared.
- The survivor also hunts stags (`FIELD_DUTIES`, FB/field_survivor.gd:50).
- Walking time is excluded, and shelf stock reduces the time.
- Both kinds are produced by the time `expansion_2` unlocks the ladder.
- No energy, timers or paid shortcut are involved. All of it is earnable at $0.

### Implementation
- `ADDITIONAL_AXES := ["orbit_upgrade_5","orbit_upgrade_7","orbit_upgrade_9"]`.
  - Remove `orbit_upgrade_10` from `PREREQUISITES`, `TITLES`, `POSITIONS` and `OFFERS` (FB/field_progression.gd:8, :18, :28, :38, :52-53).
  - `TITLES["orbit_upgrade_9"] = "Equip 2 axes (9 total)"`.
- `equipped_axes()`: start at 3, add +2 per completed id, `mini(…, AXE_LADDER_MAX)`, with **PROPOSED** `AXE_LADDER_MAX := 9`.
  - Delete the `legacy_full_orbit` shortcut (CO/field_inventory.gd:256, :264). With the save reset below, no save can carry it.
  - Keep `MAX_TOOLS 10` and the lerp in `set_count` unchanged, so T02 orbit calibration is not touched. A count of 9 gives a 0.623 s lap.
- **Remove the `KEY_U` handler** (L1/orbit_opening.gd:125-127). It calls `set_upgraded()`, which jumps 1↔10 (FB/weapon_orbit.gd:110-111). No playground path may call `set_upgraded(true)`.
- Orbit speed keeps scaling with count, as today. Kaleb has not asked to change it.

### Playground save reset (FINAL, decided 2026-11-30; replaces any migration)
- **Trigger:** bump `SAVE_VERSION` 16 → **17** (CO/field_inventory.gd:17). The 0.10.8 playground accepts **only** version 17 in `restore()` (the version list is at CO/field_inventory.gd:377).
- **On load:** `load_into()` reads `field-inventory-v1.json` (L1/field_save.gd:6, :85-98).
  - If the stored `state.version` is below 17, or the file is from any older playground build, do **not** return `ERR_FILE_CORRUPT` (:95), because that blocks persistence.
  - Instead, rename the file to `field-inventory-v1.pre-v17.json` in the same directory. This is a backup, not a deletion, and it overwrites any earlier backup.
  - Then start a fresh game as if no file existed (the `ERR_FILE_NOT_FOUND` path, :91-93) and write a v17 save on the first commit.
  - Show a one-time HUD line: "Playground reset for this test build."
- **Scope:** only the playground package (`playground10`). The checkpoint package and any non-playground profile are untouched. Nothing is migrated, and no `legacy_*` flag survives.
- A version **above** 17 keeps the existing reject behaviour.

### Acceptance test (Warden)
- **Ladder, fresh install:** each purchase in order gives counts 3, 5, 7, 9. No offer gives +1, and none reaches 10. After `_9`, no axe offer remains.
- **No path reaches 10:** pressing `U` on a hardware keyboard changes nothing. Searching the shipped scripts finds no `set_upgraded(true)` call and no `orbit_upgrade_10`.
- **Prices:** each is shown as 60s/40m, 120s/40m, 120s/60m, 180s/80m units. Each can be paid from resources gathered in the playground within 3 minutes from zero stock, timed on the Fold7.
- **Save reset:** over-install 0.10.8 on a device holding a 0.10.7 (v16) save, ideally one with `legacy_full_orbit: true`.
  - First launch shows a fresh camp with 1 axe, all offers unpaid and the reset line once.
  - `field-inventory-v1.pre-v17.json` exists and is byte-identical to the old file. The new `field-inventory-v1.json` has `version: 17`.
  - Second launch keeps the new progress, with no second reset and no reset line.
  - A v18 test file is rejected, as today.

### Official qa_ground_sweep fixture (decided 2026-11-30)

Kaleb's fixed axe ladder is 1-3-5-7-9 (`AXE_LADDER_MAX` 9). The official `tests/fixtures/camp_hud_paid.json` used by `qa_ground_sweep` previously described a staged version-8 camp that resumed on 0.10.7 as a 10-axe `legacy_full_orbit` profile. That shortcut is gone in 0.10.8, and staged pre-v17 playground profiles are reset, so that fixture would start a fresh camp.

The fixture is now a current `SAVE_VERSION` 17 snapshot with `orbit_upgrade` and the additional 5/7/9 rungs fully paid, so `equipped_axes()` is 9. The resume check expects `AXE_LADDER_MAX` tools, not 10. No other official fixture is changed.

---

## (b) Truck damage

### Trees and rocks: see U1
- Tree HP: 3 strikes (CO/resource_tree.gd:102,110). Rock HP: 3 strikes (CO/resource_rock.gd:87,90).
- The truck does 3, so it fells or breaks in one contact. The player reaches that strike strength with nine axes.
- **Acceptance test:**
  - Drive at ≥6 m/s across 5 trees and 3 rocks, outside camp, hitting them dead-centre and at the ±1.0 m chassis corners. Every target is felled or broken on its first contact.
  - The truck's speed never drops below 80 % of its entry speed in the 0.5 s after contact.
  - Truck cargo gains +3 wood per tree and +6 stone per rock within 1.0 s.
  - Inside camp the blades never cut.

### Truck versus every character (the truck must be clearly stronger)
The truck **can** hit enemies: wolves and bosses through `truck_contact` → `receive_hit(BLADE_DAMAGE)` (CO/field_opening.gd:571), and the stag through `receive_hunting_contact(…, BLADE_DAMAGE)` (CO/field_snow_truck.gd:596). Its value has to beat every character's, and it does.

| Damage source | Tree (3 strikes) | Rock (3 strikes) | Wolf (3 HP) | Boss (8 HP) | Repeat rate on one target | Citation |
|---|---|---|---|---|---|---|
| Player axe or pickaxe (1–9 axes) | 1–3 strikes | 1–3 strikes | 1–5 damage, capped by remaining HP | 1–5 damage | Orbit contacts stay at most once per lap per target (0.89 s to 0.623 s). Handheld tools still require a valid contact. | `field_progression.gd`, `field_opening.gd` |
| Roster lead (character 5) resource action | 1 strike | 1 strike | not found in source* | not found in source* | — | CO/field_opening.gd:564-565 |
| Survivor (swing, mine, defend) | 1 strike | 1 strike | 1 | 1 | per swing | FB/field_survivor.gd:1045, :1552, :732 |
| Owl | — | — | 1 | 1 | per contact | CO/field_opening.gd:1349 |
| *Guard tower (a structure, not a character)* | — | — | 3, so 1 bolt | 3, so 3 bolts | 1.65 s | CU/field_defense_tower.gd:6-8, :104 (FINAL values) |
| **Truck blades** | **3, felled in 1 contact** | **3, broken in 1 contact** | **6, so 1 hit** | **6, so 2 hits** | 0.28 s; bosses 0.90 s (**PROPOSED**) | CO/field_opening.gd:570-571; CO/field_snow_truck.gd:7, :25 |

- The blade still deals 6 damage per enemy hit, above the maximum character hit of 5. Its boss cooldown is still 0.90 s.
- \*`field_roster_action.gd` is preloaded (CO/field_opening.gd:73) but not present on 7b6d3c82. If its enemy damage exceeds 1, Forge must keep `BLADE_DAMAGE` above it. **Rule: `BLADE_DAMAGE` > the maximum character hit damage, always.**

### Wolves, bosses and stags

Current values:
- `BLADE_DAMAGE 5` (CO/field_snow_truck.gd:25), applied via `truck_contact` → `receive_hit(BLADE_DAMAGE)` (CO/field_opening.gd:571), with a re-hit every `BLADE_HIT_INTERVAL .28` s (:7, :623).
- Wolf `MAX_HEALTH 3`, boss `BOSS_HEALTH 8` (L1/field_enemy.gd:8-9). Stag `MAX_HP 3` (L1/field_wildlife.gd:9).
- Character hits do 1: player via `take_swirl_hit` → `receive_hit()` default 1 (L1/orbit_opening.gd:189, L1/field_enemy.gd:252-257); survivor `receive_hit(1…)` (FB/field_survivor.gd:732); owl 1 (CO/field_opening.gd:1349).

Only the thresholds matter, because HP is a small integer:
- Any damage of 3 or more one-shots a wolf or stag.
- 4–7 kills a boss in 2 hits.
- 8 or more one-shots a boss.

So the audit's 12–20 would **one-shot the boss**, which trivialises it.

| BLADE_DAMAGE | Wolf (3) | Stag (3) | Boss (8) | Boss HP left after hit 1 |
|---|---|---|---|---|
| 5 (current) | 1 | 1 | 2 | 3 (37 %) |
| **6 (approved)** | **1** | **1** | **2** | **2 (25 %)** |
| 12–20 (audit) | 1 | 1 | **1**, trivialised | 0 |

- **FINAL (approved 2026-11-30):** `BLADE_DAMAGE := 6`, which is 6× a character hit.
- **PROPOSED** `BLADE_BOSS_HIT_INTERVAL := 0.90`: re-hit interval for `is_boss` targets in `_sweep_blades` (:621-623). Ordinary wolves keep 0.28 s.
  - Without it, a boss dies 0.28 s after first contact.
  - With it, a boss survives ≥0.9 s of contact. That covers one alpha bite window (`ALPHA_BITE_DURATION .32`, L1/field_enemy.gd:38) for `BOSS_BITE_DAMAGE 4` (:11) against truck `MAX_HP 80` (CO/field_snow_truck.gd:10). The boss reads as a fight, and the truck is not at risk.
- **Acceptance test:**
  - Wolf and stag die on the first blade contact.
  - A boss survives the first contact with 2/8 HP, and dies on a contact ≥0.90 s later, not earlier.
  - Logged: hit timestamps and the HP sequence 8→2→0.

---

## (c) Guard tower

- Current values: `RELOAD 1.65`, `BOLT_DAMAGE 2`, `REACH 13.0`, `BOLT_SPEED 13.0`, first shot after `reload .45` (CU/field_defense_tower.gd:5-8, :15). The damage is applied at :104.
- **FINAL (Kaleb, 2026-11-30 08:50 ET):** `BOLT_DAMAGE := 3`, `RELOAD := 1.65` (unchanged).

| | Damage | Interval | DPS | Wolf (3 HP) | Boss (8 HP) | 4-wolf wave |
|---|---|---|---|---|---|---|
| Current | 2 | 1.65 s | 1.21 | 2 bolts, 1.65 s after the first | 4 bolts, 4.95 s | 8 bolts, about 11.6 s |
| **Final** | **3** | **1.65 s** | **1.82** (+50 %) | **1 bolt**, 0 s after the first | **3 bolts, 3.30 s** | 4 bolts, about 5.0 s |

- Times run from the first bolt and exclude bolt flight of ≤1.0 s at 13 m.
- Rationale: Kaleb asked for higher *damage*, and 3 is the smallest integer increase.
- Effect to flag: wolf clearing more than doubles, because one bolt now kills. The boss still takes 3 bolts.
- The rejected alternatives are in Appendix A.
- **Acceptance test:** with the tower paid, a lone wolf at 10 m dies to one bolt. A boss at 10 m takes exactly 3 bolts, and dies 3.30 s ± 0.05 s after the first bolt hits. Reach is unchanged at 13 m.

---

## (d) Survivor first job: see U2
Definitions:
- **Camp task** = any of `repair`, `assist`, `feed`, `collect` or `serve` whose target point is reachable on the camp walkways.
- `wood` within 6 m counts as the nearest-task fallback. That matches the audit's suggestion.

### Survivor count in 0.10.7 (Q6, checked in code)
**Answer: exactly one survivor.** There is one actor, one paid recruit and one replacement path, and the replacement reuses the same actor.

**Spawn and the single instance:**
- `field_settlement_loop.gd` creates one `world.survivor = Survivor.new()` in setup (FB/field_settlement_loop.gd:39-41). No other `Survivor.new()` exists in the effective sources.
- That one actor is placed at `RESCUE (-5.10, 0, 9.90)` (FB/field_survivor.gd:6, :99-106).

**Purchase:** the `survivor_plot` at `PLOT_AT (-5.5, 0, 10.9)` (FB/field_worksites.gd:6, :24) costs `SURVIVOR_BUNDLES 8` wood (FB/field_progression.gd:49).
- Older contracts cost `OLD_SURVIVOR_BUNDLES 2` instead (:50; CO/field_inventory.gd:35).
- `fund_survivor()` sets `survivor_paid` once the full price is paid (L1/field_crew.gd:45-48).

**Recruit paths.** Both end in the same `recruit_paid_survivor()`, which flips the single `rescued` flag and is a no-op if it is already true (FB/field_settlement_loop.gd:135-138):
1. **Automatic:** in `waiting_rescue`, once paid (FB/field_survivor.gd:852-857).
2. **Player contact:** the `rescue` context row (CO/field_context.gd:158-159) → `rescue()` (FB/field_settlement_loop.gd:131-133), gated by `at_rescue()` within 1.46 m (FB/field_survivor.gd:157-158).

**Replacement (same actor, not a second survivor):**
- At 0 HP (`SURVIVOR_HP 18`, L1/field_crew.gd:7, `survivor_alive` :22-23), the actor falls and hides (FB/field_survivor.gd:616-620, :681-687).
- Re-funding the same plot with `SURVIVOR_REPLACEMENT_WOOD 8` (L1/field_crew.gd:9, :49-53) restores HP.
- `_return_replacement()` then re-shows the **same** actor at `READY (-2.7, 0, 1.72)`, inside camp (FB/field_survivor.gd:12, :621-622, :689-707).

**Not survivors:**
- counter customers (`make_customer`, FB/field_survivor.gd:93-97)
- the owl (L1/field_crew.gd:4-6)
- ballista crew and counter attendant (L1/field_ballista_crew.gd, L1/field_counter_attendant.gd)

U2 therefore applies to that one actor on its first recruit and, per U2 step 7, on each replacement return.

---

## (e) Deposit and plot rules

### Current
- **Reach:** `payment_distance = max(0, plot_distance − sole_radius)` from the plot's **Brackets** mesh rect (FB/field_reach.gd:9-26). The rect is cached on first use (:11-17).
  - The limit is `NEAR 0.72` (FB/field_reach.gd:4; CO/field_context.gd:6, :190-198), with `actor_radius 0.31` (L1/layout.json:18). That puts the player's centre within **1.03 m** of the bracket edge.
  - There is a release hysteresis of +0.55 (`RELEASE_MARGIN`, L1/field_context_director.gd:13).
  - The camp gate rule is `world.camp_active and not inside` → no build (CO/field_context.gd:195).
- **Activation:** dwell `ACQUIRE_DWELL_SECONDS 0.12`, `MOVEMENT_CANCEL_THRESHOLD 0.0` (any stick input cancels), `STOP_SPEED 0.20` (L1/field_context_director.gd:9-12).
- **Priority:** by kind, `build 560 > deposit 500 > customer_service 440 > gather 300` (:37-47).
- **Storehouse:** `target_at()` returns nothing on any shelf bay (CO/field_depot.gd:93-94). The upgrade pad wins while the player is resting closer to it (:84-87, :97-99). Deposit needs `loading_distance ≤ 0.72` (:100).
- **Payment flow:**
  - A visit pays from **hand first, then shelf**, capped at the remaining cost per kind (CO/field_carry.gd:796-818, :764).
  - Departures are spaced `PAYMENT_INTERVAL 4/60` s and `PLOT_RELEASE 0.36` s (:32, :71). Hoppers use `HOPPER_SPACING 2/60` s (:73).
  - `storage_protected` amounts are never deposited (:558, :760).
  - Leaving stops unlaunched pieces (`stop_visit`, :720-724).
- **Vehicle plot:** `place_vehicle_offers()` (FB/field_camp_layout.gd:202-238). The garage footprint is added only to `solids` (walkability), never to `occupied`, so the truck plot can overlap the garage. If no cell qualifies, the plot silently keeps its old position (:238).

### Proposed rules
1. **Payment range:** valid when the capsule edge is ≤ `NEAR 0.72` m from the **union** of the painted floor rect and the Brackets rect, which is player centre ≤ 1.03 m. Standing on the plot is always valid.
   - Keep `RELEASE_MARGIN 0.55`.
   - Invalidate the `approach_rect` cache whenever the plot is moved (vehicle placement).
   - The distance itself stays the same. The audit's "≈1.2 m" is close to the current 1.03 m centre distance; the bug is the cancel rule and the exclusions.
2. **Movement:** `MOVEMENT_CANCEL_THRESHOLD := 0.15` (stick magnitude, **PROPOSED**; was 0.0). Keep `STOP_SPEED 0.20` and dwell 0.12 s.
3. **Sink priority** when several sinks are in range. Safety kinds (`enemy`, `rescue`, `npc_rescue`, repairs) keep their existing priority. Below those:
   - **P1** an open plot that needs ≥1 unit of a kind the player is **carrying**.
   - **P2** a machine hopper (`work:<kind>`) that accepts a carried kind.
   - **P3** a storehouse deposit for carried kinds the storehouse accepts (`storage_open`).
   - **P4** an open plot payable only from the shelf.
   - Within a tier: smaller `payment_distance`, then higher funded fraction (`_progress`), then offer id A→Z.
   - This replaces "build always beats deposit". A plot that needs nothing you carry no longer steals the deposit.
4. **Storehouse from any side, with instant withdrawal (FINAL, decided 2026-11-30):**
   - **Withdrawing stays instant, exactly as today.** Standing on a shelf bay withdraws at once (`bay_at`, CO/field_context.gd:173-177). There is no stand timer.
   - Deposit is valid within `NEAR` of the house `FOOTPRINT` from **every other side**: the doorway, the centre aisle, the back and the flanks (`loading_distance`, CO/field_depot.gd:75-79).
   - On a bay, withdraw wins. Step off the bay face to deposit.
   - The upgrade pad wins only when the player is on its painted print.
5. **Partial payments:** every landed unit is credited permanently to `paid[id]`. Partial progress persists across visits, saves and relaunch, with no decay and no refund on leaving. Excess carried units stay in hand. Several kinds pay in parallel in one visit.
6. **Carry behaviour:**
   - Pay from hand first, then from the shelf (only if that storage is open).
   - Never pay `storage_protected` units.
   - Leaving range mid-visit lands the in-flight pieces and keeps the rest in hand.
   - A plot that completes mid-visit cancels the remaining pieces back to hand or shelf.
7. **Edge cases:**
   - A corner approach uses the same capsule-edge rule.
   - Two plots overlapping in reach resolve by the tier order in rule 3.
   - During a wave a plot is still payable unless a hostile is targeted (safety priority).
   - In the truck: unloading goes to the storehouse only (`vehicle_bank`, needs `storage_meat`, CO/field_inventory.gd:111-113). The truck never pays plots directly.
8. **Vehicle plot:**
   - Add `garage_footprint` grown by 0.9 m to `occupied` before the search.
   - If no cell qualifies, place the plot at **PROPOSED** `VEHICLE_PLOT_FALLBACK_LOCAL := GARAGE_ALIGNMENT_POINT (0,0,-3.68)` in the garage frame (CO/field_snow_truck.gd:30), which is the court in front of the door. Log `push_warning`.
   - Never keep a position that overlaps a footprint.

### Acceptance test (Warden)
- In a **fully built camp**, for every open plot, including `snow_truck`, approach and stop from N, S, E, W and all 4 corners with the stick resting at magnitude ≤0.15. Payment starts within 0.3 s in all 8 cases.
- With wood in hand standing between the storehouse bay and a stone-only plot, the wood goes to the storehouse.
- Leave mid-payment: progress shown equals units landed, and it survives relaunch.
- The truck plot never intersects the garage footprint, verified over 3 build orders.

---

## Audit findings I disagree with
1. **Blade 12–20** one-shots the 8 HP boss. Use 6, which keeps 1 hit for wolves and 2 for the boss, plus a 0.9 s boss re-hit.
2. **"Trees … are solid bodies"**: no tree collider exists in any effective source. Only rock banks have one (CO/field_opening.gd:422). Rock banks stop the truck. For trees, the real gap is the **yield**: wood is dropped behind the truck, not loaded.
3. **"Player hits do 1 (field_opening.gd:1349)"**: that line is the **owl** hit. The player hit is `take_swirl_hit` → `receive_hit()` (L1/orbit_opening.gd:189). The value of 1 is right.
4. **Survivor "long walk to a field pine"**: from the rescue spot (outside camp), `_begin_outbound` starts at the survivor's own position and is biased to the practice pine **1.70 m** away (FB/field_survivor.gd:237-239, :1301). The real stall is the `waiting_storage` fallback (:1136-1137) and the fact that the job is not in camp.
5. **Reach "≈1.2 m"**: the current centre distance is already 1.03 m. The fixes that matter are the stick dead-zone, the sink priority and the bay/upgrade exclusions, not more range.
6. Axe ladder "1→3→5→7→9→10 or 2→4→6→8→10": Kaleb chose **1→3→5→7→9**. The audit also missed a second jump-to-10 path, the `KEY_U` debug toggle, which is now removed.

## Open questions
None blocking. All six earlier questions were decided on 2026-11-30 (see the decisions log). One follow-up for Forge: confirm on device whether `field_roster_action.gd` deals enemy damage, and if so, how much (see the table in (b)).

## Appendix A: options not chosen (for the record only, do not implement)
- **Ladder 2 → 4 → 6 → 8 → 10:** start with 2 axes. Laps would be 0.845 / 0.767 / 0.702 / 0.647 / 0.600 s, with ≤3-hit times of 2.53 / 2.30 / 2.10 / 1.94 / 1.80 s and alpha times of 6.76 / 6.13 / 5.61 / 5.17 / 4.80 s. Rejected by Kaleb, 2026-11-30 08:50 ET.
- **Tower `BOLT_DAMAGE 2`, `RELOAD 1.30` s:** 1.54 DPS (+27 %). A wolf takes 2 bolts (1.30 s) and a boss 4 bolts (3.90 s). Rejected by Kaleb, 2026-11-30 08:50 ET.
- **Legacy save migration to 9 axes with a `_10` refund:** replaced by the save reset, 2026-11-30.
- **0.4 s stand before withdrawing from a shelf:** rejected, 2026-11-30.
