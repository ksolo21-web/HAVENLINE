# World 1 (Levels 1–50) launch schedule — from Mon 2026-11-30

> **Updated 2026-11-30 (Play on hold).** Kaleb: "im not posting to google immediately". The Play Console steps, the closed test, T87 and the production application are **optional and on hold until Kaleb decides**, and none of them is on the critical path. **"Launch" in this schedule now means: World 1 L1–50 complete and verified on Kaleb's own Galaxy Z Fold7, with 4K certified (T67/T68/T69).** The Play release date is **TBD by Kaleb**. Every milestone build goes to Kaleb's Fold7 through the private builds repo [`ksolo21-web/havenline-builds`](https://github.com/ksolo21-web/havenline-builds). Its GitHub description reads: "Private signed Havenline APK builds for device testing. APKs only — no source, models, or signing keys." 0.10.8 is published there as release `v0.10.8-playground-vc18` (295,260,632-byte APK, 2026-11-30). This repo was not named in HAVENLINE's own docs; this file is now the in-repo citation. Distribution is not through Play testing tracks.

**Status: proposed plan, pending Kaleb's merge approval.** Owner direction: "we cannot spend years on world 1. we can get it done much sooner". 4K stays in launch ("4k need to be part of launch. there is no harm is the google warning"). Every Kaleb ruling in [the build plan re-cut](HAVENLINE_BUILD_PLAN_V2.md#world-1-launch-re-cut--2026-11-30) still applies.

## Assumptions

- **Parallel agents.** Forge owns builds and the engine. Loom owns art and 4K assets. Warden owns QA, the save suite and device runs. Compass owns level data, the economy model and tuning. Beacon would draft the store and closed-test material only if Kaleb takes Play off hold. Kaleb owns approvals and the Fold7 sign-off at each milestone. Integration stays serial (the current controlled-integration rule).
- **Levels are data, not hand-built scenes.** A level is a data record: objective template IDs, map-chunk IDs, unlock list, prices and tuning, and raid profile. It sits over a small set of reusable objective templates (build, upgrade, deliver, produce, sell, rescue, defend, repair, rebuy) and reusable World 1 map chunks. New levels mean new records plus Compass tuning. New engine work happens only when a band needs a missing template. The preflight fact audit for World 1 (7 native, 15 partial, 12 undefined, 16 need new systems) shows where those templates are missing. Each band below lists the templates it needs first.
- **Weeks start Monday.** Milestone dates are Fridays.

## Visual target

**Visual target (definitive list being compiled by Loom).** Kaleb, 2026-11-30: "The reference videos and images are on github to that we should be matching". The reference videos and images in the repo are the visual target. Art (Loom) and 4K certification (T68/T69) must match them. Folders found with `git ls-files`/`git ls-tree` for mp4/mov/webm/png/jpg in reference-type folders:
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

## Velocity basis (visible repo history only)

I did not invent any velocity numbers. These come from GitHub commit dates on 2026-11-30:

| Evidence | Dates (UTC) | What it shows |
|---|---|---|
| `Docs/Production/T09` on main | 29 commits, 2026-09-16 → 2026-09-18 | T09 record → approval in about 2 days |
| `Docs/Production/T10` on main | 82 commits, 2026-09-16 → 2026-09-21 (approved 2026-09-21T14:35Z) | A framework task in about 5 days |
| `Docs/Production/T11` on main | 7 commits, 2026-09-21 → 2026-09-22 (old approval 2026-09-22T15:55Z) | A follow-on task in about 1 day once its dependency is approved |
| `HavenlineLevel1` foundation (`trial/world-one-expansion-2026-11-26`) | 254 commits, 2026-11-24 → 2026-11-27; Builds 12, 13 and 14 all recorded on 2026-11-27 | From a new playable foundation to several device builds a day |
| `alfred/t10-0108-save-regress-2026-11-30` | 491 commits since 2026-11-24; 0.10.8 on 2026-11-30 | Engine and save fixes land the same day |
| T05 visual-repair loop (repair PRs, late Sept → late Oct) | About 1 month | **Reference and visual approval loops are the slow part, not code** |

So in this plan, code and data tasks are sized in days. Art approval and 4K certification are sized in weeks, and they get the buffer.

## Critical path (first two weeks)

| Week | Dates | Work | Owner |
|---|---|---|---|
| W1 | Mon 11-30 → Fri 12-04 | T81 release pipeline (signed APK, versioning, publish each build as a release in `ksolo21-web/havenline-builds`, install on Kaleb's Fold7 per build; AAB/internal-track upload is optional prep); T84 save/regression suite always on (SAVE_VERSION 17 baseline); T11 port onto 0.10.8 per the reconcile doc; T85 (T33a) economy model v1, which freezes L1–10 prices, repair/rebuy costs and tower L1 cost; T22 watchtower L1 at slot 8–10 with the no-raids-before-watchtower rule (already in field_raid_wave.gd); T83 crash/ANR reporting | Forge, Warden, Forge, Compass, Forge, Forge |
| — | on hold | *Optional, on hold until Kaleb decides:* Play Console personal account and app record, T87 store readiness, closed test. Not on the critical path. | Kaleb (decision) |
| W2 | Mon 12-07 → Fri 12-11 | T86 onboarding/FTUE for L1–3; T12 level-record schema plus loader over the objective templates; first $0 run (T63 pass 1) on L1–10; Loom locks the World 1 4K asset list and starts batch production | Compass+Forge, Forge, Warden, Loom |

## Milestones

| # | Milestone | Target (stretch) | Owner agent | Entry criteria (all must pass) | Exit criteria (all must pass) |
|---|---|---|---|---|---|
| M1 | **L1–10** Camp (hearth → counter sale) | Fri 2026-12-11 (Fri 12-11) | Compass (data), Forge (build) | T81 signed APK from `havenline-builds` installs on Kaleb's Fold7; T84 green; T11 port merged on 0.10.8; T85 L1–10 prices frozen | 10 level records load from data; watchtower L1 buyable by slot 8–10 and zero raids before it is built; repairs charge wood+stone by damage, free for small damage; destroyed equipment and the snow truck are rebought at L1; gates and fences repair only; T63 $0 run of L1–10 passes within ±25% of the model time; no save resets across builds; crash-free on Fold7 |
| M2 | **L11–20** Supply routes | Fri 2026-12-18 (Fri 12-18) | Compass, Forge | M1 exit; route, conveyor, garage and fuel templates exist or are scheduled | 20 records; truck/route objectives data-driven; T63 $0 pass 2 (L1–20); verified on Kaleb's Fold7 from `havenline-builds` |
| M3 | **L21–30** Trade & production | Fri 2027-01-08 (Fri 2026-12-31) | Compass, Forge | M2 exit; T16–T20 templates (cooker, counter, recipes, customers) | 30 records; T63 $0 pass 3; save suite covers production state; verified on Kaleb's Fold7; includes one buffer week over the holidays for Kaleb's approvals |
| M4 | **L31–40** Defense | Fri 2027-01-15 (Fri 01-08) | Compass, Forge, Warden | M3 exit; tower ladder L2–L5 (wood+stone), gate/fence repair, dog T24 and owl T27 jobs | 40 records; raids only after the watchtower; tower DPS stays under the truck blade; T31 multi-pet jobs; T63 $0 pass 4; verified on Kaleb's Fold7 |
| M5 | **L41–50** Resilient settlement | Fri 2027-01-22 (Fri 01-15) | Compass, Forge | M4 exit | 50 records; reaching L50 is an ordinary level-up (no fixed ending; the looping sandbox keeps generating demands, challenges and raids afterwards, per Kaleb); T63 $0 full World 1 pass; verified on Kaleb's Fold7; **content complete** |
| M6 | **"Launch" (T70 build-complete): World 1 complete, verified on Kaleb's Fold7, 4K certified** | **Fri 2027-02-12** (stretch **Fri 2027-01-22**) | Warden (T67/T68/T69), Loom (4K art), Forge (build), Kaleb (sign-off) | M5 exit | T67 regression and T68/T69 sustained native-4K/60 pass on the release-candidate APK on Kaleb's Fold7 (cover screen = phone evidence, inner screen = foldable evidence); no open crash/ANR cluster; Kaleb signs off on his Fold7 |
| — | *Play release (optional, on hold)* | **TBD by Kaleb** | Kaleb; Beacon drafts T87 if he decides to go ahead | Kaleb's decision; T87 complete; ≥12 testers × 14 consecutive days | Production access granted; World 1 published on Play |

### Target dates and reasoning

- **Realistic "launch" (World 1 complete, verified on Fold7, 4K certified): Friday 2027-02-12, about 10.5 weeks.** Content comes from data at about one 10-level band per week. That matches the Nov foundation cadence of several device builds a day, plus one holiday buffer week. After content is complete (01-22), 3 weeks go to tuning, the T67 regression and T68/T69 native-4K certification, because visual and 4K approvals took weeks in the T05 history. There is no Google review week any more: the earlier Mon 2027-02-22 date included up to 7 days of Play production-access review, which is now off the critical path.
- **Stretch: Friday 2027-01-22 (about 7.5 weeks).** This needs no holiday slip, Kaleb approvals within 24 h, content complete by 01-15, and 4K passing on the first certification run.
- **Play release: TBD by Kaleb.** If he decides to publish, the closed test needs at least 14 more days (12 testers opted in continuously) plus Google's review, usually seven days or less. It can start any time after he decides; with a build-complete date of 02-12, the earliest Play date would be about 3 weeks after the closed test starts.

## Top risks and mitigations

1. **Human gate on Kaleb's approvals.** Every merge and the Fold7 sign-off at each milestone need Kaleb. *Mitigation:* one batched decision card per milestone from Alfred; rulings already given are not re-asked; approval requests go out Friday with a Monday default to hold, never to proceed.
2. **4K asset throughput (Loom).** Native-4K assets and exact-match visual gates were the slowest loop in history (T05: about a month of repair cycles). *Mitigation:* lock the World 1 asset list in W2; reuse kits across bands; review in batches per milestone; start 4K captures at M1, not at the end. Never cut asset size or quality; size is not a problem for the Fold7 build, because the APK is installed directly from `havenline-builds` (T82 PAD only matters for a Play release).
3. **Device performance gate (T68/T69).** Sustained native 3840×2160 at 60 FPS on Kaleb's Fold7 (cover and inner screens) under late-World-1 load. Other representative phones or tablets are TBD. *Mitigation:* Warden records a perf profile on every milestone build from M1; budgets are tracked per band; M6 certifies the actual release candidate.
4. **Play closed test and review: DEFERRED** (Kaleb: "im not posting to google immediately"). If Kaleb decides to publish, the rule still applies: Google requires personal developer accounts created after 13 Nov 2023 to "run a closed test for their app with a minimum of 12 testers who have been opted in continuously for at least 14 days" before production access, and review "usually takes seven days or less" ([Play Console Help](https://support.google.com/googleplay/android-developer/answer/14151465), read 2026-11-30). *Mitigation if reactivated:* recruit 15–20 testers and start the closed test from the latest verified milestone build.
5. **Content tuning across 50 levels and the $0 pledge.** Kaleb wants "a hard fought battle" that will "take a while", and "hard" must not become grind that nudges toward the store. Proposed T85 targets: 24–36 h of active play to L50 at $0, with per-band hours and grind guards in [PLAN_CONFLICTS_2026-11-30.md §9](PLAN_CONFLICTS_2026-11-30.md). *Mitigation:* T85 model first; T63 $0 run at every milestone; price changes only through data records; no energy walls, loot boxes, gacha or forced ads.
6. **Meshy tool wiring.** Tool and model provenance is mixed today: the signed tool-provenance probe (`Docs/QA/Workshop-Playtest-2026-11-27/Source/probe_signed_tool_provenance.gd` on `alfred/t10-0108-save-regress-2026-11-30`) expects `axe-field-grip.glb` for the axe and `pickaxe-meshy.glb` for the pickaxe. Each new Meshy model still needs loader wiring, grip and contact scoring, and 4K review. *Mitigation:* Forge wires Meshy outputs through one asset-manifest path in W1–W2. Warden scores grips and contact on device for each band's tools before that band's milestone exits. Model binaries go only where Kaleb's no-model-binaries-in-the-public-repo rule allows.
   - **Launch criterion (per Loom):** Meshy tools ship **unmodified at a uniform scale**: the exact Meshy files, with no edits or remeshing, and one uniform scale factor per tool with no per-axis stretch. Release-candidate tool provenance must show this for every tool, or T70 cannot pass.
7. **Save stability across builds.** The T11 port touches overlay files that differ from 0.10.8. *Mitigation:* T84 runs on every build; no save resets on Kaleb's Fold7 after the M2 build.

## App size note (verified 2026-11-30)

**For the Fold7 build (the current critical path), PAD and AAB are not needed.** `havenline-builds` distributes signed APKs that Kaleb sideloads; 0.10.8 (295 MB) already installs that way, and the 100 MB APK cap and Play asset-pack limits below apply only to uploads to Google Play. **T82 Play Asset Delivery and AAB packaging are optional prep for a future Play release, not blockers.** The text below applies only if Kaleb decides to publish on Play.

Google Play's limits are on compressed download size: base module 500 MB, install-time total 4 GB, and individual asset packs 1.5 GB. Above 200 MB, users on mobile data see "a non-blocking dialog" about the app's size. Apps published as APKs are capped at 100 MB, so the release must be an AAB. Source: [Play Console Help — app size limits](https://support.google.com/googleplay/android-developer/answer/9859372). Kaleb accepted that warning. T82 PAD keeps the 4K content in asset packs so the AAB stays valid. No asset is downscaled.
