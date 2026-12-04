# World 1 full scope, lane plan and build order (T01–T80)

**Status: proposal (docs only), rev 3.** Compass, Fri 2026-12-04, about 5:45 PM ET (America/Detroit). Rev 3 applies Kaleb's six answers of 5:33 PM (R-H to R-M). Kaleb merges. This changes no code, data, task state or dependency graph, and it edits none of the plan files it flags. No account was created and no Meshy credit was spent.

**Everything dated below is an estimate. No velocity was measured.** Backend free-tier limits in section 7b come from the official pricing pages, read Dec 4, 2026; Meshy credit prices from Meshy's API pricing page, same day. Job hours are my guesses inside the 2–10 h band Alfred gave for Codex jobs. Confidence figures are judgement.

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
| R-H | 2026-12-04, 5:33 PM card, relayed 5:37 | **Merge #142 as is.** Its model binaries stay in the public repo for now; not a blocker. (Answers Q1.) | Kaleb on Alfred's card, relayed by Alfred |
| R-I | same | **Briar Vale is playable in World 1.** Six playables: Characters 1–4, Midnight Man, Briar Vale. (Answers Q2.) | same |
| R-J | same | **VIP:** keep Compass's perk list and fold in Alfred's extras that fit the pledge (pet outfits for dog/owl, camp decoration themes, truck paint, VIP badge and emotes, photo-mode filters, extra blueprint/loadout slots, a monthly VIP cosmetic drop). The monthly drop must be a fixed, known item, never random. Slots must not speed up production or progression. (Answers Q3; my keep/drop list is section 10.) | same |
| R-K | same | **Test phones are the Galaxy Z Fold7 and the Z Flip7.** The Flip7's cover screen and main screen join the perf and UI matrix. (Answers Q4; replaces "Fold7 only" in R-F.) | same |
| R-L | same | **Final art by Dec 31. No first-pass fallback.** (Answers Q5; the rev 2 fallback is removed.) | same |
| R-M | same | **Server economy, LiveOps and cloud saves run on real servers by Dec 31, not local stubs.** Billing stays stubbed at $0 until the Google launch. (Answers Q6; replaces assumption A3.) | same |

Earlier rules still in force: Kaleb's Dec 1 ruling (no ads of any kind, including rewarded); the cut list (no forge, metal bench, separate material counter, truck dock, survivor 7, post-L50 escalation); W1 completable at $0. R-F still holds for the Play work (no launch this year); its "Fold7 only" device scope is replaced by R-K.

## 2. What I read (as of the date above)

