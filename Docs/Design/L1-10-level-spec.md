# World 1, Levels 1–10: level spec for the Dec 11 M1 build

Owner: Compass (design). Status: **draft for Forge and Warden**. This is doc and data only: no engine code, nothing wired to the runtime.
Data: [`Data/levels/world1_l01_l10.json`](../../Data/levels/world1_l01_l10.json). Check it against T85 with `Data/levels/verify_world1_l01_l10.py` (step V1 below).

## Sources

| Source | Branch | SHA | Files read |
|---|---|---|---|
| Economy (bills, minutes, raids, demands) | `compass/t85-economy-2026-11-30` | `959c1c4296f83838fb7d6e2beb3a12328c3b3c58` | `Docs/Design/T85-world1-economy-model.md`, `sim/economy_w1.json`, `sim/economy_w1_levels.csv`, `sim/economy_sim.py` (`Model._level`) |
| Game code, 0.10.8 | `alfred/t10-0108-save-regress-2026-11-30` | `301f835a2065b4cc3567e27859ebca6859205a04` | `HavenlineLevel1/` field_progression, field_settlement, field_settlement_loop, field_inventory, field_crew, field_market, field_raid_director, field_raid_wave, field_map_data |
| Base | `main` | `172d3b56efe86f0c3c1436f2428781d43639f0da` | this branch's base |
| 10×50 contract (IDs, bands) | `art/world1-upgrades-50-levels-2026-11-28` | `1e04d0dee0367c0dcfbb222047de7b7ef6b6b0ee` | `Docs/Production/WorldProgression/2026-11-28-10x50/WORLD_PROGRESSION_CONTRACT.json`, `CURRENT_WORLD_PLAN.md` |
| Earlier T12 sequence (conflicts only) | `alfred/t12-10x50-preflight` | `f41d6b9daaed40fdcd161956567b1615ec911122` | `Docs/QA/Beta-T12-Progression-10x50/world1-proposed-sequence.psv`, `World1-fact-audit/facts.psv`, `World1-native-bills/` |
| Older 100-level docs (conflicts only) | `main` | `172d3b56` (the same files exist unchanged since `a4e643ae`) | `Docs/Production/T12/FROZEN_SCOPE.md`, `T12/LEVEL_CADENCE_BLUEPRINT.md`, `T12/LEVEL_1_100_MATRIX.json`, `Completeness/2026-11-27/PROGRESSION_ECONOMY_GAPS.md`, `HAVENLINE_BUILD_PLAN_V2.md` |

## Ground rules

