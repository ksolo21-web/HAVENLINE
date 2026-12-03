# World 1 (Levels 1–50) launch schedule — from Mon 2026-11-30

**Status: proposed plan, pending Kaleb's merge approval.** Owner direction: "we cannot spend years on world 1. we can get it done much sooner". 4K stays in launch ("4k need to be part of launch. there is no harm is the google warning"). Every Kaleb ruling in [the build plan re-cut](HAVENLINE_BUILD_PLAN_V2.md#world-1-launch-re-cut--2026-11-30) still applies.

## Assumptions

- **Parallel agents.** Forge owns builds and the engine. Loom owns art and 4K assets. Warden owns QA, the save suite and device runs. Compass owns level data, the economy model and tuning. Beacon drafts the store and closed-test material. Kaleb owns approvals and the Play Console account. Integration stays serial (the current controlled-integration rule).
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
| W1 | Mon 11-30 → Fri 12-04 | T81 release pipeline (signed AAB, versioning, internal-track upload, Fold7 install per build); T84 save/regression suite always on (SAVE_VERSION 17 baseline); T11 port onto 0.10.8 per the reconcile doc; T85 (T33a) economy model v1, which freezes L1–10 prices, repair/rebuy costs and tower L1 cost; T22 watchtower L1 at slot 8–10 with the no-raids-before-watchtower rule (already in field_raid_wave.gd); T83 crash/ANR reporting | Forge, Warden, Forge, Compass, Forge, Forge |
| W1 | same | Kaleb creates or confirms the Play Console personal account and the app record (needed before any closed test) | **Kaleb** |
| W2 | Mon 12-07 → Fri 12-11 | T82 Play Asset Delivery packs for 4K content; T86 onboarding/FTUE for L1–3; T12 level-record schema plus loader over the objective templates; first $0 run (T63 pass 1) on L1–10; Loom locks the World 1 4K asset list and starts batch production | Forge, Compass+Forge, Forge, Warden, Loom |

## Milestones

| # | Milestone | Target (stretch) | Owner agent | Entry criteria (all must pass) | Exit criteria (all must pass) |
|---|---|---|---|---|---|
| M1 | **L1–10** Camp (hearth → counter sale) | Fri 2026-12-11 (Fri 12-11) | Compass (data), Forge (build) | T81 builds install on Fold7; T84 green; T11 port merged on 0.10.8; T85 L1–10 prices frozen | 10 level records load from data; watchtower L1 buyable by slot 8–10 and zero raids before it is built; repairs charge wood+stone by damage, free for small damage; destroyed equipment and the snow truck are rebought at L1; gates and fences repair only; T63 $0 run of L1–10 passes within ±25% of the model time; no save resets across builds; crash-free on Fold7 |
| M2 | **L11–20** Supply routes | Fri 2026-12-18 (Fri 12-18) | Compass, Forge | M1 exit; route, conveyor, garage and fuel templates exist or are scheduled | 20 records; truck/route objectives data-driven; T63 $0 pass 2 (L1–20); **closed-test build uploaded and ≥12 testers opted in (14-day clock starts)** |
| M3 | **L21–30** Trade & production | Fri 2027-01-08 (Fri 2026-12-31) | Compass, Forge | M2 exit; T16–T20 templates (cooker, counter, recipes, customers) | 30 records; T63 $0 pass 3; save suite covers production state; includes one buffer week over the holidays for Kaleb's approvals |
| M4 | **L31–40** Defense | Fri 2027-01-15 (Fri 01-08) | Compass, Forge, Warden | M3 exit; tower ladder L2–L5 (wood+stone), gate/fence repair, dog T24 and owl T27 jobs | 40 records; raids only after the watchtower; tower DPS stays under the truck blade; T31 multi-pet jobs; T63 $0 pass 4 |
| M5 | **L41–50** Resilient settlement | Fri 2027-01-22 (Fri 01-15) | Compass, Forge | M4 exit | 50 records; World 1 completion and milestone; T63 $0 full World 1 pass; **content complete** |
| M6 | **Closed test + 4K certification** | Fri 2027-02-12 (Fri 01-22) | Warden (QA, T67/T68/T69), Loom (4K), Beacon (T87) | M5 exit; ≥12 testers opted in ≥14 consecutive days; T82 packs live | T67 regression and T68/T69 sustained native-4K/60 on phone and foldable pass on the release candidate; no open crash/ANR cluster; feedback summary written; T87 production-access application submitted by Kaleb |
| M7 | **Launch (T70)** | **Mon 2027-02-22** (stretch **Mon 2027-02-01**) | Forge (release), Kaleb (approval) | M6 exit; Google grants production access | World 1 L1–50 released to production; the Play Console size dialog is accepted per Kaleb |

