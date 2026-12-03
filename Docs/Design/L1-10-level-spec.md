# World 1, Levels 1–10: level spec (rev 4.1)

Owner: Compass (design). Status: **draft for Forge and Warden**. Doc and data only: no engine code, nothing wired to the runtime.
Data: [`Data/levels/world1_l01_l10.json`](../../Data/levels/world1_l01_l10.json). Check it with `python3 Data/levels/verify_world1_l01_l10.py` (V1).

**Rev 4.5 (T85 rev 7, Kaleb Dec 2):** the snow garage and truck leave L1–L10 and unlock at campaign level 27 ("Truck at L27 with rubber: 32 metal + 24 fuel + 24 rubber + 12 coal"). Their 70 bundles (18w+12s + 24w+16s) fold into L10's two projects (+21w+14s each), so L10's bill, wood-eq, minutes and the L1–L10 totals (157.4 min / 2516 bundles) are unchanged. `end_state.truck` is false at L10 and the verifier's G-truck now checks "not in L1–L10, unlock at L27". Note: the rev 7 sim reads L10 at 20.0 model / 19.8 p50 min with the folded items (payment order in the sim); this file keeps the published 20.8 / 20.3 so the L1–L10 totals hold.

**What changed since e5f3daed (rev 3 data):** T85 rev 4 values; Kaleb's Q1–Q4 and steering; Forge's code review (expansion_2 stays in L1; units; v18 save; Dec 11 scope); Warden's testability review (`/workspace/havenline-audit/L1-10-spec-testability-2026-11-30.md`), applied test by test.

## Sources