- **Level IDs.** Each level is `world_id` + `local_level`, the key fields in the 10×50 contract. The code already names the world `"world_01"` (field_map_data.gd:3). The display and lookup key is `W1-L01` … `W1-L10`. The contract leaves the display format open, so `W1-Lnn` is Compass's choice. Campaign ordinal = `(world − 1) × 50 + local_level`.
- **Numbers.** Every bill, minute, raid size and demand count below comes from T85 rev 3. Building prices are the code's offers (field_progression.gd:13-18, :116, :118-129). Anything T85 doesn't define is marked **TBD (Forge)**. No caps, prices or stats are invented here.
- **Units.** Bills are in bundles, and 1 bundle = 10 raw units (field_progression.gd:114). Planks and blocks are 1 wood or 1 stone each through the saw or drill (T85 §3b).
- **Pledge.** There are no energy walls and no pay-to-skip. No level reads purchases, and the economy has no spend input (T85 §1, E9). The only purchases are T88's four cosmetics, and none of them is part of L1–10 gameplay. L1–10 can be completed at $0.
- **World 1 is a looping sandbox.** L10 is an ordinary level-up, not a region exit or a finale.
- **Raids (all levels).**
  - No raid until the watchtower has been built (Kaleb's World 1 raid gate). 0.10.8 arms the raid clock when the tower *offer opens* (field_raid_wave.gd:105), so this needs Forge change **FV1**.
  - The first warning comes 1200 s after the tower is built (field_raid_director.gd:5), and every warning lasts 300 s.
  - The quiet gap between raids is 2100–3000 s. The code today uses 2400/3300 (field_raid_director.gd:6-7), so this is Forge change **FV2**.
  - L1–10 raids have 3 raiders, including 1 alpha, against a 26 HP gate. This is the FTUE grace and is pending Kaleb's K4. The code goes to 4 raiders after the first raid (field_raid_wave.gd:91), so keeping 3 is Forge change **FV3**.
- **Level time limit.** A level fails its time check if it takes more than 2× its modelled minutes (T85 §2).

## New systems (needed before L2 can exist)

| ID | System | Used by | Today in 0.10.8 |
|---|---|---|---|
| **NS1** | Level progression past Level 2: a level counter, a level loader for this JSON, and a one-time level-up commit | L2–L10 | `enter_next_level` only allows 1 → 2 (field_settlement_loop.gd:391-394). There is no `data/` folder in HavenlineLevel1 and no level loader. T85 TBD-F2. |
| **NS2** | Level-bill project pads that take multi-type bills, including planks and blocks from stock | L2–L10 | Offers are wood/stone/meat only (field_progression.gd:118-129). Planks and blocks are displayed (`price_text`, :151) and stocked (`hand_products`), but nothing is paid with them. T85 TBD-F22. |
| **NS3** | Customer demand count and size per level | L2–L10 | 0.10.8 has a meal/planks/blocks market (field_market.gd:4-7), but no per-level count. T85 TBD-F9. |
| **NS4** | A second survivor working at the same time as the first | L6 | There is one survivor (`settlement.rescued`, field_settlement.gd:30). T85 TBD-F10. |

The JSON path `Data/levels/world1_l01_l10.json` is the path from the brief. No loader exists at 301f835a, so Forge picks the `res://` location when building NS1.

## Per-level summary

The modelled minutes are T85's calibrated model. p50 and p90 come from T85's 200-run sim. Together, L1–10 model 152.2 min, about 2.5 h, inside T85's 2–3 h target for the band.

| Level | Goal (what the player sees) | Unlocks | Bill (bundles) | Model / p90 min | Demands × goods | Raid state | FTUE | New system |
|---|---|---|---|---|---|---|---|---|
| W1-L01 | Light the hearth and build the working camp | hearth, expand camp, storehouse ×3 tiers, expand east, watchtower, 3 axes, cooker, saw, drill, first survivor; owl roost (code) | 128 wood, 64 stone, 9 meat | 13.7 / 13.7 | 1 × 1 | None until the watchtower is built, then the clock arms (first warning ≥ 1200 s later, normally in L2) | Yes | N (needs FV1) |
| W1-L02 | First camp works order | 2 works orders | 89 wood, 69 stone, 28 meat | 12.0 / 12.0 | 2 × 1 | Armed; first raid: 3 raiders, 1 alpha, gate 26 HP | Yes | Y: NS1-3 |
| W1-L03 | Second camp works order | 2 works orders | 85 wood, 65 stone, 27 meat | 12.5 / 13.0 | 3 × 1 | Armed; 3 / 1; quiet gap 2100–3000 s | Yes | Y: NS1-3 |
| W1-L04 | Planks and blocks enter the bill; five axes | `orbit_upgrade_5` (3 → 5 axes) + 2 works orders | 65 wood, 60 stone, 28 meat, 20 planks, 14 blocks | 13.7 / 13.8 | 3 × 1 | Armed; 3 / 1 | — | Y: NS1-3 |
| W1-L05 | Processed-goods works order | 2 works orders | 77 wood, 57 stone, 29 meat, 24 planks, 16 blocks | 14.5 / 14.5 | 3 × 1 | Armed; 3 / 1 | — | Y: NS1-3 |
| W1-L06 | A second survivor joins the crew | `survivor_recruit` (8 wood) + 2 works orders | 95 wood, 64 stone, 32 meat, 27 planks, 18 blocks | 15.5 / 15.7 | 4 × 1 | Armed; 3 / 1 | — | Y: NS1-4 |
| W1-L07 | Automate meal service | `meal_conveyor` (10 wood, 6 stone) + 2 works orders | 104 wood, 75 stone, 35 meat, 30 planks, 20 blocks | 16.2 / 16.5 | 4 × 1 | Armed; 3 / 1 | — | Y: NS1-3 |
| W1-L08 | Seven axes | `orbit_upgrade_7` (5 → 7 axes) + 2 works orders | 97 wood, 84 stone, 42 meat, 31 planks, 21 blocks | 17.5 / 17.5 | 4 × 1 | Armed; 3 / 1 | — | Y: NS1-3 |
| W1-L09 | Connect storehouse supply | `supply_conveyors` (16 wood, 12 stone) + 2 works orders | 115 wood, 85 stone, 36 meat, 31 planks, 21 blocks | 17.8 / 18.3 | 5 × 1 | Armed; 3 / 1 | — | Y: NS1-3 |
| W1-L10 | Garage and snow truck | `snow_garage` (18 wood, 12 stone), `snow_truck` (24 wood, 16 stone) + 2 works orders | 136 wood, 97 stone, 35 meat, 30 planks, 20 blocks | 18.8 / 19.3 | 5 × 1 | Armed; 3 / 1; truck blades can cut raiding wolves (VC02) | — | Y: NS1-3 (+ FV4) |

**Difficulty from level to level.** Modelled minutes rise every level from L2 to L10 (12.0 → 18.8), demand counts never fall (2 → 5), and the two processed types arrive at L4. The raw bill rises every level from L3 to L10 (177 → 318 raw bundles). There are two dips:
- L1 → L2 (201 → 186): L1 contains the whole tutorial build-out.
- L2 → L3 (186 → 177): the raw bill drops while time still rises (12.0 → 12.5), because L3 has 3 demands to L2's 2.

T85's DC guards compare whole bands, not single levels, so these dips are allowed. See **Q3** below.

## Level detail

The items on each level's bill are in the JSON (`levels[].items`). Every works order (`Ln_project_k`) is a T85 time-budget bill, with the bill split evenly across 2 orders.

### W1-L01: Light the hearth and build the working camp
- **Outcome:** a warm, expanded camp with a three-tier storehouse, a cooker, saw and drill, a watchtower, 3 orbiting axes, a rescued survivor making wood deliveries, a first meal sold at the north counter, and the Continue button.
- **Unlocks (all of these exist in 0.10.8):** `center_hearth` 20w; `expansion_1` 12w+6s; `storage_wood` 10w; `storage_stone` 8w+6s; `storage_meat` 7w+5m; `expansion_2` 15w+10s; `watchtower` 12w+10s; `orbit_upgrade` 6s+4m; `camp_cooker` 12w+8s; `saw_bench` 14w+6s; `quarry_drill` 10w+12s; `survivor_plot` 8w (field_progression.gd:116, :118-129).
- **Bill:** 128 wood, 64 stone, 9 meat (T85 L1 = the code offers).
- **Prerequisites:** a fresh profile at SAVE_VERSION 17 (field_inventory.gd:21). Purchase order follows `PREREQUISITES` (field_progression.gd:83-92): hearth → expand camp → storehouse tiers → expand east → tower, axes and cooker → saw → drill.
- **Exit:** `ready_to_continue` (field_settlement.gd:229-234) requires the 11 offers, plus rescued, worker_deliveries > 0, served > 0, processed wood and stone > 0, **and owl_hits > 0**. Then the player presses Continue.
- **Code delta:** the owl costs 6 meat bundles (`OWL_MEAT`, field_crew.gd:5) and is required by the exit check, but T85's L1 bill leaves it out. So the real meat cost in 0.10.8 is 15, not 9. See **Q1**.
- **Raid state:** none until the watchtower is built (FV1). The first warning comes ≥ 1200 s after that. At 13.7 modelled minutes (822 s), L1 normally ends before the first warning.
- **FTUE beats.** These use the existing hint chain (field_settlement_loop.gd ~440-500) and HUD objective order (field_hud_objective.gd:15-25).
  1. Move and chop (the axe orbits automatically).
  2. "Build hearth": 20 wood. T85 hand rate with 1 axe is 15.4 b/min, about 78 s of gathering.
  3. Expand camp → build the storehouse.
  4. Hunt meat, then cook and stock the north counter, and serve the first customer.
  5. "Rescue survivor · 80 wood at the southwest plot".
  6. Tower and extra axes → saw → drill.
  7. "Befriend the owl" → "Meet a wolf outside camp with your owl".
  8. "Let the survivor deliver wood to the storehouse".
  9. Continue.

  The targets *first action < 10 s* and *hearth funded < 90 s* come from Alfred's earlier brief, not from Kaleb (PROPOSED). The T85 model's ~78 s fits inside 90 s.
- **Acceptance AT-W1-L01:**
  - **Headless.** Start a fresh v17 profile through the build-order route and pay every offer once. Pass if all of these hold:
    - the total debit is exactly 128w/64s/9m, plus 6m for the owl while Q1 is open;
    - `ready_to_continue` becomes true only after the last receipt;
    - `enter_next_level` sets level 2 exactly once;
    - a second call returns false;
    - a cold reload keeps level 2 and the balances;
    - no `raid_warning` event fires before `watchtower` completes (FV1).
  - **Fold7.** From a fresh install: the first move or chop is within 10 s; the hearth is funded within 90 s; Continue is reached within 27.4 min (2 × 13.7).

### W1-L02: First camp works order (FTUE)
- **Outcome:** the player funds two works-order pads and serves 2 customers, and the level goes up. **What the orders visibly build is open (Q4).**
- **Unlocks:** works orders 1 and 2: 45w+35s+14m and 44w+34s+14m.
- **Bill:** 89 wood, 69 stone, 28 meat. Prerequisite: W1-L01 complete.
- **Raid state:** armed. The first raid normally lands in this level: 3 raiders, 1 alpha, gate 26 HP.
- **FTUE beats (new prompt text, NS1 scope; draft copy):**
  - "Level 2: fund the camp works orders."
  - On the first warning: "Wolves heading for <camp> in 5:00. Get back and defend". This uses the existing 300 s warning with sound and a visible muted cue.
  - After the raid: "Repair damaged buildings. Small damage is free".
- **Acceptance AT-W1-L02:**
  - **Headless.** Pass if each pad accepts only its own bill, exactly. A part-paid pad keeps its contribution across a cold reload. The level goes up once, only after both pads are paid and 2 demands are served. The first raid spawns 3 raiders, of which exactly 1 is an alpha. No site takes damage before the 300 s warning ends.
  - **Fold7.** The level completes in ≤ 24.0 min.

### W1-L03: Second camp works order (FTUE)
- **Unlocks:** works orders 43w+33s+14m and 42w+32s+13m.
- **Bill:** 85 wood, 65 stone, 27 meat. Demands: 3 × 1.
- **Raid:** 3 / 1. The quiet gap after the previous raid is 2100–3000 s (FV2).
- **FTUE beat:** "Serve 3 customers this level"; then "Tip: the survivor brings wood while you hunt". The FTUE ends here.
- **Acceptance AT-W1-L03:**
  - **Headless.** Pass if the L1–3 bills contain no planks or blocks. The measured quiet gap between consecutive raids falls in [2100, 3000] s. The level goes up only after 3 served demands.
  - **Fold7.** The level completes in ≤ 25.0 min.

### W1-L04: Planks and blocks; five axes
- **Unlocks:** `orbit_upgrade_5` (12s+4m, field_progression.gd:13-18) takes the orbit from 3 to 5 axes. Planks and blocks enter bills from this level. Works orders: 33w+24s+12m+10pl+7bl and 32w+24s+12m+10pl+7bl.
- **Bill:** 65 wood, 60 stone, 28 meat, 20 planks, 14 blocks.
- **Prerequisites:** W1-L03; `orbit_upgrade` owned; saw and drill owned (L1).
- **Raid:** 3 / 1.
- **Acceptance AT-W1-L04:**
  - **Headless.** Pass if buying `orbit_upgrade_5` debits exactly 12s+4m and gives 5 orbiting tools. The works pads accept planks and blocks drawn from stock, debited once each (NS2).
  - **Fold7.** 5 axes are visible. The level completes in ≤ 27.4 min.

### W1-L05: Processed-goods works order
- **Bill:** 77 wood, 57 stone, 29 meat, 24 planks, 16 blocks (orders 39/29/15/12/8 and 38/28/14/12/8).
- **Raid:** 3 / 1. Demands: 3 × 1.
- **Acceptance AT-W1-L05:**
  - **Headless.** Pass if the bill is debited exactly and survives an interrupted payment plus cold reload with no duplicate credit.
  - **Fold7.** The level completes in ≤ 29.0 min.

### W1-L06: A second survivor joins
- **Unlocks:** `survivor_recruit`, 8 wood (= `SURVIVOR_BUNDLES`, field_progression.gd:116), **NS4**. Works orders: 44/32/16/14/9 and 43/32/16/13/9.
- **Bill:** 95 wood, 64 stone, 32 meat, 27 planks, 18 blocks.
- **Prerequisites:** W1-L05; the first survivor rescued.
- **Raid:** 3 / 1. Demands: 4 × 1.
- **Acceptance AT-W1-L06:**
  - **Headless.** Pass if two distinct living survivors exist, each claims a different job with no shared reservation, and both delivery receipts settle once. After a cold reload both survivors remain.
  - **Fold7.** Both survivors are seen working at the same time. The level completes in ≤ 31.0 min.

### W1-L07: Automate meal service
- **Unlocks:** `meal_conveyor`, 10w+6s (exists). Works orders: 47/35/18/15/10 and 47/34/17/15/10.
- **Bill:** 104 wood, 75 stone, 35 meat, 30 planks, 20 blocks.
- **Prerequisites:** W1-L06; cooker owned.
- **Raid:** 3 / 1. Demands: 4 × 1.
- **Acceptance AT-W1-L07:**
  - **Headless.** Pass if, after purchase, a meal travels from the cooker to the counter with no player carry, and one served demand banks one payment.
  - **Fold7.** The belt is visible and moving. The level completes in ≤ 32.4 min.

### W1-L08: Seven axes
- **Unlocks:** `orbit_upgrade_7`, 12s+6m (5 → 7 axes). Works orders: 49/36/18/16/11 and 48/36/18/15/10.
- **Bill:** 97 wood, 84 stone, 42 meat, 31 planks, 21 blocks.
- **Prerequisite:** W1-L07.
- **Raid:** 3 / 1. Demands: 4 × 1.
- **Acceptance AT-W1-L08:**
  - **Headless.** Pass if the debit is exactly 12s+6m and gives 7 orbiting tools.
  - **Fold7.** The level completes in ≤ 35.0 min.

### W1-L09: Connect storehouse supply
- **Unlocks:** `supply_conveyors`, 16w+12s (exists). Works orders: 50/37/18/16/11 and 49/36/18/15/10.
- **Bill:** 115 wood, 85 stone, 36 meat, 31 planks, 21 blocks.
- **Prerequisites:** W1-L08; cooker and advanced storehouse owned.
- **Raid:** 3 / 1. Demands: 5 × 1.
- **Acceptance AT-W1-L09:**
  - **Headless.** Pass if one warehouse item reaches a machine hopper unattended, and a blocked receiver holds the load and then resumes with no loss.
  - **Fold7.** The level completes in ≤ 35.6 min.

### W1-L10: Garage and snow truck
- **Unlocks:** `snow_garage` 18w+12s, then `snow_truck` 24w+16s (both exist). The garage door replaces a fence section, and both walk gates stay. Works orders: 47/35/18/15/10 and 47/34/17/15/10.
- **Bill:** 136 wood, 97 stone, 35 meat, 30 planks, 20 blocks.
- **Prerequisites:** W1-L09; east expansion and advanced storehouse owned; garage before truck.
- **Code delta (FV4):** both conveyors are bought before the garage (L7, L9), so 0.10.8 quotes the truck at 30w+20s (`TRUCK_AUTOMATION_INCREMENT`, field_inventory.gd:29, :233-246). T85 bills 24w+16s. See **Q2**.
- **Raid:** 3 / 1. The truck blades may cut raiding wolves (VC02). Demands: 5 × 1.
- **The level-up is ordinary.** Play continues into L11, with no region exit.
- **Acceptance AT-W1-L10:**
  - **Headless.** Pass if:
    - the garage and truck debit exactly what the JSON says, which FV4 must make true;
    - parking moves the cargo to the storehouse exactly once;
    - both walk gates stay passable;
    - the level counter goes to 11, and a cold reload keeps it.
  - **Fold7.** The player drives out and back, and the level completes in ≤ 37.6 min.

## Checks across L1–10 (Warden)

- **V1 (data matches T85):** `git show 959c1c4296f83838fb7d6e2beb3a12328c3b3c58:sim/economy_w1_levels.csv > /tmp/t85.csv && python3 Data/levels/verify_world1_l01_l10.py /tmp/t85.csv` → 10 PASS lines and `RESULT: PASS`. Recorded: PASS.
- **V2 (pledge):** no level, pad or prompt offers a purchase, and no timer gates a level-up.
- **V3 ($0):** a no-spend profile reaches W1-L11 on the Fold7. Full human no-spend runs continue afterward (Kaleb Q5).
- **V4 (raids):** across L2–10, every raid has 3 raiders including 1 alpha. Every quiet gap falls in [2100, 3000] s. No raid happens before the watchtower is built.

## TBD (Forge)

- **NS1–NS4** above (T85 TBD-F2, F22, F9, F10).
- **FV1–FV4** value and logic changes (FV3 waits on K4; FV4 waits on Q2).
- A headless QA script for AT-W1-L01..L10. The name and location are Forge's call.
- The `res://` location of the level data the loader reads.
- The visible payoff for the works-order pads (Q4). Equipment level prices are T85 TBD-F8 (COM-2 is paused).
- Measured gather rates, walk overhead and meat rate (T85 TBD-F1, F11). Until they exist, the time checks rest on T85's model.
- The customer arrival interval, which T85 proposes at 70 s (TBD-F9).
- A cash sink or "score only" (TBD-F7). Cash buys nothing in L1–10.

## Conflicts

**With the earlier T12 sequence** (`world1-proposed-sequence.psv` @ `f41d6b9d`, the basis of the paused COM-3 draft; that draft file was never written to disk):
1. **The PSV spreads the opening across slots 1–11, but T85 puts all of it in L1.** Hearth, expansions, storehouse tiers, cooker, counter sale, rescue, saw and drill are PSV slots 1–11, and the watchtower is slot 31. T85 L1 = the code's `ready_to_continue` set. *Resolution:* treat PSV slots 1–11 as L1 FTUE beats, not levels.
2. **The PSV puts the supply conveyor at slot 13 and garage/truck at 16–17. T85 puts them at L9 and L10, and the meal conveyor at L7.** *Resolution:* follow T85.
3. **The PSV keeps multiple survivors to slot 44 (NEEDS_SYSTEM). T85 adds the second survivor at L6.** *Resolution:* follow T85, and flag NS4 as M1 risk.
4. **The PSV has no works-order levels.** L2, L3 and L5 have no named outcome, which conflicts with contract WP05 (every level needs a useful payoff). *Resolution:* Q4.

**With the older 100-level docs** (`main` @ `172d3b56`):

5. **Old outcomes put other content in L1–10.** `PROGRESSION_ECONOMY_GAPS.md` puts fishing at L7, crops/bread at L8, a forest link at L10, the guardian dog at L4 and the owl at L5. *Resolution:* none of these is in L1–10. The owl is in L1 (code), and fishing, crops, the dog and the gray wolf are deferred to later World 1 bands.
6. **The cadence blueprint expects a visible hook at x3/x6/x9 and a major milestone at x0.** In L1–10, L6 (second survivor), L9 (supply belt) and L10 (truck) are visible. L3 is visible only through Q4. *Resolution:* L10 is an ordinary level-up under the looping-sandbox ruling, and Q4 gives L3 a visible payoff.
7. **T12 FROZEN_SCOPE has Level 1 "intrinsic-ready" with `t12.level.NNN` IDs.** Here, L1 has a real exit check, and the IDs are `world_01` + local level. *Resolution:* this spec supersedes those for World 1. Old IDs stay as history, and save mapping is T14's.
8. **The old build plan and T32 assume Level 1–100 with the Level 100 ending.** That ending is removed and World 1 loops. The T32 rename to "World 1 L1–50" is in the 10×50 package, not on main yet. *Resolution:* #114.
9. **Old policy has three active field pets and free restoration.** Here L1–10 has the owl only, repairs cost wood and stone by damage, and destroyed items are rebought at the Level 1 price (Kaleb). *Resolution:* the Kaleb rulings win.
10. **The Build 13 raid proposal has a 40–55 min repeat; Build 13 World-Progression puts garage and truck in L41–50.** Kaleb's rulings are a 2100–3000 s quiet gap, and T85 puts garage and truck at L10. *Resolution:* follow Kaleb and T85.

## Questions for Kaleb (through Alfred)

- **Q1. Is the owl required to finish L1?** 0.10.8 needs an owl hit (6 meat), but T85's bill leaves it out. **Recommend:** keep the owl roost in L1 as optional and drop `owl_hits` from the new L1 exit. That keeps the T85 bill and avoids a mandatory pet (T12 sequence review). The alternative is to keep it required and add 6 meat to the L1 bill in T85 rev 3.1.
- **Q2. Truck price at L10.** The code charges 6 more wood and 4 more stone when both conveyors come before the garage, and T85's order always triggers that. **Recommend:** remove the premium for new purchases and keep quotes already locked in old saves, so L10 costs 24w+16s as modelled.
- **Q3. "Harder every level".** Time and demands rise every level from L2. The bill size dips at L2 and L3 because L1 holds the whole tutorial. **Recommend:** accept it. The alternative is a T85 retune so the bill also never drops.
- **Q4. What do the L2–L10 works orders build?** **Recommend:** for Dec 11, plain works-order pads that level you up, each adding a visible stockpile or camp piece. Bind them to real equipment level-ups once T11 (COM-2) resumes. The alternative is to hold L2, L3 and L5 until T11 is designed.
- **K4 (already open):** keep L1–10 raids at 3 wolves with 1 alpha. **Recommend:** yes.
