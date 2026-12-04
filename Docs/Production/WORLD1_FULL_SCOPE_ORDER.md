# World 1 full scope, lane plan and build order (T01–T80)

**Status: proposal (docs only), rev 2.** Compass, Fri 2026-12-04, 5:30 PM ET (America/Detroit). Kaleb merges. This changes no code, data, task state or dependency graph, and it edits none of the plan files it flags.

**Everything dated below is an estimate. No velocity was measured.** Job hours are my guesses inside the 2–10 h band Alfred gave for Codex jobs. Confidence figures are judgement.

## 1. Rulings locked in (Kaleb, via Alfred)

| # | Date, time (ET) | Ruling | Source |
|---|---|---|---|
| R-A | 2026-12-04, about 5:13 PM | "i think most of the tasks, except the other worlds, should be in world 1" (example: T13 spend-blind Challenge Director). The L1–10 test build continues in parallel. | Alfred's relay in the Compass chat |
| R-B | 2026-12-04, 5:20 PM card, relayed 5:22 | **Dog (T24) and owl (T27) are in World 1.** Wolf, fox, lion, tiger, bear (T25, T26, T28, T29, T30) move to later updates. | Alfred's card |
| R-C | same | **Characters 2–4 (T59–T61) are in World 1. Midnight Man is playable in World 1.** | same |
| R-D | same | **Gems (T34), VIP (T36) and timed sales (T40) stay exactly as `HAVENLINE_BUILD_PLAN_V2.md` plans them:** cosmetic-only, no countdown pressure, under the pledge. Not replaced. Real pledge conflicts in the wording are flagged (section 10), not edited. | same |
| R-E | 2026-12-04, 5:23 PM | The target is the **full World 1 scope by Dec 31**, using ChatGPT and Codex alongside the team. This replaces the "late February" target and the trimmed Dec 31 cut. | Alfred's relay |
| R-F | 2026-12-04, 5:24 PM | **No Google Play launch this year.** Dec 31 means a complete W1 build on Kaleb's **Fold7 only**. Closed test, Play listing and review submission move to a 2027 phase. | Alfred's relay |
| R-G | 2026-12-04, 5:25 PM | **Keep the in-game store in the Dec 31 lanes:** full store, Gems, VIP and sales working end to end, every item priced free, no real Google Play Billing charge. The billing layer is a stub or free test mode behind one switch. It has its own acceptance test. Only real Play release work (closed test, listing, review submission) moves to 2027. Pledge unchanged: no energy walls, loot boxes or forced ads; difficulty is spend-blind. | same |

Earlier rules still in force: Kaleb's Dec 1 ruling (no ads of any kind, including rewarded); the cut list (no forge, metal bench, separate material counter, truck dock, survivor 7, post-L50 escalation); W1 completable at $0.

## 2. What I read (as of the date above)