| Source | Branch | SHA | Files read |
|---|---|---|---|
| Economy | `compass/t85-economy-2026-11-30` (PR #122) | `8f9149b7e0c65e1602f6f8917749594148b6edec` (rev 7; L1–L10 rows unchanged since rev 5.1 @`d9dbd043`, first drafted from rev 4 @`75c1089e`) | `Docs/Design/T85-world1-economy-model.md`, `sim/economy_w1.json`, `sim/economy_w1_levels.csv`, `sim/economy_sim.py` (`Model._level`) |
| Economy rows used here | this branch | — | `Data/levels/t85_rev4_1_w1_l01_l10.csv`: rev 4 rows L3–L10 verbatim; L1–L2 from the rev 4.1 retune below |
| Game code, 0.10.8 | `alfred/t10-0108-save-regress-2026-11-30` | `301f835a2065b4cc3567e27859ebca6859205a04` | `HavenlineLevel1/` field_progression, field_settlement, field_settlement_loop, field_inventory, field_raid_director, field_raid_wave, field_environment, `tests/qa_*` |
| Frozen references (PR #116) | `compass/reference-freeze-2026-11-30` | `6a5b0bd8ed35c58b359984562f7e853fb13deef2` | `Docs/Production/REFERENCE_SET_FROZEN_2026-11-30.json` (targets, `comparison_render_setup`) |
| Forge estimate | — (box file) | — | `/workspace/havenline-audit/roadmap-review/forge-basic-estimate-2026-11-30.md` |
| 10×50 contract | `art/world1-upgrades-50-levels-2026-11-28` | `1e04d0de` | `WORLD_PROGRESSION_CONTRACT.json` |

## Kaleb's decisions applied (verbatim)

- **Q1** "yes, owl optional in Level 1": no pet is in any bill or exit. The owl stays in the game as an optional pet.
- **Q2** "yes, drop the truck surcharge for new purchases": new trucks cost 24w+16s; old saves keep a stored quote. *(T85 rev 7: the truck moves to L27 at 32 metal + 24 fuel + 24 rubber + 12 coal; saves that already own a truck keep it.)*
- **Q3** "make every level cost more than the last": bill, wood-equivalent and minutes strictly rise L1 → L10 (verifier guards).
- **Q4** "yes, each pad adds a visible stockpile or camp piece": every works-order pad names its piece (below).
- **Steering** "I like having the storage house. The truck come much later in level. The pets are optional but they are to small especially the owl.": the three storehouse tiers stay in L1; garage and truck move to L10, **then to campaign level 27 in T85 rev 7** (Kaleb Dec 2: "its a truck, it will need like metal, rubber, gas, oil...etc. we may need to push getting the truck til like lvl 25 or 30") (*interpretation:* "much later" = a later level, per T85 rev 4; if Kaleb meant later inside Level 1, the truck returns as L1's last offer and L1–L3 need another retune); pet size is Loom's.
- **K4** "yes, 3 wolves early": 3 raiders including 1 alpha, gate 26 HP, through L10. Tower level 2 comes at L15.

## Rev 4.1: the L1–L3 retune (Forge's code review)

T85 rev 4 moved `expansion_2` and `quarry_drill` to L2. Forge showed that `expansion_2` cannot leave L1: the tower, `orbit_upgrade` and `camp_cooker` require it (field_progression.gd:87-89), `stage()` reaches 3 only after it (:144-147), raids arm only at stage 3 (field_raid_wave.gd:105), and the save check rejects meals, processed goods and counter stock without it (field_settlement.gd:184-216). So:

- **`expansion_2` stays in L1.** Prerequisites stay exactly as in 0.10.8 (field_progression.gd:83-92). No re-pointing.
- **DECIDED — `quarry_drill` and `watchtower` move to L2.** Kaleb: "Yes, watchtower in Level 2". Neither has a dependent in `PREREQUISITES` (the drill needs the saw, owned in L1; the tower needs expansion_2, owned in L1). Moving only the drill made L1 179 bundles and 12.5 min, longer than L2's 12.0, which fails Q3 and the ~12 min L1 target. Moving the tower as well gives L1 157 bundles, 11.2 min.
- **Side effect:** L1 has no raids at all. With FV1 the clock arms when the tower is built in L2; the first warning is 1200 s later, normally during L3.
- **Method:** T85 rev 4 sim with `l1_moved_to_l2 = ["quarry_drill","watchtower"]`, default 200 runs, seed 8501. L1–L2 rows are taken from that run; L3 is rev 4's row (rev 4.2, below). L4–L10 are rev 4's rows unchanged (a full rerun shifted L4 p50 to 15.7, above L5's 15.2, which would fail Q3; T85 must keep L4–L10 as published when it adopts this).

**New L1 bill: 106 wood, 42 stone, 9 meat (157 bundles), wood-eq 158.1, 11.2 min.**

**Rev 4.2 (M2 fix).** Rev 4.1's L3 (208 raw project bundles) was above L4's (200; the 12s+4m axe purchase is a one-off and is not counted), so M2 "raw project piles strictly rise L3 → L50" failed. Raising L4 instead would need new sim minutes (L4 p50 14.7 has only 0.5 min of room under L5's 15.2), so L3 goes back to rev 4's sim row: 95w/73s/30m = 198 b, wood-eq 240.0, 13.3/13.5/13.7 min. L3 198 < L4 200 raw; bill, wood-eq and minutes still strictly rise L2 → L3 → L4 (192 → 198 → 216; 215.0 → 240.0 → 264.4; p50 12.0 → 13.5 → 14.7; model 12.0 → 13.3 → 14.5). L4–L10 are untouched. The verifier now has guard G-M2.

| Level | rev 4 @75c1089e | rev 4.1 (this file) | Changed |
|---|---|---|---|
| L1 | 103w/42s/9m = 154 b; wood-eq 155.1; model/p50/p90 11.2/11.2/11.2; items without expansion_2 | **106w/42s/9m = 157 b; wood-eq 158.1**; 11.2/11.2/11.2; expansion_2 in, watchtower out | yes |
| L2 | 96w/77s/22m = 195 b; 218.0; 12.0 ×3; projects + expansion_2 + quarry_drill | **93w/77s/22m = 192 b; 215.0**; 12.0 ×3; projects (36/28/11, 35/27/11, unchanged) + quarry_drill + watchtower | yes |
| L3 | 95w/73s/30m = 198 b; 240.0; 13.3/13.5/13.7 | **same as rev 4** (rev 4.1 had 100w/77s/31m = 208 b, 250.9, 13.5 ×3; restored in rev 4.2 for M2); projects 48/37/15 and 47/36/15 | no |
| L4–L10 | as published | identical | no |

L1–L10 totals (sums of the per-level rows, the same as JSON `totals_l1_l10`): model **157.4 min** (about 2.6 h, inside T85's 2–3 h band target) and bill **2516 bundles**. The rows match T85 rev 5.1 @ `d9dbd043`.

**Rev 4.3 (T85 rev 5 @d9dbd043).** With the watchtower in L2 the first raid now lands in L4, so L4's sim minutes are 15.3 model / 15.2 p50 / 15.3 p90 (was stated 14.5 / 14.7 / 14.7), which tied L5. L5 gets +4 wood +1 stone: **111w/83s/34m/6pl/4bl = 238 b, wood-eq 289.0, 15.5 / 15.3 / 15.5 min** (was 107/82 = 233, 284.3, 15.3 / 15.2 / 15.3). +2w +1s cleared p50, wood-eq and bundles but still tied L4 on model minutes (G-rise model); +4w +1s is the smallest that clears all four. L6 is unchanged and still above (264 b, 323.2, 15.7 model / 15.8 p50 in rev 5; stated 16.0 / 16.1). Phone-test limits: L04 1740 → 1836.0 s, L05 1836 → 1860.0 s (2 × model). Free repair is DECIDED NO (@d0515872). Only L4 and L5 were re-stated here; T85 rev 5's sim re-measures other L1–L10 minutes slightly differently (L3 13.0 p50, L6 15.8, L7 17.2, L9 18.7) because the first raid moved; the bills are identical.

**Rev 4.4 (minutes sync, T85 rev 5 @d9dbd043).** Every L1–L10 stated minute value (model / p50 / p90), time limit (2 × model) and phone-test limit now equals T85 rev 5's `sim/economy_w1_levels.csv`; bills are unchanged. The first raid now lands in L4 (watchtower in L2), which moves the stated minutes slightly. Model and p50 minutes still strictly rise L1 → L10.

## Ground rules

- **Level IDs.** `world_id` `"world_01"` (field_map_data.gd:3) + `local_level`. Display key `W1-L01` … `W1-L10`. Campaign ordinal = `(world − 1) × 50 + local_level`.
- **Numbers.** Bills, minutes, raids and demands come from the rows above. Building prices are the code's offers. Anything undefined is **TBD (Forge)**.
- **Units (Forge Q3).** Every bill integer in the JSON is the integer the code stores in an offer cost:

  | Kind | Unit in JSON and code | What `price_text` shows (field_progression.gd:149-156) |
  |---|---|---|
  | wood, stone, meat | bundle | bundles × 10 (`units()`, :131), e.g. 8 → "80 wood" |
  | planks, blocks | piece | the count as-is, e.g. 3 → "3 planks" |

  One saw cycle turns 1 wood bundle into 1 plank, and one drill cycle 1 stone bundle into 1 block (field_settlement_loop.gd:218-226, my reading; Forge to confirm). T85 calls all of these "bundles" because 1 plank = 1 wood bundle of work. Tests assert the stored integers, not the displayed text.
- **Pledge.** No energy walls, no pay-to-skip, no loot boxes, gacha or forced ads. No level reads purchases. L1–10 completes at $0. The only purchases are T88's four cosmetics, none in L1–10 gameplay.
- **World 1 is a looping sandbox.** L10 is an ordinary level-up.
- **Raids.** No raid until the watchtower is built (FV1). First warning 1200 s after it is built; every warning 300 s. Quiet gap 2100–3000 s (FV2). **The raid clock runs across levels and is not reset by a level-up.** 3 raiders incl. 1 alpha, gate 26 HP, L1–L10 (FV3).
- **Repairs.** Every repair costs `ceil(0.35 × level price × missing/max)`, at any amount of damage, for buildings, gates, tools and the truck. **DECIDED NO free-repair threshold** (Kaleb, via Alfred); the former `repair_free_max_missing_fraction` is removed. Destroyed items are rebought at the Level 1 price.
- **Demands.** Count `2 + floor(L/3)` (L1 = 1, the 0.10.8 `served > 0` exit). Average goods per demand `1 + (L−1)/11`. **Frozen for tests:** arrival every **70 s** at every level, service 18 s + 2.5 s per good (T85 PROPOSED, TBD-F9), and the order sizes in `order_sizes_frozen` (whole orders whose mean is the average, larger first).
- **Level time limit.** ≤ 2× model minutes.
- **Save.** The level work needs **SAVE_VERSION 18 with a real v17 → v18 migration**: v17 saves accept only levels 1–2 (field_settlement.gd:190, field_inventory.gd:542-543). All fixtures for L2+ are v18.

## Target builds (Forge estimate 2026-11-30)

| Target | Levels | Contents | Status |
|---|---|---|---|
| **M1-Dec11** | **L1–L5** | 0.10.8 @301f835a + NS1–NS3 + FV1–FV4 + F23–F25 + SAVE18 | fits Dec 11 only if M1 goes first (Forge: 94/147/226 h vs 66 h for all of L1–10) |
| **M1-post-Dec11** | **L6–L10** | M1-Dec11 + NS4 | does not fit Dec 11 (NS4 ~36 h likely); **pending Alfred's decision** |

Every test below names its target build. No AT-W1 result counts until it records the runtime SHA of that build.

## New systems and Forge changes (build list)

| ID | Change | Levels | 0.10.8 today | T85 ref |
|---|---|---|---|---|
| **NS1** | Level counter past 2, a loader for this JSON, one-time level-up commit | L2–L10 | `enter_next_level` 1 → 2 only (field_settlement_loop.gd:391-394); no loader | TBD-F2 |
| **NS2** | Level-up pads with multi-kind bills incl. planks/blocks drawn from stock; each paid pad spawns its `visible_piece` | L2–L10 | offers wood/stone/meat only (:118-129) | TBD-F22 |
| **NS3** | Per-level demand count and frozen order sizes | L2–L10 | market exists (field_market.gd:4-7), no per-level count | TBD-F9 |
| **NS4** | Second simultaneous survivor | L6 | one survivor (`settlement.rescued`, field_settlement.gd:30) | TBD-F10 |
| **SAVE18** | SAVE_VERSION 18 + v17 → v18 migration (levels > 2, pad progress, raid clock, survivors) | all | v17, levels 1–2 only (field_settlement.gd:190; field_inventory.gd:542-543) | Forge est. item 11 |
| **FV1** | Arm raids when the watchtower is **complete** | L2+ | arms when the offer opens (field_raid_wave.gd:105) | reconcile item 6 |
| **FV2** | Quiet gap 2100–3000 s; clock carries across level-ups | all | 2400/3300 (field_raid_director.gd:6-7) | Kaleb D2 |
| **FV3** | 3 raiders incl. 1 alpha through L10 | L2–L10 | WAVE_LIMIT 4 after the first raid (field_raid_wave.gd:91) | K4 |
| **FV4 = F24** | No `TRUCK_AUTOMATION_INCREMENT` for new trucks; old saves keep the stored quote (rev 7: the truck is bought at L27, outside this file) | L27 | +6w +4s (+2 metal) when both lines precede the garage (field_inventory.gd:29, :233-246) | Q2 |
| **F23 (rev 4.1)** | L1 offers = hearth, expansion_1, 3 storage tiers, **expansion_2**, orbit_upgrade, cooker, saw, survivor plot. Watchtower + quarry_drill open at L2; garage + truck leave the L1 offers and open at campaign level 27 (T85 rev 7; `TRUCK_UNLOCK_LEVEL` 27). New L1 exit (below). **Prerequisites and `stage()` unchanged.** | L1, L2 | 11 offers + owl in the exit (field_settlement.gd:229-235) | TBD-F23 |
| **F25** | Goods per demand average `1 + (L−1)/11` via frozen order sizes; count `2 + floor(L/3)` | L2+ | — | TBD-F25 |

Also TBD (Forge): the `res://` path of the level data; measured gather and meat rates (TBD-F1, F11); a cash sink or "score only" (TBD-F7); the QA fixture loader for Fold7 debug builds; the 0.10.8 failed-raid wait (3300 s) under FV2.

## Per-level summary

| Level | Target | Goal | Unlocks (besides 2 works orders) | Bill (wood/stone/meat/planks/blocks) | Total b / wood-eq | Model / p50 / p90 min | Cap (2×) | Demands × order sizes | Raids |
|---|---|---|---|---|---|---|---|---|---|
| W1-L01 | M1-Dec11 | Light the hearth and build the working camp | hearth, expand camp, storehouse ×3, expand east, 3 axes, cooker, saw, first survivor (no works orders) | 106/42/9/0/0 | 157 / 158.1 | 11.2 / 11.2 / 11.2 | 22.4 min | 1 × [1] | none in L1 |
| W1-L02 | M1-Dec11 | Raise the watchtower and drill stone | `quarry_drill` 10w+12s, `watchtower` 12w+10s | 93/77/22/0/0 | 192 / 215.0 | 12.0 / 12.0 / 12.0 | 24.0 min | 2 × [1,1] | clock arms when the tower is built |
| W1-L03 | M1-Dec11 | Stock the camp | — | 95/73/30/0/0 | 198 / 240.0 | 13.0 / 13.0 / 13.0 | 26.0 min | 3 × [2,1,1] | 3 / 1, gate 26 |
| W1-L04 | M1-Dec11 | Planks and blocks enter the bill; five axes | `orbit_upgrade_5` 12s+4m | 94/84/34/2/2 | 216 / 264.4 | 15.3 / 15.2 / 15.3 | 30.6 min | 3 × [2,1,1] | 3 / 1 |
| W1-L05 | M1-Dec11 | Shore up the camp | — | 111/83/34/6/4 | 238 / 289.0 | 15.5 / 15.3 / 15.5 | 31.0 min | 3 × [2,1,1] | 3 / 1 |
| W1-L06 | post-Dec11 | A second survivor joins the crew | `survivor_recruit` 8w (NS4) | 123/88/38/9/6 | 264 / 323.2 | 15.7 / 15.8 / 15.8 | 31.4 min | 4 × [2,2,1,1] | 3 / 1 |
| W1-L07 | post-Dec11 | Automate meal service | `meal_conveyor` 10w+6s | 131/98/40/13/9 | 291 / 353.9 | 17.5 / 17.2 / 17.3 | 35.0 min | 4 × [2,2,1,1] | 3 / 1 |
| W1-L08 | post-Dec11 | Seven axes | `orbit_upgrade_7` 12s+6m | 120/103/46/17/11 | 297 / 373.6 | 17.7 / 17.8 / 18.2 | 35.4 min | 4 × [2,2,2,1] | 3 / 1 |
| W1-L09 | post-Dec11 | Connect storehouse supply | `supply_conveyors` 16w+12s | 134/101/41/20/14 | 310 / 378.6 | 18.7 / 18.7 / 18.8 | 37.4 min | 5 × [2,2,2,2,1] | 3 / 1 |
| W1-L10 | post-Dec11 | Fuel depot and cargo apron | none (garage + truck folded into the two projects; they unlock at L27) | 158/115/40/24/16 | 353 / 417.4 | 20.8 / 20.3 / 20.8 | 41.6 min | 5 × [2,2,2,2,1] | 3 / 1 |

Bill, wood-eq, p50 and model minutes all strictly rise L1 → L10 (verifier guards G-rise).

## Camp state (start and end of each level)

The JSON now has `start_state` (before anything in the level is bought) and `end_state` (after the level-up), replacing `camp_state_during_level`.

| Level | Axes start → end | Survivors | Watchtower | expansion_2 | Meal belt | Supply belts | Truck |
|---|---|---|---|---|---|---|---|
| L1 | 1 → 3 | 0 → 1 | no → no | no → yes | no | no | no |
| L2 | 3 | 1 | no → yes | yes | no | no | no |
| L3 | 3 | 1 | yes | yes | no | no | no |
| L4 | 3 → 5 | 1 | yes | yes | no | no | no |
| L5 | 5 | 1 | yes | yes | no | no | no |
| L6 | 5 | 1 → 2 | yes | yes | no | no | no |
| L7 | 5 | 2 | yes | yes | no → yes | no | no |
| L8 | 5 → 7 | 2 | yes | yes | yes | no | no |
| L9 | 7 | 2 | yes | yes | yes | no → yes | no |
| L10 | 7 | 2 | yes | yes | yes | yes | no (truck at L27, T85 rev 7) |

## Level-up pad pieces (Q4, for Loom)

Each works-order pad, when fully paid, spawns one visible piece (`items[].visible_piece`). Existing props are reused wherever possible.

| Pad | Piece | Art |
|---|---|---|
| L2_project_1 | log stack beside the storehouse | REUSE station_kit `wood` + `pad_stock` |
| L2_project_2 | stone pile on the quarry path | REUSE station_kit `stone` |
| L3_project_1 | meat drying rack by the cooker | REUSE station_kit `fishing_rack` + `meat` |
| L3_project_2 | firewood ring around the hearth | REUSE station_kit `wood` |
| L4_project_1 | plank stack beside the saw | REUSE station_kit `planks` |
| L4_project_2 | block stack beside the drill | REUSE station_kit `blocks` |
| L5_project_1 | reinforced palisade section, south fence | REUSE assets/field_camp `snowbound_palisade` |
| L5_project_2 | cargo crate stack in the yard | REUSE station_kit `cargo_crate` |
| L6_project_1 | crew lean-to shelter | **NEW** |
| L6_project_2 | crew work table | REUSE station_kit `processing_counter` |
| L7_project_1 | meal crate stack at the north counter | REUSE station_kit `meal` + `cargo_crate` |
| L7_project_2 | lantern post pair on the north path | **NEW** |
| L8_project_1 | axe rack holding the spare axes | **NEW** (reuse the existing axe mesh) |
| L8_project_2 | iron hinges and latch on the gate | REUSE assets/field_camp `snowbound_hinges` + `snowbound_latch_keeper` |
| L9_project_1 | plank-and-block bay beside the storehouse | REUSE station_kit `planks` + `blocks` + `pad_stock` |
| L9_project_2 | side hatches on the storehouse | REUSE station_kit `storehouse_hatches` |
| L10_project_1 | fuel canister rack by the depot | REUSE station_kit `fuel_canister` |
| L10_project_2 | cleared cargo apron with crates (future garage site, L27) | REUSE station_kit `cargo_crate` |

New art for Loom: 3 pieces (crew lean-to, lantern post, axe rack). Only the L6–L8 ones are post-Dec 11. Kaleb's security rule applies: no model binaries in the public repo.

## Test harness (all AT-W1 tests)

- **Headless:** `godot --headless --path HavenlineLevel1 --fixed-fps 60 -s res://tests/qa_w1_lNN_level.gd -- --seed=<113000+L> --fixture=<fixture>`. Scripts and fixtures are **TO-BUILD (Forge)**. Fixtures live in `HavenlineLevel1/tests/fixtures/w1_lNN_start_v18.json`, generated by running the previous level's script to its level-up and saving (so each one is reproducible from the one before).
- **Common headless pass clauses** (each level adds its own):
  - **H1 pads:** each pad accepts only its own JSON bill (stored integers), rejects other kinds and overpay; a part-paid pad keeps its remainder across a cold reload with no double debit or credit.
  - **H2 level-up:** `settlement.level` becomes L+1 only after every item in the level is paid **and** `served` has risen by the level's demand count with the frozen order sizes; the commit happens once; a second call returns false.
  - **H3 raid fixture (L2+):** the fixture forces `raid_warning` at simulation time t = 120 s (L2: right after the tower completes); the raid starts at t = 420 s with `raiders == 3` and `alphas == 1`; no `Clock.MAX_HP` site loses HP during the 300 s warning; after the raid, the next quiet gap drawn with the seed is in [2100, 3000] s; the level-up leaves the raid clock's remaining seconds unchanged.
  - **H4 save:** after process exit and load, `version == 18`, the level and every balance are unchanged.
  - **H5 pieces:** each paid pad's `visible_piece.id` exists in the camp layout with `visible == true` (state, not pixels), and survives the reload.
  - **H6 pledge:** no purchase, ad or SKU string is emitted, and `enter_next_level` does not read elapsed time.
  - **Evidence:** runtime SHA, this branch's SHA, sha256 of the JSON and fixture, seed, and the script's PASS/FAIL lines. The existing `qa_level1_completion.py` runner already binds a commit manifest and should be reused for this.
- **Fold7 (Galaxy Z Fold7, 1080×2520):** a QA build at the target SHA. Start from the named fixture (loaded with the debug-only fixture loader, TO-BUILD) or a fresh install. Record screen video and a per-frame frametime CSV from the first controllable frame `t0`.
  - **Common pass clauses:** level == L+1 at `t ≤` the 2× cap; **no frame > 50.000 ms once the player can move**; the share of frames over the **16.6667 ms** budget is reported (not waived, not a pass threshold); no purchase or ad prompt; every new pad piece present (logged state).
  - **Camera** for any still: the shipped field camera per `comparison_render_setup` in the #116 freeze: `field_opening`, orthographic, 13.0 m at zoom 1.0, offset (7, 11, 11), 1080×2520.
  - **Evidence:** the video and CSV sha256s, the build SHA, and the fixture sha256.
- **Visual judgements are gone as pass clauses.** L04, L06, L07 and L10 now pass on state; stills are captured as evidence against the named #116 references (path + sha256 on `compass/reference-freeze-2026-11-30` @ `6a5b0bd8`):
  - L04, L08 axes: `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/B-axe-upgrade.mp4`, sha256 `23e9bccc761ec627aa05d0d46849db51c27701842cf8b7ac987255472235af4e`
  - Level-up pads (all): `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/B-camp-purchase.mp4`, sha256 `140eedc57630289a93ebb6d18187802ac5c64ec206e2efee15d3f02116ebc760`
  - L06 second survivor identity: `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C2/front.png`, sha256 `f5169be8a00dc9a298d46f7497a3d5778ba9fab871217d16cacb1774754296fa`
  - The freeze has no conveyor or truck target, so L07 and L10 are state-only.

## Level detail and acceptance tests

### W1-L01: Light the hearth and build the working camp — target M1-Dec11
- **Items (CODE prices):** `center_hearth` 20w; `expansion_1` 12w+6s; `storage_wood` 10w; `storage_stone` 8w+6s; `storage_meat` 7w+5m; `expansion_2` 15w+10s; `orbit_upgrade` 6s+4m; `camp_cooker` 12w+8s; `saw_bench` 14w+6s; `survivor_plot` 8w. **Bill 106w/42s/9m (157).**
- **Prerequisites:** a fresh install. Order per `PREREQUISITES` (field_progression.gd:83-92, unchanged): hearth → expand camp → storehouse tiers → expand east → axes and cooker → saw.
- **Exit (F23, PROPOSED):** `ready_to_continue` when the 9 offers above are paid **and** rescued, `worker_deliveries > 0`, `served > 0`, `processed_wood > 0`. Dropped from 0.10.8 (field_settlement.gd:229-235): watchtower and quarry_drill (now L2), `processed_stone` (needs the drill), `owl_hits` (Q1). Saves that already reached level 2 under the old rule keep it.
- **Optional:** the owl (never billed, never required).
- **Raids:** none (no tower yet, FV1).
- **FTUE beats** (existing hint chain, field_settlement_loop.gd ~440-500; Forge drops the tower, drill and owl beats from the L1 chain): move and chop → "Build hearth" (20 wood, about 78 s at 15.4 b/min) → expand camp → storehouse → expand east → cook and serve the first customer → "Rescue survivor · 80 wood" → extra axes → saw → survivor delivers wood → Continue.
- **AT-W1-L01 headless** — `qa_w1_l01_level.gd` (TO-BUILD; extends `qa_level1_completion.gd`), seed 113001, fixture: empty profile. Pay the 10 items in prerequisite order. Pass iff: total debit exactly 106w/42s/9m; `ready_to_continue` false until the last exit item, then true, with `owl_hits == 0`; `quarry_drill` and `watchtower` offers are not open in L1; H2 (level 2 once; second call false); H4 (v18); no `raid_warning` or `raid_started` at any t in L1; H6.
- **AT-W1-L01 Fold7** — fresh install of the target SHA, no backup restore. Steps: 1) move, 2) chop until the hearth is funded, 3) buy items in order, 4) cook and serve 1 order, 5) rescue the survivor and let it deliver wood, 6) saw one plank, 7) Continue. Pass iff `level == 2` at `t ≤ 1344.0 s` (22.4 min) and the common clauses. Recorded, not pass clauses until Kaleb ratifies: first move or chop ≤ 10.000 s; hearth complete ≤ 90.000 s.