- `main` @ `c7749caf0` (#118, #119, #122 merged; #142, #149 and #152 are the open PRs based on main).
- `HAVENLINE_BUILD_PLAN_V2.md`, `WORLD1_SCHEDULE_2026-11-30.md`, `WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.json` (on main only the `.json` is current; the `.md` copy sits under `History/…/planning/`), `CURRENT_WORLD_PLAN.md`, `TASK_REFERENCE_MATRIX_T01_T80.md`, `GAMEPLAY_DEPTH_STANDARD.md`, `COMPLETENESS_STANDARD.md`, `WHOLE_GAME_COMPLETENESS.json`, `DEPENDENCY_GRAPH.json`, `Docs/Production/T01`–`T13`, `L1-10-level-spec.md`, `L11-50-level-spec.md`, `T85-rev6-loom-asset-list.md`.
- Open PRs #124–#152 (bases, heads, merge state, and whether each head is an ancestor of #142's head), file lists of `codex/w1-levels-2-10-2026-12-02` @ `c75133649` and `codex/w1-suite-green-2026-12-03` @ `bde462d7e`, and the Midnight Man branch `alfred/midnight-man-motion-pilot-2026-11-29`.
- Rev 3 web reads (backend pricing only, plus Meshy credit prices): supabase.com/pricing and Supabase docs, firebase.google.com/pricing, PlayFab pricing and Evaluation Mode pages, heroiclabs.com/pricing, github.com/heroiclabs/nakama-godot, oracle.com/cloud/free, docs.meshy.ai/en/api/pricing.
- Method: doc reading, grep, and `gh`/`git` reads. No sims, no builds, no engine files opened beyond names and a few constants.

## 3. Key findings

1. **The runtime is not on main, but one PR carries all of it.** I checked ancestry: the heads of #124, #125, #126, #128, #129, #130, #131, #133, #134, #136, #137, #138 and #139 are all ancestors of #142's head (`codex/w1-suite-green-2026-12-03`, `bde462d7e`). That head is 613 commits ahead of main and 0 behind. #141 → #140 → {#143 → #144, #146, #147 → #151, #148, #150} stack on top of #142. So the "fold the stack onto main early" job is: merge **#142**, then walk the chain upward. #124–#139 then become redundant and can be closed as contained. `gh` shows #142 as 0 files changed; I assume that is a display limit on a diff this large, not an empty PR.
2. **Public-repo binaries (settled by R-H).** `main` holds 405 model-binary blobs over 1 KB; #142's head holds 530, none as LFS pointers. Kaleb ruled the merge goes ahead as is and the models stay public for now. The docs rule "no model binaries in the public repo" still binds new work by Compass; I add none.
3. **More character work exists than the docs say.** On the runtime branches `field_player_wardrobe.gd` maps characters 2, 3 and 4 to `Character2/3/4Compact.glb` (8.4–9.1 MB each with three textures), and registers **id 5 Midnight Man** and **id 6 Briar Vale** (`T06_CHARACTERS`). `field_roster_motion.gd` already holds clip data for Midnight Man (jab, cross, sweeping_kick, advancing_punch, rising_knee, heavy_stomp, side_step_kick, spinning_backfist, shadow_throw; 3 combos) and Briar Vale (poison_kiss, vine_lash, root_rupture; 3 combos). `field_roster_effects.gd` exists. Portraits `camp_portrait_c2/c3/c4.png`, `t06/midnight-man-portrait.png` and `t06/briar-vale-portrait.png` exist. **`midnight-man.glb` and `briar-vale.glb` are referenced by code but are not on the branch trees I read.** The Midnight Man README still says "concept art and gameplay design only; no model, rig, runtime roster slot", which is out of date against the code. I could not open any GLB, so rig quality, skeleton fit and the 1.90 m / no-backpack rule from the frozen set (#116) are unverified.
4. **Briar Vale is in World 1 (R-I).** Her code (clips `poison_kiss`, `poison_kiss_retreat`, `vine_lash`, `root_rupture`; combos "Deadly Bloom", "Briar Trap", "Thorn Retreat") and portrait exist; her GLB does not, so she joins Loom's rig load and the Codex queue (sections 6 and 8).
5. **The dog has no runtime, model or clips.** Only review references exist (`LivingWorldTurnarounds/2026-11-28/…/guardian-dog.md`, PR #110). The owl exists (`expedition_owl.glb`, `_authored`, `_strike`, three owl sounds). Kaleb has said the pets are too small, especially the owl.
6. **Store pieces exist as stubs.** #120 is the test store with fake billing, #123 is T88 phase 1 (four cosmetics). I found no Gems wallet, VIP, sales or server/network code. Under R-M the economy, LiveOps time and cloud saves need a real backend (section 7b); only billing stays a stub.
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
| T24 | Guardian dog | **W1 (R-B)** | Ruled in; VIP pet outfit (R-J) | **No runtime, model or clips.** Review refs only (#110) | T06, T07, T14 | L, Team | LOM (model, rig, clips, outfit) · CX · GPT (brief) |
| T25 | Gray wolf | **Later (R-B)** | Ruled out of W1 | Locked | — | — | — |
| T26 | Fox | **Later (R-B)** | same | Locked | — | — | — |
| T27 | Owl | W1 | Ruled in; Kaleb: too small; VIP pet outfit (R-J) | Branch `field_owl.gd`, `expedition_owl*.glb` | T06, T07, T14 | M | LOM (rescale, outfit) · CX |
| T28 | Male lion | **Later (R-B)** | same | Locked | — | — | — |
| T29 | White tiger | **Later (R-B)** | same | Locked | — | — | — |
| T30 | Brown bear | **Later (R-B)** | same | Locked | — | — | — |
| T31 | Companion jobs, population safety | W1 | Dog + owl + survivors; proof needs 2 species | Branch `field_roster_*.gd`, `field_companion_motion.gd` | T15, T23, T24, T27 | L | CX · WAR |
| T32 | Complete World 1 L1–50 | W1 | The scope | L1–10 on the stack; L11–50 data merged (#118 draft); not built | T12–T23, T31, T85 | XL, Team | CX · LOM · CMP · GPT |
| T33 | Economy validation (T33b) | W1 | $0 and value proof | T85 rev 7 merged; #149 open | T12, T17–T20, T32 | M | CMP |
| T34 | Gems (premium economy) | **W1 (R-D)** | Cosmetic-only per plan; **server ledger at Dec 31 (R-M)** | #120 fake billing; no wallet code | T14, T33, T91 | M–L | ANV · CX |
| T35 | Store, billing, entitlements | W1 | Billing stays a free test stub behind one switch (R-G, R-M); entitlements live on the server | #120, #123 | T34 | M | ANV · CX |
| T36 | Permanent VIP | **W1 (R-D, R-J)** | Perk list in section 10 | No code | T35 | M | GPT (spec) · ANV · CX · LOM |
| T37 | LiveOps Director | W1 | R-A; **server time (R-M)** | Locked | T12, T14, T33, T34, T91 | L | CX |
| T38 | Event Composer and Validator | W1 | R-A | Locked | T37 | M | CX · GPT (content) |
| T39 | The First Thaw event | W1 | Named event | Locked | T32, T33, T38 | M | GPT (content) · CX |
| T40 | Rotations / sales | **W1 (R-D)** | Dated, no countdown | Locked | T38, T39 | M | CX · GPT (copy) |
| T41 | Anti-cheat, economic security | W1 | Purchases exist, even free; **server-side checks (R-M)** | Locked | T14, T34–T38, T91 | L | CX · WAR |
| T42 | Telemetry, crash | W1 | Local diagnostics; no third-party analytics needed at Dec 31 | #133 (APK CI); rest Locked | T13, T14, T37, T41 | M | CX |
| T43 | Identity, cloud continuity | W1 | **Real cloud saves at Dec 31 (R-M)** | Locked | T14, T41, T91 | L | CX · FRG |
| T44–T52 | Worlds 2–10 | **Later** (9) | Other worlds | Locked | T32, T43, T44 | XL each | — |
| T53 | Transport continuity | **Split** | W1: local truck and routes (in T20). Later: inter-world travel | Truck on branch | W1: T20, T32 | W1: S | CX (in T20) |
| T54 | Day/night, weather, audio, feedback | W1 | Launch quality | Branch `field_audio.gd`, `field_aurora.gd`, `field_environment.gd` | T32, T53 (W1) | L, Team | CX · LOM (audio/FX) |
| T55 | Accessibility, controls | W1 | Launch requirement; **Flip7 cover-screen layout (R-K)** | Branch `field_accessibility.gd`; #130 | T07, T43 | M | CX · BEA (captions text) · LOM (small-screen UI) |
| T56 | Performance modes | W1 | **Fold7 and Flip7 4K/60 (R-K)** | #143, #138 | T42, T54, T55 | L | CX · FRG |
| T57 | Shareable milestones | W1 | In scope, off the critical path | Locked | T12, T43 | S | CX |
| T58 | Phone/tablet/foldable acceptance | W1 | **Fold7 (cover, main) and Flip7 (cover, main) at Dec 31 (R-K)** | Device runs | T43, T54–T56 | M | WAR · FRG |
| T59 | Character 2 rig and motion | **W1 (R-C)** | Ruled in | Model in wardrobe (`Character2Compact.glb`), portrait `camp_portrait_c2.png`; final rig/motion review not done | T58 | M, Team | LOM · CX · WAR |
| T60 | Character 3 | **W1 (R-C)** | same | `Character3Compact.glb`, `camp_portrait_c3.png` | T58 | M | LOM · CX · WAR |
| T61 | Character 4 | **W1 (R-C)** | same | `Character4Compact.glb`, `camp_portrait_c4.png` | T58 | M | LOM · CX · WAR |
| T62 | Progression acceptance | **Split** | W1: L1–50. Later: 500 positions | Locked | T33, T43, T54, T58 | M | WAR · CMP |
| T63 | $0 completion test | **Split** | W1: per 10-level band. Later: each world | Pass 1 on L1–10 in M1; sims in `sim/` | T33/T85, T62 | M | CMP · WAR |
| T64 | Purchase value / fairness | W1 | Cosmetic value | Locked | T35, T36, T62, T63 | S | CMP |
| T65 | LiveOps rehearsal | **Split** | W1: events and store flows on the real server, billing stubbed. Later: each update | Locked | T39, T40, T62, T64 | M | WAR |
| T66 | Security/exploit review | W1 | Gate | Locked | T41, T43, T65 | M | WAR · CX |
| T67 | Reference/regression acceptance | **Split** | W1 content now | Reference freeze #116; Locked | T62–T66 | L | WAR · LOM |
| T68 | Native 4K/60 phone evidence | **Split** | **W1 now on the Flip7 (R-K)**; other phones and later updates after | Locked | T67 | L | WAR · FRG |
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
| T88 | Cosmetics | W1 (plus the R-J VIP extras) | — | #123 | ANV · LOM (art) |

**Proposed new IDs (not created; Alfred owns task IDs):** T89 Midnight Man playable (R-C), T90 Briar Vale playable (R-I), T91 Backend (server economy, LiveOps time, cloud saves; R-M). Until Alfred rules, they ride under T59–T61 and T43.

### Counts (T01–T80)

| Bucket | Count | Tasks |
|---|---|---|
| World 1 | **47** | T01–T11, T13–T24, T27, T31–T43 (T34–T36, T40 per R-D), T54–T61, T64, T66 |
| Split | **9** | T12, T53, T62, T63, T65, T67, T68, T69, T70 |
| Later only | **14** | T44–T52 and T25, T26, T28, T29, T30 |
| Missing | **10** | T71–T80 |
| Needs ruling | **0** | R-H to R-M settled Q1–Q6; new questions are in section 12 |

(47 + 9 + 14 + 10 = 80.) Rev 1 had 41 / 9 / 9 / 10 with 11 needing a ruling. R-B moved five pets to later; R-C and R-D moved T34, T36, T40 and T59–T61 into W1.

## 6. Loom's art and rig load (estimate)

Counts come from the asset list, the frozen reference set and the runtime file lists. "Exists" means a file or code entry is on a branch, not that it was reviewed or approved.

| Area | Models | Rigs | Animation sets / clips | Portraits, icons, other | Notes |
|---|---|---|---|---|---|
| **L11–50 content** (42 entries, 40 levels) | **14 new** (smokehouse, woodshed, crew cabin, caravan post, greenhouse, workshop tier 2, smelter, coal kiln, expansion zone, frame workbench, wall segment 1, radio tower base, contract board, radio tower signal) + **oil pump, refinery** = 16 | — | Station working states (idle, working, output, full/blocked) for about 10 machines | Icons: jerky, caravan order, greenhouse/food, contract, offline-cap badge; rubber chain (#149): resin, latex, cured rubber | **28 reuse variants** (fence 1–3, lane 2, tower tier fittings 2–5, 3 tower and 4 gate visual tiers, racks, loft, storehouse extension, beds, wagon bay, yard, kiln 2, zone 2, cabins ×2, walls 2–3, radio mast): retints and add-ons |
| **Characters 2–4** | 3 exist (`Character2/3/4Compact.glb`); verify against the frozen fronts (1.90 m, no backpack) | 3: confirm they bind to the shared skeleton contract | Shared procedural movement set (idle, walk, run, carry, harvest, attack, hurt, campfire heal); gait review for each | 3 camp portraits exist; 3 HUD portraits to the C1 CoatA190 spec (#146) to check; **3 tool-socket maps** (only `character1_sockets.json` exists) | The retarget risk is sockets and orbit-tool contact per body. T59–T61 need the C5 motion critic |
| **Midnight Man** | 1: GLB referenced but **not on the branches I read** | 1 plus cape/hair secondary bones | 9 melee/throw clips and 3 combos exist as code data; need real rig clips, contact windows per beat, VFX last | Portrait exists; **batarang prop** (new), shadow-trail FX | Follow `MOTION_PILOT.md`: Sweep first, then Breakthrough, Rebound |
| **Briar Vale** (R-I) | 1: GLB referenced but **not on the branches I read** | 1 plus vine secondary bones | 4 clips (poison_kiss, poison_kiss_retreat, vine_lash, root_rupture) and 3 combos exist as code data; need rig clips, contact windows, vine FX | Portrait exists; HUD portrait to the #146 spec | Same pipeline as Midnight Man; 1.90 m actor scale check |
| **Dog** | 1 new | 1 new quadruped | About 10: idle, walk, run, alert, bark, bite, work/fetch, carry, hurt, heal/rest | Icon, portrait, 3–4 sounds | No runtime asset exists |
| **Owl** | exists | exists | Flight, dive, strike, equip exist | Rescale (Kaleb: too small) | Small |
| **Survivors 1–6** | Confirm variants for survivors 4–6 | Shared | Work/defense/heal motions | — | State unknown; flag to Loom |
| **Store, VIP, sales UI** | — | — | — | About 12 screens or states: store, item card, Gems wallet, VIP badge and perks, sale tag, restore, confirm, event card, daily goals, offline summary, First Thaw, test-mode banner, plus a "sign in / sync" state for cloud saves | Plus T88 cosmetics art (4 items) |
| **VIP extras (R-J)** | Camp decoration theme 1 (about 3 props); first monthly drop item | — | 2 emotes × 6 playables (shared skeleton where it binds; Midnight Man and Briar Vale may need their own) | Dog outfit, owl outfit, truck paint, VIP badge and frame, 3 photo filters (shader presets, no art) | Section 10 lists what was kept |
| **Flip7 UI (R-K)** | — | — | — | Cover-screen HUD layout (small, near-square), main-screen layout check, portrait and icon legibility at cover size, store and sync screens at cover size | Fold7 cover and main screens checked too |

**Totals:** about 16 new L11–50 models + 3 character verifications + dog + Midnight Man + Briar Vale + batarang + about 4 cosmetic pieces = **about 27 models**, **about 6 rigs** (dog, Midnight Man, Briar Vale, three character confirmations), roughly **50–60 clips or sets** to author or review (dog 10, Midnight Man 12, Briar Vale 7, shared set review ×3, about 10 machine state sets, 12 emote retargets), **about 12 portraits/icons**, 4 cosmetic textures, the UI screens in two extra layouts (Flip7 cover and main), and **28 reuse variants**. Every item is at **final quality by Dec 31 (R-L)**.

Loom's time: the T05 visual-repair loop took about a month, and approvals, not geometry, were the slow part. With no first-pass fallback (R-L), every model needs its final approval inside the four weeks. That is the second critical path (section 9).

### Meshy credits (estimate against the 2,000-credit cap; nothing spent without Kaleb's OK)

Prices are Meshy's **API** prices (https://docs.meshy.ai/en/api/pricing, read Dec 4, 2026): Image to 3D on `meshy-7.1` 20 credits mesh only or 30 with 2K/4K texture; Retexture 10; Remesh 5; Auto-rigging 5; Animation 3 per action. Meshy's Help Center notes the Free plan has no API access, and a third-party guide (Troiana, checked Nov 4) says remesh, rigging and the included animations cost 0 in the web app, so web-app use would cost less than this table. `meshy-7` stops working for 3D generation on Dec 31, 2026, so use `meshy-7.1`. Meshy auto-rigs quadrupeds but gives them walking animations only (https://docs.meshy.ai/en/webapp/guides/3d-model/rigging), so the dog's other 9 clips are hand-made by Loom.

Workflow assumed: mesh-only tries first (20 each, 2 tries), then retexture the keeper (10) and remesh it (5) = **55 per new model**.

| Item | Count | Per item | Credits |
|---|---|---|---|
| L11–50 new models (14 + pump + refinery) | 16 | 55 | 880 |
| Reuse variants that need a retexture (rest are Blender edits, 0) | about 14 of 28 | 10 | 140 |
| Dog: model, quadruped rig, walk | 1 | 55 + 5 + 3 | 63 |
| Midnight Man: regenerate, rig, up to 10 library actions (combos hand-keyed) | 1 | 55 + 5 + 30 | 90 |
| Briar Vale: same | 1 | 55 + 5 + 30 | 90 |
| C2–C4 re-rig, only if the fit check fails | 3 | 1 + 5 | 18 |
| Batarang prop | 1 | 30 | 30 |
| VIP extras: 2 pet outfits and truck paint (retexture), 3 camp-theme props, first monthly drop item | 7 | 10 or 55 | 250 |
| Survivor 4–6 variants (retexture) | 3 | 10 | 30 |
| **Planned total** | | | **about 1,590** |
| **Reserve for retries** | | | **about 410 (20%)** |

If the Midnight Man and Briar Vale GLBs are recovered from an earlier branch, about 180 credits come back. Owl rescale, icons and portraits cost no Meshy credits. I do not know how many of the 2,000 are already used (Q8). Proposed control: Loom asks Kaleb to OK each weekly batch with its credit line and the running total.

## 7. Store, billing stub and real server, with their acceptance tests (in the Dec 31 build)

**Design (Anvil + Codex):** one `BillingProvider` interface. A single switch `billing_mode` (`free_test` default, `play` later) selects the implementation. `free_test` is a local stub: every SKU price is $0 and labelled "FREE (test)", and no Google Play Billing client is created. **Billing is the only stub (R-M).** A $0 "purchase" in `free_test` produces a test receipt that the client sends to the **real server**, which validates it, writes the ledger row and grants Gems, VIP or the cosmetic. The Gems balance, entitlements, LiveOps windows and cloud saves live on the server (section 7b). In 2027 the `play` provider sends a real Play purchase token to the same server call.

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

BILL1–BILL3 now pass only when the grant is written by the server, not by the client.

Switching to `play` is a 2027 task (section 11).

**Server acceptance (SRV1–SRV7), on the real backend, both phones:**

| Check | Pass condition |
|---|---|
| SRV1 ledger authority | With the app's public key, a direct insert or update on the wallet, ledger or entitlement tables is refused (row-level security). Only the server functions change them |
| SRV2 idempotency | The same test receipt or grant request sent twice gives one ledger row and one grant |
| SRV3 server time | LiveOps windows and sale dates are decided on server time. Moving the phone clock a week forward or back opens or closes nothing |
| SRV4 cloud save | Save on the Fold7, restore on the Flip7 under the same account: level, inventory, cosmetics, Gems and VIP match exactly. A conflict keeps the newer save and a backup of the other |
| SRV5 offline | Play 30 minutes in airplane mode, reconnect: the save syncs, nothing is granted twice, and World 1 progress never needed the network |
| SRV6 no secrets | A static scan of the APK and the public repo finds only the public (anon) key; no service-role key, database password or function secret |
| SRV7 spend-blind | Extends BILL7: the Challenge Director and level data never read server wallet, VIP or entitlement state |

## 7b. Backend choice (R-M): free options compared

Limits below are from each official pricing page, read Dec 4, 2026. "Tester scale" means the Fold7, the Flip7 and, in 2027, a closed test of about 12–20 testers.

| | **Supabase Free** | Firebase Spark (free) | PlayFab Evaluation Mode (free) | Nakama, self-hosted | Nakama on Heroic Cloud |
|---|---|---|---|---|---|
| Pricing page | https://supabase.com/pricing | https://firebase.google.com/pricing | https://developer.microsoft.com/en-us/games/products/playfab/pricing/ and https://docs.xbox.com/services/playfab/pricing/evaluation-mode | https://github.com/heroiclabs/nakama (open source) | https://heroiclabs.com/pricing/ |
| Free-tier limits | $0, no card. Unlimited API requests; 50,000 MAU; 500 MB database; 5 GB egress; 1 GB file storage; Edge Functions 500,000 invocations/month; Realtime 200 peak connections and 2M messages/month; anonymous sign-ins included. **Paused after 1 week of inactivity; 2 active projects** | $0, no card. Firestore 1 GiB stored, 50K reads, 20K writes, 20K deletes per day, 10 GiB/month egress; Auth 50K MAU; Remote Config; Realtime DB 100 connections, 1 GB. **Cloud Functions "not applicable" on Spark**; they need Blaze (pay as you go, card attached; 2M invocations/month free) | $0. **1,000 lifetime player accounts per title**, up to 10 titles. CloudScript (classic), Multiplayer Servers and Insights not available in Evaluation Mode. Standard is $99/month | Software free. Needs a host: e.g. Oracle Cloud Always Free Ampere VM (https://www.oracle.com/cloud/free/), which needs a card for verification and may reclaim idle resources | **No free tier.** Managed hosting is sold; Satori (LiveOps) from $600/month |
| Godot 4 Android | Community addon `supabase-community/godot-engine.supabase` (MIT, 4.x branch). Its REST API (PostgREST, Auth, Edge Functions) also works from Godot's own `HTTPRequest`, so the addon is optional | Community only: GodotNuts GodotFirebase (REST) or GodotFirebaseAndroid (native, Godot 4.2–4.7) | No official Godot SDK; REST from `HTTPRequest` | **Official** client `heroiclabs/nakama-godot` v3.4.0 | Same official client |
| Server economy | Strong: Postgres transactions, SQL functions as the only write path, row-level security, a ledger table | Weak on Spark: no Functions, only security rules; a real authoritative ledger needs Blaze | Good built-in economy, but no custom server code in Evaluation Mode | Strong: built-in wallet and ledger, server runtime (TypeScript/Go/Lua) | Strong |
| LiveOps timing | Server `now()`, an events table with start and end dates; Edge Functions or SQL for windows | Remote Config (free) plus server timestamps | Title data; scheduling features limited in Evaluation Mode | Server runtime, server time | Satori is paid |
| Cloud saves | A saves table (JSON, version, updated_at) or Storage (1 GB) | Firestore | Player data | Storage engine | Storage engine |
| Lock-in | **Low**: open source, plain Postgres, self-hostable with Docker | High (proprietary) | High (proprietary) | Low (open source) | Low to medium |
| Stays free at tester scale? | Yes, far inside every limit. Risk: the 1-week pause | Saves and Remote Config yes; the server economy no (Blaze) | Yes (1,000 lifetime accounts is enough), but no server code | Software yes; hosting needs a card and someone to run it | No |

**Pick: Supabase Free.** It is the only option that is free with no card, gives a real server-authoritative path (Postgres functions plus row-level security), covers all three R-M pieces in one project, and keeps lock-in low because it is plain Postgres that can later be self-hosted or moved. **Runner-up: self-hosted Nakama** (best game features and an official Godot client) if Kaleb accepts a card-verified host and the upkeep; I would not start it before Dec 31 because nobody on the team owns server operations.

Supabase risks and how the plan handles them:
- **1-week inactivity pause.** Daily Fold7 and Flip7 testing keeps the project active through December. If it pauses, Kaleb restores it from the dashboard. Before the 2027 closed test, Pro ($25/month) removes the pause; that is a 2027 money decision for Kaleb.
- **Community Godot addon.** Codex wraps the backend in one `BackendService` script over `HTTPRequest`, so the addon is optional and swapping backends later touches one file.
- **Backups.** Forge exports the schema and data weekly to a private location, never the public repo.
- **Public repo.** Only the public (anon) key may appear in the build or repo; the service-role key and function secrets stay in the Supabase dashboard (SRV6).

**Account Kaleb would approve (nothing created yet):** one Supabase account at https://supabase.com/dashboard (sign up with Kaleb's GitHub or email), one **Free** organization ("Havenline"), one project (for example "havenline-w1", region near Kaleb), anonymous sign-ins switched on. No card, no paid plan. Kaleb creates it himself or approves Forge doing it, and invites Forge and Codex's working account as needed.

## 8. Lane plan to Dec 31

### Capacity (assumptions)

- **A1.** Codex and ChatGPT/Dot run on Kaleb's side and are not charged to the team cap. The 12% per day cap applies to the agent lanes (Anvil, Forge, Loom, Warden, Beacon, Compass, Alfred). I cannot convert 12% into tasks. Working rule: each agent gets one batched deliverable per day; Warden gates per merge group, not per PR; Compass runs a 200-run sim only when level data or economy numbers change; Loom submits art in batches.
- **A2.** Codex runs one job at a time, 2–10 h each. I assume Kaleb can keep a job running about 6.5–8 h of each day, holidays included.
- **A3 (rev 3, replaces the stub assumption).** The economy ledger, LiveOps time and cloud saves run on the Supabase Free project in section 7b from week 2. Billing stays the `free_test` stub. This assumes Kaleb approves the account by **Mon Dec 7**.

**Freed by moving Play release work to 2027 (R-F), given to the critical path:** Beacon's whole Dec 31 lane (T87 drafts: data safety, content rating, privacy policy, listing) becomes content support: store, VIP, event and onboarding copy, caption text, and a second Fold7 test-pass reader for Warden. Codex frees about two jobs (T82 finishing, T81 upload and Play vitals). ChatGPT frees about two slots (listing and policy copy). Forge frees about two days (PAD verification, internal-track upload). The store is kept (R-G), so Anvil, Codex and ChatGPT store work is not freed.

### Codex queue (my estimate, rev 3)

| Group | Tasks | Jobs | Hours |
|---|---|---|---|
| Fold and fixes (#143 perf, #147 clearances) | — | 2 | 8 |
| 50-level loader + save identity and cloud-ready save envelope | T12, T14 | 1 | 6 |
| L11–50 templates: bills from stock, offline production, daily goals, recipes | T11, T17–T19 | 3 | 18 |
| Rubber chain (#149) | T19 | 1 | 5 |
| Director retune + spend-blind guard | T13 | 1 | 5 |
| Tower, gate, wall logic | T03, T22 | 2 | 10 |
| Garage, truck, caravan L27, fuel | T20, T53 | 1 | 5 |
| Survivors to 6 | T23 | 2 | 10 |
| Dog, owl | T24, T27 | 2 | 10 |
| Population safety | T31 | 1 | 6 |
| Characters 2–4, Midnight Man, **Briar Vale** | T59–T61, T89, T90 | **4** | **21** |
| **Backend foundation**: schema migrations, row-level security, anonymous sign-in, `BackendService` client | T91, T43 | 1 | 7 |
| **Server ledger**: Gems wallet, receipts, entitlements as server functions, idempotency | T34, T41 | 1 | 7 |
| Store, Gems, VIP, sales on the server ledger, billing stub, BILL tests | T34–T36, T40 | 4 | 22 |
| **VIP extras** (section 10 list) | T36, T88 | 2 | 10 |
| LiveOps on server time (Director, composer, First Thaw, rotation) | T37–T40 | **4** | **20** |
| **Cloud saves** and conflict handling | T43 | 1 | 6 |
| Security (server-side checks) and local telemetry | T41, T42 | 2 | 9 |
| Audio, day/night, weather | T54 | 2 | 10 |
| Accessibility, modes, share, onboarding | T55–T57, T86 | 3 | 14 |
| **Fold7 and Flip7** perf and 4K | T56, T68, T69 | **3** | **15** |
| **Flip7 cover-screen layout** | T55, T58 | 1 | 5 |
| Integration and bug reserve (more with a server) | — | 5 | 25 |
| **Total** | | **49 jobs** | **about 254 h** |

Rev 2 was 40 jobs and 204 h. The rulings add about 50 h: the backend (+19 h net, replacing the stub group), Briar Vale (+5), VIP extras (+10), Flip7 (+10) and more integration (+5).

If Anvil takes the store and VIP-extras UI skeletons (about 3 jobs) and Forge the build pipeline, Flip7 profiling harness and the backend migrations deploy (about 3 jobs), **about 43 jobs and 224 h** stay with Codex. Over 27 days (Dec 5–31) that is **8.3 h a day with no day off**, above the 6.5–8 h in A2. That is the binding constraint.

### Parallel lanes (who does what, rev 3)

| Lane | Dec 31 load |
|---|---|
| **Codex** | The queue above, one job at a time, in the order of section 9 |
| **ChatGPT/Dot** | Art-brief pack (with a Meshy credit line per item), the six-playable character kit brief, store/VIP spec and the server data contract (SKU ids, ledger reason codes, event schedule format), LiveOps event content, #118 re-pins (ChatGPT owns the L11–50 data) |
| **Anvil** | Store and VIP-extras UI skeletons on #120/#123; sync and sign-in screens |
| **Forge** | Signed builds for both phones; Flip7 install and perf profiling (cover and main); backend: project setup once Kaleb approves, migrations deploy, secrets kept out of the repo, weekly export; confirm `field_camp_dock.gd` is the garage door, not the cut dock |
| **Loom** | Final art (R-L) for section 6: 16 new models, 28 variants, dog, Midnight Man, **Briar Vale (model, rig, vine bones, 4 clips, 3 combos)**, C2–C4 fit and sockets, owl rescale, VIP extras, **Flip7 cover-screen UI layout and small-size legibility**. Meshy within the 2,000-credit cap, each batch OK'd by Kaleb |
| **Warden** | Gates per merge group; BILL1–7 and **SRV1–7**; **UI and perf matrix on four screens: Fold7 cover, Fold7 main, Flip7 cover, Flip7 main**, plus fold/unfold and flip open/close mid-play; T58, T63, T66, T68 (Flip7), T69 (Fold7) |
| **Beacon** | Store, VIP, event, onboarding and sync copy; captions; a second test-pass reader on both phones |
| **Compass** | L11–50 camp layout (#144), fishing placement, dog unlock level, VIP perk sign-off, sims only when data or economy numbers change, T33/T64 |
| **Meshy** | About 1,590 planned credits plus about 410 reserve (section 6); no spend without Kaleb's OK |

### Weekly milestones

**Week 1, Dec 5–11: fold, foundations, backend account, briefs.**
- Kaleb merges **#142 as is (R-H)** after Warden's gate. #141 → #140 → leaves follow. L1–10 test build on the Fold7 and the Flip7 (M1, target Fri Dec 11).
- Kaleb approves the Supabase account (target **Mon Dec 7**); Forge sets up the project.
- CX: loader + save envelope (job 1); templates (job 2); backend foundation (job 3) once the account exists.
- GPT: art-brief pack; character kit brief for the six playables and the dog; store/VIP spec and data contract.
- LOM: batch 1 to final (smokehouse, woodshed, crew cabin, pump, refinery) after Kaleb OKs its credits; C2–C4 fit check; dog model start; recover or regenerate the Midnight Man and Briar Vale GLBs.
- WAR: gate for the fold; install matrix on both phones. FRG: signed builds for both phones. ANV: store skeleton. BEA: copy.

**Week 2, Dec 12–18: L11–30 playable, server ledger live.**
- CX: templates, rubber chain, Director retune, tower ladder tiers, truck/caravan L27, server ledger, store core (BILL1–3 on the server, SRV1–2).
- LOM: batch 2 (greenhouse, workshop, caravan post, smelter, kiln); C2–C4 sockets; dog rig; Midnight Man and Briar Vale rigs; Flip7 cover HUD layout.
- Milestone: **L1–30 playable on both phones**, store granting through the server, C2–C4 selectable.

**Week 3, Dec 19–25: L31–50 content, every system present.**
- CX: survivors to 6, dog and owl, population safety, VIP perks and extras (BILL4–5), LiveOps on server time (SRV3), cloud saves (SRV4–5), audio, Flip7 cover layout.
- LOM: batch 3 (expansion zone, frame bench, walls, radio tower, contract board); dog clips; Midnight Man and Briar Vale clips and combos; VIP extras art.
- Milestone: **L1–50 walkable end to end on both phones by Thu Dec 24, on the real server, final art where approved.**
- Dec 25 assumed light.

**Week 4, Dec 26–31: integrate, gate, hand off.**
- Feature freeze Sat Dec 26 noon; bug fixes only after Mon Dec 28.
- WAR: T58 on four screens, T68 (Flip7) and T69 (Fold7) 4K/60, T63 full $0 pass, T66 exploit review, BILL1–7, SRV1–7. CMP: T33, T64, final sims. FRG: signed builds and T70 manifest.
- Milestone: **signed complete W1 build on the Fold7 and the Flip7, Thu Dec 31, final art, real server.**

### Merge order and dependencies

1. **#142** (carries #124–#139 content, 613 commits). **Merge as is (R-H)** after a Warden gate.
2. **#141**, then **#140**.
3. Leaves on #140: **#143**, **#146**, **#147**, **#148**, **#150**; then **#151** (on #147) and **#144** (on #143).
4. Close **#124–#139** as contained, after confirming nothing unique remains (they sit on `alfred/t12-m1-levels-2026-12-01`, which is 23 commits behind main).
5. **#145** (on `codex/w1-main-runtime-base-2026-12-03`) is independent; re-check it after step 1.
6. Docs PRs (#149, #152) merge independently of the runtime.
7. Then in code order: loader/save envelope → templates → backend foundation → server ledger → Director and tower ladder → L27 truck and rubber → survivors/pets → characters → store → LiveOps → cloud saves → gates.

Hard dependencies: T12 loader before any L11–50 content. **Kaleb's Supabase approval before any server job.** Server ledger before the store jobs. The VIP perk list (section 10) before the VIP job. Dog model and rig (LOM) before the dog jobs. Rigs and sockets for C2–C4, Midnight Man and Briar Vale before their integration jobs.

## 9. Critical path and slip triggers

**Path 1, binding: the serial Codex queue.** About 43–49 jobs and 224–254 h inside 27 days, which needs 8.3–9.4 h of Codex a day, every day. Order: fold #142 → loader/save envelope → templates → backend foundation → server ledger → Director, towers, L27 truck, rubber → survivors, pets → six playables → store and VIP extras → LiveOps on server time → cloud saves → Flip7 layout and perf → gates → handoff.

**Path 2: final art and rigs (R-L), no fallback.** About 27 models, 6 rigs and 50–60 clips must reach final approval by about Dec 24 so week 4 is gates only. The Midnight Man and Briar Vale GLBs are the first link: if they cannot be recovered, both are regenerated and rigged in week 2.

**Path 3: the backend account.** Every server job waits on Kaleb approving the Supabase account. Each day after Dec 7 moves SRV1–7 a day.

**Path 4: Flip7 perf.** The 4K/60 bar on a smaller phone is untested. If the Flip7 cannot hold it, the fix is renderer work, not tuning.

**Slip triggers (each one means the Dec 31 bar is lost unless something else is cut):**

| # | Date | Trigger |
|---|---|---|
| S1 | Mon Dec 7 | Supabase account not approved |
| S2 | Tue Dec 8 | #142 not merged, or the fold gate red |
| S3 | Wed Dec 9 | Midnight Man and Briar Vale GLBs neither recovered nor regenerating (Kaleb's Meshy OK needed) |
| S4 | any 3 days | Codex averages under 7 h a day |
| S5 | Sun Dec 13 | Loom batch 1 (5 models) not approved at final quality |
| S6 | Tue Dec 15 / Tue Dec 22 | Meshy spend over 1,000 / over 1,600 credits (retries eating the reserve) |
| S7 | Fri Dec 18 | L1–30 not playable on both phones, or the store not granting through the server |
| S8 | Sun Dec 20 | Flip7 main screen misses 4K/60 by more than 15% frame time in a sustained run |
| S9 | Thu Dec 24 | L1–50 not walkable end to end on the real server |
| S10 | any day after Dec 11 | New scope added |
| S11 | Mon Dec 28 | Any BILL or SRV check red |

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
- Plan `:15` says T36 "may only sell clearly priced cosmetics", which sits uneasily with "lasting benefits". **Fix by definition, not by rewording:** the approved perk list (section 10, written up as GPT job 3) states VIP perks are cosmetic or convenience only, and BILL4 tests it.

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

### VIP perks kept and dropped (R-J)

Test for each: cosmetic or a convenience that never touches difficulty, timers, offline caps, production rates, raids or progression; no randomness; no pressure. BILL4 proves it with the same-seed fixture (VIP on vs off gives identical raid timing, bill sizes and level minutes).

| Perk | Decision | Why |
|---|---|---|
| Profile frame, name colour (my list) | **Keep** | Pure cosmetic |
| VIP-only cosmetic set (my list) | **Keep** | Pure cosmetic |
| Extra wardrobe/loadout slots (my list, Alfred's "loadout slots") | **Keep** as saved outfit and cosmetic presets only | A loadout holds looks, not tools, stats or gear, so it cannot speed anything |
| Dog and owl pet outfits | **Keep** | Visual only; no change to pet stats, hitbox, size or job speed. Must not undo Kaleb's "pets too small" fix |
| Camp decoration themes | **Keep**, with limits | Recolours and decor props only. Footprint-free: no change to clearances, routes, pads or capacity |
| Truck paint | **Keep** | Visual only; no speed or capacity change |
| VIP badge | **Keep** | Cosmetic |
| Emotes | **Keep 2** | Cosmetic; an emote can't be used in a raid and gives no invulnerability or pause |
| Photo-mode filters | **Keep** as filters on the T57 share card | Cosmetic. A full photo mode is not in scope, so filters apply to the share capture |
| Monthly VIP cosmetic drop | **Keep**, with conditions | A fixed, named item shown before the month starts, the same for every VIP, never random. Once released it stays claimable for good, with no "claim before" date, so it creates no countdown pressure. Dec 31 ships the first item |
| Extra **blueprint** slots | **Drop** | Saved build layouts let a player re-place a camp faster after a raid or expansion, which speeds progression (R-J says slots must not). Loadout slots above are kept |
| Any extra build queue, worker, storage, offline-cap or speed-up slot | **Drop** | Production and progression |

Still flagged and not edited (unchanged from above): `GAMEPLAY_DEPTH_STANDARD.md:109` and `:35`.

## 11. 2027 launch phase (separate from the Dec 31 plan)

**Not in any Dec 31 lane.** It starts when Kaleb decides to launch.

Prerequisites:
1. Dec 31 Fold7 build accepted, with the T63/T66/T67/T69 evidence retained.
2. Kaleb creates or confirms the Play Console account and the app record.
3. **T82** Play Asset Delivery finished and verified with the native-4K content (#141 stays in the stack, dormant). The Play size warning stays accepted per Kaleb's earlier ruling.
4. **Billing switch to `play`:** real Play Billing, SKUs with real prices, purchase tokens verified by the same server that runs the Dec 31 ledger (section 7b), restore and refund consistency. Decide whether to move the backend to Supabase Pro ($25/month) so it never pauses. BILL1–BILL7 re-run in `play` mode on internal test accounts.
5. **T83** Play Console vitals; **T81** internal-track upload.
6. **T87** (Beacon drafts, Kaleb owns the account): app setup, data safety, target SDK, content rating, privacy policy, listing, review submission.
7. **Closed test:** at least 12 testers opted in for 14 consecutive days. This clock cannot be compressed.
8. Google grants production access.
9. **T68** native 4K/60 evidence on any phones beyond the Fold7 and Flip7 (both are covered at Dec 31 under R-K).
10. **T70** production release.

## 12. Resolved and open

**Resolved:** late pets (R-B); Characters 2–4 and Midnight Man (R-C); Gems, VIP and sales stay as planned (R-D); target date and store scope (R-E, R-F, R-G). Rev 2's questions: **Q1** merge #142 as is (R-H); **Q2** Briar Vale in (R-I); **Q3** VIP list plus extras (R-J, section 10); **Q4** Fold7 and Flip7 (R-K); **Q5** no fallback, final art (R-L); **Q6** real servers, billing stubbed (R-M). T16 fishing and the T24 dog stay as Compass planned: fishing placement and the dog's free, optional unlock level are set in the L11–50 data in week 1; pets never appear in a bill or exit.

**New questions for Kaleb:**

- **Q7 (backend account).** Approve one Supabase Free account, organization and project (section 7b), no card? Who creates it, you or Forge, and can it be done by Mon Dec 7?
- **Q8 (Meshy).** How many of the 2,000 credits are left, and is the plan web app or API? Do you want to OK each weekly batch (batch 1 is about 275 credits for five models) or the whole 1,590-credit plan at once?
- **Q9 (Flip7 cover screen).** Should the whole game be playable on the cover screen, or is a readable HUD, pause and menus enough there with play on the main screen? Running a full app on the cover screen may need a Samsung setting; Forge will check. Full play adds about one Codex job and a Loom layout pass.
- **Q10 (Flip7 4K/60).** Same native-4K, 60 fps bar as the Fold7 on both Flip7 screens?
- **Q11 (offline).** My default: World 1 is fully playable offline at $0; only the store, Gems, VIP, events and cloud sync need the network. Confirm.
- **Q12 (task IDs, for Alfred).** Create T89 Midnight Man, T90 Briar Vale and T91 Backend, or keep them under T59–T61 and T43?

## 13. Honest read on Dec 31

Rev 3 removes the fallback (R-L) and adds Briar Vale, the Flip7, the VIP extras and a real backend. The numbers that decide it:
- **Codex:** about 224–254 h (43–49 jobs). At 6.5 h a day it ends about **Jan 8**; at 8 h about **Jan 1**; it fits Dec 31 only at 8.3 h every day with no lost day and no rework.
- **Loom:** about 27 models, 6 rigs and 50–60 clips to final approval; the T05 loop took about a month for one kit.
- **Account:** the server path can't start until Kaleb approves Supabase.

| Outcome on Dec 31 | My confidence |
|---|---|
| **The full bar:** every system on the real server, L1–50 on both phones, final art on everything, all critic scores, BILL and SRV green, sustained 4K/60 evidence on the Fold7 and Flip7 | **about 5%** (rev 2: 10%) |
| Not a plan, a forecast of the most likely Dec 31 state: all systems on the real server and L1–50 playable on both phones, with some final-art approvals, critic scores and 4K evidence still open | about 30% (rev 2's comparable figure: 40%) |

**Slip date if the full bar slips: Feb 1 to Feb 19, 2027 (median about Feb 9).** Basis: Codex finishes about Jan 1–8, then about two weeks of gates and fixes, with final-art approvals for the late batches and the two new playables running past mid-January. That is about a week later than rev 2's Jan 24–Feb 7, from the roughly 50 h the rulings added. It is an estimate, not measured velocity.

**What makes it slip, in order of likelihood:** Codex hours (S4), new scope or rework after phone testing (S10), Loom final approvals (S5), the backend account date (S1), the Midnight Man and Briar Vale GLBs (S3), Flip7 perf (S8), late gate failures (S11).

**What would raise the odds, without breaking the pledge or a ruling:** a second Codex lane running at the same time (it would roughly halve path 1); Kaleb approving the backend account and the whole Meshy plan this weekend; Q9 answered "HUD and menus only" on the cover screen.

## 14. First jobs (re-ranked)

**Codex, in priority order:**
1. **Loader and save envelope.** From #142's head, load all 50 records from the #118 data; add `world_id`, local level and a cloud-ready save envelope (`save_version`, `updated_at`, `device_id`) with a migration. *Accept:* all 50 records load; schema rejection (14 cases) and Level 1 parity (692 checks) still pass; a v18 save migrates and reloads; a Level 10 replay still totals 353 bundles.
2. **L11–50 template engine.** Multi-kind bills drawn from stock, offline production and daily goals from L11, storehouse offline cap 8 h → 12 h at L21, recipes (refinery, smelter, coal kiln, frame bench). *Accept:* `verify_world1_l11_l50.py` guards pass on the loaded data; a headless replay of L11–L20 matches the data bills; offline-cap and skip-dailies fixtures pass.
3. **Backend foundation (new, moved up; needs Q7).** SQL migrations for players, saves, wallet, ledger, entitlements and events; row-level security that refuses client writes; anonymous sign-in; one `BackendService` script over `HTTPRequest`. *Accept:* SRV1 and SRV6 pass against the real project; the client signs in on the Fold7 and the Flip7 and reads server time. If Q7 is not approved when job 2 ends, the Director retune runs third instead.

The store foundation drops to fourth: built on a local ledger it would be rework under R-M, so it now follows the server ledger job.

**ChatGPT/Dot, in priority order:**
1. **Art-brief pack (moved up; final art, no fallback).** One brief per item: the 16 new models, 28 variants, icons, dog model/rig/10 clips, VIP extras art, with references, belt and 1.90 m scale, reuse source, priority and a **Meshy credit line** per item. *Accept:* covers the 42 entries plus pump, refinery, dog, icons and extras; Loom confirms it is buildable; the credit lines total at or under section 6.
2. **Six-playable character kit brief.** C2–C4 socket maps and fit checklist; Midnight Man (9 clips, 3 combos, throw, batarang); **Briar Vale (4 clips, 3 combos, vine bones, vine FX)**; owl rescale; dog and owl outfit fit; 2 emotes; HUD portraits; cover-screen portrait size. *Accept:* each item has references, clip names with durations and contact beats, and a pass/fail check Warden can run.
3. **Store, VIP and server data contract.** The section 10 perk list as screen copy, the SKU table (all $0 test), sale wording with dates and no timers, restore and sync flows, plus the data contract Codex builds against: SKU ids, ledger reason codes, entitlement ids, the event schedule format for First Thaw and the rotation, and the monthly-drop calendar. *Accept:* every perk maps to a BILL4 fixture; no countdown wording; no strike-through price; every grant has a reason code; Compass signs it against section 10.

## 15. Top risks

- **R1. The Codex queue.** One job at a time and no slack (section 9).
- **R2. Final art with no fallback.** About 27 models, 6 rigs and 50–60 clips to final approval inside four weeks.
- **R3. Backend newness.** No server code exists yet; the first server job waits on Q7. The free project pauses after a week without use.
- **R4. Flip7.** Two new screens in the matrix, an untested 4K/60 bar, and a cover screen that may need its own layout.
- **R5. Scope growth.** Each new ruling adds jobs (rev 3 added about 50 h).
- **R6. Meshy credits.** About 20% reserve; unknown balance (Q8).
- **R7. Cut-list drift.** The runtime has `field_camp_dock.gd` and a truck "redock" QA fixture (`qa_0107_issue05_truck_redock.gd`) while the cut list says no truck dock. Forge should confirm it is the garage door and not the cut dock before L27.
- **R8. Pledge wording.** `GAMEPLAY_DEPTH_STANDARD.md:109` stays a real conflict on paper until the perk list and the BILL tests make it moot (section 10).
- **R9. Public repo.** The backend adds secrets; only the public key may ever be committed (SRV6).

