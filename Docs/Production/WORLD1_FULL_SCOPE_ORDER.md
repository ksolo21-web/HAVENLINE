# World 1 full scope and build order (T01–T80)

**Status: proposal (docs only).** Compass, Fri 2026-12-04 (America/Detroit). Kaleb merges; this changes no code, data, task state or dependency graph.

**Owner direction (Kaleb, 2026-12-04 5:13 PM ET, verbatim):** "i think most of the tasks, except the other worlds, should be in world 1". His example was T13, the spend-blind Challenge Director. The L1–10 test build continues in parallel and is not blocked by this doc.

## Sources read (as of the date above)

- `main` @ `c7749caf0` (#118 L1–50 draft data merged; #119 L1–10 data and #122 T85 rev 7 merged as `b088439ee` / `7062fa9a6`).
- `Docs/Production/HAVENLINE_BUILD_PLAN_V2.md` (2026-11-30 World 1 re-cut), `Docs/Production/WORLD1_SCHEDULE_2026-11-30.md`.
- `Docs/Production/WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.json` (on `main` only the `.json` is current; the `.md` copy lives under `History/2026-11-28-before-functional-value/planning/`), `CURRENT_WORLD_PLAN.md`.
- `Docs/Production/T01`–`T13` folders; `Docs/Design/L1-10-level-spec.md`, `Docs/Design/L11-50-level-spec.md`, `Data/levels/world1_l11_l50.json`.
- Open draft PRs: #140 (tutorial to L2, head `82543a157`), #147 (World 1 scale, `c98c9ba59`), #148 (G1 fixes + L27 vehicle receipts, `57c66e4d2`), #150 (plot cost label, `eb1c9542a`), #151 (C1 relaxed idle, `b268104ef`), #149 (rubber chain, `36d0c040d`). Also referenced: #114, #117, #120, #123, #125, #126, #133, #134, #136, #137, #139, #141, #144, #145.
- Game runtime file lists on `alfred/t10-0108-save-regress-2026-11-30` @ `301f835a2` and `codex/w1-levels-2-10-2026-12-02` @ `c75133649` (file names and grep only; nothing was run).

**Method:** doc reading, grep and gh/git reads only. No sims, no builds.

## Ground rules applied

- **Pledge:** no energy walls, loot boxes, gacha, or forced or rewarded ads (Kaleb, Dec 1: no rewarded ads either). Difficulty is spend-blind. Monetization is priced cosmetics only. World 1 is completable at $0.
- **Launch cut list** (enforced by `Data/levels/verify_world1_l11_l50.py` guard CUT): no forge, metal bench, separate material counter, truck dock, survivor 7 or post-L50 escalation.
- **Pets** are optional in W1 data: `rules.pets = "optional; never in a bill or exit"`. Survivor cap is 6.
- **Stale line to fix:** BUILD_PLAN_V2 (re-cut bullet "Post-launch unless cosmetics ship") still says "only opt-in rewarded ads". That predates Kaleb's Dec 1 no-ads ruling (#114 records it). This doc follows Dec 1.

## Key finding: what "built" means today

The 0.10.8 game runtime (`HavenlineGodot/…/field_*.gd`, `level_loader.gd`, etc.) is **not on `main`**. `main` has docs, level data, sims and the older `HavenlineLevel1/` opening. All runtime work sits in a stack of unmerged draft PRs:

`main ← … #139 ← #142/#141 ← #140 ← #147/#148/#150 ← #151`, plus the save chain `#124 ← #125 ← #126/#134/#136` and `#137` on `#134`.

In the table below, **"branch"** means the code exists on those branches (evidence: file names) and is not merged. Folders `Docs/Production/T01`–`T11` hold historical September approvals of the old foundation. Per BUILD_PLAN_V2 they do not cover the 0.10.8 port (T11 is "in progress").

## Legend

- **Scope:** W1 = World 1 launch; Later = later-world update; Split = a W1 part now plus a later part; **RULING** = needs a Kaleb ruling; Missing = no source definition.
- **State:** Merged (on main) · Branch (code on an unmerged branch/PR) · PR (specific open PR) · Planned (spec or data only) · Locked (no work yet).
- **Effort:** S ≤ 2 days · M ≤ 1 week · L 1–3 weeks · XL more than 3 weeks or multi-agent. **Codex** = one focused agent/PR stream; **Team** = needs art (Loom), QA (Warden) and/or engine (Forge) together.

## Per-task scope (T01–T80)

| Task | Title | Scope | Reason (one line) | Current state and evidence | Depends on | Effort |
|---|---|---|---|---|---|---|
| T01 | Snow trees and forest framing | W1 | W1 terrain identity | Merged historical approval (`Docs/Production/T01/VERIFIED_COMPLETION.md`); 0.10.8 forest on branch (`field_forest.gd`); scale rework in #147 | — | S, Codex |
| T02 | Terrain, snow, work floor, lakeshore | W1 | W1 map | Merged historical (`T02/VERIFIED_COMPLETION.md`, `RIVER_VERIFIED_COMPLETION.md`); branch `field_lakeshore.gd`, `field_river.gd`; L34/L37 `expansion_zone(_2)` floors are Planned | T01 | M, Codex |
| T03 | Fences, gates, work lanes | W1 | W1 defense ladder (fence_segment 1–3, gate_visual tier 1–4, wall_segment 1–3 at L13–L49) | Merged historical; gate scale in #147; upgrade tiers Planned (`world1_l11_l50.json`) | T02 | L, Team (art for 4 gate + 3 wall stages) |
| T04 | Camera and screen composition | W1 | W1 readability at late camp sizes | Branch `field_camera.gd`; #147 keeps camera 13.0 / pinch 6.5; #148 fixes G1 orbit hit geometry | T03 | S, Codex |
| T05 | Production station and prop kit | W1 | W1 stations (smokehouse, woodshed, greenhouse, workshop, smelter, coal kiln, frame workbench) | Branch `field_station_kit.gd`, `field_processors.gd`; 42 new L11–50 content entries Planned | T03 | XL, Team (art-gated). **Exclude forge and metal bench (cut).** |
| T06 | Character 1 movement | W1 | Playable hero | Merged historical; branch `field_character_motion.gd`; #151 relaxed idle | T03 | S, Codex |
| T07 | Control and Context Director | W1 | One-joystick rule | Branch `field_context_director.gd`, `context_director.gd` | T04, T06 | S, Codex |
| T08 | Inventory, carrying, transfers | W1 | Core loop | Merged historical; branch `field_inventory.gd`, `field_carry.gd`, `field_storage_house.gd` | T05–T07 | M, Codex. **No separate material counter (cut).** |
| T09 | Harvesting and auto acquisition | W1 | Core loop incl. metal/coal/oil for L27–L50 bills | Merged historical; branch `field_harvest_yields.gd`, `field_fuel_salvage.gd`; #135 hit points | T06–T08 | M, Codex |
| T10 | World Transformation Framework | W1 | Exactly-once plot transforms for 50 levels | Merged historical (`Docs/Production/T10`); branch `field_world_transform.gd`; saves on `alfred/t10-0108-save-regress` | T05, T08, T09 | M, Codex |
| T11 | Camp construction / visual upgrades | W1 | Every L11–50 build/upgrade step uses it | **In progress**: #117 (T11 basic 1a) open; status `T11/CURRENT_STATUS_2026-11-30.md` | T05, T10 | L, Codex |
| T12 | Progression architecture | **Split** | W1: world_id + local level 1–50 identity, loader, 50 records. Later: worlds 2–10 records. | Data: #118 merged as draft (`world1_l11_l50.json`), #119 merged; loader in PR #134/#137 (`level_loader.gd`, `level_schema.gd`) for L1–10 | T07, T08, T10, T11 | W1 L, Codex |
| T13 | Spend-blind Challenge Director | W1 | Kaleb's example; raids run L2/L4→L50 | Branch `field_raid_director.gd`, `field_raid_wave.gd` (no raid before watchtower, FV1/FV2 timers); L11–50 raid profiles Planned in data; must never read spend/VIP/cosmetic signals | T12 | L, Codex + Compass tuning |
| T14 | Save/versioning | W1 | Saves must carry world_id now so W2 needs no reset | PRs #125 (v17→18), #136 hardening, #128/#129 open (non-draft); Warden T84 suite | T08, T10, T12 | M, Codex |
| T15 | Customers/NPC crowds and routing | W1 | Counter loop, customer_lane_2 (L14) | Branch `customer-route.gd`, `field_market.gd`, `spatial_queue` | T04–T07, T14 | M, Codex |
| T16 | Fishing and initial food processing | W1 (**ambiguous**) | Plan keeps it in launch | Branch `manual_fishing_intent.gd`; **no fishing content in L1–50 data** (food is meat; L11 smokehouse). Compass must place it or Kaleb defers it | T08, T09, T15 | M, Codex |
| T17 | Customer service, payment, reinvestment | W1 | Core sell loop | Branch `field_counter.gd`, `field_counter_attendant.gd`, `field_goods_exchange.gd` | T15, T16 | M, Codex |
| T18 | Conveyors and helpers | W1 | Paid belts already in L1–10 | Branch `field_conveyor_*.gd` (11 files); #147 notes "all eight paid belt" checks; renders in #121 | T16, T17 | L, Team |
| T19 | Wheat / additional food | W1 | L24 greenhouse, L26 beds_2 (rubber tap kit per #149) | Planned (data) | T16, T18 | M, Codex + art |
| T20 | Road and vehicle customers | W1 | L23 caravan_post, L27 caravan_wagon_bay; W1 local truck work stays here | Planned (data); truck on branch `field_snow_truck.gd`; #148 L27 receipts | T15, T17 | M, Codex. **No truck dock (cut)**; see risk R5 |
| T21 | Hostiles, hunting, weapons | W1 | Raids and hunting are W1 | Branch `field_enemy.gd`, `field_wildlife.gd`, `field_encounters.gd` | T06–T09, T13 | L, Codex |
| T22 | Defensive structures | W1 | Tower ladder L2 → tier 5 fittings (L45) | Branch `field_defense_tower.gd`, `field_ballista_crew.gd`; ladder Planned in data | T11, T21 | L, Team (5 visual tiers) |
| T23 | Survivors | W1 | Cap 6, cabins L22/L33/L39 | Branch `field_survivor.gd`, `field_crew.gd`; data Planned | T06, T07, T14, T21 | L, Codex. **No survivor 7 (cut).** |
| T24 | Guardian dog | W1 (**ambiguous**) | Plan keeps the dog for multi-pet proof | **Not built**: no dog runtime (only `tests/test_population.gd` mentions it). Pets are optional and never in a bill or exit; no acquisition path is authored | T06, T07, T14 | L, Team (model + rig + jobs) |
| T25 | Gray wolf | **RULING** | Nov 30 cut moved late pets to updates; Dec 4 direction suggests W1 | Locked | T06, T07, T14 | L, Team |
| T26 | Fox | **RULING** | As T25; scope text says "authored later-world availability" | Locked | T06, T07, T14 | L, Team |
| T27 | Owl | W1 | In the playable foundation | Branch `field_owl.gd`, `qa_field_owl.gd`; Kaleb: owl "too small" (L1-10 spec, steering) | T06, T07, T14 | M, Codex + art |
| T28 | Male lion | **RULING** | As T25; "later-world intent" | Locked | T06, T07, T14 | L, Team |
| T29 | White tiger | **RULING** | As T25; "later-world intent" | Locked | T06, T07, T14 | L, Team |
| T30 | Brown bear | **RULING** | As T25 | Locked | T06, T07, T14 | L, Team |
| T31 | Companion jobs and population safety | W1 | Multi-survivor + multi-pet proof | Branch `field_roster_*.gd`, `field_companion_motion.gd`; needs ≥2 pet species (dog + owl) | T15, T23, T24, T27 (+ late pets if ruled in) | L, Team |
| T32 | Complete World 1 L1–50 | W1 | The release | L1–10 data merged (#119) and built on the stack (#137, #140); L11–50 data merged as draft (#118); content not built | T12–T23, T31, T85 | XL, Team |
| T33 | Economy validation (T33b) | W1 | $0 and value proof | T85 rev 7 merged (`7062fa9a6`); rubber chain #149 | T12, T17–T20, T32 | M, Compass |
| T34 | Gems / premium economy | **RULING** | Pledge: priced cosmetics only | Locked; test store and fake billing in #120 | T14, T33 | M–L, Codex |
| T35 | Store, billing, entitlements | W1 | Cosmetic store | PR #120 (fake billing), #123 (T88 cosmetics phase 1) | T34 (or direct pricing) | M, Codex |
| T36 | Permanent VIP | **RULING** | Pledge conflict if VIP gives gameplay | Locked | T35 | M, Codex |
| T37 | LiveOps Director | W1 | Kaleb: most tasks in W1 | Locked | T12, T14, T33, T34 | L, Codex (+ backend) |
| T38 | Event Composer and Validator | W1 | Events limited to W1 content | Locked | T37 | M, Codex |
| T39 | The First Thaw launch event | W1 | Named launch event | Locked | T32, T33, T38 | M, Compass + Codex |
| T40 | Weekly/seasonal/holiday/sales rotations | **RULING** | "No countdown pressure" vs timed sales | Locked | T38, T39 | M, Codex |
| T41 | Anti-cheat and economic security | W1 | Needed once purchases exist | Locked | T14, T34–T38 | L, Codex |
| T42 | Telemetry, difficulty analytics, crash | W1 | T83 slice first | T83/#133 (APK CI) in flight; rest Locked | T13, T14, T37, T41 | M, Codex |
| T43 | Identity, cloud continuity | W1 | Save protection at launch | Locked | T14, T41 | L, Codex (+ Play Games/back end) |
| T44–T52 | Worlds 2–10 | **Later** (9 rows) | Other worlds (Kaleb's explicit exception) | Locked | T32, T43, T44 | XL each, Team |
| T53 | Transportation continuity | **Split** | W1: local truck/routes (L27 truck, caravans) in T20/T32. Later: inter-world travel | Truck on branch (`field_snow_truck.gd`, `truck_access.gd`); inter-world Locked | W1 part: T20, T32 | W1 S (in T20) |
| T54 | Day/night, weather, audio, feedback | W1 | Launch quality | Branch `field_audio.gd`, `field_aurora.gd`, `field_environment.gd` | T32, T53 (W1 part) | L, Team |
| T55 | Accessibility and controls | W1 | Launch requirement | Branch `field_accessibility.gd`; PR #130 | T07, T43 | M, Codex |
| T56 | Performance/Quality/Balanced/Battery modes | W1 | Fold7 4K/60 needs it | PR #143 (software-GL budget misses), #138 | T42, T54, T55 | L, Team |
| T57 | Shareable milestones | W1 | Kept in scope; not on the T70 path | Locked | T12, T43 | S, Codex |
| T58 | Phone/tablet/foldable acceptance | W1 | Fold7 is the target | Warden device runs; Locked as a task | T43, T54–T56 | M, Warden |
| T59 | Character 2 rig/motion | **RULING** | Nov 30 cut moved C2–C4 to updates; Dec 4 direction suggests W1 | Locked; C2–C4 Meshy fronts frozen in #116; #140 says "all four playable variants" share the 1.90 m collider | T58 | M, Team |
| T60 | Character 3 rig/motion | **RULING** | As T59 | Locked | T58 | M, Team |
| T61 | Character 4 rig/motion | **RULING** | As T59 | Locked | T58 | M, Team |
| T62 | Progression acceptance | **Split** | W1: 50-level acceptance. Later: 500-position acceptance | Locked | T33, T43, T54, T58 (+ ruled-in tasks) | M, Warden |
| T63 | $0 completion test | **Split** | W1: passes per 10-level band. Later: each world | Pass 1 on L1–10 scheduled (M1); sims in `sim/` | T33/T85, T62 | M, Warden + Compass |
| T64 | Purchase value/fairness | W1 | Cosmetic value check | Locked | T35, T36 (if ruled), T62, T63 | S, Compass |
| T65 | LiveOps launch rehearsal | **Split** | W1 events now; each later update rehearsed then | Locked | T39, T40 (if ruled), T62, T64 | M, Team |
| T66 | Security/exploit review | W1 | Launch gate | Locked | T41, T43, T65 | M, Codex |
| T67 | Reference/regression acceptance | **Split** | W1 released content now; later content per update | Reference freeze #116; Locked | T62–T66 | L, Warden + Loom |
| T68 | Native 4K/60 phone evidence | **Split** | W1 release certified; recertify per update | Locked; PAD in #141 (T82) | T67 | L, Warden |
| T69 | Native 4K/60 tablet/foldable evidence | **Split** | Same as T68, on Fold7 | Locked | T67 | L, Warden |
| T70 | Release handoff | **Split** | Ships W1 L1–50; later-update plan attached | Locked | T68, T69, T81–T87 | S, Forge + Kaleb |
| T71–T80 | (no definition) | **Missing** (10 rows) | `source_missing`: no recovered title or scope | Nothing to schedule; new IDs start at T81 | — | — |

New tasks from the re-cut (all W1): T81 release pipeline (#133 APK CI), T82 Play Asset Delivery (#141), T83 crash/ANR, T84 save suite, T85 economy model (merged rev 7, #149 open), T86 onboarding (#140), T87 Play closed test (Kaleb owns the account), T88 cosmetics (#123).

### Counts (T01–T80)

| Bucket | Count | Tasks |
|---|---|---|
| World 1 | **41** | T01–T11, T13–T24, T27, T31–T33, T35, T37–T39, T41–T43, T54–T58, T64, T66 |
| Split (W1 part + later part) | **9** | T12, T53, T62, T63, T65, T67, T68, T69, T70 |
| Later worlds only | **9** | T44–T52 |
| Needs Kaleb ruling | **11** | T25, T26, T28, T29, T30, T34, T36, T40, T59, T60, T61 |
| Source missing | **10** | T71–T80 |

Compared with the Nov 30 re-cut, no row moves into W1 without a ruling: every W1 and Split row above was already in the launch scope. The Dec 4 direction affects only the 11 ruling rows (8 deferred by the Nov 30 cut, 3 conditional on the pledge).

## Needs Kaleb ruling

1. **Late pets T25 wolf, T26 fox, T28 lion, T29 tiger, T30 bear.**
   - Conflict: on Nov 30 Kaleb said "move … late pets … to updates". The Dec 4 direction ("except the other worlds") reads as bringing them back. Fox, lion and tiger also carry later-world identity in the scope text.
   - Cost: each is a new model, rig and species attacks, plus T31 population proof. That is about 5 × L of Team work, art-gated.
   - Option: keep the dog and owl in W1 and ship the five late pets with their worlds, or as W1 post-launch updates.
2. **Characters 2–4 (T59–T61).**
   - Conflict: same Nov 30 cut ("extra characters … to updates").
   - Evidence they are closer than the pets: C2–C4 Meshy fronts are frozen (#116), and #140 refers to four playable variants on one collider.
   - Ask: W1 selectable characters, or updates? Also, is Midnight Man (5th playable, `CURRENT_WORLD_PLAN.md`) W1?
3. **T34 Gems (premium currency).**
   - Pledge: priced cosmetics only.
   - A premium currency is not banned, but it hides prices and adds a server-authoritative balance (T34) and anti-cheat surface (T41).
   - Pledge-safe version: no gems at launch. Sell cosmetics at clear local prices through T35/T88 (already the #120/#123 direction).
4. **T36 Permanent VIP.**
   - Any gameplay perk (speed, resources, offline boost) breaks "difficulty is spend-blind" and "cosmetics only".
   - Pledge-safe version: a one-time "Supporter" cosmetic pack with no gameplay effect, or cut from launch.
5. **T40 Sales rotations.**
   - Pledge: "no countdown pressure". Timed sales are countdowns.
   - Pledge-safe version: weekly/seasonal/holiday *events* stay (free rewards). Cosmetic price changes show no timer and no "ends in" copy, or there are no sales at launch.

Ambiguities, not rulings (Compass will resolve unless Kaleb wants to):

- **T16 fishing:** it is in the launch scope, but no L1–50 level uses fish. Either place a fishing/smokehouse join in L11–L20 data, or defer it.
- **T24 dog:** it is in the launch scope but not built, and there is no acquisition path. Pets cannot be in a bill or exit, so the dog needs a free, optional unlock (e.g. rescue at a set level).

## World 1 build order after the L1–10 test build

**Phase 0 (in flight, not this doc):** land the L1–10 stack (#139 → #141 → #140 → #147/#148/#150 → #151; the save chain #124 → #125 → #126/#134/#136/#137; #133 CI). This also puts the 0.10.8 runtime on `main`. M1 target Fri 2026-12-11.

| Phase | Window (target) | Work | Owner |
|---|---|---|---|
| **P1 Foundations for 50 levels** | Dec 7 → Dec 18 | T12 loader over all 50 records + world_id/local-level save identity (T14); NS templates the L11–50 spec needs (multi-kind bills from stock, offline production and daily goals from L11, recipes refinery/smelter/kiln/frame bench, rubber tap + 6.0 s cure); T13 director retune across L2–L50 bands with a spend-blind guard test; T22 tower ladder tiers 2–5 (logic); T83 crash reporting | Codex/Forge, Compass tuning |
| **P2 L11–30 content** | Dec 14 → Jan 8 | Smokehouse, woodshed, fences 1–3, customer lane 2, storehouse upgrade, survivor 4 cabin, caravan post/wagon bay, greenhouse + beds 2, workshop tier 2/yard, snow garage + truck at L27 (T20, T53-W1); T17/T19 chains; T23 survivors to 4; T16 decision; Loom greybox → art | Codex + Loom + Compass |
| **P3 L31–50 + defense** | Jan 4 → Jan 22 | Smelter, coal kiln 1–2, crew cabins 1–2 (cap 6), expansion zones 1–2, walls 1–3, gate tiers 3–4, tower visual tiers 2–3, frame workbench, radio tower base/mast/signal, contract board; T21 weapons; T24 dog + T27 owl jobs; T31 multi-actor proof | Codex + Loom + Warden |
| **P4 Launch systems** (parallel from P2) | Dec 21 → Jan 29 | T35 + T88 cosmetic store; T37/T38/T39 LiveOps + First Thaw; T41 anti-cheat; T42 telemetry; T43 cloud continuity; T54 audio/day-night; T55 accessibility; T56 player modes; T57 share; T86 onboarding past L2 | Codex, Forge |
| **P5 Acceptance and release** | Jan 22 → Feb 22 | T63 $0 pass per band (continuous from P1), T33b, T62, T64, T65, T66, T67, T58, T68/T69 native 4K/60 on phone and Fold7; T87 closed test (≥12 testers × 14 consecutive days) → production access → T70 | Warden, Loom, Beacon, Kaleb |

**Critical path:** T12 loader + save identity → T13 director / T22 ladder (raids span every band) → T32 L11–50 content, **gated by art for ~42 new content entries** → T63 full $0 pass → T67 → T68/T69 4K → T70. The second hard clock is **T87**: the 14-day closed test cannot be compressed. Its build must be uploaded by about Jan 25 for a Feb 22 launch.

## Dec 31 read (signed Fold7 build with L1–50)

**Honest read:** as of today, Dec 31 fits a **signed Fold7 build that loads and can play all 50 level records end-to-end**. Raids, towers and truck would be on existing templates, the new L11–50 content would be greybox or placeholder, and the pets would be dog-less or owl-only. It does **not** fit the full W1 scope above. The Nov 30 schedule already put L21–30 at Jan 8 (stretch Dec 31) and content-complete at Jan 22. The runtime is still unmerged on Dec 4, and Kaleb's Dec 4 direction adds systems work (T13 full retune, T37–T43, T54–T56). My read: full W1 scope lands **late Feb at best**, and later if the late pets or C2–C4 are ruled into W1. This is a judgement, not a measured velocity.

**What pushes the date:**

- art for the 42 new content entries and the 4K pass;
- the L1–10 stack merge slipping past Dec 11;
- the T13 retune across 50 levels;
- a backend for T37/T41/T43;
- any RULING row moved into W1.

**Cut lines to hold Dec 31 (in order):**

1. **Placeholder art** for L11–50 new content. Final art follows in a later build.
2. **T13 Dec 31 = existing raid director** plus the spend-blind guard and band tables only. The full difficulty analytics loop waits for T42.
3. **No LiveOps, cloud, anti-cheat or store** in the Dec 31 build (T35/T37–T43). It is an internal or closed-test build.
4. **Pets:** owl only. The dog follows in P3.
5. **No 4K certification** for Dec 31. T68/T69 stay on the launch path, not on the Dec 31 build.
6. **Defer T16 fishing and T57 share** to post-Dec 31.

## Top risks

- **R1. Art throughput.**
  - About 42 new L11–50 content entries, plus 4 gate tiers, 3 tower visual tiers and 3 wall stages, must match the repo references and native 4K.
  - Repo history shows visual-approval loops are the slow part (the T05 loop took about 1 month).
- **R2. Unmerged runtime stack.**
  - The 0.10.8 runtime is not on `main`, and it sits under more than 15 stacked draft PRs.
  - Every content PR in P2/P3 compounds rebase and conflict risk until the stack lands.
- **R3. Scope growth from Dec 4.**
  - Pulling the late pets (5 × L) and C2–C4 into W1 adds work roughly the size of a whole phase.
  - T31 population safety grows with every species.
- **R4. Backend tasks with no owner yet** (T34/T37/T41/T43). Server authority, cloud saves and event delivery need infrastructure nobody has started. They are the likeliest late surprise.
- **R5. Cut-list drift.**
  - The runtime has `field_camp_dock.gd` and a truck "redock" QA fixture (`qa_0107_issue05_truck_redock.gd`), while the cut list says "no truck dock". The data guard checks level data, not runtime.
  - Forge should confirm this is the garage door/parking, not the cut truck dock, before L27 ships.
- **R6. Closed-test clock.** T87 needs ≥12 testers for 14 consecutive days and Google production-access review, so any slip in P3 moves launch day for day.

## Next actions

- Kaleb: answer the 5 ruling items above (late pets, C2–C4/Midnight Man, gems, VIP, sales).
- Compass: resolve T16 fishing placement and the T24 dog acquisition level in the L11–50 data, after the rulings.
- Docs: fix the stale "opt-in rewarded ads" line in BUILD_PLAN_V2 when the next plan PR lands (Dec 1 ruling).