### W1-L02: Raise the watchtower and drill stone — M1-Dec11
- **Items:** `L2_project_1` 36w/28s/11m (log stack); `L2_project_2` 35w/27s/11m (stone pile); `quarry_drill` 10w+12s; `watchtower` 12w+10s. **Bill 93w/77s/22m (192).**
- **Prerequisites:** W1-L01 complete; saw (L1) for the drill; expansion_2 (L1) for the tower.
- **Raids:** the clock arms when the tower completes (FV1). First warning 1200 s later, normally in L3.
- **FTUE:** "Fund the works order" → "Build the drill" → "Raise the watchtower" → "Repair damaged buildings. **Repairs cost wood and stone by damage.**"
- **AT-W1-L02 headless** — `qa_w1_l02_level.gd`, seed 113002, fixture `w1_l02_start_v18.json`. H1–H6 with 2 demands [1,1]. Also: `processed_stone` rises after the drill; H3 runs with the warning forced at t = tower complete + 120 s; a site at 90% HP costs `ceil(0.35 × price × 0.1)`, one at 80% HP costs `ceil(0.35 × price × 0.2)`.
- **AT-W1-L02 Fold7** — fixture `w1_l02_start_v18.json` (or Continue from a passing L01). Steps: fund both pads, build the drill and tower, serve 2 orders, defend the forced raid. Pass iff `level == 3` at `t ≤ 1440.0 s` + common clauses.

