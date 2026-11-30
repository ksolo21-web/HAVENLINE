# T11 camp construction vs T10 0.10.7 playground: design-side reconcile list

Author: Compass (design). v1 written Mon 30 Nov 2026 about 13:50 ET; v2 about 14:20 ET with Kaleb's answers; v3 about 14:55 ET with his gates/fences and softener answers ; v4 about 15:00 ET with his repair and truck answers (decisions log below). Doc-only. No code was changed. Kaleb decides any merge to `main`.

## Refs compared

| Ref | SHA |
|---|---|
| T11 `alfred/t11-camp-construction-2026-11-29` | `e3184e5b3e5c8009bb826696e5e626d2a6a0df5b` |
| T10 0.10.7 `review/t10-playground-feedback-2026-11-30` | `7b6d3c82e341547224e135ea30f597dc1e9937bf` |
| Merge base | `dc44fa812697ed3dce3eb306e75b2f61e3b0fcc1` (T09 commit) |
| T10 decisions `alfred/t10-0107-fixes-2026-11-30` | `aac576ab20583c16106a55497b0b0cf39ce8d57a` (`Docs/Design/0107-playground-fix-spec.md`, the "fix spec") |
| Heights and doors `compass/carry-crate-spec-2026-11-30` | `41e3494896614c16a4a0a36cec6745c5ba5677aa` (`Docs/Design/carry-crate-spec.md`, the "crate spec") |