- `main` @ `c7749caf0` (#118, #119, #122 merged; #142, #149 and #152 are the open PRs based on main).
- `HAVENLINE_BUILD_PLAN_V2.md`, `WORLD1_SCHEDULE_2026-11-30.md`, `WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.json` (on main only the `.json` is current; the `.md` copy sits under `History/…/planning/`), `CURRENT_WORLD_PLAN.md`, `TASK_REFERENCE_MATRIX_T01_T80.md`, `GAMEPLAY_DEPTH_STANDARD.md`, `COMPLETENESS_STANDARD.md`, `WHOLE_GAME_COMPLETENESS.json`, `DEPENDENCY_GRAPH.json`, `Docs/Production/T01`–`T13`, `L1-10-level-spec.md`, `L11-50-level-spec.md`, `T85-rev6-loom-asset-list.md`.
- Open PRs #124–#152 (bases, heads, merge state, and whether each head is an ancestor of #142's head), file lists of `codex/w1-levels-2-10-2026-12-02` @ `c75133649` and `codex/w1-suite-green-2026-12-03` @ `bde462d7e`, and the Midnight Man branch `alfred/midnight-man-motion-pilot-2026-11-29`.
- Method: doc reading, grep, and `gh`/`git` reads. No sims, no builds, no engine files opened beyond names and a few constants.

## 3. Key findings

1. **The runtime is not on main, but one PR carries all of it.** I checked ancestry: the heads of #124, #125, #126, #128, #129, #130, #131, #133, #134, #136, #137, #138 and #139 are all ancestors of #142's head (`codex/w1-suite-green-2026-12-03`, `bde462d7e`). That head is 613 commits ahead of main and 0 behind. #141 → #140 → {#143 → #144, #146, #147 → #151, #148, #150} stack on top of #142. So the "fold the stack onto main early" job is: merge **#142**, then walk the chain upward. #124–#139 then become redundant and can be closed as contained. `gh` shows #142 as 0 files changed; I assume that is a display limit on a diff this large, not an empty PR.
2. **Public-repo binary policy conflict.** The repo is PUBLIC. `main` already holds 405 model-binary blobs over 1 KB (.glb/.fbx/.obj/.blend). #142's head holds 530, none stored as LFS pointers. Merging #142 therefore adds about 125 more model binaries to a public repo, against the rule "no model binaries (.glb/.fbx/.obj/.blend) and no paid ZIPs in the public repo". I did not check how the existing 405 got there. Needs an Alfred or Kaleb ruling before the fold (Q1).
3. **More character work exists than the docs say.** On the runtime branches `field_player_wardrobe.gd` maps characters 2, 3 and 4 to `Character2/3/4Compact.glb` (8.4–9.1 MB each with three textures), and registers **id 5 Midnight Man** and **id 6 Briar Vale** (`T06_CHARACTERS`). `field_roster_motion.gd` already holds clip data for Midnight Man (jab, cross, sweeping_kick, advancing_punch, rising_knee, heavy_stomp, side_step_kick, spinning_backfist, shadow_throw; 3 combos) and Briar Vale (poison_kiss, vine_lash, root_rupture; 3 combos). `field_roster_effects.gd` exists. Portraits `camp_portrait_c2/c3/c4.png`, `t06/midnight-man-portrait.png` and `t06/briar-vale-portrait.png` exist. **`midnight-man.glb` and `briar-vale.glb` are referenced by code but are not on the branch trees I read.** The Midnight Man README still says "concept art and gameplay design only; no model, rig, runtime roster slot", which is out of date against the code. I could not open any GLB, so rig quality, skeleton fit and the 1.90 m / no-backpack rule from the frozen set (#116) are unverified.
4. **Briar Vale is a sixth playable nobody has ruled on** (Q2).
5. **The dog has no runtime, model or clips.** Only review references exist (`LivingWorldTurnarounds/2026-11-28/…/guardian-dog.md`, PR #110). The owl exists (`expedition_owl.glb`, `_authored`, `_strike`, three owl sounds). Kaleb has said the pets are too small, especially the owl.
6. **Store pieces exist as stubs.** #120 is the test store with fake billing, #123 is T88 phase 1 (four cosmetics). I found no Gems wallet, VIP, or sales code.
7. **L11–50 Loom load is already inventoried:** 42 content entries over 40 levels (`T85-rev6-loom-asset-list.md`): 14 new models plus oil pump and refinery, the rest reuse variants (section 6).
8. **#149 (rubber chain) is design-only** and builds after the test build. It adds resin pines, a latex step at the refinery and a cure on the smokehouse racks.

## 4. Legend

- **Scope:** W1 = World 1 (Dec 31 build); Split = a W1 part and a later part; Later = later update; Missing = no source definition.
- **State:** Merged (on main) · Branch (code in an unmerged PR/branch) · Planned (spec or data only) · Locked (no work).
- **Effort:** S ≤ 2 days · M ≤ 1 week · L 1–3 weeks · XL more than 3 weeks. **Codex-job** = one 2–10 h Codex job (or a few); **Team** = needs art and QA with code.
- **Lanes:** CX Codex · GPT ChatGPT/Dot (design, content, art briefs, copy; no repo) · ANV Anvil · FRG Forge · LOM Loom · WAR Warden · BEA Beacon · CMP Compass. The first lane is primary.

## 5. Per-task scope and lane (T01–T80)

| Task | Title | Scope | Reason | State and evidence | Depends on | Effort | Lane |
|---|---|---|---|---|---|---|---|
| T01 | Snow trees, forest framing | W1 | Map identity | Merged historical (`T01/VERIFIED_COMPLETION.md`); branch `field_forest.gd`; scale-up #147 | — | S, Codex-job | CX · LOM |
| T02 | Terrain, snow, work floor, lakeshore | W1 | Map | Merged historical; branch `field_lakeshore.gd`, `field_river.gd`; L34/L37 expansion zones Planned | T01 | M, Codex-job | CX · CMP (layout) |
| T03 | Fences, gates, lanes | W1 | Fence 1–3, gate tiers 1–4, wall 1–3 (L13–L49) | Merged historical; gate scale #147; tiers Planned | T02 | L, Team | CX (logic) · LOM (7 tiers) |
| T04 | Camera and composition | W1 | Late-camp readability | Branch `field_camera.gd`; #147, #148 | T03 | S | CX · WAR |
| T05 | Station and prop kit | W1 | Smokehouse, woodshed, greenhouse, workshop, smelter, kiln, frame bench, refinery, pump | Branch `field_station_kit.gd`, `field_processors.gd`; art Planned. **No forge or metal bench.** | T03 | XL, Team | LOM · CX |
| T06 | Character 1 | W1 | Hero | Merged historical; #151 idle, #146 portrait | T03 | S | LOM · CX |
| T07 | Control and Context Director | W1 | One-joystick rule | Branch `field_context_director.gd` | T04, T06 | S | CX |
| T08 | Inventory, carrying | W1 | Core loop | Merged historical; branch `field_inventory.gd`, `field_storage_house.gd`. **No separate material counter.** | T05–T07 | M | CX |
| T09 | Harvesting | W1 | Core loop; metal/coal/oil for L27–50 | Merged historical; branch `field_harvest_yields.gd`; #135 | T06–T08 | M | CX |
| T10 | World Transformation | W1 | Exactly-once plot transforms ×50 | Merged historical; branch `field_world_transform.gd` | T05, T08, T09 | M | CX |
| T11 | Camp construction | W1 | Every L11–50 build/upgrade step | In progress: #117 | T05, T10 | L | CX |
| T12 | Progression architecture | **Split** | W1: world_id + local level 1–50, loader, 50 records. Later: W2–10 records | Data merged (#118 draft, #119); loader #134/#137 (`level_loader.gd`) | T07, T08, T10, T11 | W1: L | CX · CMP · GPT (data re-pin) |
| T13 | Spend-blind Challenge Director | W1 | Kaleb's example; raids span L2–L50 | Branch `field_raid_director.gd`, `field_raid_wave.gd`; L11–50 profiles Planned in data | T12 | L | CX · CMP (tuning) |
| T14 | Save/versioning | W1 | Save carries world_id from day one | #125 (v18), #136, #128/#129 | T08, T10, T12 | M | CX · WAR |
| T15 | Customers and routing | W1 | Counter loop, lane 2 at L14 | Branch `customer-route.gd` | T04–T07, T14 | M | CX |
| T16 | Fishing, food processing | W1 (**ambiguous**) | Plan keeps it in launch | Branch `manual_fishing_intent.gd`; no fish in L1–50 data (food is meat; smokehouse L11) | T08, T09, T15 | M | CMP (placement) · CX |
| T17 | Customer service, payment | W1 | Sell loop | Branch `field_counter*.gd` | T15, T16 | M | CX |
| T18 | Conveyors | W1 | Paid belts already in L1–10 | Branch `field_conveyor_*.gd`; renders #121 | T16, T17 | L | CX · LOM |
| T19 | Wheat / food chain | W1 | L24 greenhouse, L26 beds | Planned | T16, T18 | M | CX · LOM |
| T20 | Road, vehicle customers, local truck | W1 | Caravan L23, wagon bay + truck L27 | Planned; truck on branch (`field_snow_truck.gd`); #148 receipts. **No truck dock.** | T15, T17 | M | CX · FRG |
| T21 | Hostiles, hunting, weapons | W1 | Raids, hunting | Branch `field_enemy.gd`, `field_wildlife.gd` | T06–T09, T13 | L | CX |
| T22 | Defensive structures | W1 | Tower ladder tiers 2–5 | Branch `field_defense_tower.gd`, `field_ballista_crew.gd`; ladder Planned | T11, T21 | L | CX · LOM |
| T23 | Survivors | W1 | Cap 6; cabins L22/33/39 | Branch `field_survivor.gd`, `field_crew.gd`. **No survivor 7.** | T06, T07, T14, T21 | L | CX · LOM (variants) |
| T24 | Guardian dog | **W1 (R-B)** | Ruled in | **No runtime, model or clips.** Review refs only (#110) | T06, T07, T14 | L, Team | LOM (model, rig, clips) · CX · GPT (brief) |
| T25 | Gray wolf | **Later (R-B)** | Ruled out of W1 | Locked | — | — | — |
| T26 | Fox | **Later (R-B)** | same | Locked | — | — | — |
| T27 | Owl | W1 | Ruled in; Kaleb: too small | Branch `field_owl.gd`, `expedition_owl*.glb` | T06, T07, T14 | M | LOM (rescale) · CX |
| T28 | Male lion | **Later (R-B)** | same | Locked | — | — | — |
| T29 | White tiger | **Later (R-B)** | same | Locked | — | — | — |
| T30 | Brown bear | **Later (R-B)** | same | Locked | — | — | — |
| T31 | Companion jobs, population safety | W1 | Dog + owl + survivors; proof needs 2 species | Branch `field_roster_*.gd`, `field_companion_motion.gd` | T15, T23, T24, T27 | L | CX · WAR |
| T32 | Complete World 1 L1–50 | W1 | The scope | L1–10 on the stack; L11–50 data merged (#118 draft); not built | T12–T23, T31, T85 | XL, Team | CX · LOM · CMP · GPT |
| T33 | Economy validation (T33b) | W1 | $0 and value proof | T85 rev 7 merged; #149 open | T12, T17–T20, T32 | M | CMP |
| T34 | Gems (premium economy) | **W1 (R-D)** | Cosmetic-only per plan; stub ledger at Dec 31 | #120 fake billing; no wallet code | T14, T33 | M–L | ANV · CX |
| T35 | Store, billing, entitlements | W1 | Free test mode behind one switch (R-G) | #120, #123 | T34 | M | ANV · CX |
| T36 | Permanent VIP | **W1 (R-D)** | Perk list must be defined first | No code. Perks undefined (matrix md:850, "Define each perk…") | T35 | M | GPT (spec) · ANV · CX |
| T37 | LiveOps Director | W1 | R-A | Locked | T12, T14, T33, T34 | L | CX |
| T38 | Event Composer and Validator | W1 | R-A | Locked | T37 | M | CX · GPT (content) |
| T39 | The First Thaw event | W1 | Named event | Locked | T32, T33, T38 | M | GPT (content) · CX |
| T40 | Rotations / sales | **W1 (R-D)** | Dated, no countdown | Locked | T38, T39 | M | CX · GPT (copy) |
| T41 | Anti-cheat, economic security | W1 | Purchases exist, even free | Locked | T14, T34–T38 | L | CX · WAR |
| T42 | Telemetry, crash | W1 | Local diagnostics now | #133 (APK CI); rest Locked | T13, T14, T37, T41 | M | CX |
| T43 | Identity, cloud continuity | W1 | Stub/local at Dec 31 | Locked | T14, T41 | L | CX |
| T44–T52 | Worlds 2–10 | **Later** (9) | Other worlds | Locked | T32, T43, T44 | XL each | — |
| T53 | Transport continuity | **Split** | W1: local truck and routes (in T20). Later: inter-world travel | Truck on branch | W1: T20, T32 | W1: S | CX (in T20) |
| T54 | Day/night, weather, audio, feedback | W1 | Launch quality | Branch `field_audio.gd`, `field_aurora.gd`, `field_environment.gd` | T32, T53 (W1) | L, Team | CX · LOM (audio/FX) |
| T55 | Accessibility, controls | W1 | Launch requirement | Branch `field_accessibility.gd`; #130 | T07, T43 | M | CX · BEA (captions text) |
| T56 | Performance modes | W1 | Fold7 4K/60 | #143, #138 | T42, T54, T55 | L | CX · FRG |
| T57 | Shareable milestones | W1 | In scope, off the critical path | Locked | T12, T43 | S | CX |
| T58 | Phone/tablet/foldable acceptance | W1 | **Fold7 only at Dec 31** (Q4) | Device runs | T43, T54–T56 | M | WAR |
| T59 | Character 2 rig and motion | **W1 (R-C)** | Ruled in | Model in wardrobe (`Character2Compact.glb`), portrait `camp_portrait_c2.png`; final rig/motion review not done | T58 | M, Team | LOM · CX · WAR |
| T60 | Character 3 | **W1 (R-C)** | same | `Character3Compact.glb`, `camp_portrait_c3.png` | T58 | M | LOM · CX · WAR |
| T61 | Character 4 | **W1 (R-C)** | same | `Character4Compact.glb`, `camp_portrait_c4.png` | T58 | M | LOM · CX · WAR |
| T62 | Progression acceptance | **Split** | W1: L1–50. Later: 500 positions | Locked | T33, T43, T54, T58 | M | WAR · CMP |
| T63 | $0 completion test | **Split** | W1: per 10-level band. Later: each world | Pass 1 on L1–10 in M1; sims in `sim/` | T33/T85, T62 | M | CMP · WAR |
| T64 | Purchase value / fairness | W1 | Cosmetic value | Locked | T35, T36, T62, T63 | S | CMP |
| T65 | LiveOps rehearsal | **Split** | W1: events and store flows on the stub. Later: each update | Locked | T39, T40, T62, T64 | M | WAR |
| T66 | Security/exploit review | W1 | Gate | Locked | T41, T43, T65 | M | WAR · CX |
| T67 | Reference/regression acceptance | **Split** | W1 content now | Reference freeze #116; Locked | T62–T66 | L | WAR · LOM |
| T68 | Native 4K/60 phone evidence | **Split** | W1 now; later per update. **Phones other than Fold7: Q4** | Locked | T67 | L | WAR |
| T69 | Native 4K/60 tablet/foldable evidence | **Split** | Fold7, live fold | Locked | T67 | L | WAR |
| T70 | Release handoff | **Split** | Dec 31: Fold7 build manifest and handoff. Play release: section 11 | Locked | T68/T69, T81, T84 | S | FRG · Kaleb |
| T71–T80 | (no definition) | **Missing** (10) | `source_missing` | Nothing to schedule | — | — | — |

### New tasks from the re-cut

| Task | Title | Dec 31 | 2027 | State | Lane |
|---|---|---|---|---|---|
| T81 | Release pipeline | Signed build (universal APK or local bundletool) and Fold7 install per build | Play internal-track upload | #133 APK CI | FRG |
| T82 | Play Asset Delivery | none | all of it (#141 stays in the stack, dormant) | #141 | — (2027) |
| T83 | Crash/ANR reporting | Local crash log feeding T42 | Play Console vitals | #133 | FRG · CX |
| T84 | Save/regression suite | W1 | — | #128/#129/#131 | WAR |
| T85 | Economy model | W1 | — | Merged rev 7; #149 | CMP |
| T86 | Onboarding | W1 (beyond L2) | — | #140 | CX · GPT (copy) |
| T87 | Play store and closed-test readiness | none | all of it | — | BEA (2027) |
| T88 | Cosmetics | W1 | — | #123 | ANV · LOM (art) |

### Counts (T01–T80)

| Bucket | Count | Tasks |
|---|---|---|
| World 1 | **47** | T01–T11, T13–T24, T27, T31–T43 (T34–T36, T40 per R-D), T54–T61, T64, T66 |
| Split | **9** | T12, T53, T62, T63, T65, T67, T68, T69, T70 |
| Later only | **14** | T44–T52 and T25, T26, T28, T29, T30 |
| Missing | **10** | T71–T80 |
| Needs ruling | **0** | the five earlier items are settled; new open questions are in section 12 |

(47 + 9 + 14 + 10 = 80.) Rev 1 had 41 / 9 / 9 / 10 with 11 needing a ruling. R-B moved five pets to later; R-C and R-D moved T34, T36, T40 and T59–T61 into W1.

## 6. Loom's art and rig load (estimate)

Counts come from the asset list, the frozen reference set and the runtime file lists. "Exists" means a file or code entry is on a branch, not that it was reviewed or approved.

| Area | Models | Rigs | Animation sets / clips | Portraits, icons, other | Notes |
|---|---|---|---|---|---|
| **L11–50 content** (42 entries, 40 levels) | **14 new** (smokehouse, woodshed, crew cabin, caravan post, greenhouse, workshop tier 2, smelter, coal kiln, expansion zone, frame workbench, wall segment 1, radio tower base, contract board, radio tower signal) + **oil pump, refinery** = 16 | — | Station working states (idle, working, output, full/blocked) for about 10 machines | Icons: jerky, caravan order, greenhouse/food, contract, offline-cap badge; rubber chain (#149): resin, latex, cured rubber | **28 reuse variants** (fence 1–3, lane 2, tower tier fittings 2–5, 3 tower and 4 gate visual tiers, racks, loft, storehouse extension, beds, wagon bay, yard, kiln 2, zone 2, cabins ×2, walls 2–3, radio mast): retints and add-ons |
| **Characters 2–4** | 3 exist (`Character2/3/4Compact.glb`); verify against the frozen fronts (1.90 m, no backpack) | 3: confirm they bind to the shared skeleton contract | Shared procedural movement set (idle, walk, run, carry, harvest, attack, hurt, campfire heal); gait review for each | 3 camp portraits exist; 3 HUD portraits to the C1 CoatA190 spec (#146) to check; **3 tool-socket maps** (only `character1_sockets.json` exists) | The retarget risk is sockets and orbit-tool contact per body. T59–T61 need the C5 motion critic |
| **Midnight Man** | 1: GLB referenced but **not on the branches I read** | 1 plus cape/hair secondary bones | 9 melee/throw clips and 3 combos exist as code data; need real rig clips, contact windows per beat, VFX last | Portrait exists; **batarang prop** (new), shadow-trail FX | Follow `MOTION_PILOT.md`: Sweep first, then Breakthrough, Rebound |
| **Briar Vale** (if ruled in, Q2) | 1, GLB missing | 1 plus vine secondary | 3 clips, 3 combos in code | Portrait exists | Not in any ruling |
| **Dog** | 1 new | 1 new quadruped | About 10: idle, walk, run, alert, bark, bite, work/fetch, carry, hurt, heal/rest | Icon, portrait, 3–4 sounds | No runtime asset exists |
| **Owl** | exists | exists | Flight, dive, strike, equip exist | Rescale (Kaleb: too small) | Small |
| **Survivors 1–6** | Confirm variants for survivors 4–6 | Shared | Work/defense/heal motions | — | State unknown; flag to Loom |
| **Store, VIP, sales UI** | — | — | — | About 12 screens or states: store, item card, Gems wallet, VIP badge and perks, sale tag, restore, confirm, event card, daily goals, offline summary, First Thaw, test-mode banner | Plus T88 cosmetics art (4 items) |

**Totals:** about 16 new + 3 character verifications + 1 dog + 1 Midnight Man = **21 models** (22 with Briar Vale), **about 5 rigs** (dog, Midnight Man, three character confirmations), roughly **35–45 animation clips or sets** to author or review (dog 10, Midnight Man 12 including combos and throw, shared set review ×3, about 10 machine state sets), **about 10 portraits/icons** plus the UI screens, and **28 reuse variants**.

Loom's time: the T05 visual-repair loop took about a month, and approvals, not geometry, were the slow part. A first-pass-then-polish plan is the only way this fits (section 13).

## 7. Store stub and its acceptance test (in the Dec 31 build)

**Design (Anvil + Codex):** one `BillingProvider` interface. A single switch `billing_mode` (`free_test` default, `play` later) selects the implementation. `free_test` is a local stub: every SKU price is $0 and labelled "FREE (test)", and no Google Play Billing client is created. The server-authoritative parts of T34/T41 run against a local stub ledger that keeps the same interfaces, so a real server can replace it in 2027 (assumption A3).

**Acceptance (BILL1–BILL7), all at $0, headless where possible:**

| Check | Pass condition |
|---|---|
| BILL1 purchase | Buying a cosmetic, a Gems pack and VIP each produces one receipt and one grant; a double tap or replayed callback does not double-grant |
| BILL2 grant | Gems balance changes only through receipts; the earned-money wallet and physical inventory are untouched |
| BILL3 restore | Wipe the local entitlement cache, restore: cosmetics, Gems and VIP return exactly once |
| BILL4 VIP perks | Each perk on the approved list works. A difficulty fixture run (same seed, VIP on vs off) gives identical raid timing, bill sizes and level minutes |
| BILL5 sale state | A sale shows a dated window and a tag. A UI scan finds no countdown widget or "ends in" text. Price display stays "FREE (test)" with no struck-through fake list price |
| BILL6 no billing calls | A counter on the provider boundary reads 0 real-billing calls. A build check finds no `com.android.billingclient` class loaded in `free_test` |
| BILL7 spend-blind | A static check that the Challenge Director and level data never read purchase, VIP or Gems state. The existing guard `PLEDGE` and the sim check E9 (`grep` for purchase terms in `economy_w1.json` = 0) still pass |

Switching to `play` is a 2027 task (section 11).

## 8. Lane plan to Dec 31

### Capacity (assumptions)

- **A1.** Codex and ChatGPT/Dot run on Kaleb's side and are not charged to the team cap. The 12% per day cap applies to the agent lanes (Anvil, Forge, Loom, Warden, Beacon, Compass, Alfred). I cannot convert 12% into tasks. Working rule: each agent gets one batched deliverable per day; Warden gates per merge group, not per PR; Compass runs a 200-run sim only when level data or economy numbers change; Loom submits art in batches.
- **A2.** Codex runs one job at a time, 2–10 h each. I assume Kaleb can keep a job running about 6.5–8 h of each day, holidays included.
- **A3.** The server-authoritative economy, LiveOps time and cloud continuity run on local stubs at Dec 31. The real server is 2027.

**Freed by moving Play release work to 2027 (R-F), given to the critical path:** Beacon's whole Dec 31 lane (T87 drafts: data safety, content rating, privacy policy, listing) becomes content support: store, VIP, event and onboarding copy, caption text, and a second Fold7 test-pass reader for Warden. Codex frees about two jobs (T82 finishing, T81 upload and Play vitals). ChatGPT frees about two slots (listing and policy copy). Forge frees about two days (PAD verification, internal-track upload). The store is kept (R-G), so Anvil, Codex and ChatGPT store work is not freed.

### Codex queue (my estimate)

| Group | Tasks | Jobs | Hours |
|---|---|---|---|
| Fold and fixes (#143 perf, #147 clearances) | — | 2 | 8 |
| 50-level loader + save identity | T12, T14 | 1 | 6 |
| L11–50 templates: bills from stock, offline production, daily goals, recipes | T11, T17–T19 | 3 | 18 |
| Rubber chain (#149) | T19 | 1 | 5 |
| Director retune + spend-blind guard | T13 | 1 | 5 |
| Tower, gate, wall logic | T03, T22 | 2 | 10 |
| Garage, truck, caravan L27, fuel | T20, T53 | 1 | 5 |
| Survivors to 6 | T23 | 2 | 10 |
| Dog, owl | T24, T27 | 2 | 10 |
| Population safety | T31 | 1 | 6 |
| Characters 2–4, Midnight Man | T59–T61 | 3 | 16 |
| Store, Gems, VIP, sales, billing stub, BILL tests | T34–T36, T40 | 4 | 22 |
| LiveOps | T37–T39 | 3 | 15 |
| Security, continuity, telemetry | T41–T43 | 3 | 14 |
| Audio, day/night, weather | T54 | 2 | 10 |
| Accessibility, modes, share, onboarding | T55–T57, T86 | 3 | 14 |
| Fold7 perf and 4K | T56, T69 | 2 | 10 |
| Integration and bug reserve | — | 4 | 20 |
| **Total** | | **40 jobs** | **about 204 h** |

If Anvil takes the store UI skeleton and Forge the build pipeline, about six jobs leave the Codex queue, leaving **about 34 jobs and 175 h**. Over 27 days (Dec 5–31) that is **6.5 h a day with no day off**. That is the binding constraint, not art.

### Weekly milestones

**Week 1, Dec 5–11: fold, foundations, briefs.**
- Kaleb merges **#142** after Warden's gate (the fold). #141 → #140 → leaves follow. L1–10 test build on the Fold7 (M1, target Fri Dec 11).
- CX: loader + save identity (job 1); template engine started (job 2).
- GPT: store/VIP/sales spec and copy (unblocks the Codex store jobs); art-brief pack for all 42 entries; character, dog and Midnight Man briefs; re-pin #118 cells.
- LOM: first-pass Meshy batch 1 (smokehouse, woodshed, crew cabin, pump, refinery); C2–C4 fit check; dog model start; recover and check the Midnight Man GLB.
- CMP: L11–50 camp layout ruling (#144), fishing placement, dog unlock level; sim after the #118 re-pin.
- WAR: gate for the fold; Fold7 install matrix. FRG: signed build without Play. ANV: store skeleton on #120/#123. BEA: store, event and onboarding copy.

**Week 2, Dec 12–18: L11–30 playable, store working.**
- CX: templates, rubber chain, Director retune, tower ladder tiers, truck/caravan L27, store core (BILL1–BILL3).
- LOM: batch 2 (greenhouse, workshop, caravan post, smelter, kiln); C2–C4 sockets; dog rig; Midnight Man Sweep slice.
- Milestone: **L1–30 playable on the Fold7**, store at BILL1–BILL3, C2–C4 selectable.

**Week 3, Dec 19–25: L31–50 content, all systems present.**
- CX: survivors to 6, dog and owl jobs, population safety, VIP perks and sales (BILL4–BILL5), LiveOps stub, audio.
- LOM: batch 3 (expansion zone, frame bench, walls, radio tower, contract board); dog clips; Midnight Man combos.
- Milestone (**optional earlier test, replaces the old Dec 31 cut-line section**): **L1–50 walkable end to end on the Fold7 by Thu Dec 24**, first-pass art allowed, store present.
- Dec 25 assumed light.

**Week 4, Dec 26–31: integrate, gate, hand off.**
- Feature freeze Sat Dec 26 noon; bug fixes only after Mon Dec 28.
- WAR: T58 and T69 on the Fold7, T63 full $0 pass, T66 exploit review, BILL1–BILL7. CMP: T33, T64, final sims. FRG: signed build and T70 manifest.
- Milestone: **signed complete W1 build on the Fold7, Thu Dec 31.**

### Merge order and dependencies

1. **#142** (carries #124–#139 content, 613 commits). Needs the Q1 ruling on model binaries and a Warden gate.
2. **#141**, then **#140**.
3. Leaves on #140: **#143**, **#146**, **#147**, **#148**, **#150**; then **#151** (on #147) and **#144** (on #143).
4. Close **#124–#139** as contained, after confirming nothing unique remains (they sit on `alfred/t12-m1-levels-2026-12-01`, which is 23 commits behind main).
5. **#145** (on `codex/w1-main-runtime-base-2026-12-03`) is independent; re-check it after step 1.
6. Docs PRs (#149, #152) merge independently of the runtime.
7. Then in code order: loader/save identity → templates → Director and tower ladder → L27 truck and rubber → survivors/pets → characters → store → LiveOps → gates.

Hard dependencies: T12 loader before any L11–50 content. The VIP perk list (GPT) before the VIP job. Dog model and rig (LOM) before the dog jobs. Rig and sockets for C2–C4 and Midnight Man before their integration job.

## 9. Critical path (half confirmed, half corrected)

**The guess was art and rigging. I only half confirm it.**

- **The binding path is the serial Codex queue.** About 34–40 jobs and 175–204 h must run one at a time inside 27 days. That alone needs 6.5–7.6 h a day every day. Any added job pushes the date.
- **Art and rig is the second path and it gates acceptance, not coding.** Much of the character work already exists in code (three characters, Midnight Man clips and combos, portraits). The new work is the dog (model, rig, 10 clips), 16 new models, and Midnight Man's final GLB and clips.
- Path: fold #142 → loader/save identity → templates → L11–50 content (needs Loom batches 1–3) → survivors/pets/characters → store → Fold7 gates → handoff.

## 10. Pledge review of Gems, VIP and sales (flagged, not edited)

I checked the wording against three tests: VIP gives only cosmetic or convenience perks that never touch difficulty, timers or progression; Gems can't buy progression; sales have no countdown timers.

**Stale (Kaleb's Dec 1 no-ads ruling):**
- `Docs/Production/HAVENLINE_BUILD_PLAN_V2.md:15` and `:138`: "only opt-in rewarded ads and priced cosmetics".
- `Docs/Production/DEPENDENCY_GRAPH.json:1342`: "Rewarded ads, if any, are opt-in only."
- `Docs/Production/ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md:838` (and `.json:2885`): "Optional rewarded ads, if adopted, remain optional and never required."
- Related: matrix `.md:828`: "no gacha, loot boxes or forced/mid-play ads" bans only *forced* ads.
- Open PR #114 is the natural place to fix these. I did not edit any of them.

**VIP is not defined as cosmetic or convenience.**
- Matrix `.md:850` (T36): "Permanent VIP must show lasting benefits and preserve fair normal-player progression." "Lasting benefits" can be read as gameplay benefits. No sentence says VIP never changes difficulty, timers or progression.
- Matrix T36 "Next action": "Define each perk with exact UI wording and persistence proof before review." So no perk list exists yet.
- `COMPLETENESS_STANDARD.md:41`: "VIP is an entitlement."
- Plan `:15` says T36 "may only sell clearly priced cosmetics", which sits uneasily with "lasting benefits". **Fix by definition, not by rewording:** the approved perk list (GPT job 1) states VIP perks are cosmetic or convenience only, and BILL4 tests it.

**Gems: nothing states what they may buy.**
- Cosmetic-only is stated for T34 only in the pledge sentence at plan `:15`/`:138`. T34 itself (matrix `.md:800` ff.) says only "server-authoritative" and "separate from physical earned inventory".
- `GAMEPLAY_DEPTH_STANDARD.md:109`: "Optional premium purchases preserve their stated value and cannot become the only recovery, required-worker-intelligence or basic carrying path." That wording permits premium purchases that touch recovery, worker intelligence or carrying, as long as they are not the only path. That conflicts with "Gems can't buy progression" and cosmetics-only.
- `GAMEPLAY_DEPTH_STANDARD.md:35` lists only "forced premium revival" as a default exclusion, which leaves optional premium revival open. `WHOLE_GAME_COMPLETENESS.json:173` says "no paid revive", so the two files disagree.
- This is the one I call a **real conflict.**

**Sales and countdowns.**
- Matrix `.md:938` (T40): "Weekly/seasonal/holiday/sale rotations must keep honest value and clear dates; avoid pressure countdowns and confusing bundles." "Avoid pressure countdowns" is softer than the plan's "no countdown pressure" and allows a non-pressure countdown.
- `WHOLE_GAME_COMPLETENESS.json:380` uses "server-time expiry". Expiry is fine as a date, but nothing forbids showing it as a ticking timer.
- Plan `:138` lists "sale rotation" under launch LiveOps with no countdown ban in that sentence.
- Not a breach as written, but BILL5 enforces "dates only, no timer widget".

**Free test mode (R-G).** A sale on a $0 item has no real discount, so test mode must not show a struck-through list price, or it would model the "fake discount" the plan forbids (`:138`). BILL5 covers this.

## 11. 2027 launch phase (separate from the Dec 31 plan)

**Not in any Dec 31 lane.** It starts when Kaleb decides to launch.

Prerequisites:
1. Dec 31 Fold7 build accepted, with the T63/T66/T67/T69 evidence retained.
2. Kaleb creates or confirms the Play Console account and the app record.
3. **T82** Play Asset Delivery finished and verified with the native-4K content (#141 stays in the stack, dormant). The Play size warning stays accepted per Kaleb's earlier ruling.
4. **Billing switch to `play`:** real Play Billing, SKUs with real prices, server-authoritative balances on a real backend (T34/T41/T43), restore and refund consistency. BILL1–BILL7 re-run in `play` mode on internal test accounts.
5. **T83** Play Console vitals; **T81** internal-track upload.
6. **T87** (Beacon drafts, Kaleb owns the account): app setup, data safety, target SDK, content rating, privacy policy, listing, review submission.
7. **Closed test:** at least 12 testers opted in for 14 consecutive days. This clock cannot be compressed.
8. Google grants production access.
9. **T68** native 4K/60 phone evidence on physical phones, if Q4 says it is needed.
10. **T70** production release.

## 12. Resolved and open

**Resolved by the rulings:** late pets (R-B); Characters 2–4 and Midnight Man (R-C); Gems, VIP and sales stay as planned (R-D); target date and store scope (R-E, R-F, R-G). T16 fishing and the T24 dog stay as Compass planned to settle them (section 5): fishing placement and the dog's free, optional unlock level are set in the L11–50 data in week 1; pets never appear in a bill or exit.

**Still open:**

- **Q1 (binaries).** Merging #142 adds about 125 model binaries to the public repo, which already holds 405. Do we merge as is, move them to LFS or a private asset store first, or accept it?
- **Q2 (Briar Vale).** The runtime already registers a sixth playable, Briar Vale (poison and vine combos). In or out of World 1?
- **Q3 (VIP perks).** Approve this default: VIP perks are cosmetic or convenience only (profile frame, name colour, a VIP-only cosmetic set, extra wardrobe or loadout slots). Nothing touches difficulty, timers, offline caps, production rates or progression. Is that the intent?
- **Q4 (device scope).** Dec 31 acceptance on the Fold7 only: is T68 phone certification (other phones) a 2027 item? Default: yes.
- **Q5 (fallback).** If section 13 shows Dec 31 slipping, do you want the first-pass-art fallback (a complete build with all features and every ruling in place, final art and some evidence after Dec 31)?
- **Q6 (stub server).** Confirm the server-authoritative economy, LiveOps time and cloud continuity may run on local stubs at Dec 31.

## 13. Honest read on Dec 31

**Is it realistic fully parallel?** Not at full quality. Two numbers decide it: the Codex queue needs about 6.5–7.6 h a day for 27 straight days, and Loom must deliver 21–22 models, about 5 rigs and 35–45 clips with approval loops that took a month on T05.

| Outcome on Dec 31 | My confidence |
|---|---|
| Every system present and L1–50 playable on the Fold7 with first-pass art, store working at $0, BILL1–BILL7 passing | about 40% |
| The same with final art, all critic scores and the sustained 4K/60 evidence | about 10% |

**If Dec 31 is held to the fuller bar, my estimate is that the build lands between Jan 24 and Feb 7** (median Jan 31). That is earlier than the previous late-February figure only because the Play work (the 14-day closed test, listing) is out of the path. It is an estimate, not measured velocity.

**What makes it slip, in order of likelihood:**
1. The Codex queue loses even two days (each lost day is about 6.5 h).
2. Any new job (Briar Vale, a later ruling, rework after Fold7 testing).
3. Loom approval loops on the 16 new models and the dog.
4. The fold: #142 has 613 commits unreviewed as a unit, and Q1 is unresolved.
5. Gates failing late (a defect found in week 4 with no time to fix).
6. Midnight Man's GLB cannot be found or does not fit the rig.

**Fallback that keeps a complete W1 build on the Fold7 by Dec 31 without breaking the pledge** (needs Q5):
1. First-pass art for the 16 new models: Meshy models used unmodified at uniform scale, reuse variants as retints. Final art follows in January.
2. Gate, tower and wall tiers ship as the planned visual tiers only (they never change stats).
3. Briar Vale stays hidden if Q2 says out.
4. LiveOps ships First Thaw and one weekly rotation on the local clock; the rest of the rotation catalogue follows.
5. Cloud continuity ships as local export and restore on the stub.
6. T57 share and Battery mode drop to January.
7. Sustained 4K/60 certification (full T69 evidence) and the C5 critic pass move to January; the Dec 31 build still passes the Fold7 functional gates.

Every ruling stays in place (dog, owl, C2–C4, Midnight Man, Gems, VIP, sales at $0) and the pledge is untouched. The fallback reduces art finish and evidence depth, not scope. If Kaleb says no to any of items 1–7, that item stays in and the date moves.

## 14. First jobs

**Codex, in priority order:**
1. **Loader and save identity.** From #142's head, make the level loader load all 50 records from the #118 data, and add `world_id` plus local level to the save with a migration. *Accept:* all 50 records load; schema rejection (14 cases) and Level 1 parity (692 checks) still pass; a v18 save migrates and reloads; a Level 10 replay still totals 353 bundles.
2. **L11–50 template engine.** Multi-kind bills drawn from stock, offline production and daily goals from L11, storehouse offline cap 8 h → 12 h at L21, recipes (refinery, smelter, coal kiln, frame bench). *Accept:* `verify_world1_l11_l50.py` guards pass on the loaded data; a headless replay of L11–L20 matches the data bills; offline-cap and skip-dailies fixtures pass.
3. **Store foundation.** `BillingProvider` with the `free_test` default and the single switch, local receipt ledger, Gems wallet, VIP entitlement and sale state, over #120/#123. *Accept:* BILL1, BILL2, BILL3 and BILL6 pass; the BILL7 static check passes.

**ChatGPT/Dot, in priority order:**
1. **Store, Gems, VIP and sales spec and copy.** The VIP perk list (per Q3), SKU table (all $0 test), screen copy, sale-state wording without timers, restore flow. *Accept:* every perk marked cosmetic or convenience and linked to a BILL4 fixture; no countdown wording; no list-price strike-through; Compass signs it against section 10.
2. **Art-brief pack for L11–50 and the dog.** One brief per item: the 16 new models and 28 reuse variants, icons, dog model/rig/10 clips, with references, dimensions on the belt scale and the 1.90 m actor scale, reuse source and priority. *Accept:* briefs cover the 42 entries plus pump, refinery, dog and icons; Loom confirms the list is complete and buildable.
3. **Character and Midnight Man kit brief.** C2–C4 socket maps and fit checklist, Midnight Man clip list (9 clips, 3 combos, throw, batarang), owl rescale target, HUD portrait set. *Accept:* each item has references, clip names with durations and contact beats, and a pass/fail check Warden can run.

## 15. Top risks

- **R1. The Codex queue.** One job at a time and no slack (section 9).
- **R2. Loom approvals.** 21–22 models and the dog rig inside four weeks.
- **R3. The fold.** 613 commits and 530 model binaries enter at once (Q1).
- **R4. Scope growth.** Each new ruling adds jobs; Briar Vale is already in code.
- **R5. Cut-list drift.** The runtime has `field_camp_dock.gd` and a truck "redock" QA fixture (`qa_0107_issue05_truck_redock.gd`) while the cut list says no truck dock. The data guard checks level data, not runtime. Forge should confirm it is the garage door and not the cut dock before L27.
- **R6. Pledge wording.** The Gems wording at `GAMEPLAY_DEPTH_STANDARD.md:109` is a real conflict until the perk list and the BILL tests make it moot (section 10).