### W1-L03: Stock the camp — M1-Dec11
- **Items:** `L3_project_1` 48w/37s/15m (drying rack); `L3_project_2` 47w/36s/15m (firewood ring). **Bill 95w/73s/30m (198).**
- **AT-W1-L03 headless** — `qa_w1_l03_level.gd`, seed 113003, fixture `w1_l03_start_v18.json`. H1–H6 with 3 demands [2,1,1]. The quiet gap is measured by advancing the **simulation** clock from raid end to the next warning: in [2100, 3000] s (FV2). Not attempted on device.
- **AT-W1-L03 Fold7** — fixture `w1_l03_start_v18.json`. Fund both pads, serve 3 orders, defend the forced raid. Pass iff `level == 4` at `t ≤ 1560.0 s` + common clauses.

### W1-L04: Planks and blocks; five axes — M1-Dec11
- **Items:** `L4_project_1` 47w/36s/15m/1pl/1bl (plank stack); `L4_project_2` same (block stack); `orbit_upgrade_5` 12s+4m. **Bill 94w/84s/34m/2pl/2bl (216).**
- **Prerequisites:** W1-L03 complete; `orbit_upgrade` (L1).
- **AT-W1-L04 headless** — `qa_w1_l04_level.gd` (reuses `qa_orbit.gd` helpers), seed 113004, fixture `w1_l04_start_v18.json` (axes 3, saw and drill owned). `orbit_upgrade_5` debits exactly 12 stone bundles + 4 meat bundles and sets the axe count to 5. Planks and blocks are drawn from stock once (stock before − bill = stock after; no second debit on reload). H1–H6 with 3 demands [2,1,1].
- **AT-W1-L04 Fold7** — fixture `w1_l04_start_v18.json`. Buy the axes, saw and drill the needed pieces, fund both pads, serve 3 orders. Pass iff logged `axes == 5` after the purchase, `level == 5` at `t ≤ 1836.0 s` + common clauses. Evidence: a still at the field camera 2 s after the upgrade, filed against `B-axe-upgrade.mp4` (sha256 above).