Citation prefixes:
- **L1** = `HavenlineLevel1/` on T11 e3184e5b. Files T11 did not touch are byte-identical to the merge base.
- **L1@T10** = `HavenlineLevel1/` on 7b6d3c82.
- **FB** = `Playtests/T10-Feedback/Source/`, **CU** = `Playtests/T10-Feedback/Checkpoint-Update/`, **CO** = `Playtests/T10-Feedback/Crude-Oil-and-Blades/Source/`, all on 7b6d3c82.
- **P8** = `Playtests/T10-Feedback/Playground-0.10.8/Source/` on aac576ab (Forge's 0.10.8 work in progress).
- **L1@0108** = `HavenlineLevel1/` on `alfred/t10-0108-save-regress-2026-11-30` @ `301f835a`. Forge has folded the 0.10.8 overlay into `HavenlineLevel1/` there, and the tuning constants now live in `HavenlineLevel1/field_progression.gd`. **Build-side items cite this tree.**

## What actually diverged

- **T11 since the merge base:** 368 files, almost all QA evidence and review assets. Only 7 runtime scripts changed: `field_camera.gd`, `field_camp_dock.gd`, `field_camp_layout.gd`, `field_conveyor_aisles.gd`, `field_hud.gd`, `field_layout_hud.gd`, `field_opening.gd`. They cover touch/keyboard input, the objective card and conveyor-grid painting. The shelter is review art and QA probes only; it has no runtime purchase, price or slot (`Docs/Design/CampShelter/2026-11-29/reinforced-review/README.md`; `Starter-game-candidate.md`).
- **T10 since the merge base:** 22 runtime scripts changed in `HavenlineLevel1/`. The live APK runs the overlay order `L1 → FB → CU → CO` (fix spec line 28): 39 overlay scripts, **every one of which differs from the T11 copy of the same file** (blob check, 7b6d3c82 vs e3184e5b).
- **Consequence:** T11 is built on the pre-0.10.7 project sources. Merging it as-is, or building from it, drops every 0.10.6/0.10.7 fix and every 0.10.8 decision. The 5 files edited on both sides (`field_camp_dock`, `field_camp_layout`, `field_conveyor_aisles`, `field_opening`, `field_hud`) are rewritten in the overlays with different formatting, so a text merge will conflict across the whole file.

## Decisions log (2026-11-30)

Kaleb's words, verbatim, verified by the parent agent in Kaleb's answered card in Alfred's chat.

| Date | Topic | Kaleb, verbatim | Effect here |
|---|---|---|---|
| 2026-11-30 | Shelter | "We dont need shelters for the survivors at all actually. they are healed by the camp fire like the user." | Rows 18–21 cut. New row 24: survivor campfire healing. |
| 2026-11-30 | Raid | "Raid-destroyed equipment must be rebought from level 1" | Row 22. |
| 2026-11-30 | Raid (clarified) | "Only if the equipment is completely destroyed, not just damaged. damaged can be repaired" | Row 22 is a two-state rule: damaged = repair, keep level; destroyed = Level 1, rebuy. |
| 2026-11-30 | Towers | "Add a guard tower upgrade ladder now" | Row 23, ladder below. |
| 2026-11-30 | Gates and fences | "Gates and fences just get repaired, never rebought" | Gates and fences are never reset or rebought, at any HP. See "Gates and fences". |
| 2026-11-30 | Raid softeners | He chose only "No World 1 raids before the watchtower exists" | Now a rule: "World 1 raid gate". The other two proposed softeners are removed. |
| 2026-11-30 | Repair cost | "Repairs cost wood and stone by damage, free for small damage" | The damage-scaled repair formula and its free threshold are **approved in principle**. The exact 35% and 10% numbers stay Compass tuning. |
| 2026-11-30 | Snow truck | "A destroyed snow truck is rebought from level 1" | The truck is equipment: repaired by the formula when damaged, rebought at its Level 1 price at 0 HP. |
| 2026-11-30 | Save version | Team's call (relayed by Alfred, no Kaleb quote needed) | Row 3: SAVE_VERSION 17, for Forge to confirm. |

**Superseded on `main`:** completeness decisions CD01 and CD02 (`Docs/Production/Completeness/2026-11-27/`, e.g. CD02 text in `Review/INDEPENDENT_PRELIMINARY_RETEST_R2.json:95`) are superseded wherever they conflict with the rulings in this log (repair cost, rebuy at Level 1, gates/fences, truck). A separate build-plan PR updates `main`; this doc does not touch it.

## Reconcile table

Rows 1–13 are conflicts where taking T11 would regress a 0.10.7 fix or a decided 0.10.8 value. They come first. Unknowns are marked **TBD**. Rows 18–21 (shelter) were cut on 2026-11-30 and moved to the Cut list; rows 22–24 carry Kaleb's new decisions.

| # | Area | T11 behavior (file:line) | T10 behavior (file:line) | Ruling | Rationale | Acceptance test (Warden) | Owner |
|---|---|---|---|---|---|---|---|
| 1 | Source baseline / build path | T11 edits 7 L1 scripts on the merge base. For 5 of them the APK overlay replaces the L1 file, so the T11 edits would be silently dropped from a playground build. | APK = `L1 → FB → CU → CO` (fix spec :28). 0.10.8 sources are seeded in P8 (d505411b). | **MERGE BOTH** | T10/P8 is the runtime of record; port only the T11 deltas (rows 14–18) on top of P8, never the other way. | Build the playground from the merged tree. For each of the 5 shared files, the packed script equals P8 + the listed T11 hunks (diff review), and every row 2–13 test below still passes. | Forge |
| 2 | Axe ladder | One `orbit_upgrade` offer (L1/field_progression.gd:7, :48 costs 6 stone + 4 meat) jumps straight to `MAX_TOOLS 10` (L1/weapon_orbit.gd:11, :111). `KEY_U` debug jump (L1/orbit_opening.gd:125). | 0.10.7: 3→5→7→9→10 (FB/field_progression.gd:8, :17-18, :27-28); `legacy_full_orbit` = 10 (CO/field_inventory.gd:12, :256, :264). **FINAL 1→3→5→7→9**, `orbit_upgrade_10`, `legacy_full_orbit` and `KEY_U` removed (fix spec :17, §a). P8/field_tuning.gd:7-11. | **T10 WINS** | Kaleb's approved ladder; T11 reintroduces the 1→10 jump. | Fresh save: buy each axe offer in turn; the count reads 1,3,5,7,9 and no 10 offer exists. `KEY_U` does nothing. Costs match P8/field_tuning.gd:11 `AXE_LADDER_COSTS`. | Forge |
| 3 | Save version / reset | `SAVE_VERSION 14`, accepts 6–14 (L1/field_inventory.gd:14, :343). T11 frozen scope says save versioning belongs to T14 (`Docs/Production/T11/FROZEN_SCOPE.md`, Exclusions). | 0.10.7: `SAVE_VERSION 16` (CO/field_inventory.gd:17). P8 @aac576ab had 16 plus `PLAYGROUND_SAVE_SCHEMA 1088` (P8/field_tuning.gd:20), which nothing reads. L1@0108 @301f835a: `SAVE_VERSION 17` (L1@0108/field_inventory.gd:21) and `_reset_stale()` renames any v2–v16 profile to `field-inventory-v1.pre-v17.json` before load (L1@0108/field_save.gd:84-97, :135; L1@0108/field_progression.gd:23). | **T10 WINS: SAVE_VERSION 17** (ruling for Forge to confirm) | One number, already implemented and already resetting; 1088 is unreferenced, so dropping it is the smallest change. | Load a v16 0.10.7 save and a v14 T11-era save: each is renamed to the backup name, `playground_reset` is true, and the game starts fresh with no carried axes, stock or buildings. A v17 save reloads unchanged. `PLAYGROUND_SAVE_SCHEMA` appears nowhere in the build. | Forge |
| 4 | Truck damage vs wolves/boss | `receive_hit(2, …)` literal (L1/field_opening.gd:529). | `BLADE_DAMAGE 5` (CO/field_snow_truck.gd:25, CO/field_opening.gd:571). **FINAL 6**, PROPOSED boss re-hit interval 0.90 s (fix spec :261-262; P8/field_tuning.gd:28-29). | **T10 WINS** | Kaleb: truck "much higher than the characters"; 6 = 6× a character hit and still a 2-hit boss. | Wolf and stag die on the first blade contact. Boss HP goes 8→2→0, second hit ≥0.90 s after the first (fix spec :265-268). | Forge |
| 5 | Truck blade vs trees/rocks | `BLADE_HALF_SPAN .55` (L1/field_snow_truck.gd:19); sweep runs after `move_and_slide` (:535 vs :554), so the truck stops on rock banks. | Same in 0.10.7 (CO/field_snow_truck.gd:21, :550 vs :569). **FINAL**: drive-through, sweep before move, `BLADE_HALF_SPAN 1.18`, `TRUCK_RESOURCE_STRENGTH 3`, tree wood into cargo (fix spec §U1 :66-76; P8/field_tuning.gd:24-30). | **T10 WINS** | Approved 0.10.8 behavior; T11 has no truck changes to keep. | Drive at full speed through a seated rock and a rooted tree, off-centre within ±1.18 m. Each breaks on one contact, speed never drops to 0, yield lands in truck cargo the same tick. Blades stay off inside camp. | Forge |
| 6 | Guard tower damage | Bolt hit is a literal `1` (L1/field_defense_tower.gd:103), `RELOAD 1.65` (:6). | `BOLT_DAMAGE 2` (CU/field_defense_tower.gd:8, :104). **FINAL 3 every 1.65 s** (fix spec :18, :275; P8/field_tuning.gd:35-36). | **T10 WINS** | Kaleb asked for tower damage "a bit higher"; T11 is even lower than 0.10.7. | Tower paid: a lone wolf at 10 m dies to 1 bolt; a boss at 10 m takes exactly 3 bolts and dies 3.30 s ± 0.05 s after the first hit; reach 13 m (fix spec :286). | Forge |
| 7 | Fuel source | `fuel` is a field kind and `collect()` accepts it (L1/field_inventory.gd:18, :59-62). The salvage site yields a `fuel_donor` (L1/field_fuel_salvage.gd:83). No `crude_oil` kind. | Since 0.10.6 (dcc5bf2a): `collect()` rejects fuel (CO/field_inventory.gd:68-69); the field drops `crude_oil` (CO/field_fuel_salvage.gd:296); fuel comes only from the storehouse refinery (CO/field_inventory.gd:22, :248, :509, :522). | **T10 WINS** | Refined-only fuel is the shipped 0.10.6 loop and Compass's ruling today; the QA test is the outdated side. | `collect(token,"fuel")` returns false. Salvage yields crude oil only. Refine at the storehouse, withdraw to pack: the HUD fuel count reads 100, 101 and 2500 correctly. | Forge |
| 8 | Survivor first job | After purchase the survivor goes `waiting_rescue` → `waiting_storage` and can idle (L1/field_survivor.gd:23, :153, :850-860). | Same idle path in 0.10.7 (FB/field_survivor.gd:23, :155, :852-865). **FINAL**: starts the nearest camp task on the recruit frame, never waits (fix spec §U2 :82-128; P8/field_tuning.gd:53-57). | **T10 WINS** | Kaleb: survivor "didnt start helping immediately". | Fix spec :126-128: on the recruit frame the phase is not `waiting_rescue`/`waiting_storage`/`idle`, and the survivor moves >0.05 m within 0.25 s. In a full camp the chosen duty is the minimum-distance candidate. | Forge |
| 9 | Deposit and plot payment | `NEAR .72` from the Brackets rect only (L1/field_reach.gd:4); any stick input cancels (`MOVEMENT_CANCEL_THRESHOLD 0.0`, L1/field_context_director.gd:11); build always beats deposit (L1/field_context.gd:134-166). | **FINAL rules** (fix spec §e :341-379): reach from union of painted floor + Brackets, stick dead-zone 0.15, carried-kind-first sink priority P1–P4 (P8/field_tuning.gd:40, :42-43; f3f110d3). | **T10 WINS** | Fixes plots stealing deposits and missed payments at edges/corners. | Fully built camp: every open plot, approached from 8 directions with stick ≤0.15, starts payment within 0.3 s. Wood in hand between the storehouse bay and a stone-only plot goes to the storehouse (fix spec :376-377). | Forge |
| 10 | Truck plot placement | `place_vehicle_offers()` from the merge base (L1/field_camp_layout.gd:160); garage not in `occupied`, so the plot can overlap the garage. | Overlap exists in 0.10.7 (FB/field_camp_layout.gd:202-238). **FINAL**: plot kept off the garage with fallback `(0,0,-3.68)` (447e3673; P8/field_tuning.gd:45, :47). | **T10 WINS** | Same bug; 0.10.8 fix is approved. | Over 3 build orders the truck plot never intersects the garage footprint; when no cell qualifies it sits at the fallback and logs a warning (fix spec :379). | Forge |
| 11 | Belt and fence clearance | Grid painting rewritten for speed, bounded to each shape (L1/field_conveyor_aisles.gd:77-121); comment says the same distance predicates decide solidity. | 0.10.7 aisle rewrite (FB/field_conveyor_aisles.gd, blob 67c6a73a). **0.10.8**: `BELT_FENCE_CLEARANCE 0.9` m, route-out check and stuck relocation (7bf007e5; P8/field_tuning.gd:50). | **MERGE BOTH** | T10 clearance and routing behavior win; the T11 bounded paint is a pure optimisation worth keeping only if routes are identical. | On P8 + T11 paint, the solid-cell set and every service route are byte-identical to P8 alone in the 0.10.8 paid-camp fixture; no belt-fence gap is under 0.9 m; install time is not slower. | Forge |
| 12 | Player and survivor height | One `actor_height 1.75` for everyone (L1/layout.json:17). | **Decided**: player (Coat A) 1.90 m, survivors and companions 2–4 1.75 m (crate spec :18, :24). Not yet in code (crate spec :20, post-0.10.8). | **T10 WINS** | Kaleb's ruling today; T11 assets and shelter checks must be measured against a 1.90 m player. | After the post-0.10.8 change: player capsule height 1.90 m, survivor and companion 1.75 m (read back at runtime); Coat A renders at 1.90 m; survivors unchanged. | Forge (code), Loom (art) |
| 13 | Door clearance | T11 shelter has a provisional 2.8 m height and no shipping scale (`Docs/Design/CampShelter/2026-11-29/Starter-game-candidate.md`); `reinforced-review/doorway_clearance.py` is a mesh check, not a lintel spec. Storehouse doors reach 1.832 m and collision is 1.70 m (L1/field_storage_house.gd:71-75, :91-97, measured in crate spec :178). | **Decided**: every walk-through opening ≥2.0 m clear, covering storehouse doors, soffits and any future walk-in building (crate spec :25, :197). Shelters are cut (2026-11-30). | **T10 WINS** | A 1.90 m player (capsule top about 1.935 m) clips a 1.83 m door. | The 1.90 m capsule passes every storehouse door with ≥2.0 m measured clear (lintel, soffit and collider) and zero collision contacts. | Loom (mesh), Forge (collision) |
| 14 | Camp dock multi-touch | Second finger on the dock is swallowed and cannot trigger controls or a pinch, even after the first finger lifts (L1/field_camp_dock.gd:38, :528, :539, `_owns_surface`). | 0.10.7 dock is the overlay rewrite (FB/field_camp_dock.gd); L1@T10 adds cargo choice on leaving Pack and wrapped balance lines (L1@T10/field_camp_dock.gd:162, :185). | **MERGE BOTH** | Independent fixes; T11's stops accidental double taps, T10's are 0.10.7 UI. | On the merged build: with one finger held on the dock, a second finger on a tab, Build or the sheet does nothing and does not pan or zoom. Leaving Pack still offers the cargo choice; Pack/Storage text wraps inside the sheet. | Forge |
| 15 | Camp layout editor input | Keyboard Tab/arrows/Enter, Place commits on release over the button, focus loss resets the preview (L1/field_camp_layout.gd:475, :538, :562, :592, :608). | L1@T10 adds `walking_path`/`route_revision` (L1@T10/field_camp_layout.gd:40, :349); FB/P8 add vehicle-plot walkable floor (row 10). | **MERGE BOTH** | T11 input is additive and accessibility-positive; T10 routing must stay. | Keyboard-only: Tab cycles owned buildings, arrows move 0.25 m (counter 0.5 m), Enter places. Touch: press Place, drag off, release: no placement. App switch mid-drag restores the original spot. Row 10 test still passes. | Forge |
| 16 | Objective card | Collapsible objective with a toggle and its own input/gesture routing (L1/field_hud.gd:74, :462-488, :524; L1/field_camera.gd:97-104; L1/field_opening.gd:294-295, :420). | Camp-entry flash and compass reposition (L1@T10/field_hud.gd:493; L1@T10/field_opening.gd:86, :831); crude oil and fuel HUD row (CO/field_hud.gd:18, :451). | **MERGE BOTH** | Both are HUD additions; the fuel/crude row must stay visible. | With the card collapsed and expanded, at phone, tablet and Fold layouts: the camp-entry flash shows for 2.4 s on entering camp, the crude/fuel row is visible, the camera framing excludes the card's real bounds, and the toggle does not block movement. | Forge |
| 17 | Layout HUD accessibility | Buttons and hint get `accessibility_name`; hint text explains keyboard use (L1/field_layout_hud.gd:34, :106-113). | No T10 change to this file. | **KEEP T11** | No conflict; improves screen-reader support. | Screen reader reads each layout button label and the current hint; the hint changes between touch and keyboard modes. | Forge |
| 22 | Raid damage: damaged vs destroyed (two states) | T11 catalogue proposed rebuying destroyed equipment at Level 1 (`T11-catalogue-reconciliation.md`, Furnace row). | Raid sites have HP (L1@0108/field_raid_director.gd:11-16) and are down at exactly 0 (:65-66). Today a destroyed building gets a fixed "Rebuild" bill that restores full condition: furnace 16 wood + 25 stone + 8 metal, others 12 wood + 8 stone + 5 metal (:76-90; L1@0108/field_raid_sites.gd:177). The truck wrecks at HP 0 (L1@0108/field_snow_truck.gd:1045-1049) and is rebought at its offer price (L1@0108/field_inventory.gd:144). | **NEW (Kaleb, 2026-11-30)** | Kaleb: destroyed means rebuy from Level 1; damaged can be repaired. Full spec in "Raid damage: two-state rule". | See "Raid damage" tests R1–R6. | Forge |
| 23 | Guard tower upgrade ladder | T11 catalogue: one `watchtower` offer, no ladder (`T11-catalogue-reconciliation.md`, Watchtower row). | One tower, 3 damage every 1.65 s, reach 13 m (L1@0108/field_progression.gd:42-43; L1@0108/field_defense_tower.gd:5, :8, :10). | **NEW (Kaleb, 2026-11-30)** | Kaleb: "Add a guard tower upgrade ladder now". Levels 2–5 in "Guard tower ladder", resources only. | See "Guard tower ladder" tests T1–T5. | Forge |
| 24 | Survivor healing | T11 planned a survivor shelter (cut, see Cut list). | The player heals +3 HP every 1.0 s inside the camp while the hearth is lit (L1@0108/field_opening.gd:27-28, :981-1003). The survivor has 18 HP (L1@0108/field_crew.gd:7), loses HP to wolves (L1@0108/field_survivor.gd:817-830) and never heals; only the 8-wood replacement restores it (L1@0108/field_crew.gd:9). | **NEW (Kaleb, 2026-11-30)** | Kaleb: survivors "are healed by the camp fire like the user". Same rule, same numbers. Full spec in "Survivor campfire healing". | See tests H1–H4. | Forge |

## Cut list (2026-11-30)

| Old row | Topic | Why cut |
|---|---|---|
| 18 | Shelter payment authority (stored-only receipt vs carried-first plots) | No shelter offer will exist. Ordinary plots keep the T10 rules in row 9. |
| 19 | Shelter footprint vs survivor `READY (-2.7, 0, 1.72)` | No shelter hull will be placed, so the possible overlap with READY (FB/field_survivor.gd:11) and the camp edge goes away. Nothing to test. |
| 20 | Shelter as a live offer | Kaleb: no shelters. T11 shelter GLBs and QA stay as history only; Loom does no further shelter work. |
| 21 | Shelter occupancy vs survivor count | No shelter, so no capacity question. Healing moves to the campfire (row 24). |

## Survivor campfire healing (row 24)

**Rule:** a survivor heals exactly like the player, with the same numbers.

Player rule today (L1@0108/field_opening.gd:981-1003; identical in FB/field_opening.gd:23-24, :940-962 and CO/field_opening.gd:23-24, :944-966):
- **Rate:** `CAMP_HEAL_HP 3` HP every `CAMP_HEAL_INTERVAL 1.0` s (L1@0108/field_opening.gd:27-28), whole intervals only, capped at max HP.
- **Where:** there is no radius. Healing applies anywhere inside the current camp court rectangle, `is_inside_camp()` against `COURTS[perimeter_stage-1]` (L1@0108/field_environment.gd:34, :231-234). The courts are (-5,-4)–(5,4), then (-5.5,-5.5)–(7.5,5), then (-10,-9)–(10,5.4).
- **Conditions:** HP above 0 and below max, the hearth is lit (`hearth_fire.fired`, L1@0108/field_hearth_fire.gd:9, :42), not resetting or closing, and saving is not blocked (:982).
- Player max HP is `10 * FieldEnemy.MAX_HEALTH` = 30 (L1@0108/field_opening.gd:25; field_enemy.gd:8).

Survivor spec:
- Survivor max HP stays `SURVIVOR_HP 18` (L1@0108/field_crew.gd:7). Same +3 HP per 1.0 s, same court rectangle, same lit-hearth condition, its own elapsed timer (reset to 0 when the condition fails, like the player's).
- A **fallen** survivor (HP 0, `phase "fallen"`, L1@0108/field_survivor.gd:146) is not healed; the existing 8-wood replacement (field_crew.gd:9) still applies. This mirrors the player rule, which also needs HP > 0.
- Healing is written through the same journal as damage (`settlement.survivor_hp`, field_survivor.gd:824-825) and saved; the health label (:827) updates.
- If a raid destroys the hearth (`furnace` at 0 HP), the fire goes out (L1@0108/field_raid_sites.gd:241-246) and **nobody** heals until it is rebuilt. Intended: it makes the hearth worth defending.

Tests (Warden):
- **H1** Survivor at 9/18 HP inside the camp, hearth lit: HP reads 12 after 1.0 s, 15 after 2.0 s, 18 after 3.0 s and never exceeds 18.
- **H2** Same survivor one step outside the court rectangle: HP stays 9 for 5 s. Step back in: first +3 lands 1.0 s later, not sooner.
- **H3** Hearth destroyed (furnace HP 0): neither player nor survivor heals for 5 s. Rebuild the hearth: both resume at +3 per 1.0 s.
- **H4** Survivor at 0 HP (fallen): no healing; the replacement plot still asks for 8 wood. Save at 12/18, reload: 12/18.

## Raid damage: two-state rule (row 22)

### Threshold (existing code, no new number)
Every raid target already has HP: gates 26, fences 30, furnace (hearth) 36, cooker 28, saw 24, drill 30, tower 34 (L1@0108/field_raid_director.gd:11-16). The truck has `MAX_HP 80` (L1@0108/field_snow_truck.gd:20).
- **Destroyed** = HP is exactly 0 (`is_down`, field_raid_director.gd:65-66; truck wreck, field_snow_truck.gd:1045-1049).
- **Damaged** = HP from 1 to max − 1.

### Which items are "equipment"
- **Equipment** (two-state rule applies): guard tower, hearth/furnace, cooker, saw bench, quarry drill (`BUILDINGS`, L1@0108/field_raid_sites.gd:8) and the snow truck.
- **Not equipment**: gates and fences. Kaleb: "Gates and fences just get repaired, never rebought". See "Gates and fences" below.
- **Axes:** they have no HP and no raid can reach them (they orbit the player, not a raid site), so they can't be damaged or destroyed. No change.

### Damaged (HP 1 to max − 1): keep level, repair
- **Keeps working at full effectiveness.** That matches the code today: only a down item turns off (tower, field_defense_tower.gd:50; hearth, field_raid_sites.gd:241-246). Reason: a reduced-output state would cripple the camp during the fight and is hard to read on a phone. Damaged is a warning, destroyed is the penalty.
- **Keeps its level** (tower ladder level, any future machine level).
- **Repair cost (approved in principle by Kaleb, "by damage, free for small damage"; the 0.35 factor is Compass tuning):** for each resource in the **current level's purchase cost** C (the build price at Level 1, otherwise the last upgrade paid),
  `bill = ceil(0.35 × C × missing_HP / max_HP)`.
  At HP 1 that is about 35% of C, and never more.
- **Free repair:** if missing HP is 10% of max or less, the repair costs nothing (approved in principle by Kaleb; the 10% threshold is Compass tuning).
- **Instant**, on the existing repair pad or by the survivor (field_raid_sites.gd:184-219). No timer, no energy, no real-money or ad skip, and no ad-only path.
- **Resources only:** wood, stone and meat from the current price. This removes the metal from today's fixed bills.

Worked examples (current level cost C, max HP):

| Item | C | HP | Missing | Bill |
|---|---|---|---|---|
| Tower L1 | 12 wood + 10 stone (field_progression.gd:125) | 1 / 34 | 97% | 5 wood + 4 stone |
| Tower L1 | same | 17 / 34 | 50% | 3 wood + 2 stone |
| Tower L1 | same | 31 / 34 | 9% | free |
| Tower L5 (proposed C 16 wood + 18 stone) | | 1 / 34 | 97% | 6 wood + 7 stone |
| Snow truck | 24 wood + 16 stone (field_progression.gd:128) | 1 / 80 | 99% | 9 wood + 6 stone (today: 8 wood + 6 metal, field_snow_truck.gd:379) |
| Snow truck | same | 40 / 80 | 50% | 5 wood + 3 stone |
| Snow truck | same | 77 / 80 | 4% | free |
| Axe L9 (hypothetical only; axes can't be damaged) | 18 stone + 8 meat | 50% | | 4 stone + 2 meat |

### Destroyed (HP exactly 0): reset to Level 1, rebuy
- The item stops working, drops to **Level 1** and loses all higher levels.
- It is rebought at its normal **Level 1 offer price** in in-game resources (field_progression.gd:121-128): hearth 20 wood; cooker 12 wood + 8 stone; saw 14 wood + 6 stone; drill 10 wood + 12 stone; tower 12 wood + 10 stone; truck 24 wood + 16 stone. Then it is back at full HP. Higher levels must be bought again at their normal prices.
- This replaces today's fixed "Rebuild" bills with metal (field_raid_director.gd:82-90). The truck already works this way (wreck → repurchase, field_inventory.gd:144).
- Never a real-money shortcut, rewarded-ad-only restore, timer or energy.
- **Snow truck (Kaleb: "A destroyed snow truck is rebought from level 1"):** the truck is equipment. Damaged (HP 1–79 of `MAX_HP 80`, L1@0108/field_snow_truck.gd:20) it keeps working and is repaired by the same formula on its Level 1 price, replacing today's wood + metal bill (field_snow_truck.gd:379). At 0 HP it wrecks (:1045-1049), resets to Level 1 and is rebought at its Level 1 price, 24 wood + 16 stone (field_progression.gd:128), through `vehicle_repurchase` (field_inventory.gd:144). The truck has no upgrade ladder today, so Level 1 is its only level; any future truck upgrades are lost on destruction.
- **Truck salvage:** the existing salvage-before-rebuy step (`vehicle_recover_salvage`, CO/field_inventory.gd:132) stays.

### Tests (Warden)
- **R1 Damaged keeps level:** tower at L3 with 20/34 HP fires 4 damage every 1.35 s. Repair bill = ceil(0.35 × C × 14/34) per kind with C = the L3 cost; after paying, HP 34 and still L3.
- **R2 Boundary HP 1:** take a tower to exactly 1 HP: it still fires, the pad says "Repair", the bill is 35%-capped and the level is unchanged.
- **R3 Boundary HP 0:** one more point of damage: the tower stops firing, its level reads 1, the pad offers the Level 1 price only (12 wood + 10 stone), and after rebuying it fires at L1 values. The L2–L5 offers reappear at full price.
- **R4 Free repair:** tower at 31/34 → repair costs 0 and completes on contact.
- **R5 Truck (two states):** truck at 1/80 → "Repair" bill 9 wood + 6 stone, no metal, it still drives and its blade still cuts; after paying, HP 80 on the same frame. Truck at 77/80 → repair is free. Truck at exactly 0 → wreck, salvage recoverable, then the only offer is "Rebuy" at 24 wood + 16 stone (no repair, no money, ad or timer); after rebuying it is Level 1 at 80 HP and blade values are unchanged (6 damage, 1.18 m half-span).
- **R6 No paid path:** in both states, no screen offers money, gems or an ad to repair or restore. Repair and rebuy complete on the same frame as payment (no timer).
- **R7 Gates and fences:** see G1–G2 below.

### Gates and fences (Kaleb, 2026-11-30)
- **Rule:** gates and fences are **never reset or rebought**, even at 0 HP (breached). At any HP from 0 to max − 1 they are repaired through today's path: the repair pad or the survivor (L1@0108/field_raid_sites.gd:184-219), instant, wood and stone only.
- **Repair bill: keep today's formula, unchanged.** wood = ceil(missing ÷ 4), stone = ceil(missing ÷ 12) (L1@0108/field_raid_director.gd:86-87). It is already proportional to missing HP, resources-only and instant, so nothing conflicts. The 35% formula needs a purchase price, and gates and fences have no offer of their own (they come with the camp expansions), so it can't apply cleanly. No free-repair threshold is added for them.
- Examples: gate (max 26) at 0 HP = 7 wood + 3 stone; fence (max 30) at 0 HP = 8 wood + 3 stone; gate at 20/26 = 2 wood + 1 stone.
- Breached at 0 HP, a gate or fence still lets wolves through until it is repaired, as today (field_raid_sites.gd:240, :264-270).

Tests (Warden):
- **G1** Gate at exactly 0 HP: the pad says "Repair" (not "Rebuild"), offers only 7 wood + 3 stone, and no rebuy or Level 1 offer appears. After paying, HP is 26 on the same frame and the gate is closed.
- **G2** Fence at 0 HP and at 15/30: both repairable via today's bill (8 wood + 3 stone; 4 wood + 2 stone); no offer to rebuy; no money, ad or timer on the pad.

### World 1 raid gate (Kaleb, 2026-11-30)
- **Today:** the raid director's quiet-phase countdown only runs while `enabled` is true (L1@0108/field_raid_director.gd:33-35), starting from `FIRST_WARNING_AFTER 1200` s (:5, :22). `enabled` is `has_defenses` = perimeter stage ≥ 3 **and** (the watchtower offer is **open** or complete) (L1@0108/field_raid_wave.gd:104-107). So today raids can be scheduled once the tower offer appears, before the tower exists.
- **Rule (chosen: the timer starts only once the watchtower exists):** in World 1 (`WORLD_ID "world_01"`, L1@0108/field_map_data.gd:3, the only world today), `has_defenses` requires the watchtower to have been built: drop `offer_open("watchtower")` at field_raid_wave.gd:105. The 1200 s first-warning countdown therefore starts on the frame the watchtower is completed, and the player gets the full 1200 s plus the 300 s warning after building it. I picked this over "hold a due raid until the tower exists" because it is one condition change, it never stacks a held raid that fires the moment the tower goes up, and it is easy to test.
- "Exists" means **built at least once**. A raid that later destroys the tower does not pause the schedule (otherwise losing the tower would switch raids off). If the Level 1 reset in row 22 clears `complete("watchtower")`, Forge keeps a saved "watchtower ever built" flag for this check.
- Owner: **Forge**.

Tests (Warden):
- **W1** Fresh v17 save, stage 3, watchtower offer open but unpaid, camp unattended for 1500 s of active time: the raid phase stays `quiet`, `seconds_left` stays 1200, and no warning fires.
- **W2** Complete the watchtower at time t: the first `raid_warning` fires no earlier than t + 1200 s of active, unattended time, and the attack 300 s after that.
- **W3** After the first raid, destroy the tower (HP 0): the raid schedule keeps running (next warning within the 2400–3300 s window), and save/reload keeps the "ever built" state.


### $0-completability risk in World 1 (two-state model)
- **Lower than today for damage:** repair is capped at 35% of the current level price and drops metal.
- **Main risk: destruction of an upgraded tower.** At L5 the player loses 46 wood + 54 stone of upgrades (proposed costs below) plus the L1 rebuild. Hearth destruction also stops all healing until 20 wood is paid. Gates and fences never add rebuy cost: they are only ever repaired.
- Existing protections: a 300 s warning before each attack (field_raid_director.gd:4), the first warning no earlier than 1200 s of active time (:5), a warning only starting when the camp is unattended (:36), attacks lasting 105 s (:9), and 2400–3300 s between raids (:6-7).
- **World 1 raid gate (Kaleb's choice, now a rule):** no raid is scheduled in World 1 until the watchtower is built, so the camp always has a defender before the first raid. Spec below.
- Re-earn rates and World 1 time-to-complete at $0 are still **TBD** (Economy stub in the balance workbook), so this needs a playtest number before ship.

## Guard tower ladder (row 23)

All numbers are **proposed tuning, Compass**, except Level 1, which is the approved 0.10.7 value (fix spec :18, :275). Costs are bundles (×10 units). Wood and stone only, the same kinds as the tower build; no paywall, no energy, no ads, no timers. Each level requires the previous one.

Grounding:
- Enemy HP: wolf 3, boss 8 (field_enemy.gd:8-9). Damage 3 already one-shots a wolf; 4 makes the boss a 2-bolt kill; 8 would one-shot the boss, so damage is capped at 4 and later levels improve fire rate and reach.
- Truck blade: 6 damage every 0.28 s on wolves (21.4 DPS) and every 0.90 s on a boss (6.67 DPS) (field_progression.gd:33-35). Every tower level stays below 6.67 DPS, so the truck stays the strongest damage dealer, and the player still clears the field.
- Axe ladder costs for scale: 6s+4m, 12s+4m, 12s+6m, 18s+8m (field_progression.gd:13). The tower ladder costs a little more per step because it defends the whole camp on its own.

| Level | Damage | Interval (s) | Reach (m) | Cost to reach this level | DPS | Wolf TTK | Boss bolts / TTK after first hit | Wolves per minute |
|---|---|---|---|---|---|---|---|---|
| 1 (approved) | 3 | 1.65 | 13 | build: 12 wood + 10 stone | 1.82 | 1 bolt, 0 s | 3 / 3.30 s | 36.4 |
| 2 | 3 | 1.45 | 14 | 8 wood + 8 stone | 2.07 | 1 bolt, 0 s | 3 / 2.90 s | 41.4 |
| 3 | 4 | 1.35 | 14 | 10 wood + 12 stone | 2.96 | 1 bolt, 0 s | 2 / 1.35 s | 44.4 |
| 4 | 4 | 1.20 | 15 | 12 wood + 16 stone | 3.33 | 1 bolt, 0 s | 2 / 1.20 s | 50.0 |
| 5 | 4 | 1.00 | 16 | 16 wood + 18 stone | 4.00 | 1 bolt, 0 s | 2 / 1.00 s | 60.0 |

Totals: upgrades 46 wood + 54 stone (100 bundles), on top of the 22-bundle build. Bolt speed stays 13 m/s (field_defense_tower.gd), so TTK is measured from the first bolt hit, as in the fix spec.

Tests (Warden), each with the tower paid at that level, enemies placed 10 m away (and at the new reach edge):
- **T1 (L1):** a wolf dies to 1 bolt; a boss takes exactly 3 bolts, dying 3.30 s ± 0.05 s after the first hit; nothing beyond 13 m is targeted.
- **T2 (L2):** costs exactly 8 wood + 8 stone; boss 3 bolts, 2.90 s ± 0.05 s; a wolf at 13.9 m is targeted, one at 14.1 m is not.
- **T3 (L3):** 10 wood + 12 stone; boss 2 bolts, 1.35 s ± 0.05 s; reach 14 m.
- **T4 (L4):** 12 wood + 16 stone; boss 2 bolts, 1.20 s ± 0.05 s; reach 15 m.
- **T5 (L5):** 16 wood + 18 stone; boss 2 bolts, 1.00 s ± 0.05 s; reach 16 m; no L6 offer exists.
- **All levels:** no offer shows money, an ad or a timer; logged tower DPS < 6.67; after destruction (R3) the tower is L1 again.

## Ruling counts

| Ruling | Rows | Count |
|---|---|---|
| T10 WINS | 2–10, 12, 13 (row 3 now: SAVE_VERSION 17) | 11 |
| MERGE BOTH | 1, 11, 14, 15, 16 | 5 |
| KEEP T11 | 17 | 1 |
| NEW (Kaleb, 2026-11-30) | 22, 23, 24 | 3 |
| DEFER | none | 0 |
| **Active total** | | **20** |
| CUT (shelter) | 18, 19, 20, 21 | 4 |

## Build-side items for Forge

Base: L1@0108 (`alfred/t10-0108-save-regress-2026-11-30` @301f835a). Line numbers are from that tree.

1. **Save (row 3):** keep `SAVE_VERSION 17` (field_inventory.gd:21) and `_reset_stale` (field_save.gd:84-97, :135). Delete `PLAYGROUND_SAVE_SCHEMA 1088` wherever it still exists (P8/field_tuning.gd:20 on aac576ab; it is read nowhere). Optional: trim the 6–16 entries from the `current` list (field_inventory.gd:381), since stale saves never reach it. Please confirm 17 to Alfred.
2. **Survivor campfire healing (row 24):** add a survivor heal tick using `CAMP_HEAL_HP` / `CAMP_HEAL_INTERVAL` (field_opening.gd:27-28) and the same conditions as `is_camp_healing()` (:981-982), applied to `settlement.survivor_hp` (field_survivor.gd:824-827), capped at `SURVIVOR_HP 18` (field_crew.gd:7), not when fallen (:146), saved through the journal.
3. **Raid two-state (row 22):**
   - Replace `repair_bill()` (field_raid_director.gd:76-90) for equipment (`BUILDINGS`, field_raid_sites.gd:8) with the Kaleb-approved damage-scaled bill `ceil(0.35 × C × missing/max)` per kind, C = current level's price; free when missing ≤ 10% of max. Gates and fences keep their current formula (:86-87).
   - At HP 0, equipment resets to Level 1 and the pad offers the Level 1 offer price (field_progression.gd:121-128), not the fixed metal bills (:82-90); change the pad verb/flow at field_raid_sites.gd:177, :184-219.
   - Truck (equipment, Kaleb approved): repair bill at field_snow_truck.gd:379 becomes the 35% formula on 24 wood + 16 stone with the 10% free threshold (no metal); at 0 HP keep wreck → salvage → `vehicle_repurchase` (field_inventory.gd:144) at 24 wood + 16 stone and reset any truck level to 1. No hold: build it now. Test R5.
   - Store a tower level that is reset to 1 on destruction and saved.
4. **Guard tower ladder (row 23):** add `watchtower_2`…`watchtower_5` offers with the costs above and chained prerequisites; per-level damage/interval/reach constants next to `TOWER_BOLT_DAMAGE` / `TOWER_RELOAD_SECONDS` (field_progression.gd:42-43), read by field_defense_tower.gd:5, :8, :10, :91, :106.
5. **Gates and fences (row 22):** never reset or rebought at any HP. Keep `repair_bill()` for `gate`/`fence` ids unchanged (field_raid_director.gd:86-87) and keep the "Repair" verb for them at 0 HP (field_raid_sites.gd:177 already says "Rebuild" only for `BUILDINGS`); make sure the new Level 1 rebuy path in item 3 never applies to them.
6. **World 1 raid gate:** at field_raid_wave.gd:105 change `has_defenses` to `stage >= 3 and <watchtower built at least once>` (drop `offer_open("watchtower")`), scoped to `WORLD_ID "world_01"` (field_map_data.gd:3). The countdown already pauses while disabled (field_raid_director.gd:33-35). Add a saved "ever built" flag if the row 22 reset clears `complete("watchtower")`.
7. **Rows 2, 4–10, 12–13:** already in 0.10.8 or listed in the carry crate spec; keep them when porting T11.
8. **T11 ports (rows 1, 11, 14–17):** port the T11 input, objective-card, accessibility and conveyor-paint changes onto L1@0108, not the other way. Do not port any shelter code or assets.

## Open questions

None for Kaleb. For Forge only: confirm SAVE_VERSION 17 (row 3, unchanged).
