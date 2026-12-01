# HAVENLINE BUILD PLAN V2 — Controlled Parallel Production

**Authoritative production plan.** This plan supersedes `Docs/Production/Archive/SEQUENTIAL_REPAIR_PLAN.pre-v2.2026-09-11.md` for forward production governance. The archived plan remains byte-identical to the pre-migration source and is retained for audit/recovery.

## World 1 launch re-cut — 2026-11-30

**Proposed plan revision (docs only) — pending Kaleb's merge approval.** It supersedes the 2026-11-28 sentence "No owner, dependency, task state or gameplay source is changed here" for the items listed below. The [10×50 package](WorldProgression/2026-11-28-10x50/) is imported verbatim as the 28 Nov scope record. Its contract hash is unchanged (`dc14be6be6093851355d79ef095fd5a1de72520b9fbdf65d9cf4ce89422a6fa1`, the same bytes the T12 preflight pins).

**Kaleb's decisions (verbatim):** "Yes, 10 worlds x 50 levels is final" · "First release is all of World 1, levels 1-50" · "Yes, move Worlds 2-10, extra characters, late pets and 4K to updates", then corrected for 4K: "4k need to be part of launch. there is no harm is the google warning" · "Repairs cost wood and stone by damage, free for small damage" · "A destroyed snow truck is rebought from level 1" · "Raid-destroyed equipment must be rebought from level 1" · "Only if the equipment is completely destroyed, not just damaged. damaged can be repaired" · "Gates and fences just get repaired, never rebought" · "Add a guard tower upgrade ladder now" · "No World 1 raids before the watchtower exists" · "We dont need shelters for the survivors at all actually. they are healed by the camp fire like the user." · "we cannot spend years on world 1. we can get it done much sooner".