### W1-L05: Shore up the camp — M1-Dec11
- **Items:** `L5_project_1` 56w/42s/17m/3pl/2bl (palisade section); `L5_project_2` 55w/41s/17m/3pl/2bl (crate stack). **Bill 111w/83s/34m/6pl/4bl (238; rev 4.3, was 107/82 = 233).**
- **AT-W1-L05 headless** — `qa_w1_l05_level.gd`, seed 113005, fixture `w1_l05_start_v18.json`. Pay 20 wood bundles into `L5_project_1`, quit, reload: remainder exactly 36w/42s/17m/3pl/2bl, no credit to `L5_project_2`, no stock refund. Then H1–H6 with 3 demands [2,1,1].
- **AT-W1-L05 Fold7** — fixture `w1_l05_start_v18.json`. Pass iff `level == 6` at `t ≤ 1860.0 s` + common clauses.

### W1-L06: A second survivor — post-Dec11 (needs NS4)
- **Items:** `L6_project_1` 58w/44s/19m/5pl/3bl (lean-to, NEW art); `L6_project_2` 57w/44s/19m/4pl/3bl (work table); `survivor_recruit` 8w. **Bill 123w/88s/38m/9pl/6bl (264).**
- **AT-W1-L06 headless** — `qa_w1_l06_level.gd` (extends `qa_worker_jobs.gd` / `qa_crew_haul.gd`), seed 113006, fixture `w1_l06_start_v18.json` (one survivor rescued). Paying `survivor_recruit` creates a second survivor: distinct IDs, `hp > 0`, disjoint job slots; each delivery writes one receipt ID, and a second settle of that ID is rejected; both survive a reload. H1–H6 with 4 demands [2,2,1,1].
- **AT-W1-L06 Fold7** — fixture `w1_l06_start_v18.json`. Pass iff in some logged frame both survivor IDs have `job != idle`, `level == 7` at `t ≤ 1884.0 s` + common clauses. Evidence still vs C2 `front.png` (sha256 above).