### Target dates and reasoning

- **Realistic launch: Monday 2027-02-22 (12 weeks).** Content comes from data at about one 10-level band per week. That matches the Nov foundation cadence of several device builds a day, plus one holiday buffer week. After content complete (01-22), 3 weeks go to tuning, the T67 regression and T68/T69 native-4K certification, because visual and 4K approvals took weeks in the T05 history. Then up to 7 days for Google's production-access review.
- **Stretch launch: Monday 2027-02-01 (9 weeks).** This needs no holiday slip, Kaleb approvals within 24 h, the closed test opted in by 12-14, content complete by 01-15, and 4K passing on the first certification run.
- The 14-day closed test runs **in parallel** with M3–M5 content, not after it. Testers receive updated builds on the same track, which Google allows ("Updating your app in closed testing before releasing to production…").

## Top risks and mitigations

1. **Human gate on Kaleb's approvals.** Every merge, the Play account and the production application need Kaleb. *Mitigation:* one batched decision card per milestone from Alfred; rulings already given are not re-asked; approval requests go out Friday with a Monday default to hold, never to proceed.
2. **4K asset throughput (Loom).** Native-4K assets and exact-match visual gates were the slowest loop in history (T05: about a month of repair cycles). *Mitigation:* lock the World 1 asset list in W2; reuse kits across bands; review in batches per milestone; start 4K captures at M1, not at the end. Never cut asset size or quality; size is handled by T82 PAD.
3. **Device performance gate (T68/T69).** Sustained native 3840×2160 at 60 FPS on phone and foldable under late-World-1 load. *Mitigation:* Warden records a perf profile on every milestone build from M1; budgets are tracked per band; M6 certifies the actual release candidate.
4. **Play closed test and review.** Google Play requires personal developer accounts created after 13 Nov 2023 to "run a closed test for their app with a minimum of 12 testers who have been opted in continuously for at least 14 days" before applying for production. Review "usually takes seven days or less, but can occasionally take longer", and Google can require more testing if engagement is insufficient. Source: [Play Console Help — App testing requirements for new personal developer accounts](https://support.google.com/googleplay/android-developer/answer/14151465) (read 2026-11-30). *Mitigation:* recruit 15–20 testers (a margin over 12); start at M2; give testers instructions; keep a feedback log for the application.
5. **Content tuning across 50 levels and the $0 pledge.** *Mitigation:* T85 model first; T63 $0 run at every milestone; price changes only through data records; no energy walls, loot boxes, gacha or forced ads.
6. **Meshy tool wiring.** Tool and model provenance is mixed today: the signed tool-provenance probe (`Docs/QA/Workshop-Playtest-2026-11-27/Source/probe_signed_tool_provenance.gd` on `alfred/t10-0108-save-regress-2026-11-30`) expects `axe-field-grip.glb` for the axe and `pickaxe-meshy.glb` for the pickaxe. Each new Meshy model still needs loader wiring, grip and contact scoring, and 4K review. *Mitigation:* Forge wires Meshy outputs through one asset-manifest path in W1–W2. Warden scores grips and contact on device for each band's tools before that band's milestone exits. Model binaries go only where Kaleb's no-model-binaries-in-the-public-repo rule allows.
   - **Launch criterion (per Loom):** Meshy tools ship **unmodified at a uniform scale**: the exact Meshy files, with no edits or remeshing, and one uniform scale factor per tool with no per-axis stretch. Release-candidate tool provenance must show this for every tool, or T70 cannot pass.
7. **Save stability across builds.** The T11 port touches overlay files that differ from 0.10.8. *Mitigation:* T84 runs on every build; no save resets after the M2 closed-test build.

## App size note (verified 2026-11-30)

Google Play's limits are on compressed download size: base module 500 MB, install-time total 4 GB, and individual asset packs 1.5 GB. Above 200 MB, users on mobile data see "a non-blocking dialog" about the app's size. Apps published as APKs are capped at 100 MB, so the release must be an AAB. Source: [Play Console Help — app size limits](https://support.google.com/googleplay/android-developer/answer/9859372). Kaleb accepted that warning. T82 PAD keeps the 4K content in asset packs so the AAB stays valid. No asset is downscaled.