- **Release = T70 ships World 1 Frozen Home Camp, local Levels 1–50 only.**
- **4K is in World 1; its certification comes in a later build** (Kaleb, 2026-11-30: "Dec 31 counts as World 1 done; certify 4K/60 in a later build"). T68/T69 sustained native-4K/60 evidence stays in World 1 scope, but the edges T70←T68 and T70←T69 are lifted for "done" (T70←T67 is kept). This is a timing change, not a cut. Asset size and quality are not cut. *(Updated 2026-11-30, Play on hold:* certification runs on the signed APK installed on Kaleb's Fold7 from the private `ksolo21-web/havenline-builds` repo, so T82 Play Asset Delivery and AAB packaging are optional prep for a future Play release, not blockers. The Play Console size warning remains accepted per Kaleb if Play is used later.)
- **Moved to post-launch updates (IDs kept):** T44–T52 Worlds 2–10; T53 inter-world continuity (World 1 local truck work stays in T20/T32); T59–T61 Characters 2–4; late pets T25 gray wolf, T26 fox, T28 lion, T29 tiger, T30 bear.
- **Kept in launch:** dog T24 and owl T27. The graph needs them because WP15 requires multiple simultaneous pets, T31 needs at least two species to prove multi-pet jobs, and the owl already exists in the playable foundation.
- **A few priced cosmetics ship at launch (Kaleb, 2026-11-30: "Allow a few priced cosmetics at launch after all", which reverses "No cosmetics at launch" for a small set only).** The set is the new proposed task **T88**, decided by Kaleb (Q9: "Ship the Ember and Spruce coats at $1.99, Aurora truck paint at $2.99 and Aurora garage paint at $0.99, no campfire flame"): four recolors of existing kits, CS1–CS4, direct one-time purchases, cosmetic only. It is pulled from T34/T36/T40 and sits on the launch path (T70←T88), sold through T35 with T41 scoped to receipt validation. The rest of T34 Gems, T36 VIP and T40 sales stays post-launch. The proposed list, prices, billing plan and acceptance tests are in [PLAN_CONFLICTS §1](PLAN_CONFLICTS_2026-11-30.md), and billing is tested against a fake stand-in until Kaleb publishes (Q10: "Keep Play fully on hold and test billing with a fake stand-in until I publish"). Pledge: no energy walls, loot boxes, gacha or ads of any kind (rewarded ads ruled out by Kaleb, Dec 1); priced cosmetics only; World 1 completable at $0.
- **Ordering fixes:** watchtower L1 by World 1 slot 8–10 under T22, with no World 1 raids before the watchtower is built. Economy model before content: T33 splits into **T85 (= T33a) model ahead of T32** and **T33 (= T33b) validation**. The $0 World 1 test T63 runs early (from L1–10) and repeats at every 10-level milestone; T62 consumes it.
- **Graph:** [DEPENDENCY_GRAPH.json](DEPENDENCY_GRAPH.json) keeps `tasks` exactly T01–T70, as `validate_migration.py` requires. It adds `release_scope`/`scope_title` per task, and removes every edge from post-launch or conditional tasks into launch tasks. New tasks and their edges are in the top-level `world1_launch_recut_2026_11_30` block. The T70 launch closure contains no post-launch task.
- **CD01/CD02** are marked superseded in [WHOLE_GAME_COMPLETENESS.json](WHOLE_GAME_COMPLETENESS.json); see the `superseded_2026_11_30` fields.
- **T11 status (corrects the PREPARED/APPROVED conflict):** **in progress**. T11 camp construction is being ported onto 0.10.8 (HavenlineLevel1 on `alfred/t10-0108-save-regress-2026-11-30` @301f835a) per `Docs/Design/t11-vs-t10-reconcile.md` (`compass/t11-t10-reconcile-2026-11-30` @190be1ac). The September APPROVED receipt is historical and does not cover the port. The production table and wave checkpoint below are hash-bound historical snapshots (verify_plan.py), so they are left unchanged. Details: [T11 current status](T11/CURRENT_STATUS_2026-11-30.md).
- **Schedule:** [World 1 L1–50 schedule in weeks](WORLD1_SCHEDULE_2026-11-30.md). **Updated 2026-11-30 (Kaleb: "im not posting to google immediately"):** "launch" = World 1 complete, verified on Kaleb's Fold7, 4K certified: **re-cut 2026-11-30 to Thu 2026-12-31** (Kaleb: "i will challenge the team to finish world 1 before 2027"). The bands are L1–10 Fri 12-11, L11–20 Tue 12-15, L21–30 Sat 12-19, L31–40 Wed 12-23, then the Dec 24–25 holiday, then L41–50 content complete Sun 12-27, 4K certified with Kaleb's Fold7 sign-off Wed 12-30, and a buffer day Thu 12-31. Each band is verified on Kaleb's Fold7 via `ksolo21-web/havenline-builds`. **Capacity reality:** Forge estimates about 1 engineer-year at today's pace, which is about 83–250 days at 8–12 one-to-two-hour cycles a day (midpoint about 2027-04-29). So the full L1–50 does not fit by Dec 31 at today's pace, and **Kaleb decided Q8:** "Keep Dec 31 for a signed Fold7 build with L1-50 playable; some systems ship basic, polish and 4K certification follow". The Dec 31 bands are the active plan, and "basic" is defined per system in [PLAN_CONFLICTS §10](PLAN_CONFLICTS_2026-11-30.md). Q5 is decided (sims plus Fold7 spot checks) and so is Q7 (Fold7 checks Dec 11, 15, 21, 23 and 28–30). **4K decided**: Kaleb: "Dec 31 counts as World 1 done; certify 4K/60 in a later build". 4K/60 certification (T68/T69) is a later-build item, not a cut. *(Superseded: Q6 "Slip done until 4K/60 passes".)* No ruling (4K, the store, a few priced cosmetics, the looping sandbox) is cut by default. The schedule lists [what must be true](WORLD1_SCHEDULE_2026-11-30.md#what-must-be-true-to-hit-dec-31), the ranked risks with cut-lines (each drops a feature, never a level), and accelerated $0 balance sims. The fallback is the previous plan (done Fri 2027-02-12). The Play release date is TBD by Kaleb. T87, the closed test and the production application are optional and on hold until Kaleb decides.
- **Conflicts resolved 2026-11-30 (see [PLAN_CONFLICTS_2026-11-30.md](PLAN_CONFLICTS_2026-11-30.md)):** CD11 Level 100 ending superseded; **World 1 has no fixed ending**. Kaleb: "its a looping sandbox. the user can just keep playing. more customer demands and challenges and raids. the road to level 50 for the user will be a hard fought battle and take a while". VC01: "Truck unloads what fits and keeps the rest aboard". VC02: "Truck blades are off by default in camp but can cut raiding wolves" (a player toggle, raiding wolves only). The raid warning and the timer don't conflict. T35: "Keep the store and billing in launch". What it sells with no cosmetics is open question Q4. T41: recommended scope-down to purchase receipt validation. T85: proposed $0 pacing targets of 24–36 h active play to L50.
- **Visual target (definitive list being compiled by Loom).** Kaleb, 2026-11-30: "The reference videos and images are on github to that we should be matching". The reference videos and images in the repo are the visual target. Art (Loom) and 4K certification (T68/T69) must match them. Folders found with `git ls-files`/`git ls-tree` for mp4/mov/webm/png/jpg in reference-type folders:
  - Reference videos: these are not on `main`. They are on the Codex HavenlineLevel1 branches, e.g. `alfred/t10-0108-save-regress-2026-11-30`. The authority doc `Docs/Design/ReferenceVideoLock/REFERENCE_VIDEO_LOCK.md` is also on main.
    - `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/` has 3 mp4 locked sequences. Its parent folder adds 9 comparison images.
    - `Docs/QA/Field-Loop-2026-11-26/References/Locked-sequences/` (3 mp4)
    - `Docs/QA/Reference-Playtest-2026-11-26/Views/` (3 videos, 25 images)
    - `Docs/QA/Camp-production-2026-11-26/Reference/` (2 videos, 1 image)
    - `Docs/QA/Beta-T06-Character1-2026-11-28/Owner-Reference/Materials/` (2 videos, 14 images)
    - `Docs/QA/Beta-T09-Harvesting-2026-11-28/Strict-reference-review/Videos/` (7 videos)
    - `Docs/QA/Camp-Field-2026-11-27/References/Rigs/Current-compact/` (12 videos, 44 images)
  - Reference images on `main`:
    - `Docs/Design/RenderArchive/2026-11-23/native-reference/` (55)
    - `Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/` (12)
    - `Docs/Design/InvaderTurnarounds/2026-11-24/` (144)
    - `Docs/Design/ResourceTurnarounds/2026-11-23/`, `…-expansion/`, `…-plots/` (25 / 27 / 84)
    - `Docs/Production/T05/ReferenceFrames/` (7)
    - Pinned render catalogue: `Docs/Production/ReferenceRefresh/2026-11-27/RENDER_CATALOGUE.md`
- **Meshy tools (launch criterion, per Loom):** used unmodified at a uniform scale. See risk 6 in the schedule.

### Release scope of existing tasks (the production table below keeps its historical rows)

| Scope | Tasks |
|---|---|
| **World 1 launch** | T01–T24, T27, T31–T33, T35, T37–T39, T41–T43, T54–T58, T62–T70 (including **T68/T69 native 4K**) |
| **Post-launch update** | T25, T26, T28, T29, T30 (late pets); T34 Gems, T36 VIP, T40 sales, except the minimal T88 launch cosmetics set (Kaleb: "Allow a few priced cosmetics at launch after all"); the rest is cosmetic-only when it ships, with no countdown pressure; T44–T52 (Worlds 2–10); T53 (inter-world continuity); T59–T61 (Characters 2–4) |
| **Optional, on hold until Kaleb decides** | T87 Play Store and closed-test readiness; the closed test; the production application (Kaleb: "im not posting to google immediately") |
| **Optional prep (not a blocker)** | T82 Play Asset Delivery / AAB packaging; not needed for the Fold7 APK |
| **Notes** | T22: watchtower L1 by World 1 slot 8–10; no World 1 raids before it is built. T33 = T33b validation; T85 = T33a model, ahead of T32. T63: $0 run from L1–10, repeated at each milestone. T70: ships World 1 L1–50 only. T57 stays in scope but is not on the T70 path. |

### New tasks (T71–T80 stay reserved; new IDs start at T81)

| ID | Task | Owner | Depends on | Feeds |
|---|---|---|---|---|
| **T81** | Release pipeline first: signed APK, versioning, publish each build to the private `ksolo21-web/havenline-builds` releases, Fold7 install every build (AAB/internal-track upload is optional prep) | Forge | — | T83, T84, T70 |
| **T82** | *Optional prep, not a blocker:* Play Asset Delivery packs for native-4K content and AAB packaging, needed only for a future Play release; size warning accepted per Kaleb | Forge | T81 | (T87 if reactivated) |
| **T83** | Early crash/ANR reporting (early slice of T42) | Forge | T81 | T42 (T87 if reactivated) |
| **T84** | Always-on save/regression suite; no save resets on Kaleb's Fold7 after the M2 build | Warden | T81 | T14 (and every build) |
| **T85** | **T33a** World 1 economy model before content (sources/sinks, repair/rebuy, tower ladder, $0 time per band) | Compass | T11 | T32, T63 |
| **T86** | Onboarding / first-time user experience | Compass + Forge | T07 | T32 |
| **T87** | *Optional, ON HOLD until Kaleb decides:* Play Store and closed-test readiness (app setup, data safety, target SDK, content rating, privacy policy, listing, ≥12 testers × 14 consecutive days, production-access application) | Beacon drafts; Kaleb owns the account | T81, T82, T83 | — (no edge into T70) |

## Current world plan and upgrade references — 2026-11-28

**Current owner direction: ten worlds, fifty local levels each, five hundred planned level positions.** Initial release is **World 1 Frozen Home Camp, local Levels 1–50**. Worlds 2–10 follow as connected updates. This supersedes older active references to a 100-level launch or a ten-level World 1.

Read the [current world plan](WorldProgression/2026-11-28-10x50/CURRENT_WORLD_PLAN.md), [world contract](WorldProgression/2026-11-28-10x50/WORLD_PROGRESSION_CONTRACT.json), and complete [T01–T80 scope delta](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) / [JSON](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.json). Original task names, dependencies and lifecycle snapshots remain recorded in that delta. The table below uses current scope names while preserving historical migration states. No owner, dependency, task state or gameplay source is changed here.

World 1 appearance-upgrade references are the current art focus. Keep selected baseline designs and resource/conveyor scale; equipment levels and appearance stages are distinct from world levels. No new asset caps or unlock levels are inferred. [Migration requirements](WorldProgression/2026-11-28-10x50/MIGRATION_REQUIREMENTS.md) record the actual schemas, validators, saves and release gates needing a coherent versioned change. The original100 outcomes remain preserved content inputs; this correction does not manufacture500 outcomes or approve the game.

**Latest upgrade-value direction:** upgrades must show substantial appearance changes tied to real production input/output, defense/attack or useful work gains worth purchasing. The storage house is explicitly included. Multiple pets and multiple survivors must operate simultaneously with meaningful jobs and combat roles. Preserve baseline designs and ordinary resource/conveyor unit scale; upgraded footprint, silhouette and ports may change when benefit, attainable cost and safe routes are mapped. Cosmetic reinforcement alone is insufficient. New stats, asset caps, unlock levels and numeric actor limits remain unapproved; the prior staged three-pet/two-escort policy is retained for reconciliation with a separate local workforce. See the current world contract for exact owner messages and approval limits.

## Current research and render requirements — 2026-11-27

Read the [current T01–T80 reference/render refresh](TASK_PLAN_REFRESH_2026-11-27.md) before new task implementation or review. Its [task-by-task crosswalk](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md) attaches current source observations, pinned GitHub renders, task-specific proof and next actions to all 80 requested IDs. T01–T70 retain their IDs and dependencies; current scope revisions are in the 10×50 delta above. T71–T80 remain `SOURCE_NOT_FOUND` and are not invented work.

The earlier reference refresh pinned Build 11, game source `989edd9283148e9f712387fb937ea36038cbd9d2`; [exact receipt and limits](ReferenceRefresh/2026-11-27/LATEST_BUILD_EVIDENCE.json). Continue from the newer Codex foundation with current ownership and source identity. The migration checkpoint/table below is historical, not today's lifecycle: T01–T11 have historical completion records, while current candidates and seven preserved visual holds require scoped reconciliation. No old approval automatically passes new assets.

Use the selected GitHub renders as exact design inputs, with image/model/scene hashes and actual in-game comparisons. The ordinary critic floor remains ≥9.5; **the requested 9.9 match is attained only when every applicable reference-comparison dimension reaches ≥9.9**, all mandatory evidence passes, and stronger exact-10 C1 style/reference requirements remain satisfied. [Match rules and enforcement gaps](TASK_PLAN_REFRESH_2026-11-27.md#what-99-matching-means) prevent archive/static-art scores or stale validator passes from becoming runtime approvals.

## Current whole-game gap closure

The [latest observed Build13/source delta](Completeness/2026-11-27/LATEST_SOURCE_DELTA.md) preserves the3fad deep audit and records game source `2654f5019b7212968d28600cb071bf1c231c9030`, evidence cutoff `2f46e72e300a719f34ca9b0e9b718282a5a88ddd`. Newly available reported tests and scoped9.5/9.9 reviews are credited with their exact limits; current final reference>=9.9 and stronger exact10 requirements remain.

Use [COMPLETENESS_STANDARD.md](COMPLETENESS_STANDARD.md), [WHOLE_GAME_COMPLETENESS.json](WHOLE_GAME_COMPLETENESS.json), the [compact T01–T80 map](Completeness/2026-11-27/TASK_COMPLETENESS_T01_T80.md), and [CURRENT_GAMEPLAY_SOURCE.json](CURRENT_GAMEPLAY_SOURCE.json). Twelve selected CD decisions now resolve the prior D01–D05 behavior choices; all runtime evidence and numeric tuning remain open. The dated plan retains 100 prior-layout authored outcomes, explicit value-chain choices, recoverable stakes, player-like logical survivor cargo, all-seven-pet attack requirements, ten transaction boundaries and landscape reconciliation. The current 10×50 contract supersedes the earlier progression counts/ranges; those100 outcomes are reusable inputs, not a complete500-level campaign. Existing task IDs/dependencies/statuses/ownership and historical receipts remain unchanged.

## Migration checkpoint (historical snapshot)

- Integration branch remains `codex/havenline-sequential-task-01`; T03 is grandfathered to finish there because its runtime work was already integrated before this migration.
- T01 and T02 remain APPROVED at their recorded accepted sources. Their approvals are not revoked by the stricter forward score rule.
- T03 is APPROVED at accepted gameplay source `5df9726e0b1c33f0f8865385b1c49aca229fd461`.
- T04 is APPROVED at accepted gameplay source `e08fd37e9a999d878644c03089c4b4b253bd7472`.
- T05 is APPROVED at accepted gameplay source `fa6fa70f154f3757d22303522ca3f6de2c3d391f`; 18 suites / 1119 checks, 77 source-bound frames, strict C1+C2 PASS, C6 minimum 9.1, final pixel signoff and G1-G14 passed.
- T06 is APPROVED at accepted isolated source `47f86fae25b099abb5c7096c37ca7495453b2b8f`, integrated at `91f35f331aaabe2b1785b10c0d911f20da6f12d9`; 19 suites / 1345 checks, exact runtime-review identity, exhaustive motion/surface evidence, C1 9.42, C2 9.42, C5 9.31 and fresh C6 passed.
- T07 is APPROVED at accepted isolated source `0a30dc0859541626eb6aa9a9bb749abc93dcb355`, integrated at `94b3f6c5097356a3857ebd13a77fb1e316eb06ae`; 21 suites / 1441 checks, exact-source visual/device/save/performance evidence, C2 9.46, C3 9.68, C4 9.24, C6 9.53 and C11 9.18 passed.
- T08 is APPROVED at exact integrated source `9d56ea8ae972d0a0705ff8b985e13fab31dde493`; 23 suites / 1535 checks, 44/44 locked frames, both locked recordings, exact route/conservation evidence, C2 9.55, C3 9.48, C4 9.52 and C6 9.61 passed.
- T09 is APPROVED. Exact integrated source 5415d85838ecf4bea8b3c71662072670e61797a0 passed 17 suites / 1006 checks, 7/7 save cases, 6/6 device cases, 1193/1193 indexed hashes, G1-G14, and fresh independent C2/C3/C4/C5/C6 review with every mandatory dimension strictly above 9.0 and zero unresolved defects.
- T10 World Transformation Framework is APPROVED at exact integrated source `eba0107def258824549fb10d81785290d0c81d97`; fresh impacted regression passed 7 suites / 653 checks, 7/7 save cases, 216/216 device projections and 36/36 native-4K captures. C1/C2/C3/C4 passed on the current candidate, C6/C7 were preserved under critic-specific invalidation with audited invariant proof, minimum mandatory dimension 9.350213966238757, zero unresolved defects.
- T11 Camp construction and visual upgrade system is PREPARED on `havenline/T11-camp-construction` from T10 approval commit `87a4346eb33473c3723c7b7c1bbf1dd04dba9131`. T12+ remains dependency-gated.
- Forward PASS requires each applicable mandatory critic dimension to score **at least 9.5/10, unrounded**. Exactly 9.5 passes the numerical floor. Aim for 9.9 or better; 10/10 is the ideal. All mandatory gates must pass with zero unresolved mandatory defects. See [current score enforcement](#current-critic-score-enforcement).

## Permanent Havenline product contract

Havenline stays simple and immediately enjoyable. Its permanent gameplay language is:

**MOVE → AUTO-INTERACT → GATHER → VISIBLY CARRY → DELIVER → TRANSFORM → RESCUE → BUILD/UPGRADE → EXPLORE → DEFEND.**

Controls remain one primary movement joystick with auto collect, auto gather/harvest, auto attack, contextual unloading/deposit, contextual rescue/interactions, and only minimal deliberate-choice controls. Do not turn Havenline into button-heavy RPG combat, 4X warfare, complicated manual inventory, mandatory multiplayer, guild warfare, global free-text chat, unrestricted building, or an energy-wall game.

The campaign plan is ten connected worlds with fifty local levels each. Initial release delivers World 1 Frozen Home Camp, local Levels1–50; Worlds2–10 arrive through later connected updates. Every authored level still needs a practical payoff and meaningful visible progression. Reconcile the earlier approximately-three-level visual cadence and ten-level milestone targets against the fifty-level World1 design; those targets do not assign asset caps or fixed new unlocks. Preserve the spend-blind adaptive Challenge Director, seven companions (guardian dog, gray wolf, fox, owl, male lion, white tiger, brown bear), weather/day-night, survivor rescue/workers, production, defense, physical carrying, world transformation, monetization/VIP, LiveOps, security, adaptive phone/tablet/foldable support, and existing native-4K/60 physical-device target. Each release must pass its applicable finished-content gates; full five-hundred-position campaign acceptance remains a later obligation, with explicit dependency reconciliation before any release approval.

## Whole-game stakes, capable companions and resource value

The [gameplay-depth standard](GAMEPLAY_DEPTH_STANDARD.md) and [machine-readable requirements](GAMEPLAY_DEPTH_CONTRACT.json) add the current user requirements for meaningful player risk, smart and useful survivors/pets, all-human-task survivor assistance including delegated plot purchases and large mixed loads, full actor/equipment/enemy animation, and worthwhile materials/currencies. Use the [T01–T80 responsibility crosswalk](GameplayDepth/2026-11-27/TASK_GAMEPLAY_DEPTH_T01_T80.md) and [source audit](GameplayDepth/2026-11-27/README.md) with each forward task packet.

These are forward requirements, not an assertion that the full game already implements them. The current CD decisions select the forward loss/recovery, carrying, recipe identities, pet-team and currency direction; owners still freeze numerical tuning and prove implementation. Earlier D01–D05 proposal wording is retained in its dated audit. Existing task definitions, dependency edges, statuses, ownership, historical evidence and stronger reference gates remain intact. Introducing tasks must prove useful resource/job contracts before their own integration; T33 and T31 later reconcile and integrate them, avoiding a backward dependency on those later tasks.

## Automatic resource / tool / actor / animation contract

`Docs/Production/RESOURCE_TOOL_ACTOR_STANDARD.md` and its machine-readable registries are mandatory forward-governance inputs:

- `RESOURCE_ACTION_REGISTRY.json`
- `ACTOR_CAPABILITY_MATRIX.json`
- `ANIMATION_ACTION_MATRIX.json`
- `TASK_SCOPE_OVERRIDES.json`

No production resource may become valid without a registered acquisition method, appropriate tool/method, carry presentation, destination and applicable actor/animation proof. Any resource introduced by T44-T52 must be registered and resolved before the introducing region can become `INTEGRATION_READY`.

Human helpers and rescued survivors may gather, carry, deposit, build, repair, guard and attack when their registered role permits it, but they must use role-distinct authored work/combat motion rather than simply replaying the selected player's animation. Logical impacts remain synchronized to the same authoritative gameplay beat.

All seven animal companion tasks require species-appropriate motion and real useful attacks alongside their specialties. Every species, including fox and owl, requires authoritative contact/damage, miss, interruption, recall, recovery and return-to-job evidence. Animals do not silently use human tools. T27 additionally requires authored owl flight, takeoff, landing, wing-clearance, aerial navigation and dive-attack proof.

The existing orbiting/swiveling placeholder gather/attack presentation is explicitly non-final: T09 owns removal/replacement of the gathering-side presentation, while T21 owns removal/replacement of the combat-side presentation and weapon progression. T06 and T59-T61 prove character-specific tool/weapon contact and motion compatibility.

This contract is fail-closed in task-packet generation and candidate closure. C5 Motion/Rigging remains mandatory for T09, T16, T19, T21, T23 and all seven pet attacks. For T44–T52 it is also required whenever evaluated resource action profiles require regional contact/use-state review, including approved-clip reuse, or a new action/profile is introduced. The current evaluator derives actual profile coverage and reruns at closure; a stored passing receipt cannot waive a current failure. See the forward standard for the phase-safe T23 deferral.

**Non-disruption:** T05 was already assigned before this contract. Its frozen scope is not expanded or invalidated. If a later harvesting/combat task requires a physical tool asset T05 did not author, the later task owns it within authorized paths or raises a structured change request.

## Monetization and LiveOps rules

No energy wall, mandatory payment, fake discount, hidden spend-based difficulty, or intentionally miserable F2P path. Challenge Director may never consume purchase history, VIP, or spend signals. Purchases retain advertised value. Use one primary premium currency. VIP is permanent and transparent. World 1 local Levels1–50 must remain realistically completable at $0; the same requirement applies to later released worlds and eventually the complete ten-world campaign. **Pledge (updated Dec 1):** no energy walls, loot boxes, gacha or ads of any kind (rewarded ads ruled out by Kaleb, Dec 1); priced cosmetics only; Gems (T34), VIP (T36) and sales (T40) are cosmetic-only with no countdown pressure and are post-launch (Kaleb, 2026-11-30: "No cosmetics at launch"); launch LiveOps therefore has no sale rotation. Launch LiveOps includes The First Thaw, weekly gameplay and sale rotation, seasonal/holiday frameworks, server-authoritative time, automatic validated scheduling, pre-approved composition, and a remote kill switch.

## Controlled parallel-production model

The old pure serial model is replaced by:

**DEPENDENCY GRAPH → ISOLATED PARALLEL BUILD → CONTROLLED INTEGRATION → FULL IMPACT-BASED REGRESSION → APPLICABLE SPECIALIST CRITICS → FIX/RETEST → APPROVE → UNLOCK DEPENDENTS.**

Only the integration owner may integrate production candidates into the integration branch. Isolated builders may never self-approve production. No two active workstreams may own the same production path. Foreign-path needs become structured change requests. A stale candidate must reconcile to the current integration candidate, rerun affected tests, and recapture affected evidence before integration.

## Task states

`LOCKED → PREPARED → ASSIGNED → BUILDING_ISOLATED → BUILT_PENDING_DEPENDENCY → INTEGRATION_READY → INTEGRATING → UNDER_REVIEW → FIX_REQUIRED → APPROVED`, with `BLOCKED` available whenever a mandatory prerequisite cannot currently be satisfied. State changes require evidence; time passing never advances status.

## Universal gates

- **G1 Dependency — required upstream interfaces/approved prerequisites satisfied.**
- **G2 Path ownership — only authorized production paths changed.**
- **G3 Scope — frozen requirements addressed; no unauthorized scope added.**
- **G4 Build/import — no compile/import/parser/resource failure.**
- **G5 Functional — feature operates through required use states.**
- **G6 Regression — impacted approved work remains valid.**
- **G7 Evidence provenance — evidence is current, exact-source-bound and hashed.**
- **G8 Performance budget — CPU/GPU/memory/geometry/physics/animation/resource budgets respected.**
- **G9 Persistence — save/reload/migration/recovery works where applicable.**
- **G10 Security/economy — required for purchases, economy, LiveOps, cloud and competitive-value systems.**
- **G11 Accessibility/adaptive UI — required for player-facing controls/UI where relevant.**
- **G12 Critic coverage — every required critic has current complete evidence.**
- **G13 Score: final reference-sensitive dimensions >=9.9 unrounded; all existing exact-10 visual requirements remain stronger; other mandatory specialist dimensions >=9.5. A reference-sensitive 9.5 result is interim only. Every mandatory check passes, evidence is complete and independent, and no known unapproved deviation remains. No averaging or rounding.**
- **G14 Integration — the merged integration candidate, not merely the isolated branch, passes affected regression.**

### Current critic score enforcement

Use the [current forward acceptance standard](REFERENCE_ACCEPTANCE_STANDARD.md) and [machine-readable policy](REFERENCE_ACCEPTANCE_POLICY.json). These apply game-wide to new reviews, changed candidates and reapprovals. Every reference-sensitive dimension must reach at least 9.9; existing whole-frame, shipping and style requirements still require exact 10 in their mandatory visual dimensions. Other mandatory specialist dimensions remain at least 9.5 unless a named requirement is stronger. A 9.5 reference-sensitive result records progress only and cannot close a task or authorize integration.

The forward critic harness, specialist runner, closure and visual/style checks use the current policy. Reviews carry its ID and SHA-256, exact candidate identity and complete evidence. Historical receipts preserve their recorded scores and cannot approve new work; active invalidations remain effective. Run `python3 tools/havenline/production/validate_migration.py --forward-policy-only` to check policy consistency. A score-only or historical validator pass cannot substitute for the complete current approval path. Active development branches must incorporate these gates before claiming compliance; archived workflows remain inactive.

[T01–T11 production reconciliation against Codex Build 9](T01_T11_PRODUCTION_RECONCILIATION_2026-11-27.md)

## Production sequence

Current scope names reflect the 10×50 correction. Original names and dependencies are preserved in the [scope delta](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.json); historical migration states below are unchanged and do not approve the new scope. Use the current delta with dated reference requirements.

| ID | Current production scope | State at migration (historical) | Current scope / preserved reference requirements |
|---|---|---|---|
| T01 | Reference snow-covered trees and forest framing | APPROVED | [T01 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t01) |
| T02 | Terrain, snow, warm work-floor and lakeshore | APPROVED | [T02 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t02) |
| T03 | Fences, gates and navigable work lanes | APPROVED | [Current T03 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T03 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t03) |
| T04 | Reference camera and automatic screen composition | APPROVED | [T04 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t04) |
| T05 | Production station and prop kit | APPROVED | [Current T05 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T05 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t05) |
| T06 | Character 1 complete movement/interactions | APPROVED | [T06 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t06) |
| T07 | Havenline Simple Control & Context Director | APPROVED | [T07 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t07) |
| T08 | Visible inventory, physical carrying and transfers | APPROVED | [Current T08 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T08 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t08) |
| T09 | Harvesting and automatic acquisition | APPROVED | [T09 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t09) |
| T10 | World Transformation Framework | APPROVED | [T10 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t10) |
| T11 | Camp construction and visual upgrade system | PREPARED | [Current T11 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T11 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t11) |
| T12 | Ten-world progression architecture — 50 local levels per world | LOCKED | [Current T12 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T12 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t12) |
| T13 | Progressive Difficulty & spend-blind Challenge Director | LOCKED | [Current T13 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T13 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t13) |
| T14 | Save-state/versioning foundation | LOCKED | [T14 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t14) |
| T15 | Customer/NPC models, crowds and routing | LOCKED | [T15 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t15) |
| T16 | Fishing and initial food processing | LOCKED | [Current T16 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T16 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t16) |
| T17 | Customer service, physical payment and reinvestment | LOCKED | [Current T17 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T17 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t17) |
| T18 | Mechanized fishing, conveyors and helpers | LOCKED | [Current T18 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T18 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t18) |
| T19 | Wheat/additional food production | LOCKED | [Current T19 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T19 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t19) |
| T20 | Road and vehicle customer service | LOCKED | [T20 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t20) |
| T21 | Visible hostiles, hunting and weapon progression | LOCKED | [Current T21 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T21 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t21) |
| T22 | Working defensive structures | LOCKED | [Current T22 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T22 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t22) |
| T23 | Survivor rescue and basic survivor identity | LOCKED | [Current T23 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T23 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t23) |
| T24 | Guardian dog | LOCKED | [Current T24 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T24 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t24) |
| T25 | Gray wolf | LOCKED | [Current T25 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T25 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t25) |
| T26 | Fox | LOCKED | [Current T26 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T26 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t26) |
| T27 | Owl | LOCKED | [Current T27 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T27 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t27) |
| T28 | Male lion | LOCKED | [Current T28 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T28 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t28) |
| T29 | White tiger | LOCKED | [Current T29 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T29 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t29) |
| T30 | Brown bear | LOCKED | [Current T30 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T30 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t30) |
| T31 | Integrated companion jobs and population safety | LOCKED | [Current T31 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T31 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t31) |
| T32 | Complete World 1 Frozen Home Camp — local Levels 1–50 | LOCKED | [Current T32 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T32 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t32) |
| T33 | World1 economy and future connected-campaign F2P progression | LOCKED | [Current T33 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T33 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t33) |
| T34 | Server-authoritative premium economy | LOCKED | [T34 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t34) |
| T35 | Store, billing and entitlement system | LOCKED | [T35 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t35) |
| T36 | Permanent VIP system | LOCKED | [T36 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t36) |
| T37 | LiveOps Director | LOCKED | [T37 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t37) |
| T38 | Automatic Event Composer & Validator | LOCKED | [T38 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t38) |
| T39 | The First Thaw launch event | LOCKED | [T39 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t39) |
| T40 | Weekly/seasonal/holiday/sales rotations | LOCKED | [T40 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t40) |
| T41 | Anti-cheat and economic-security foundation | LOCKED | [T41 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t41) |
| T42 | Privacy-respecting telemetry, difficulty analytics and crash diagnostics | LOCKED | [T42 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t42) |
| T43 | Identity, cloud continuity and recovery | LOCKED | [T43 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t43) |
| T44 | World 2 Forest and Lakeshore — local Levels 1–50 | LOCKED | [Current T44 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T44 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t44) |
| T45 | World 3 Desert Canyons — local Levels 1–50 | LOCKED | [Current T45 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T45 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t45) |
| T46 | World 4 Underwater Refuges — local Levels 1–50 | LOCKED | [Current T46 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T46 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t46) |
| T47 | World 5 Sky Islands — local Levels 1–50 | LOCKED | [Current T47 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T47 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t47) |
| T48 | World 6 Volcanic Forge — local Levels 1–50 | LOCKED | [Current T48 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T48 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t48) |
| T49 | World 7 Swamp Boardwalks — local Levels 1–50 | LOCKED | [Current T49 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T49 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t49) |
| T50 | World 8 Ruined Settlement — local Levels 1–50 | LOCKED | [Current T50 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T50 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t50) |
| T51 | World 9 Underground Mines — local Levels 1–50 | LOCKED | [Current T51 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T51 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t51) |
| T52 | World 10 Alien Frontier — local Levels 1–50 | LOCKED | [Current T52 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T52 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t52) |
| T53 | World1 local transport and later inter-world continuity | LOCKED | [Current T53 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T53 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t53) |
| T54 | Day/night, weather, [music, SFX and event coverage](#t54--music-sound-effects-and-event-coverage) | LOCKED (full-world); audio coverage required for Level 1 acceptance | [T54 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t54) |
| T55 | Accessibility and control customization | LOCKED | [Current T55 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T55 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t55) |
| T56 | Performance/Quality/Balanced/Battery player modes | LOCKED | [T56 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t56) |
| T57 | Basic shareable milestone system | LOCKED | [T57 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t57) |
| T58 | Phone/tablet/foldable functional acceptance | LOCKED | [T58 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t58) |
| T59 | Character 2 final rigging and motion review | LOCKED | [T59 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t59) |
| T60 | Character 3 final rigging and motion review | LOCKED | [T60 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t60) |
| T61 | Character 4 final rigging and motion review | LOCKED | [T61 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t61) |
| T62 | Release-scoped progression and full ten-world campaign acceptance | LOCKED | [Current T62 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T62 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t62) |
| T63 | Released-world and full-campaign $0 completion test | LOCKED | [Current T63 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T63 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t63) |
| T64 | Purchase-value/fairness test | LOCKED | [T64 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t64) |
| T65 | World1 launch and later-update LiveOps rehearsal | LOCKED | [Current T65 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T65 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t65) |
| T66 | Security/exploit attack review | LOCKED | [T66 requirements](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t66) |
| T67 | Released-content and later full-campaign reference/regression acceptance | LOCKED | [Current T67 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T67 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t67) |
| T68 | Sustained native4K/60 phone evidence for each affected release | LOCKED | [Current T68 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T68 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t68) |
| T69 | Sustained native4K/60 tablet/foldable evidence for each affected release | LOCKED | [Current T69 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T69 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t69) |
| T70 | World1 release handoff and later connected-update handoffs | LOCKED | [Current T70 scope](WorldProgression/2026-11-28-10x50/TASK_SCOPE_DELTA_T01_T80.md) · [T70 preserved references](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t70) |

Detailed dependencies and critic applicability are machine-authoritative in `DEPENDENCY_GRAPH.json` and `CRITIC_MATRIX.json`. Mandatory forward scope overlays for resource/tool/actor/animation behavior are machine-authoritative in `TASK_SCOPE_OVERRIDES.json` and the three contract registries. T01–T10 accepted records remain authoritative; T10 closure is recorded in `Docs/Production/T10/verified-completion.json`.

## T71–T80 — requested IDs without recovered source definitions

All ten rows remain explicit source gaps in the [current crosswalk](ReferenceRefresh/2026-11-27/TASK_REFERENCE_MATRIX_T01_T80.md#t71) and the preserved [custody index](../RepositoryArchive/Plans/TASK_CUSTODY_T01_T80.md). They have no invented names, dependencies, assets or runtime assignments.

## T54 — Music, sound effects and event coverage

**T54 owns audio direction, music, ambience, sound effects (SFX), the cue register, mix and listening approval.** Every gameplay or UI task owns emitting accurate events and demonstrating coverage for the player-facing states it introduces. Apply this requirement to the active Level 1 playtest now; do not wait for full-world T54. This is a Level 1 acceptance requirement, not activation or approval of full-world T54 or a change to the production dependency graph. Later tasks extend the same register as their features enter scope.

### Required Level 1 coverage

| Event family | Gameplay owner(s) | Required audio coverage |
|---|---|---|
| App, menus and controls | T07, T55 | Boot/title, pause/resume, menu open/back, select/confirm/cancel, unavailable actions, settings and accessibility previews. |
| Snow, camp and movement | T01–T04, T06, T54 | Wind and visible water where applicable; camp versus snow footsteps and landings tied to contact; furnace ignition and proximity ambience; gate approach/open/close/latch, with clear camp-to-field transitions. |
| Harvest, carry and storage | T08, T09 | Equip/swing/contact/miss as applicable; tree fall and regrowth; distinct material families for wood, quarry stone and relevant ores; pickup, full bag, rejected pickup, first and last item of a transfer, and storage-full feedback. Batch rapid transfers rather than spamming one cue per unit. |
| Purchases, construction and placement | T10, T11 | Unaffordable/blocked action, partial contribution, committed purchase, construction start/reveal/upgrade, and preview/blocked/confirm/cancel for paid equipment placement. No success cue on a preview, failure or replay. |
| Machines and delivery | T05, plus the task owning a given route or upgrade | Start/run/stop, missing input, output ready/full, material transfer and stalls. Cover cooker, saw and drill separately; cover conveyor movement, blocked/full states and restart when the feature is in the candidate. |
| Customers, survivors and companions | T15, T17, T23, and the applicable companion task | Arrival/queue/service as applicable; order, physical meal handoff and committed payment each distinct; rescue, work, delivery and relevant species actions. Applies to the actual Level 1 slice without unlocking future features or introducing fish to Level 1. |
| Threats, combat, recovery and progression | T12, T13, T21, T22, T54 | Threat warning distinct from attack, actual hit, player hurt/low health, defeat/recovery, healing start/end, victory, milestone and level transition. Playback follows actual state, not animation or previews alone. |

**Music and ambience:** establish a recognizable Havenline theme with field/exploration, camp/warmth and active-threat states; define boot/menu, milestone/victory and defeat/recovery handling where used. Specify entry, exit, priority and transitions, including when not to restart a track. Layer wind, hearth and local mechanical or environmental ambience independently. Cover day/night, weather, new regions and other later states under T54 as they are introduced; do not require every event to change the music.

**Cue register:** for every player-facing event and variant, record its source task, real trigger/phase, SFX and music/ambience response (or deliberate reuse/silence with a reason), output controls, timing, priority, concurrency, visual equivalent when important, asset source/usage rights, and test evidence. Include start/stop, success/denial, cancellation, repeat, interruption and restore where applicable. Intentional batching or shared cues are allowed only when the outcome remains clear in play. A row with no disposition or proof is open; an existing cue name alone does not pass it.

**Acceptance on the exact signed Level 1 candidate:** run a continuous route with sound and muted; include rapid 50+ item transfers, simultaneous machines, threat and purchase cues under load, and interrupted/reloaded events. Verify no missing or double success sounds, no clipping or audible loop seams, and that combat warnings and payment confirmations are not masked. Verify persisted music, SFX and ambience controls and pause/resume, audio interruption, and output changes. Require independent listening on real Android phone speakers (Fold7 cover and inner modes) and headphones, with critical events readable on mute. Keep the signed build identity, event times, captured playback, reviewer verdict and open gaps together. Desktop and mixer receipts support integration but cannot substitute for listening. Apply the Level 1 critic floor of 9.5/10 to applicable audio criteria; do not average away a failed critical cue.

## Wave checkpoint after T10 approval

- **Completed A / T04** — approved camera/composition; preserve its accepted source.
- **Completed B / T05** — approved station/prop kit; preserve accepted source `fa6fa70f154f3757d22303522ca3f6de2c3d391f`.
- **Completed C / T06** — approved Character 1 motion/contact foundation; preserve accepted source `47f86fae25b099abb5c7096c37ca7495453b2b8f` and integrated source `91f35f331aaabe2b1785b10c0d911f20da6f12d9`.
- **Completed D / T07** — deterministic simple-control/context director is APPROVED; preserve accepted source `0a30dc0859541626eb6aa9a9bb749abc93dcb355` and integrated source `94b3f6c5097356a3857ebd13a77fb1e316eb06ae`.
- **Completed E / T08** — visible inventory, carrying and transfers is APPROVED at exact integrated source `9d56ea8ae972d0a0705ff8b985e13fab31dde493`; preserve its 23-suite / 1535-check closure, complete locked-reference review and strict C2/C3/C4/C6 approval.
- **Completed F / T09** — Exact integrated source 5415d85838ecf4bea8b3c71662072670e61797a0 passed 17 suites / 1006 checks, 7/7 save cases, 6/6 device cases, 1193/1193 indexed hashes, G1-G14, and fresh independent C2/C3/C4/C5/C6 review with every mandatory dimension strictly above 9.0 and zero unresolved defects.
- **Completed G / T10** — World Transformation Framework is APPROVED at exact integrated source `eba0107def258824549fb10d81785290d0c81d97`; preserve its verified completion, C1/C2/C3/C4 current-candidate passes, C6/C7 preservation proof, and fresh integrated regression.
- **Prepared H / T11** — Camp construction and visual upgrade system is PREPARED on `havenline/T11-camp-construction`; it may move to ASSIGNED before runtime construction. T12+ remains dependency-gated.
- **Workstream Q** — QA/automation/integration infrastructure only.

These workstreams may build in parallel only after T03 is APPROVED and the registry assigns disjoint path ownership. Integration remains serial and integration-owner-controlled.

## Evidence and review

Every frozen candidate package contains exact source/commit hashes, changed-file list, test logs, deterministic screenshots/videos, performance records, raw critic inputs/outputs, known failures and dispositions. Relevant visual evidence includes front, rear, left, right, 3/4, gameplay-scale, close detail, overhead, applicable day/night/weather, and native 3840×2160 scale-1. Motion tasks additionally require real-time and slow cycles, turns/transitions, feet/toes/knees/hands, gear and animal appendage/contact views. Save and device matrices run early rather than waiting for final release.

Applicable resource/tool/actor tasks must additionally prove actual tool contact, animation impact timing, carry/delivery behavior, role-distinct helper/survivor motion, and species-specific companion work/attack motion. The candidate manifest stores hashes for the resource/action, actor-capability and animation-action registries so stale or selectively bypassed contracts fail closure.

## Performance rule

A task can fail even when visually excellent if it consumes an unsustainable share of the full-game budget. Early performance evidence protects headroom but cannot certify physical performance. Only T68/T69 can certify sustained native internal >=3840×2160 at >=60 FPS on representative physical phone/tablet/foldable hardware under finished load for the exact released content set. World1 certification must cover representative late-world conditions; affected later updates require renewed evidence. This scope clarification lowers no resolution, frame-rate, duration or physical-device requirement.

## Later connected worlds and optional post-launch roadmap

**Post-launch updates (2026-11-30 re-cut):** Worlds 2–10 (T44–T52), inter-world continuity (T53), Characters 2–4 (T59–T61) and late pets (T25, T26, T28, T29, T30). None of them is a dependency of the World 1 launch (T70). Worlds2–10 and their fifty local levels remain planned connected updates under T44–T52. They are distinct from the optional additions below. Current release gates must be reconciled explicitly; future worlds are neither deleted nor falsely marked complete.

- additional activities beyond a released world’s authored milestones.
- new event families.
- richer secrets.
- more companion cosmetics/interactions.
- controlled decoration zones.
- deeper survivor personality.
- expanded photo tools.
- asynchronous friends/Haven visits.
- community projects.
- optional future 2–4-player co-op.
- additional regions/expansions beyond the planned ten worlds.
- future local-level-cap increases beyond the planned fifty only when meaningful new progression exists.

These optional additions are not introduced as World1 release dependencies by the 10×50 correction. They require their own approved scope revision. The planned Worlds2–10 continue under the explicit connected-update roadmap.