### W1-L07: Automate meal service — post-Dec11
- **Items:** `L7_project_1` 61w/46s/20m/7pl/5bl (meal crates); `L7_project_2` 60w/46s/20m/6pl/4bl (lantern posts, NEW art); `meal_conveyor` 10w+6s. **Bill 131w/98s/40m/13pl/9bl (291).**
- **Prerequisites:** W1-L06 complete; `camp_cooker` (L1).
- **AT-W1-L07 headless** — `qa_w1_l07_level.gd` (reuses `qa_paid_conveyors.gd`, `qa_unattended_lines.gd`), seed 113007, fixture `w1_l07_start_v18.json`. After the belt purchase, with the player ≥ 6 m from cooker and counter and `held_meal == 0`, a meal's `line_progress` rises cooker → counter and `served` rises by 1 with one cash receipt; a second receipt for that order is rejected. H1–H6 with 4 demands [2,2,1,1].
- **AT-W1-L07 Fold7** — fixture `w1_l07_start_v18.json`. Pass iff `meal_conveyor` complete and logged `line_progress("meal")` rises over ≥ 60 consecutive frames, `level == 8` at `t ≤ 2100.0 s` + common clauses.

### W1-L08: Seven axes — post-Dec11
- **Items:** `L8_project_1` 60w/46s/20m/9pl/6bl (axe rack, NEW art); `L8_project_2` 60w/45s/20m/8pl/5bl (gate fittings); `orbit_upgrade_7` 12s+6m. **Bill 120w/103s/46m/17pl/11bl (297).**
- **Prerequisites (MD = JSON):** W1-L07 complete **and** `orbit_upgrade_5` owned (L4) (field_progression.gd:84).
- **AT-W1-L08 headless** — `qa_w1_l08_level.gd` (reuses `qa_orbit.gd`), seed 113008, fixture `w1_l08_start_v18.json`. `orbit_upgrade_7` debits exactly 12s+6m and sets the axe count to 7. H1–H6 with 4 demands [2,2,2,1].
- **AT-W1-L08 Fold7** — fixture `w1_l08_start_v18.json`. Pass iff logged `axes == 7`, `level == 9` at `t ≤ 2124.0 s` + common clauses.

