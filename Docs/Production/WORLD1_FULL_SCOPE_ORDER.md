# World 1 full scope, lane plan and build order (T01–T80)

**Status: proposal (docs only), rev 5.** Compass, Fri 2026-12-04, about 6:10 PM ET (America/Detroit). Rev 5 locks Kaleb's 6:01 PM answers (R-V to R-AA) and corrects R-N: Kaleb owns the Supabase account, saves link through Google sign-in, 60 fps is the gate and 120 the target, the native-4K packs stay, and ChatGPT drafts the SQL. Rev 4 added the 5:50 and 5:51 PM rulings (R-N to R-U). Kaleb merges. This changes no code, data, task state or dependency graph, and it edits none of the plan files it flags. I created no account and spent no Meshy credit (Loom has used 180 on the rubber batch, R-O).

**Everything dated below is an estimate. No velocity was measured.** Backend free-tier limits in section 7b come from the official pricing pages, read Dec 4, 2026; Meshy credit prices from Meshy's API pricing page, same day; the Supabase pause rule and terms from Supabase's docs, same day. Job hours are my guesses inside the 2–10 h band Alfred gave for Codex jobs. Confidence figures are judgement.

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
| R-K | same | **Test phones are the Galaxy Z Fold7 and the Z Flip7.** The Flip7's cover screen and main screen join the perf and UI matrix. (Answers Q4; replaces "Fold7 only" in R-F. **Its 4K/60 perf wording is superseded by R-R.**) | same |
| R-L | same | **Final art by Dec 31. No first-pass fallback.** (Answers Q5; the rev 2 fallback is removed.) | same |
| R-M | same | **Server economy, LiveOps and cloud saves run on real servers by Dec 31, not local stubs.** Billing stays stubbed at $0 until the Google launch. (Answers Q6; replaces assumption A3.) | same |
| R-N | 2026-12-04, 5:50 PM; **corrected 6:01 PM** | **Backend approved (Q7).** One free Supabase account: no card, one organization, one project, anonymous sign-in on. **Correction (6:01 PM): Kaleb created the account himself with his GitHub at 5:56 PM ET, not with the bot email.** Alfred connects it through the Supabase connector, and **Forge sets up the project through that connector.** Kaleb owns the account, so pause warnings go to his inbox. Compass does not sign up. | Kaleb via Alfred |
| R-O | same | **Meshy (Q8).** Kaleb's earlier whole-plan cap of about **2,000 credits** stands, with **no per-batch approval while under it**. **180 are used** (Loom's rubber batch). **Loom uses the API.** | same |
| R-P | same | **Flip7 cover screen (Q9).** The **full game must be playable on the cover screen.** Adds a Codex job for cover-screen layout and input, a Loom pass for UI and readability assets, and Warden tests. | same |
| R-Q | same | **Flip7 performance (Q10).** No 4K/60 on the Flip7; a smooth 60 fps at native resolution on both Flip7 screens. **Superseded in full by R-R a minute later.** | same |
| R-R | 2026-12-04, 5:51 PM | **Frame-rate bar (replaces Q10, R-Q and every 4K/60 ruling).** On **both the Fold7 and the Flip7, all four screens: native resolution at 60 fps minimum, up to 120 fps where the display allows. 4K is no longer the bar on either phone.** | same |
| R-S | 2026-12-04, 5:50 PM | **Always online (Q11).** The game **requires a connection**; it is not offline-first. Plan for connection loss and retry, server-authoritative state, and keeping the free project from pausing (7 idle days). Replaces my offline default. | same |
| R-T | same | **No new T-numbers (Q12).** Server-side items stay under the existing T59–T61 and T43. My proposed T89, T90 and T91 are withdrawn. | same |
| R-U | same | **From the rubber calls:** resin taps sit at **1.0–1.2 m height on the pines**, and **Codex adds tree fading near the player.** Both go to the Codex queue and the rubber/tree specs (section 6). | same |
| R-V | 2026-12-04, 6:01 PM | **Server authority (Q13): yes.** The server owns saves, time, ownership and progress checks; the phone runs the simulation (section 7c). | Kaleb via Alfred |
| R-W | same | **Save linking (Q14): Google sign-in** links saves across the Fold7 and Flip7: anonymous sign-in first, then link to Google. **Kaleb-only step:** a Google Cloud OAuth client on Kaleb's account. **Nobody creates it without his OK.** | same |
| R-X | same | **Frame rate (Q15): 60 fps is the gate, 120 fps is a target.** Confirms rev 4's reading of R-R. | same |
| R-Y | same | **4K assets (Q16):** keep the existing native-4K packs (#141, T82); author **nothing new above 2K**. | same |
| R-Z | same | **Supabase Pro (Q17):** $25/month noted as a **heads-up only**; no decision. | same |
| R-AA | same | **ChatGPT drafts the SQL migrations and server functions.** Alfred writes that prompt; Forge applies them through the connector. About 14 h leave the Codex queue. | same |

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
| T01 | Snow trees, forest framing | W1 | Map identity | Merged historical (`T01/VERIFIED_COMPLETION.md`); branch `field_forest.gd`; scale-up #147; **tree fade near the player (R-U)** | — | S, Codex-job | CX · LOM |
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
| T19 | Wheat / food chain; rubber chain (#149) | W1 | L24 greenhouse, L26 beds; rubber: resin from the pines, latex at the refinery, cure on the racks. **Taps at 1.0–1.2 m on the pines (R-U)** | Planned (#149 design only) | T16, T18 | M | CX · LOM |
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
| T34 | Gems (premium economy) | **W1 (R-D)** | Cosmetic-only per plan; **server ledger at Dec 31 (R-M)** | #120 fake billing; no wallet code | T14, T33 | M–L | ANV · CX |
| T35 | Store, billing, entitlements | W1 | Billing stays a free test stub behind one switch (R-G, R-M); entitlements live on the server | #120, #123 | T34 | M | ANV · CX |
| T36 | Permanent VIP | **W1 (R-D, R-J)** | Perk list in section 10 | No code | T35 | M | GPT (spec) · ANV · CX · LOM |
| T37 | LiveOps Director | W1 | R-A; **server time (R-M)** | Locked | T12, T14, T33, T34 | L | CX |
| T38 | Event Composer and Validator | W1 | R-A | Locked | T37 | M | CX · GPT (content) |
| T39 | The First Thaw event | W1 | Named event | Locked | T32, T33, T38 | M | GPT (content) · CX |
| T40 | Rotations / sales | **W1 (R-D)** | Dated, no countdown | Locked | T38, T39 | M | CX · GPT (copy) |
| T41 | Anti-cheat, economic security | W1 | Purchases exist, even free; **server-side checks (R-M)** | Locked | T14, T34–T38 | L | CX · WAR |
| T42 | Telemetry, crash | W1 | Local diagnostics; no third-party analytics needed at Dec 31 | #133 (APK CI); rest Locked | T13, T14, T37, T41 | M | CX |
| T43 | Identity, cloud continuity, **backend** | W1 | **Real cloud saves, server time and the always-online connection layer at Dec 31 (R-M, R-S).** Hosts the backend foundation that T34, T37 and T41 wait on | Locked | T14, T41 | L | CX · FRG |
| T44–T52 | Worlds 2–10 | **Later** (9) | Other worlds | Locked | T32, T43, T44 | XL each | — |
| T53 | Transport continuity | **Split** | W1: local truck and routes (in T20). Later: inter-world travel | Truck on branch | W1: T20, T32 | W1: S | CX (in T20) |
| T54 | Day/night, weather, audio, feedback | W1 | Launch quality | Branch `field_audio.gd`, `field_aurora.gd`, `field_environment.gd` | T32, T53 (W1) | L, Team | CX · LOM (audio/FX) |
| T55 | Accessibility, controls | W1 | Launch requirement; **full game playable on the Flip7 cover screen (R-P)**: layout and input | Branch `field_accessibility.gd`; #130 | T07, T43 | M | CX · BEA (captions text) · LOM (small-screen UI) |
| T56 | Performance modes | W1 | **60 fps minimum at native resolution on all four screens, up to 120 fps where the display allows (R-R); frame-rate setting** | #143, #138 | T42, T54, T55 | L | CX · FRG |
| T57 | Shareable milestones | W1 | In scope, off the critical path | Locked | T12, T43 | S | CX |
| T58 | Phone/tablet/foldable acceptance | W1 | **Fold7 (cover, main) and Flip7 (cover, main) at Dec 31 (R-K)**; cover-screen playthrough (R-P) | Device runs | T43, T54–T56 | M | WAR · FRG |
| T59 | Character 2 rig and motion | **W1 (R-C)** | Ruled in | Model in wardrobe (`Character2Compact.glb`), portrait `camp_portrait_c2.png`; final rig/motion review not done | T58 | M, Team | LOM · CX · WAR |
| T60 | Character 3 | **W1 (R-C)** | same | `Character3Compact.glb`, `camp_portrait_c3.png` | T58 | M | LOM · CX · WAR |
| T61 | Character 4 | **W1 (R-C)** | same | `Character4Compact.glb`, `camp_portrait_c4.png` | T58 | M | LOM · CX · WAR |
| T62 | Progression acceptance | **Split** | W1: L1–50. Later: 500 positions | Locked | T33, T43, T54, T58 | M | WAR · CMP |
| T63 | $0 completion test | **Split** | W1: per 10-level band. Later: each world | Pass 1 on L1–10 in M1; sims in `sim/` | T33/T85, T62 | M | CMP · WAR |
| T64 | Purchase value / fairness | W1 | Cosmetic value | Locked | T35, T36, T62, T63 | S | CMP |
| T65 | LiveOps rehearsal | **Split** | W1: events and store flows on the real server, billing stubbed. Later: each update | Locked | T39, T40, T62, T64 | M | WAR |
| T66 | Security/exploit review | W1 | Gate | Locked | T41, T43, T65 | M | WAR · CX |
| T67 | Reference/regression acceptance | **Split** | W1 content now | Reference freeze #116; Locked | T62–T66 | L | WAR · LOM |
| T68 | Frame-rate evidence, Flip7 (was native 4K/60 phone evidence) | **Split** | **W1 now on the Flip7, cover and main: 60 fps gate at native res, 120 target (R-R)**; other phones and later updates after | Locked | T67 | M | WAR · FRG |
| T69 | Frame-rate evidence, Fold7 (was native 4K/60 tablet/foldable evidence) | **Split** | Fold7 cover and main, live fold: 60 fps gate at native res, 120 target (R-R) | Locked | T67 | M | WAR |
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

**No new T-numbers (R-T).** Server work rides under T43 (backend foundation, ledger, server time, cloud saves, connection layer); Midnight Man and Briar Vale ride under T59–T61. T34, T37 and T41 wait on the T43 backend foundation.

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
| **Store, VIP, sales UI** | — | — | — | About 12 screens or states: store, item card, Gems wallet, VIP badge and perks, sale tag, restore, confirm, event card, daily goals, offline summary, First Thaw, test-mode banner, plus sign-in/link and sync states and the **connection-loss pause and retry overlay (R-S)** | Plus T88 cosmetics art (4 items) |
| **VIP extras (R-J)** | Camp decoration theme 1 (about 3 props); first monthly drop item | — | 2 emotes × 6 playables (shared skeleton where it binds; Midnight Man and Briar Vale may need their own) | Dog outfit, owl outfit, truck paint, VIP badge and frame, 3 photo filters (shader presets, no art) | Section 10 lists what was kept |
| **Flip7 UI (R-K)** | — | — | — | Cover-screen HUD layout (small, near-square) **for the full game (R-P): larger touch targets, scalable text and icons, simplified context buttons, readability assets**, main-screen layout check, portrait and icon legibility at cover size, store and sync screens at cover size | Fold7 cover and main screens checked too |

**Totals:** about 16 new L11–50 models + 3 character verifications + dog + Midnight Man + Briar Vale + batarang + about 4 cosmetic pieces = **about 27 models**, **about 6 rigs** (dog, Midnight Man, Briar Vale, three character confirmations), roughly **50–60 clips or sets** to author or review (dog 10, Midnight Man 12, Briar Vale 7, shared set review ×3, about 10 machine state sets, 12 emote retargets), **about 12 portraits/icons**, 4 cosmetic textures, the UI screens in two extra layouts (Flip7 cover and main), and **28 reuse variants**. Every item is at **final quality by Dec 31 (R-L)**.

Loom's time: the T05 visual-repair loop took about a month, and approvals, not geometry, were the slow part. With no first-pass fallback (R-L), every model needs its final approval inside the four weeks. That is the second critical path (section 9).

### Meshy credits (estimate against Kaleb's whole-plan cap of 2,000; no per-batch approval while under it, R-O)

Prices are Meshy's **API** prices (https://docs.meshy.ai/en/api/pricing, read Dec 4, 2026): Image to 3D on `meshy-7.1` 20 credits mesh only or 30 with 2K/4K texture; Retexture 10; Remesh 5; Auto-rigging 5; Animation 3 per action. Loom uses the API (R-O), so these API prices apply. Meshy's Help Center notes the Free plan has no API access. `meshy-7` stops working for 3D generation on Dec 31, 2026, so use `meshy-7.1`. Meshy auto-rigs quadrupeds but gives them walking animations only (https://docs.meshy.ai/en/webapp/guides/3d-model/rigging), so the dog's other 9 clips are hand-made by Loom.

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
| **Planned total (still to spend)** | | | **about 1,590** |
| **Already used (Loom's rubber batch, R-O)** | | | **180** |
| **Planned plus used** | | | **about 1,770** |
| **Reserve under the 2,000 cap** | | | **about 230 (about 13% of the 1,820 left)** |

If the Midnight Man and Briar Vale GLBs are recovered from an earlier branch, about 180 credits come back, which would restore the reserve to about 410. Owl rescale, icons, portraits, cover-screen UI assets and tree fade cost no Meshy credits. **The reserve is thinner than in rev 3** because 180 are already gone. If the rubber batch already covers pieces I counted (refinery, pump, resin or tap props), the reserve grows by up to that amount; Loom should list what the 180 bought. Control: no per-batch approval while the running total (180 used plus spend) is under 2,000; Loom posts the running total with each batch, and past 1,500 it stops and asks (trigger S6).

### Rubber taps and tree fade (R-U): additions to the rubber and tree specs

These two are Kaleb's calls from the #149 rubber work. #149 itself is a separate PR; the lines below are what this plan asks it, and Codex, to carry.

- **Tap height.** Resin taps (spile, spout and bucket) sit **1.0–1.2 m above ground on the resin pines**, a single `tap_height_m` per tree in data, default 1.1 m. At the 1.90 m actor that is waist to lower chest, so a player standing at the tree reaches it without a reach animation. Loom builds the tap assembly so the bucket reads at ortho 13.0 and at Flip7 cover-screen size (section 7d).
- **Raid damage and repair (unchanged from #149's rules):** the hit zone is now the tap assembly and the trunk band around 1.0–1.2 m, so a raider at ground level can reach it.
- **Tree fade near the player (new Codex job, about 4 h).** Trees and fence-line pines that sit between the camera and the player fade with a dithered alpha: radius about 3.0 m from the player on the ground plane, minimum opacity about 0.25, fade time about 0.2 s. **Fade only the canopy and the trunk above about 2.0 m; nothing below 1.4 m fades**, so taps, buckets and trunk bases stay visible and tappable. Applies to all six playables. It ties to the #147 foreground-pine performance fix and must cost no more than about 0.5 ms on the Flip7 main screen. *Accept:* no tree hides the player for more than 0.3 s while walking the L1 yard; taps never fade; the frame-time cost is inside the section 7d budget.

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

**Server acceptance (SRV1–SRV9), on the real backend, both phones:**

| Check | Pass condition |
|---|---|
| SRV1 ledger authority | With the app's public key, a direct insert or update on the wallet, ledger or entitlement tables is refused (row-level security). Only the server functions change them |
| SRV2 idempotency | The same test receipt or grant request sent twice gives one ledger row and one grant |
| SRV3 server time | LiveOps windows and sale dates are decided on server time. Moving the phone clock a week forward or back opens or closes nothing |
| SRV4 cloud save | Sign in anonymously on the Fold7, **link to Google (R-W)**, play; then sign in with the same Google account on the Flip7: level, inventory, cosmetics, Gems and VIP match exactly. A conflict keeps the newer save and a backup of the other. Linking never loses the anonymous progress |
| SRV5 connection loss | Switch to airplane mode mid-raid for 10 minutes, then reconnect: play pauses within the grace window, no damage, loss or spend occurs, the same-seed state hash matches on resume, nothing is granted twice, and the player sees the pause overlay with a Retry button (section 7c) |
| SRV6 no secrets | A static scan of the APK and the public repo finds only the public (anon) key; no service-role key, database password or function secret |
| SRV7 spend-blind | Extends BILL7: the Challenge Director and level data never read server wallet, VIP or entitlement state |
| SRV8 keep-alive | The daily health check (section 7c) shows a real read and write on each of the last 7 days, and Kaleb has seen no Supabase pause warning in his inbox (Alfred asks him once a week) |
| SRV9 reconnect is not a gate | After any loss and reconnect, no store, sale, VIP or Gems prompt appears, no timer or energy gate is added, and the offline claim (section 7c) is granted the same for a VIP and a non-VIP account |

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
- **1-week inactivity pause.** Because the game now requires a connection (R-S), a pause would stop every player. The plan for it is in section 7c; the real fix is Pro ($25/month) before any outside tester.
- **Community Godot addon.** Codex wraps the backend in one `BackendService` script over `HTTPRequest`, so the addon is optional and swapping backends later touches one file.
- **Backups.** Forge exports the schema and data weekly to a private location, never the public repo.
- **Public repo.** Only the public (anon) key may appear in the build or repo; the service-role key and function secrets stay in the Supabase dashboard (SRV6).

**Account (R-N, corrected):** **Kaleb created the Supabase account himself with his GitHub at 5:56 PM ET on Dec 4.** It holds one **Free** organization and one project (for example "havenline-w1"), anonymous sign-ins on, no card. Alfred connects it through the Supabase connector, and **Forge sets up the project through that connector**: migrations (drafted by ChatGPT, R-AA), row-level security, the Google auth provider once the OAuth client exists (R-W), and secrets kept out of the public repo. Pause warnings go to Kaleb's inbox, as the owner.

## 7c. Always online (R-S): connection loss, server authority, offline production, keep-alive

**What "server-authoritative" means here (confirmed by Kaleb, R-V).** A real-time camp game cannot run its moment-to-moment simulation on a free server: the Free plan has 500,000 Edge Function calls a month, and plain database calls (RPC) are not metered the same way but add latency. So the server is authoritative for **what you own, when things happen and what progress counts**: Gems, entitlements, purchases, level unlocks, event and sale windows, server time, saves, and the offline claim. The phone simulates the minute-to-minute play for feel, and the server checks it. If Kaleb wants the server to run the simulation itself, that is a different, much larger project and moves the date a lot.

**1. Connection loss and retry UX (non-punishing).**
- The phone keeps a **write-ahead journal** on disk: every state-changing action gets an id and is written locally first, so killing the app or losing signal loses nothing. The server replays the journal idempotently (same id twice, one effect).
- On a drop: a small, non-blocking "Reconnecting…" tag for a **5-second grace**; then the game **pauses** with an overlay: "Paused. Your camp is safe. Reconnecting…" and a **Retry** button. While paused, raids, belts, production, customers and damage all stop, so nothing can be lost or gained during the gap.
- Retries use backoff (1, 2, 4, 8, then every 15 s). On success: a 3-second "Resuming" beat and play continues where it stopped.
- If the connection is gone more than 5 minutes the overlay offers "Keep waiting" and "Quit safely"; both keep the journal. Resume after a cold start restores from the last server checkpoint plus the journal.
- Launch needs a connection. If there is none, the first screen says so plainly, with Retry. No ads, no store prompt and no purchase nudge appears on any of these screens.

**2. Server-authoritative state.** The server owns: wallet and ledger, entitlements, level unlock and progress checkpoints, event and sale windows, server time, and the saved game (a checkpoint every minute or two of play, and on every level completion). The server checks each checkpoint for plausibility against the level data (bundles delivered, minimum minutes for the level, stock that could exist) and refuses impossible jumps, which is also the T41 exploit defence. A refused checkpoint never deletes the player's journal.

**3. Offline-production rules when the server owns time.** "Offline" now only means the app is closed or in the background (a connection loss mid-play is a pause, not production time).
- On close or background the client writes a checkpoint; the server stores `last_seen` in **server time**.
- On the next launch the server computes `elapsed = min(server_now − last_seen, storehouse cap)` (8 h, 12 h from L21, unchanged). The client cannot supply the elapsed time, and changing the phone clock changes nothing (SRV3).
- The server computes the offline grant from the stored station state and the recipe data with the same rule the level data uses, and writes one ledger row. The client displays it; it does not decide it. Idempotent: a repeated claim returns the same grant.
- **VIP and spend never change this**: the same cap, rates and result for every account (BILL4 and SRV9). This is a rule inherited from the existing design, not a new gate.

**4. Pledge check: does always-online break it?** No, with these rules, all tested (SRV5, SRV7, SRV9, BILL7):
- **No energy walls.** Being online adds no timer, stamina or "wait or pay" state. The only waits are the ones already in the level data (production and cure times), the same at $0.
- **No spend gate on reconnect.** Reconnecting never shows or requires a purchase; Gems and VIP state never gate play, and the Director never reads them.
- **No punishment.** Connection loss never costs resources, progress or a raid result.
- **Free at $0.** World 1 stays completable with no purchase. The one new cost of being online is that the **backend must be up**, and that is the risk below.
- Flag for the store listing in 2027: an always-online game must say so in its Play listing and data-safety form (T87, 2027).

**5. Keeping the free project from pausing.** What Supabase says (https://supabase.com/docs/guides/platform/free-project-pausing, https://supabase.com/kb/faqs/platform/free-postgres-for-side-projects, read Dec 4, 2026): a Free project with too little database activity over **7 days** is paused; "typically a few user requests to the database each day over the previous week is enough", but **"that isn't a guarantee"**; a warning email goes to the project owner about a week before; a paused project can be restored from the dashboard for up to 1 year; **the only official way to avoid pausing is the Pro plan** ($25/month). The FAQ also says to upgrade "if users start relying on" a project.

Approach, in order:
- **Real use.** Warden and Forge play the test build daily on both phones through December, and every session makes real reads and writes (sign-in, server time, checkpoints).
- **A scheduled health check, owned by Forge.** Once a day a job signs in with its own anonymous health user and calls a `health_check()` function that does **one real write (a row in a small `health` table) and one read**. Use real database queries, not a ping to the web root. Run it from a box routine or a scheduled job in Forge's pipeline, with only the public (anon) key. Log each run; two missed days is trigger S12. Do not run it more than a few times a day.
- **Watch the pause warning.** Kaleb owns the account, so Supabase's warning email (about a week before a pause) goes to **Kaleb's inbox**, not to a bot. Alfred asks Kaleb once a week whether one arrived and passes any warning to Forge at once; Forge's health-check log is the daily signal the team can see itself.
- **If it pauses anyway:** restore from the dashboard (data is kept), then raise it with Kaleb.
- **Terms caveat.** I found no rule in Supabase's docs or terms of service that forbids a once-a-day health query, and Supabase does not describe it as a supported feature. The terms require use within the granted access and the plan's limits; a one-call-a-day check on our own project stays far inside the Free quotas. It is a workaround, not a guarantee, and Supabase's own advice is to move to Pro once real users depend on it. **Recommendation: Pro ($25/month) before any outside tester or the closed test**, which also removes this whole risk. Anonymous sign-ins also carry an IP rate limit of 30 per hour (https://supabase.com/docs/guides/auth/auth-anonymous), which testers sharing one network could hit; Forge raises it in the dashboard if needed.
- **Save linking (R-W).** An anonymous Supabase user loses the account on a new device or after clearing data, so a player signs in anonymously first and then **links Google sign-in** (Supabase identity linking). The Flip7 then signs in with the same Google account and pulls the save. This needs a **Google Cloud OAuth client on Kaleb's account** (an Android client tied to the app's package name and Forge's signing-key fingerprint, plus a web client for Supabase's Google provider). **Only Kaleb creates it, and nobody does without his OK.** Until it exists, everything else runs on anonymous accounts and only SRV4 waits.

## 7d. Frame-rate bar and Warden's four-screen matrix (R-R)

**The bar.** Native resolution on each screen. **60 fps minimum is the pass/fail gate; 120 fps is the target on any screen whose display allows it, measured and reported but not a gate** (confirmed by Kaleb, R-X). 4K is not a target anywhere, so no 4K evidence is on the critical path.

**Screens** (specs below are from memory of Samsung's published figures, unverified; Forge records the real resolution and refresh range on each device before the first run):

| Screen | Approx. native resolution | Approx. pixels | Notes |
|---|---|---|---|
| Fold7 main (unfolded) | about 2184 × 1968 | about 4.3 M | Heaviest; still about half of 4K |
| Fold7 cover | about 2520 × 1080 | about 2.7 M | Tall and narrow; HUD layout check |
| Flip7 main | about 2520 × 1080 | about 2.7 M | Tall; one-handed reach |
| Flip7 cover | about 1050 × 1050 | about 1.1 M | Near-square, small; the full game is playable here (R-P) |

**Frame-time budgets:**

| Target | Frame budget | Gate or target | Pass condition (5-minute sustained run per scenario) |
|---|---|---|---|
| 60 fps | **16.67 ms** | **Gate** | average at most 16.7 ms; p95 at most 16.7 ms; p99 at most 20 ms; no single frame over 33 ms outside a load screen; 1% low at least 50 fps |
| 120 fps | **8.33 ms** | Target (report) | average at most 8.3 ms; p95 at most 8.8 ms; p99 at most 10 ms. Report the highest tier held (120, 90 or 60) per screen and scenario |

**Scenarios, on each of the four screens:** L1 yard with foreground pines and the tree fade; a mid camp (about L25); the L50 camp at full build; a peak raid; the store and Gems screens; an unfold, fold, flip-open and flip-close in mid-play; and a 15-minute run for heat (frame time and phone temperature at minute 0 and 15). Also: the Auto, 60 and 120 settings (below) each switch correctly, and play survives a refresh-rate change.

**Frame-rate setting (Codex job).** A graphics setting **Auto / 60 / 120**. Auto asks Android for the display's highest rate the phone allows and **falls back to 60 when the phone gets hot** (thermal throttling) or battery saver is on. Render scale stays at native resolution; the game never trades resolution below native to hold the rate without telling the player. Frame pacing is steady, not just a high average. Warden's capture uses the same frame-time log.

**Drop or reshape (Codex queue):** the three 4K jobs (4K render path, 4K sustained evidence, 4K tablet evidence, 15 h) become two: the **frame-rate policy and setting** (about 5 h) and a **performance pass to hold 60 and reach 120 where cheap** (about 7 h). A frame-rate cap/setting job is needed, and it is the first of the two. T68 and T69 stay as Flip7 and Fold7 frame-rate evidence runs (Warden). The existing native-4K packs in #141 and T82 stay (R-Y); nothing new is authored above 2K.

## 8. Lane plan to Dec 31

### Capacity (assumptions)

- **A1.** Codex and ChatGPT/Dot run on Kaleb's side and are not charged to the team cap. The 12% per day cap applies to the agent lanes (Anvil, Forge, Loom, Warden, Beacon, Compass, Alfred). I cannot convert 12% into tasks. Working rule: each agent gets one batched deliverable per day; Warden gates per merge group, not per PR; Compass runs a 200-run sim only when level data or economy numbers change; Loom submits art in batches.
- **A2.** Codex runs one job at a time, 2–10 h each. I assume Kaleb can keep a job running about 6.5–8 h of each day, holidays included.
- **A3 (rev 3, replaces the stub assumption).** The economy ledger, LiveOps time and cloud saves run on the Supabase Free project in section 7b from week 2. Billing stays the `free_test` stub. Kaleb created the account (R-N); Forge sets up the project through the Supabase connector by **Mon Dec 7**. The game requires a connection (R-S).

**Freed by moving Play release work to 2027 (R-F), given to the critical path:** Beacon's whole Dec 31 lane (T87 drafts: data safety, content rating, privacy policy, listing) becomes content support: store, VIP, event and onboarding copy, caption text, and a second Fold7 test-pass reader for Warden. Codex frees about two jobs (T82 finishing, T81 upload and Play vitals). ChatGPT frees about two slots (listing and policy copy). Forge frees about two days (PAD verification, internal-track upload). The store is kept (R-G), so Anvil, Codex and ChatGPT store work is not freed.

### Codex queue (my estimate, rev 5)

| Group | Tasks | Jobs | Hours |
|---|---|---|---|
| Fold and fixes (#143 perf, #147 clearances) | — | 2 | 8 |
| 50-level loader + save identity and cloud-ready save envelope | T12, T14 | 1 | 6 |
| L11–50 templates: bills from stock, offline production, daily goals, recipes | T11, T17–T19 | 3 | 18 |
| Rubber chain (#149), **resin taps at 1.0–1.2 m (R-U)**, raid damage and repair rules | T19 | 1 | 6 |
| **Tree fade near the player** (section 6; ties to the #147 foreground-pine fix) | T01 | 1 | 4 |
| Director retune + spend-blind guard | T13 | 1 | 5 |
| Tower, gate, wall logic | T03, T22 | 2 | 10 |
| Garage, truck, caravan L27, fuel | T20, T53 | 1 | 5 |
| Survivors to 6 | T23 | 2 | 10 |
| Dog, owl | T24, T27 | 2 | 10 |
| Population safety | T31 | 1 | 6 |
| Characters 2–4, Midnight Man, **Briar Vale** | T59–T61 | **4** | **21** |
| **Backend client and anonymous sign-in**: `BackendService` over `HTTPRequest`, sign-in, server time, health call (SQL and server functions drafted by ChatGPT and applied by Forge, R-AA) | T43 | 1 | 4 |
| **Google sign-in link (R-W)**: Android Google sign-in, link to the anonymous account, sign in on a second phone, SRV4 | T43 | 1 | 5 |
| Store, Gems, VIP, sales on the server ledger, billing stub, BILL tests | T34–T36, T40 | 4 | 22 |
| **VIP extras** (section 10 list) | T36, T88 | 2 | 10 |
| LiveOps on server time (Director, composer, First Thaw, rotation) | T37–T40 | **4** | **20** |
| **Cloud saves** and conflict handling | T43 | 1 | 6 |
| **Always-online (R-S):** connection manager, loss and retry pause, write-ahead journal, resume | T43, T55 | 1 | 6 |
| **Server time and the server-computed offline claim** (section 7c) | T12, T37, T43 | 1 | 5 |
| **Server checkpoint validation** (plausibility checks, idempotent journal replay) | T41, T43 | 1 | 6 |
| Security (server-side checks) and local telemetry | T41, T42 | 2 | 9 |
| Audio, day/night, weather | T54 | 2 | 10 |
| Accessibility, modes, share, onboarding | T55–T57, T86 | 3 | 14 |
| **Frame-rate policy and setting (R-R):** native-res rendering, refresh-rate request, Auto/60/120, thermal fallback, frame-time capture | T56 | 1 | 5 |
| **Performance pass (R-R):** hold 60 fps at native res on all four screens, reach 120 where cheap | T56, T68, T69 | 1 | 7 |
| **Flip7 cover screen, full game (R-P):** layout, scalable HUD, input reach, context buttons, camera framing, menus and store | T55, T58 | 2 | 11 |
| Integration and bug reserve (more with a server, four screens and connection loss) | — | 6 | 30 |
| **Total on Codex before offload** | | **54 jobs** | **about 279 h** |

Rev 2 was 40 jobs and 204 h; rev 3 was 49 and 254 h; rev 4 was 54 and 284 h. **Rev 5:** the two backend jobs (foundation 7 h, server ledger 7 h) leave Codex because ChatGPT drafts the SQL and server functions (R-AA; about 14 h, now ChatGPT's and Forge's); Codex keeps a 4 h client job and gains a 5 h Google link job (R-W). So the whole plan is **56 jobs and about 293 h across all lanes**, and Codex's table is **54 jobs and about 279 h** before the Anvil and Forge offload.

With Anvil taking the store, VIP-extras and connection-overlay UI skeletons (about 4 jobs) and Forge the build pipeline, the frame-time capture harness and the migrations deploy (about 3 jobs, 34 h together), **about 47 jobs and 245 h** stay with Codex. Over 27 days (Dec 5–31) that is **about 9.1 h a day with no day off** (10.3 h with no offload), against the 6.5–8 h in A2. That is the binding constraint, and it still does not fit.

### Parallel lanes (who does what, rev 4)

| Lane | Dec 31 load |
|---|---|
| **Codex** | The queue above, one job at a time, in the order of section 9 |
| **ChatGPT/Dot** | Art-brief pack (with a Meshy credit line per item, nothing above 2K, R-Y), the six-playable character kit brief, store/VIP spec and the server data contract (SKU ids, ledger reason codes, event schedule format, journal action ids, checkpoint fields), LiveOps event content, #118 re-pins (ChatGPT owns the L11–50 data). **Now in the plan (R-AA): drafts the SQL migrations, row-level security and server functions** (ledger, grants, server time, offline claim, checkpoint checks, health check) from Alfred's prompt; Forge applies them and Warden runs SRV1–3 |
| **Anvil** | Store and VIP-extras UI skeletons on #120/#123; sign-in/link, sync and **connection-loss overlay** screens; cover-screen store layout |
| **Forge** | Signed builds for both phones; **sets up Kaleb's Supabase project through the connector Alfred connects (R-N)** and owns backend setup: applies ChatGPT's migrations, keeps secrets out of the repo, weekly export, the **daily keep-alive health check**; provides the signing-key fingerprint Kaleb needs for the Google OAuth client (R-W); records each screen's real resolution and refresh range; frame-time capture harness on both phones; confirms `field_camp_dock.gd` is the garage door, not the cut dock |
| **Loom** | Final art (R-L) for section 6: 16 new models, 28 variants, dog, Midnight Man, **Briar Vale (model, rig, vine bones, 4 clips, 3 combos)**, C2–C4 fit and sockets, owl rescale, VIP extras, resin tap assembly at 1.0–1.2 m, **Flip7 cover-screen UI and readability assets for the full game (R-P)**, connection-loss overlay art. Meshy through the API within the 2,000 cap (180 used), no per-batch approval while under it |
| **Warden** | Gates per merge group; BILL1–7 and **SRV1–9**; **UI and perf matrix on four screens (Fold7 cover and main, Flip7 cover and main): 60 fps gate at 16.67 ms and 120 fps target at 8.33 ms, per section 7d**; cover-screen full-game playthrough (R-P); connection-loss and reconnect tests; fold/unfold and flip open/close mid-play; T58, T63, T66, T68 (Flip7), T69 (Fold7) |
| **Beacon** | Store, VIP, event, onboarding, sync and **connection-loss and retry copy**; captions; a second test-pass reader on both phones |
| **Compass** | L11–50 camp layout (#144), fishing placement, dog unlock level, VIP perk sign-off, sign-off of the offline-claim rule and checkpoint plausibility limits, sims only when data or economy numbers change, T33/T64 |
| **Meshy** | About 1,590 planned credits still to spend plus 180 used, about 230 reserve under the 2,000 cap (section 6); API; no per-batch approval while under the cap |

### Weekly milestones

**Week 1, Dec 5–11: fold, foundations, backend account, briefs.**
- Kaleb merges **#142 as is (R-H)** after Warden's gate. #141 → #140 → leaves follow. L1–10 test build on the Fold7 and the Flip7 (M1, target Fri Dec 11).
- Kaleb's Supabase account exists (created 5:56 PM Dec 4, R-N). Alfred connects it; Forge sets up the project through the connector by **Mon Dec 7**, applies ChatGPT's first migrations, and starts the daily keep-alive check. Kaleb is asked when he can create the Google OAuth client (R-W), needed by Dec 18.
- CX: loader + save envelope (job 1); templates (job 2); backend client and anonymous sign-in (job 2) once Forge has the project up.
- GPT: art-brief pack; character kit brief for the six playables and the dog; store/VIP spec and data contract.
- LOM: batch 1 to final (smokehouse, woodshed, crew cabin, pump, refinery); C2–C4 fit check; dog model start; recover or regenerate the Midnight Man and Briar Vale GLBs.
- WAR: gate for the fold; install matrix on both phones. FRG: signed builds for both phones. ANV: store skeleton. BEA: copy.

**Week 2, Dec 12–18: L11–30 playable, server ledger live.**
- CX: templates, rubber chain with taps at 1.0–1.2 m, tree fade, Director retune, tower ladder tiers, truck/caravan L27, store wired to the ledger functions ChatGPT drafted and Forge applied, connection manager and pause/retry (SRV5, SRV9), store core (BILL1–3 on the server, SRV1–2).
- LOM: batch 2 (greenhouse, workshop, caravan post, smelter, kiln); C2–C4 sockets; dog rig; Midnight Man and Briar Vale rigs; Flip7 cover HUD layout.
- Milestone: **L1–30 playable on both phones**, store granting through the server, C2–C4 selectable.

**Week 3, Dec 19–25: L31–50 content, every system present.**
- CX: survivors to 6, dog and owl, population safety, VIP perks and extras (BILL4–5), LiveOps on server time (SRV3), server-computed offline claim, cloud saves and the Google link once Kaleb's OAuth client exists (SRV4), checkpoint validation, audio, Flip7 cover-screen layout and input, frame-rate setting and performance pass.
- LOM: batch 3 (expansion zone, frame bench, walls, radio tower, contract board); dog clips; Midnight Man and Briar Vale clips and combos; VIP extras art.
- Milestone: **L1–50 walkable end to end on both phones by Thu Dec 24, on the real server, final art where approved.**
- Dec 25 assumed light.

**Week 4, Dec 26–31: integrate, gate, hand off.**
- Feature freeze Sat Dec 26 noon; bug fixes only after Mon Dec 28.
- WAR: T58 on four screens, frame-rate evidence T68 (Flip7) and T69 (Fold7), 60 fps gate and 120 fps target, T63 full $0 pass, T66 exploit review, BILL1–7, SRV1–9. CMP: T33, T64, final sims. FRG: signed builds and T70 manifest.
- Milestone: **signed complete W1 build on the Fold7 and the Flip7, Thu Dec 31, final art, real server.**

### Merge order and dependencies

1. **#142** (carries #124–#139 content, 613 commits). **Merge as is (R-H)** after a Warden gate.
2. **#141**, then **#140**.
3. Leaves on #140: **#143**, **#146**, **#147**, **#148**, **#150**; then **#151** (on #147) and **#144** (on #143).
4. Close **#124–#139** as contained, after confirming nothing unique remains (they sit on `alfred/t12-m1-levels-2026-12-01`, which is 23 commits behind main).
5. **#145** (on `codex/w1-main-runtime-base-2026-12-03`) is independent; re-check it after step 1.
6. Docs PRs (#149, #152) merge independently of the runtime.
7. Then in code order: loader/save envelope → backend client → templates → connection manager and server time → Director and tower ladder → L27 truck and rubber → survivors/pets → characters → store → LiveOps → cloud saves → checkpoint validation → frame-rate setting, cover screen and performance pass → gates.

Hard dependencies: T12 loader before any L11–50 content. **Forge's Supabase project (due Mon Dec 7) and ChatGPT's SQL before any server job; the backend client before the connection manager; Kaleb's Google OAuth client before the Google link job.** Server ledger before the store jobs. The VIP perk list (section 10) before the VIP job. Dog model and rig (LOM) before the dog jobs. Rigs and sockets for C2–C4, Midnight Man and Briar Vale before their integration jobs.

## 9. Critical path and slip triggers

**Path 1, binding: the serial Codex queue.** About 47–54 jobs and 245–279 h inside 27 days, which needs **9.1–10.3 h of Codex a day, every day**. Order: fold #142 → loader/save envelope → backend client and anonymous sign-in → templates → connection manager and server time → Director, towers, L27 truck, rubber with taps, tree fade → survivors, pets → six playables → store and VIP extras (on ChatGPT's ledger functions) → LiveOps on server time → cloud saves, Google link and checkpoint validation → Flip7 cover screen, frame-rate setting and performance pass → gates → handoff. A2 assumes 6.5–8 h a day, so this path alone is already past Dec 31.

**Path 2: final art and rigs (R-L), no fallback.** About 27 models, 6 rigs and 50–60 clips must reach final approval by about Dec 24, inside a Meshy reserve of about 230. The Midnight Man and Briar Vale GLBs are the first link.

**Path 3: the backend, now with no offline mode.** Kaleb's account exists (R-N). Forge's project setup through the connector (due Mon Dec 7) and ChatGPT's SQL drafts (R-AA) come before every server job. Because the game requires a connection (R-S), **a paused or broken backend stops every build on every phone**, so the keep-alive check is on this path.

**Path 3b: Kaleb's Google OAuth client (R-W).** Only Kaleb can create it, with Forge's signing-key fingerprint. It gates the Google link job and SRV4 (saves across phones), nothing else. Needed by **Fri Dec 18** so the link job runs in week 3.

**Path 4: four-screen frame rate and the cover screen.** 60 fps at native resolution is the gate on all four screens (120 is a target, R-X), and the full game must play on the Flip7 cover screen. If a screen misses 60, the fix is renderer work. **No 4K evidence is on the critical path (R-R, R-Y).**

**Slip triggers (each one means the Dec 31 bar is lost unless something else is cut):**

| # | Date | Trigger |
|---|---|---|
| S1 | Mon Dec 7 | Forge has not set up the project through the Supabase connector, or ChatGPT's first migrations are not applied |
| S2 | Tue Dec 8 | #142 not merged, or the fold gate red |
| S3 | Wed Dec 9 | Midnight Man and Briar Vale GLBs neither recovered nor being regenerated |
| S4 | any 3 days | Codex averages under 8 h a day (the plan needs 9.1; under 7 h it is plainly lost) |
| S5 | Sun Dec 13 | Loom batch 1 (5 models) not approved at final quality |
| S6 | Tue Dec 15 / Tue Dec 22 | Meshy running total, **including the 180 already used**, over 1,000 by Dec 15 or over 1,500 by Dec 22 |
| S7 | Fri Dec 18 | L1–30 not playable on both phones, the store not granting through the server, or the connection-loss pause (SRV5, SRV9) not working on a build |
| S8 | Sun Dec 20 | Any of the four screens misses the 60 fps gate (p95 over 16.7 ms) in a 5-minute run on the then-current build |
| S9 | Thu Dec 24 | L1–50 not walkable end to end on the real server |
| S10 | any day after Dec 11 | New scope added |
| S11 | Mon Dec 28 | Any BILL, SRV or 60 fps gate red |
| S12 | any day | Two missed daily health checks in Forge's log, or **Kaleb reports a Supabase pause warning in his inbox** |
| S13 | Sat Dec 19 | The full game (every context action, store, menus) not playable on the Flip7 cover screen |
| S14 | Fri Dec 18 | **Kaleb's Google OAuth client not created** (a Kaleb-only step), so the Google link job and SRV4 cannot finish |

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
4. **Billing switch to `play`:** real Play Billing, SKUs with real prices, purchase tokens verified by the same server that runs the Dec 31 ledger (section 7b), restore and refund consistency. **Supabase Pro ($25/month) before any outside tester or the closed test is a heads-up only (R-Z), not a decision:** the game requires a connection, so a pause would stop every player, and Supabase advises upgrading once users rely on a project (section 7c). Play listing and data-safety text must say the game is online-only. BILL1–BILL7 re-run in `play` mode on internal test accounts.
5. **T83** Play Console vitals; **T81** internal-track upload.
6. **T87** (Beacon drafts, Kaleb owns the account): app setup, data safety, target SDK, content rating, privacy policy, listing, review submission.
7. **Closed test:** at least 12 testers opted in for 14 consecutive days. This clock cannot be compressed.
8. Google grants production access.
9. Frame-rate evidence on any phones beyond the Fold7 and Flip7 (both are covered at Dec 31 under R-R).
10. **T70** production release.

## 12. Resolved and open

**Resolved:** late pets (R-B); Characters 2–4 and Midnight Man (R-C); Gems, VIP and sales stay as planned (R-D); target date and store scope (R-E, R-F, R-G). Rev 2's questions: **Q1** merge #142 as is (R-H); **Q2** Briar Vale in (R-I); **Q3** VIP list plus extras (R-J, section 10); **Q4** Fold7 and Flip7 (R-K); **Q5** no fallback, final art (R-L); **Q6** real servers, billing stubbed (R-M). Rev 3's questions: **Q7** Supabase approved, account Kaleb's own (R-N); **Q8** Meshy cap and API (R-O); **Q9** full game on the cover screen (R-P); **Q10** replaced by the frame-rate bar (R-Q, R-R); **Q11** always online (R-S); **Q12** no new T-numbers (R-T). Rev 4's questions: **Q13** server authority as read (R-V); **Q14** Google sign-in (R-W); **Q15** 60 gate, 120 target (R-X); **Q16** keep the 4K packs, nothing new above 2K (R-Y); **Q17** Pro as a heads-up (R-Z). Plus ChatGPT drafting the SQL (R-AA). T16 fishing and the T24 dog stay as Compass planned: fishing placement and the dog's free, optional unlock level are set in the L11–50 data in week 1; pets never appear in a bill or exit.

**Open questions:** none.

**Kaleb-only step to schedule (not a question):** create the Google Cloud OAuth client on his account (R-W) by **Fri Dec 18**, using Forge's signing-key fingerprint. Nobody creates it for him.

## 13. Honest read on Dec 31

Rev 5 takes about 14 h of SQL off Codex (R-AA) and adds about 5 h for the Google link (R-W) plus a 4 h client job. The numbers that decide it:
- **Codex:** 47 jobs and about **245 h** after the Anvil and Forge offload (54 jobs and 279 h before it; 56 jobs and 293 h across all lanes). Over Dec 5–31 that is **about 9.1 h a day**, against 6.5–8 h in A2. At 8 h a day the queue ends about **Jan 4**; at 7 h about **Jan 8**; at 6.5 h about **Jan 10**.
- **Loom:** about 27 models, 6 rigs and 50–60 clips to final, with a Meshy reserve of about 230.
- **Backend:** Kaleb's account exists; Forge's setup is due Dec 7, and every phone depends on it. Saves across phones also wait on Kaleb's Google OAuth client (S14).

| Outcome on Dec 31 | My confidence |
|---|---|
| **The full bar:** every system on the real server and always online, Google-linked saves across phones, L1–50 on both phones including the Flip7 cover screen, final art on everything, all critic scores, BILL and SRV green, the 60 fps gate passed at native resolution on all four screens | **about 4%** (rev 4: 3%; rev 3: 5%; rev 2: 10%) |
| A forecast, not a plan: all systems on the real server and L1–50 playable on both phones, with some final-art approvals, critic scores, cover-screen polish and the 120 fps target still open | **about 22%** (rev 4: 20%; rev 3: 30%; rev 2: 40%) |

**Slip date if the full bar slips: Feb 3 to Feb 24, 2027 (median about Feb 12).** Basis: Codex ends about Jan 4–10, then about two weeks of gates and fixes, with the late final-art batches and the two new playables running past mid-January. About two days earlier at the median than rev 4 (Feb 5–26, median Feb 14), from about 5 net Codex hours saved. It is an estimate, not measured velocity.

**What makes it slip, in order of likelihood:** Codex hours (S4), new scope or rework after phone testing (S10), Loom final approvals (S5), the backend setup or a pause (S1, S12), the Midnight Man and Briar Vale GLBs (S3), a screen missing 60 fps (S8) or the cover screen not fully playable (S13), the Google OAuth client (S14), late gate failures (S11).

**What would raise the odds, without breaking the pledge or a ruling:** a second Codex lane running at once (it would roughly halve path 1); Kaleb creating the Google OAuth client early; Forge delivering the backend by Dec 7 with the keep-alive running. Cutting scope is not on this list because every item is ruled in.

## 14. First jobs (re-ranked)

**Codex, in priority order:**
1. **Loader and save envelope.** From #142's head, load all 50 records from the #118 data; add `world_id`, local level and a cloud-ready save envelope (`save_version`, `updated_at`, `device_id`, `last_checkpoint_server_time`) with a migration. *Accept:* all 50 records load; schema rejection (14 cases) and Level 1 parity (692 checks) still pass; a v18 save migrates and reloads; a Level 10 replay still totals 353 bundles.
2. **Backend client and anonymous sign-in (reshaped; R-N, R-AA).** One `BackendService` script over `HTTPRequest`: anonymous sign-in, server time, the `health_check()` call, and hooks for the ledger functions, against the schema and server functions ChatGPT drafts and Forge applies (Codex no longer writes the SQL). About 4 h. *Accept:* SRV1, SRV6 and the SRV8 health call pass against Kaleb's project; the client signs in on the Fold7 and the Flip7 and reads server time. If the project or the first migrations are not live when job 1 ends, the L11–50 template engine runs second instead. The Google link is a later job (R-W), after Kaleb creates the OAuth client.
3. **L11–50 template engine.** Multi-kind bills drawn from stock, offline production and daily goals from L11, storehouse offline cap 8 h → 12 h at L21, recipes (refinery, smelter, coal kiln, frame bench). *Accept:* `verify_world1_l11_l50.py` guards pass on the loaded data; a headless replay of L11–L20 matches the data bills; offline-cap and skip-dailies fixtures pass. (The offline claim itself becomes server-computed later, section 7c.)

Why backend second: the server chain (client → store → LiveOps → cloud saves → connection manager → checkpoint validation → Google link) is the longest single chain, and with always-online it gates every phone build. Rev 5 keeps the rev 4 order; only job 2's content changes (no SQL on Codex). The templates gate content but not the backend. The store foundation stays fourth or later; the connection manager and frame-rate setting follow in week 2.

**ChatGPT/Dot, in priority order (unchanged from rev 3, with additions to job 3):**
1. **Art-brief pack.** One brief per item: the 16 new models, 28 variants, icons, dog model/rig/10 clips, VIP extras art, resin tap assembly at 1.0–1.2 m, with references, belt and 1.90 m scale, reuse source, priority and a **Meshy credit line** per item (2K textures). *Accept:* covers the 42 entries plus pump, refinery, dog, icons and extras; Loom confirms it is buildable; the credit lines total at or under section 6.
2. **Six-playable character kit brief.** C2–C4 socket maps and fit checklist; Midnight Man (9 clips, 3 combos, throw, batarang); Briar Vale (4 clips, 3 combos, vine bones, vine FX); owl rescale; dog and owl outfit fit; 2 emotes; HUD portraits; **cover-screen portrait and icon sizes**. *Accept:* each item has references, clip names with durations and contact beats, and a pass/fail check Warden can run.
3. **Store, VIP and server data contract.** The section 10 perk list as screen copy, the SKU table (all $0 test), sale wording with dates and no timers, restore and sync flows, **connection-loss and retry copy**, plus the data contract Codex builds against: SKU ids, ledger reason codes, entitlement ids, journal action ids, checkpoint fields, the event schedule format and the monthly-drop calendar. *Accept:* every perk maps to a BILL4 fixture; no countdown wording; no strike-through price; every grant has a reason code; Compass signs it against section 10.

## 15. Top risks

- **R1. The Codex queue.** About 9.1 h a day needed (10.3 h with no offload), one job at a time, no slack (section 9).
- **R2. Final art with no fallback.** About 27 models, 6 rigs and 50–60 clips to final approval inside four weeks, with a thin Meshy reserve (about 230).
- **R3. Backend dependence.** The game requires a connection, so a paused or failed free project stops all play. Keep-alive is a workaround, not a guarantee (section 7c); Pro is the real fix.
- **R4. Four screens.** A 60 fps gate on four screens, a full-game cover screen, and fold and flip transitions in mid-play.
- **R5. Scope growth.** Each new ruling adds jobs (rev 3 added about 50 h, rev 4 about 30 h more).
- **R6. Meshy credits.** 180 used, about 230 reserve; Loom to list what the 180 bought.
- **R7. Cut-list drift.** The runtime has `field_camp_dock.gd` and a truck "redock" QA fixture (`qa_0107_issue05_truck_redock.gd`) while the cut list says no truck dock. Forge should confirm it is the garage door and not the cut dock before L27.
- **R8. Pledge wording.** `GAMEPLAY_DEPTH_STANDARD.md:109` stays a real conflict on paper until the perk list and the BILL tests make it moot (section 10).
- **R9. Public repo.** The backend adds secrets; only the public key may ever be committed (SRV6).
- **R10. Account linking.** Saves move between phones only after Kaleb creates the Google OAuth client (R-W, S14) and the link job lands.