### W1-L09: Connect storehouse supply — post-Dec11
- **Items:** `L9_project_1` 59w/45s/21m/10pl/7bl (storeyard bay); `L9_project_2` 59w/44s/20m/10pl/7bl (storehouse hatches); `supply_conveyors` 16w+12s. **Bill 134w/101s/41m/20pl/14bl (310).**
- **Prerequisites:** W1-L08 complete; cooker + storage_meat (L1).
- **AT-W1-L09 headless** — `qa_w1_l09_level.gd` (reuses `qa_unattended_lines.gd`, `qa_storage_stream.gd`), seed 113009, fixture `w1_l09_start_v18.json`. One stored wood bundle reaches the saw hopper with the player not carrying it. Disconnect the receiver: `line_load == 1`, progress frozen, stock unchanged; reconnect: the same bundle completes, the hopper rises by 1, no second debit. H1–H6 with 5 demands [2,2,2,2,1].
- **AT-W1-L09 Fold7** — fixture `w1_l09_start_v18.json`. Pass iff one unattended delivery is logged, `level == 10` at `t ≤ 2244.0 s` + common clauses.

### W1-L10: Fuel depot and cargo apron — post-Dec11
- **Items (T85 rev 7):** `L10_project_1` 79w/58s/20m/12pl/8bl (fuel rack); `L10_project_2` 79w/57s/20m/12pl/8bl (cargo apron). **Bill 158w/115s/40m/24pl/16bl (353)**, unchanged. The garage + truck bundles (18w+12s + 24w+16s) are folded in at +21w+14s per project; both unlock at campaign level 27.
- **Prerequisites:** W1-L09 complete.
- **AT-W1-L10 headless** — `qa_w1_l10_level.gd`, seed 113010, fixture `w1_l10_start_v18.json` (both belts owned). Each project debits exactly its bill and spawns its visible piece; no garage or truck offer is open at L10 (offer gate `TRUCK_UNLOCK_LEVEL` 27); a v17-migrated save that already owns a truck keeps it. H1–H6 with 5 demands [2,2,2,2,1]; `level == 11`.
- **AT-W1-L10 Fold7** — fixture `w1_l10_start_v18.json`. Steps: pay both project pads, serve the 5 demands. Pass iff both pieces are visible, no garage/truck offer is shown, `level == 11` at `t ≤ 2496.0 s` + common clauses.

## Cross-level checks

| ID | Script | Target | Pass iff |
|---|---|---|---|
| **V1 data** | `Data/levels/verify_world1_l01_l10.py` | none (data) | 10 PASS level lines; guards G-rise (bill, wood-eq, p50 and model minutes strictly rise), G-pet (no pet in any bill), G-owl (no owl in the L1 exit), G-truck (garage/truck not in any L1–L10 item, unlock or end state; `rules.truck_first_level` 27, T85 rev 7), G-units; `RESULT: PASS` |
| **V2 pledge** | `qa_w1_pledge_scan.gd` (TO-BUILD) | M1-Dec11 | every pad title, HUD string and prompt in L1–L10 has no IAP, ad or SKU token; `enter_next_level` reads no elapsed time |
| **V3 $0** | Fold7 chain of the 10 Fold7 tests | both | each level within its cap, frametime logged, zero spend in the receipt log; then reaches W1-L11 |
| **V4 raids** | `qa_w1_raid_soak.gd` (TO-BUILD; extends `qa_camp_raid.gd`), seed 113100 | M1-Dec11 | simulation-clock soak L1 → L5 (L1 → L10 post-Dec 11): no raid before the tower is built; every raid 3 / 1; every quiet gap in [2100, 3000] s; level-ups never reset the clock |
| **V5 repair/rebuy** | `qa_w1_repair_rebuy.gd` (TO-BUILD) | M1-Dec11 | any damage costs: 5% missing costs `ceil(0.35 × level price × 0.05)` (never 0 for a damaged item); 20% missing costs `ceil(0.35 × level price × 0.2)`; a destroyed cooker rebuys at 12w+8s |
| **V6 save v17 → v18** | `qa_w1_save_v17_to_v18.gd` (TO-BUILD; extends `qa_field_save.gd`) | M1-Dec11 | a v17 save at level 1 mid-route and one at level 2 (old exit, owl_hits > 0, automated truck quote) load as v18 with level, balances, receipts and truck quote unchanged (a save that already owns a truck keeps it, T85 rev 7); v18 accepts levels 3–11; a v18 save never loads into a v17 build silently |

## Existing `qa_*` suite (0.10.8 @301f835a): reuse, extend or update

| Existing test | Action |
|---|---|
| `qa_level1_completion.gd` (+ `.py` runner) | **UPDATE** for F23: `ORDER` drops `watchtower`, `EQUIPMENT` drops `quarry_drill`; no `owl_hits` or `processed_stone` requirement; keep the "old save already at level 2" case. `qa_w1_l01_level.gd` extends it and reuses the `.py` commit-manifest runner for evidence. |
| `qa_truck_quotes.gd` | **UPDATE** (Forge, T85 rev 7): new builds quote 32 metal + 24 fuel + 24 rubber + 12 coal at L27; keep the stored-quote case for old saves. Not an L1–L10 test any more. |
| `qa_camp_raid.gd` | **UPDATE** for FV1/FV2 (arm on tower complete; gaps 2100/3000). Keep the 1200 s first warning and the no-hit-during-warning checks; V4 extends it. |
| `qa_build_offer_route.gd` | **UPDATE** (likely) for the new L1 offer list. |
| `qa_field_save.gd` | **UPDATE** for v18; V6 extends it. |
| `qa_snow_truck.gd` | **UPDATE** (Forge, T85 rev 7): the L10 fixture checks move to an L27/L28 fixture; not an L1–L10 test any more. |
| `qa_orbit.gd` | REUSE (L04, L08). |
| `qa_paid_conveyors.gd`, `qa_unattended_lines.gd`, `qa_storage_stream.gd` | REUSE (L07, L09). |
| `qa_worker_jobs.gd`, `qa_autonomous_worker.gd`, `qa_crew_haul.gd`, `qa_field_hearth.gd` | REUSE (L01 survivor and hearth); L06 extends for NS4. |
| `qa_field_context.gd` | unchanged (desktop p95 budget; not the Fold7 frame rule). |

## Warden's review: status per test

| Level | Test | Script / procedure | Warden (e5f3daed) | Now |
|---|---|---|---|---|
| L01 | headless | `qa_w1_l01_level.gd` (extends qa_level1_completion) | PARTIAL | fixed: script, seed, fps, fixture, frozen bill (Q1 closed), no-raid-in-L1, v18, extend not fork |
| L01 | Fold7 | fresh install, 7 steps, 1344.0 s | PARTIAL | fixed: steps, recording, frame rule; 10 s / 90 s kept as recorded until Kaleb ratifies |
| L02 | headless | `qa_w1_l02_level.gd` | PARTIAL | fixed: fixture, raid fixture, frozen demands, "damage" = `Clock.MAX_HP` sites, every repair costs (no free threshold) |
| L02 | Fold7 | fixture, 1440.0 s | PARTIAL | fixed |
| L03 | headless | `qa_w1_l03_level.gd` | PARTIAL | fixed: gap on simulation clock; level-up asserted |
| L03 | Fold7 | fixture, 1560.0 s | PARTIAL | fixed; no gap on device |
| L04 | headless | `qa_w1_l04_level.gd` | PARTIAL | fixed: axe count field, single debit, level-up |
| L04 | Fold7 | fixture, 1836.0 s | NOT TESTABLE | fixed: state `axes == 5`; still vs B-axe-upgrade.mp4 as evidence |
| L05 | headless | `qa_w1_l05_level.gd` | PARTIAL | fixed: exact interrupted-payment steps, level-up |
| L05 | Fold7 | fixture, 1860.0 s | PARTIAL | fixed |
| L06 | headless | `qa_w1_l06_level.gd` | PARTIAL | fixed in spec; blocked on NS4 (post-Dec 11) |
| L06 | Fold7 | fixture, 1884.0 s | NOT TESTABLE | fixed: `job != idle` for both IDs in one frame |
| L07 | headless | `qa_w1_l07_level.gd` | PARTIAL | fixed: `line_progress`, receipt once, level-up |
| L07 | Fold7 | fixture, 2100.0 s | NOT TESTABLE | fixed: logged `line_progress` over 60 frames |
| L08 | headless | `qa_w1_l08_level.gd` | PARTIAL | fixed: MD/JSON prerequisite agree, level-up |
| L08 | Fold7 | fixture, 2124.0 s | PARTIAL | fixed: `axes == 7` from state |
| L09 | headless | `qa_w1_l09_level.gd` | PARTIAL | fixed: item, hopper, block/resume observables |
| L09 | Fold7 | fixture, 2244.0 s | PARTIAL | fixed |
| L10 | headless | `qa_w1_l10_level.gd` | PARTIAL | rev 4.5: projects only; no garage/truck offer at L10 (truck at L27) |
| L10 | Fold7 | fixture, 2496.0 s | PARTIAL | rev 4.5: drive route removed with the truck move |

MD/JSON mismatches: L08 prerequisite now agrees; `camp_state_during_level` split into `start_state` / `end_state`; repair rule is the same in both files (every repair costs; no free threshold); owl resolved by Q1 (not in any bill or exit); `raid.armed` is now machine-readable (`armed_at_start` + `arms_when`). Units are stated per kind.

Every result is still blocked on its target build existing: no AT-W1 test can be scored on 0.10.8 except V1.

## Conflicts (unchanged from e5f3daed except where noted)

1. The earlier T12 PSV spreads the opening across slots 1–11; T85 puts it in L1. *Resolution:* those slots are L1 FTUE beats.
2. The PSV puts the supply belt at slot 13 and garage/truck at 16–17; T85 rev 4 put them at L9 and L10; T85 rev 7 moves garage/truck to L27. *Resolution:* follow T85.
3. The PSV keeps multiple survivors until slot 44; T85 adds the second at L6. *Resolution:* follow T85; NS4 is post-Dec 11.
4. The PSV has no works-order levels. *Resolution:* Q4 closed; each pad adds a piece.
5. Old 100-level outcomes put fishing, crops, dog and owl in L1–10. *Resolution:* none are; the owl is an optional L1 pet.
6. The cadence blueprint wants visible hooks at x3/x6/x9. *Resolution:* L3 drying rack/firewood ring, L6 survivor, L9 belts; L10 is ordinary.
7. T12 FROZEN_SCOPE IDs `t12.level.NNN`. *Resolution:* superseded by `world_01` + local level; save mapping is T14's.
8. The Level 100 ending. *Resolution:* removed; World 1 loops (#114).
9. Old policy: three active pets and free restoration. *Resolution:* pets optional; every repair costs (Kaleb: no free repair).
10. Build 13 put garage/truck in L41–50. *Resolution:* L27 per T85 rev 7 and Kaleb's Dec 2 decision (was L10 in rev 4).
11. **New:** T85 rev 4 moved expansion_2 to L2, which the code cannot do. *Resolution:* rev 4.1 above; T85 needs a matching patch.

## Open items

- **Kaleb (through Alfred):** (a) watchtower in L2: DECIDED ("Yes, watchtower in Level 2"); (b) ratify or drop the L1 "first action ≤ 10 s, hearth ≤ 90 s" targets; (c) confirm "much later" = a later level (T85's reading).
- **Alfred:** L6–L10 after Dec 11 (Forge estimate).
- **Compass/T85:** patch the economy doc and CSV to rev 4.2 for L1–L2 (L3–L10 = rev 4).
