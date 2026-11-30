# World 1 (Levels 1–50) launch schedule — from Mon 2026-11-30

> **Re-cut 2026-11-30 (Dec 31 challenge).** Kaleb: "i will challenge the team to finish world 1 before 2027". **New target: World 1 L1–50 done — verified on Kaleb's Fold7 and 4K certified — by Thu 2026-12-31** (31 days from Mon 11-30). **Capacity check: the full scope does not fit at today's pace (see Capacity reality). Kaleb chose Q8: "Keep Dec 31 for a signed Fold7 build with L1-50 playable; some systems ship basic, polish and 4K certification follow". 4K decided: "Dec 31 counts as World 1 done; certify 4K/60 in a later build" (4K/60 certification is a later-build item, not a cut).** This replaces the 2027-02-12 target and stretch dates below. The earlier dates are kept only as the fallback if every cut-line is used and Dec 31 still slips. **Dec 31 does not fit at today's pace** (see "Capacity reality" and "Honest read").

> **Updated 2026-11-30 (Play on hold).** Kaleb: "im not posting to google immediately". The Play Console steps, the closed test, T87 and the production application are **optional and on hold until Kaleb decides**, and none of them is on the critical path. **"Launch" in this schedule now means: World 1 L1–50 complete and verified on Kaleb's own Galaxy Z Fold7, with 4K certified (T67/T68/T69).** The Play release date is **TBD by Kaleb**. Every milestone build goes to Kaleb's Fold7 through the private builds repo [`ksolo21-web/havenline-builds`](https://github.com/ksolo21-web/havenline-builds). Its GitHub description reads: "Private signed Havenline APK builds for device testing. APKs only — no source, models, or signing keys." 0.10.8 is published there as release `v0.10.8-playground-vc18` (295,260,632-byte APK, 2026-11-30). This repo was not named in HAVENLINE's own docs; this file is now the in-repo citation. Distribution is not through Play testing tracks.

**Status: proposed plan, pending Kaleb's merge approval.** Owner direction: "we cannot spend years on world 1. we can get it done much sooner". 4K stays in launch ("4k need to be part of launch. there is no harm is the google warning"). Every Kaleb ruling in [the build plan re-cut](HAVENLINE_BUILD_PLAN_V2.md#world-1-launch-re-cut--2026-11-30) still applies.

## Capacity reality (added 2026-11-30 from Forge's input via Alfred)

**Forge's input.** The engine must-haves for "done" (a signed Fold7 build with L1–50 playable) are:
- T12: L1–50 driven from data, with save migrations
- T11: camp completion
- The raid, repair and truck rules, including VC01 unload-what-fits and the VC02 blade toggle
- Native 60/30
- A reproducible signed build

Kaleb's store and a few priced cosmetics stay in. **Forge estimates about 1 engineer-year at today's pace**, and one-task-at-a-time cycles take 1–2 h each.

**Conversion (Compass's assumptions, stated):**
- 1 engineer-year ≈ 2,000 focused hours (about 250 working days × 8 h). At 1–2 h per cycle, that is about **1,000–2,000 cycles**.
- Realistic rate: **8–12 cycles per day, every day including weekends**. This rate assumes one serial integration lane (Forge), per-cycle review, and gates that wait on Kaleb. Agents don't stop for weekends, but integration is serial.
- Calendar days from Tue 12-01:
  - Best case: 1,000 cycles at 12/day = about 83 days, to about **Sun 2027-02-21**.
  - Midpoint: 1,500 cycles at 10/day = 150 days, to about **Thu 2027-04-29**.
  - Worst case: 2,000 cycles at 8/day = 250 days, to about **Sat 2027-08-07**.
- **Available: 31 days**, about 250–370 cycles. That is roughly **12–37% of the estimate** (about 25% at the midpoint).
- The Feb 12 fallback (74 days, about 590–890 cycles) also falls short of the estimate's low end.

**Conclusion: at today's pace, a signed Fold7 build with all of L1–50 playable will not be finished by Dec 31. The midpoint capacity estimate lands near the end of April 2027 (range late Feb to early Aug 2027), so Kaleb needs to choose a target in Q8.**

### What fits by Dec 31 at today's pace (full scope, before "basic" was allowed)

| Item | Status by Dec 31 | Why |
|---|---|---|
| **Engine: reproducible signed build** (T81) | **Fits** | 0.10.8 is already a signed APK in `ksolo21-web/havenline-builds`. Making it reproducible and versioned is a small, bounded task. |
| **Engine: raid, repair and truck rules** (repair by damage, rebuy at L1, gates and fences repair-only, VC01, VC02) | **Fits** | Small, localized changes. The Forge items have file:line on 301f835a (§4 of PLAN_CONFLICTS). |
| **Engine: T11 camp completion** | **At risk** | The port onto 0.10.8 is in progress, and the overlay files differ from 0.10.8. |
| **Engine: T12 L1–50 from data, with save migrations** | **At risk** | The schema, loader and L1–10 records fit. Templates for the 16 "needs new system" facts plus migrations across 50 levels make the bulk of the estimate. |
| **Engine: native 60/30, plus 4K certified (Kaleb: "4k need to be part of launch")** | **Won't fit at today's pace** | Sustained Fold7 performance under late-World-1 load, plus T67/T68/T69 certification. Visual and 4K approval loops took weeks in history (T05: about a month). |
| ↳ *after Kaleb's 4K decision* | **Later build (not a cut)** | Kaleb: "Dec 31 counts as World 1 done; certify 4K/60 in a later build". 4K/60 certification no longer blocks "done". |
| **Store, billing and a few priced cosmetics** (T35 + T41 receipt validation + T88 set; Kaleb: "Keep the store and billing in launch", "Allow a few priced cosmetics at launch after all") | **At risk** (not cut) | Billing integration, plus four recolors of existing kits (CS1–CS4) from Loom alongside the 4K load. Billing is tested on the fake billing adapter until Kaleb publishes (Q10, decided). |
| **Band L1–10** (Dec 11) | **Fits** | Existing templates, the T11 port and the economy model v1. |
| **Band L11–20** | **At risk** | Needs the route, conveyor, garage and fuel templates, plus VC01. |
| **Band L21–30** | **At risk** | Needs the T16–T20 production, counter and customer templates. |
| **Band L31–40** | **Won't fit at today's pace** | Needs the tower ladder L2–L5, the dog/owl jobs and the raid scale-up. |
| **Band L41–50 + post-L50 sandbox loop** | **Won't fit at today's pace** | It sits behind every template above, plus loop scaling. |

### Kaleb's decision (Q8) and what "basic" means

**Q8, decided.** Kaleb: "Keep Dec 31 for a signed Fold7 build with L1-50 playable; some systems ship basic, polish and 4K certification follow". **The Dec 31 band dates (M0–M6) below are now the active plan.** Some systems ship in a **basic** version. A basic version is the minimum acceptable version that still keeps every Kaleb ruling: the store, a few priced cosmetics, all 50 levels and the looping sandbox. Polish follows in later builds.

**4K: DECIDED.** Kaleb: "Dec 31 counts as World 1 done; certify 4K/60 in a later build". A signed Fold7 build with L1–50 playable on Dec 31 counts as World 1 done. **4K/60 certification (T68 cover screen, T69 inner screen) moves to a later build. It is not cut.** Native-4K assets and quality stay as planned, and certification still has to pass in that build. *Superseded history:* Q6 "Slip done until 4K/60 passes" conflicted with Q8, and Kaleb resolved it with the quote above.

| System | Basic (minimum acceptable; keeps every ruling) | Polish that follows | Status by Dec 31 with basic allowed |
|---|---|---|---|
| **T11 camp completion** | Every building that the L1–50 records need can be placed, built, upgraded, damaged, repaired and rebought under today's rules. Each upgrade tier shows at least one clearly visible appearance change, per the upgrade-value direction. | Free re-layout and extra appearance stages per tier | **At risk** (port still in progress) |
| **T12 L1–50 from data + save migrations** | All 50 levels exist as data records over the existing templates, plus only the minimum new templates the bands need. Saves use one forward migration path: a SAVE_VERSION bump that T84 tests every build, with no save resets on the Fold7 after M2. Every level is playable and completable at $0. | Per-level hand tuning and extra template variety, delivered as data patches | **At risk** (templates for L31–50 are the largest item) |
| **Looping sandbox after L50** | Customer demands, challenges and raids keep coming after L50 on a simple scaling curve, with no finale or lockout. | Tuned curves, from the full human no-spend runs (Q5) | **At risk** (behind L41–50) |
| **Store and billing (T35 + T41)** | One store screen with a preview, the local price, Buy, Restore purchases and the cosmetic on/off toggle. Play Billing one-time non-consumables. T41 does receipt validation only: signature and token check, acknowledgement, no double grant, and refunds revert to the default look. Tested against the fake billing adapter, CS-A1 to CS-A12. | Real-Play verification only after Kaleb publishes (Q10: fake stand-in until then), plus store presentation polish | **At risk** (not cut) |
| **A few priced cosmetics (T88)** | CS1–CS4 (Q9, decided): recolors of existing kits only, plus a wardrobe/garage toggle. The default 18617 look stays free. | More items after launch (the rest of T34/T36/T40) | **At risk** (not cut; Loom's load is small) |
| **Raid, repair and truck rules (VC01, VC02)** | The full rules; these don't need a basic version | — | **Fits** |
| **Reproducible signed build** | Full | — | **Fits** |
| **Native 60/30 and 4K/60 certification** | Not part of "done". Kaleb: "Dec 31 counts as World 1 done; certify 4K/60 in a later build". Done needs a stable, playable signed Fold7 build; T67 regression still gates it | 4K/60 certification (T68/T69) in a later build. **Not a cut**: native-4K assets stay | **Later-build item**, so it no longer blocks Dec 31 |

**Bands, with basic allowed:**
- L1–10: **Fits**.
- L11–20 and L21–30: **At risk**.
- L31–40 and L41–50 with the loop: these move from "Won't fit at today's pace" to **At risk**, but only if Forge confirms the basic scope.

Forge's 1 engineer-year estimate was for the full must-haves, so **Forge should re-estimate the basic scope**. Until then, the capacity numbers above still describe the full scope.

**Decided with Q8:**
- **Q5:** Kaleb: "Yes, sims plus my Fold7 spot checks; full human no-spend runs continue afterward". Pacing is proven by the economy sim, the headless bot runs and his Fold7 spot checks.
- **Q7:** Kaleb: "Fold7 checks on Dec 11, 15, 21, 23 and 28-30".

The band dates below are the **active plan** (Kaleb picked Q8 (a)).

## Assumptions

- **Parallel agents.** Forge owns builds and the engine. Loom owns art and 4K assets. Warden owns QA, the save suite and device runs. Compass owns level data, the economy model and tuning. Beacon would draft the store and closed-test material only if Kaleb takes Play off hold. Kaleb owns approvals and the Fold7 sign-off at each milestone. Integration stays serial (the current controlled-integration rule).
- **Levels are data, not hand-built scenes.** A level is a data record: objective template IDs, map-chunk IDs, unlock list, prices and tuning, and raid profile. It sits over a small set of reusable objective templates (build, upgrade, deliver, produce, sell, rescue, defend, repair, rebuy) and reusable World 1 map chunks. New levels mean new records plus Compass tuning. New engine work happens only when a band needs a missing template. The preflight fact audit for World 1 (7 native, 15 partial, 12 undefined, 16 need new systems) shows where those templates are missing. Each band below lists the templates it needs first.
- **Calendar.** Agents work every day, including weekends and Dec 24–25. Kaleb's Fold7 checks, decided (Q7): "Fold7 checks on Dec 11, 15, 21, 23 and 28-30".

## Visual target

**Look reference targets (Kaleb, relayed via Alfred, 2026-11-30; full paths in [PLAN_CONFLICTS §11](PLAN_CONFLICTS_2026-11-30.md)):**
- "Character 1 is the Nov 26 bright blue 18617 look with belt and hip pouch" (1.90 m). Source: `Docs/Design/CharacterTurnarounds/2026-11-26/character-1-design-18617/` (`sources/18617-original.jpg`, `selected/character-1-cardinal.png`, `selected/character-1-oblique.png`) on `art/character-1-2026-11-26` @74817145.
- "Survivors follow my Nov 27 Meshy fronts": `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/Derived-roster-fronts.png` and `C2/`, `C3/`, `C4/front.png` on `alfred/t10-0108-save-regress-2026-11-30` @301f835a.
- "Yes, make the attack tools the same size as the carried tools": axe 0.85 m (S 0.446644) and pickaxe 0.98 m (S 0.515017), uniform scale everywhere. Spec: `Docs/Design/tool-lengths-2026-11-30.md` on `compass/tool-lengths-2026-11-30` @be2221bf.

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

## Milestones — Dec 31 re-cut

| # | Band | Old date | **New date** | Days in band | Owner agent | Exit criteria (all must pass) |
|---|---|---|---|---|---|---|
| M0 | Foundation: T81 signed APK → `havenline-builds` → Fold7; T84 save suite; T11 port on 0.10.8; T85 economy model v1 (all bands); level-record schema + loader; T86 onboarding | — | **Sat 12-05** | 6 | Forge, Warden, Compass | Data-driven level records load; T85 model covers L1–50 plus the post-L50 loop; save suite green on every build |
| M1 | **L1–10** Camp | Fri 12-11 | **Fri 12-11** (kept) | 6 | Compass, Forge | As before: 10 records; watchtower L1 by slot 8–10, with zero raids before it is built; repair and rebuy rules; gates and fences repair-only; T63 $0 sim pass on L1–10; Fold7 check |
| M2 | **L11–20** Supply routes | Fri 12-18 | **Tue 12-15** | 4 | Compass, Forge | 20 records; VC01 partial unload; truck/route templates; $0 sim pass L1–20; Fold7 check |
| M3 | **L21–30** Trade & production | Fri 01-08 | **Sat 12-19** | 4 | Compass, Forge | 30 records; T16–T20 templates; $0 sim pass L1–30; save suite covers production state; Fold7 check (Mon 12-21) |
| M4 | **L31–40** Defense | Fri 01-15 | **Wed 12-23** | 4 | Compass, Forge, Warden | 40 records; tower ladder L2–L5; VC02 in-camp blade toggle; dog T24 and owl T27 jobs; $0 sim pass L1–40; Fold7 check (Wed 12-23, before the holiday) |
| — | *Holiday: Dec 24–25 — no Kaleb gates; agents continue M5 work* | | | | | |
| M5 | **L41–50** Resilient settlement + post-L50 sandbox loop | Fri 01-22 | **Sun 12-27** | 4 | Compass, Forge | 50 records; reaching L50 is an ordinary level-up and the loop continues; full $0 sim pass L1–50; **content complete** |
| M6 | **Done: signed Fold7 build with L1–50 playable + Kaleb's Fold7 sign-off** | Fri 02-12 | **Wed 12-30** | 3 | Warden, Forge, Kaleb | T67 regression on the release-candidate APK; no open crash/ANR cluster; Kaleb signs off on his Fold7 (Mon 12-28 to Wed 12-30). **4K/60 certification (T68/T69) moves to a later build** (Kaleb: "Dec 31 counts as World 1 done; certify 4K/60 in a later build") |
| — | **4K line: DECIDED** | | **later build** | | Warden, Loom, Forge | Kaleb: "Dec 31 counts as World 1 done; certify 4K/60 in a later build". T68 (cover screen) and T69 (inner screen) sustained native-4K/60 certification runs in a later build. It is not a cut. *(Superseded: Q6 "Slip done until 4K/60 passes".)* |
| — | **Buffer** | — | **Thu 12-31** | 1 | all | One day for a final fix build |

The Play release stays **TBD by Kaleb** and off this path.

## What must be true to hit Dec 31

1. **Parallel tracks from day 1.** Forge (engine/templates/perf), Loom (art/4K), Warden (save suite/$0 sims/device), and Compass (level data/economy) all run at once. Integration stays serial, but Forge integrates at least daily. No track waits for a band to finish before starting the next band's prep.
2. **Level data is templated by band, not hand-built per level.** Each band is one table of level records over reusable objective templates and map chunks. Compass authors a band's 10 records in about one day. Any template a band still needs (the preflight audit has 16 needing new systems) must be in Forge's queue at least one band ahead.
3. **T85 economy model done early (by M0, Sat 12-05)** for all 50 levels and the post-L50 loop. Bands then tune data against it; they don't invent prices.
4. **Warden's save suite (T84) and the $0 tests (T63) run every band, not at the end.** The $0 tests use accelerated sims (below), and each band's exit requires a pass on L1 through that band.
5. **Loom's art throughput.** Character legs (the Coat A leg work in flight), the Meshy tools unmodified at one uniform scale (lengths being set now), and the World 1 4K asset list must be locked by M1. 4K captures run per band from M1. Upgrade appearance stages are delivered one band ahead of the data that uses them.
6. **Forge's perf build and 4K certification.** A profiled Fold7 perf build ships with every band. A failure blocks that band's exit, not the end. T68/T69 4K/60 certification runs in a later build after Dec 31 (Kaleb: "Dec 31 counts as World 1 done; certify 4K/60 in a later build"). 4K captures per band continue, so it doesn't start cold.
7. **Post-launch scope cuts hold.** These stay out: Worlds 2–10 (T44–T52), T53, Characters 2–4 (T59–T61), late pets (T25/T26/T28–T30), T87/closed test/Play, and T82 PAD. The store, billing and a few priced cosmetics stay in (Kaleb rulings) and are not cut by default. Anything else new must fit without moving a band date or is dropped (see cut-lines).
8. **Kaleb's Fold7 checks are pre-booked**: about 30 minutes each on 12-11, 12-15, 12-21, 12-23 and 12-28/29/30, with Alfred batching any decisions.

## Squaring the 24–36 h $0 pacing target with 31 days

A human $0 run of 24–36 h active play can't be repeated per band within 31 days, so **pacing is validated by accelerated, automated balance sims, plus short human spot checks**:
- **Economy sim (Compass, off-engine):** a script that walks every level record over the T85 sources, sinks, repair/rebuy bills and raid cadence (1.1–1.5 raids/h). It reports the modelled $0 hours per band, any grind-guard breaches (more than 45 min per level, more than 20 min of pure gathering, more than 2× the model), and raid-loss ceilings. It runs on every data change in seconds.
- **Headless bot run (Warden + Forge, proposed):** a scripted bot plays the real game headless at a raised time scale. Each band's levels are reached at $0, and wall time is logged against the model. This needs a small bot/driver harness from Forge, which is new work and not yet existing tooling.
- **Human spot checks:** Kaleb's Fold7 checks for feel. Warden plays the first and last level of each band at normal speed.
- **Honest read:** the sims can prove the numbers add up, but not that 24–36 h *feels* hard-fought rather than grindy. Full human $0 playthroughs continue after Dec 31 as data-only tuning patches (no new levels, no new systems).

**Honest read on the date.** Measured against Forge's estimate (Capacity reality), Dec 31 for the full L1–50 is **not achievable at today's pace**, not just a stretch. The history behind this (see Velocity basis) shows code moving in days, but visual and 4K approval loops taking weeks (T05: about a month). The bands now get 4 days each instead of a week, with 3 days for 4K certification instead of 3 weeks. Even with every cut-line below and on-time Fold7 checks, it doesn't close a gap of roughly 3–4×. The previous plan (done Fri 2027-02-12) is also below Forge's estimate.

## Top risks (ranked), mitigations and cut-lines

Each cut-line drops a feature, never a level. All 50 levels ship. **Nothing here cuts a Kaleb ruling by default.** Where a fallback would touch one (4K, the store and cosmetics, the looping sandbox), it is listed as an option Kaleb chooses, never a default.

| # | Risk | Mitigation | Cut-line fallback (drops a feature, never a level) |
|---|---|---|---|
| 1 | **Fold7 performance (T67) by Dec 31, and 4K/60 certification (T68/T69) in the later build** | Perf profile and 4K captures every band from M1; perf failures block the band, not the end; profile-driven optimization that leaves 4K output and asset quality unchanged | **Decided, not a cut:** Kaleb: "Dec 31 counts as World 1 done; certify 4K/60 in a later build". 4K assets and quality are not reduced. *(Superseded options: Q6 a/b.)* |
| 2 | **Loom art throughput** (legs, Meshy tools, 4K assets, upgrade appearance stages) | Asset list locked by M1; kit reuse; batch reviews per band; Meshy tools used unmodified | Later bands reuse earlier appearance stages for some upgrades; extra appearance stages ship in a post-launch art update. The levels and their gameplay stay. |
| 3 | **Missing templates / new systems** (16 per the preflight audit) | Templates queued one band ahead; bands authored only over existing templates | Drop the new template types not needed by any level (e.g. T57 shareable milestones, T39 First Thaw event, T65 LiveOps rehearsal), and rewrite affected level records over existing templates. |
| 4 | **Kaleb's sign-off gate and the holidays** | Pre-booked Fold7 windows; batched decisions via Alfred; no gates on Dec 24–25 | Combine M4 and M5 into one Fold7 check on Mon 12-28, with Warden's device captures as interim evidence. |
| 5 | **Pacing / $0 validation time** (24–36 h target) | Economy sim on every change; headless bot run per band | Demands, challenges and raids keep coming after L50 (Kaleb's looping sandbox). Option, not a default: the loop's difficulty scaling starts as a simple curve and is tuned by data patches. |
| 6 | **Save stability through the T11 port** and daily integration | T84 on every build; no save resets after M2 | Defer non-essential T11 visual-upgrade extras not used by any L1–50 record. |
| 7 | **Scope creep** (PR #109 extras, anything beyond the must-haves) plus the store, billing and cosmetics load | New items must fit without moving a band date; the store, billing and a few priced cosmetics stay in (Kaleb: "Keep the store and billing in launch", "Allow a few priced cosmetics at launch after all") | **No default cut to the store or cosmetics.** PR #109 extras stay out. Options for Kaleb only, if it slips: fewer cosmetic items at launch, or a later "done" date (Q8). Live billing tests wait for Kaleb's Play decision. |

## Previous plan (fallback only, superseded by the Dec 31 re-cut)

Kept verbatim below for reference. If Dec 31 slips after every cut-line, these dates are the fallback. The detailed risk notes (Meshy tool provenance, the deferred Play closed-test rule, save stability) still apply.

### Critical path (first two weeks)

| Week | Dates | Work | Owner |
|---|---|---|---|
| W1 | Mon 11-30 → Fri 12-04 | T81 release pipeline (signed APK, versioning, publish each build as a release in `ksolo21-web/havenline-builds`, install on Kaleb's Fold7 per build; AAB/internal-track upload is optional prep); T84 save/regression suite always on (SAVE_VERSION 17 baseline); T11 port onto 0.10.8 per the reconcile doc; T85 (T33a) economy model v1, which freezes L1–10 prices, repair/rebuy costs and tower L1 cost; T22 watchtower L1 at slot 8–10 with the no-raids-before-watchtower rule (already in field_raid_wave.gd); T83 crash/ANR reporting | Forge, Warden, Forge, Compass, Forge, Forge |
| — | on hold | *Optional, on hold until Kaleb decides:* Play Console personal account and app record, T87 store readiness, closed test. Not on the critical path. | Kaleb (decision) |
| W2 | Mon 12-07 → Fri 12-11 | T86 onboarding/FTUE for L1–3; T12 level-record schema plus loader over the objective templates; first $0 run (T63 pass 1) on L1–10; Loom locks the World 1 4K asset list and starts batch production | Compass+Forge, Forge, Warden, Loom |

### Milestones

| # | Milestone | Target (stretch) | Owner agent | Entry criteria (all must pass) | Exit criteria (all must pass) |
|---|---|---|---|---|---|
| M1 | **L1–10** Camp (hearth → counter sale) | Fri 2026-12-11 (Fri 12-11) | Compass (data), Forge (build) | T81 signed APK from `havenline-builds` installs on Kaleb's Fold7; T84 green; T11 port merged on 0.10.8; T85 L1–10 prices frozen | 10 level records load from data; watchtower L1 buyable by slot 8–10 and zero raids before it is built; repairs charge wood+stone by damage, free for small damage; destroyed equipment and the snow truck are rebought at L1; gates and fences repair only; T63 $0 run of L1–10 passes within ±25% of the model time; no save resets across builds; crash-free on Fold7 |
| M2 | **L11–20** Supply routes | Fri 2026-12-18 (Fri 12-18) | Compass, Forge | M1 exit; route, conveyor, garage and fuel templates exist or are scheduled | 20 records; truck/route objectives data-driven; T63 $0 pass 2 (L1–20); verified on Kaleb's Fold7 from `havenline-builds` |
| M3 | **L21–30** Trade & production | Fri 2027-01-08 (Fri 2026-12-31) | Compass, Forge | M2 exit; T16–T20 templates (cooker, counter, recipes, customers) | 30 records; T63 $0 pass 3; save suite covers production state; verified on Kaleb's Fold7; includes one buffer week over the holidays for Kaleb's approvals |
| M4 | **L31–40** Defense | Fri 2027-01-15 (Fri 01-08) | Compass, Forge, Warden | M3 exit; tower ladder L2–L5 (wood+stone), gate/fence repair, dog T24 and owl T27 jobs | 40 records; raids only after the watchtower; tower DPS stays under the truck blade; T31 multi-pet jobs; T63 $0 pass 4; verified on Kaleb's Fold7 |
| M5 | **L41–50** Resilient settlement | Fri 2027-01-22 (Fri 01-15) | Compass, Forge | M4 exit | 50 records; reaching L50 is an ordinary level-up (no fixed ending; the looping sandbox keeps generating demands, challenges and raids afterwards, per Kaleb); T63 $0 full World 1 pass; verified on Kaleb's Fold7; **content complete** |
| M6 | **"Launch" (T70 build-complete): World 1 complete, verified on Kaleb's Fold7, 4K certified** | **Fri 2027-02-12** (stretch **Fri 2027-01-22**) | Warden (T67/T68/T69), Loom (4K art), Forge (build), Kaleb (sign-off) | M5 exit | T67 regression and T68/T69 sustained native-4K/60 pass on the release-candidate APK on Kaleb's Fold7 (cover screen = phone evidence, inner screen = foldable evidence); no open crash/ANR cluster; Kaleb signs off on his Fold7 |
| — | *Play release (optional, on hold)* | **TBD by Kaleb** | Kaleb; Beacon drafts T87 if he decides to go ahead | Kaleb's decision; T87 complete; ≥12 testers × 14 consecutive days | Production access granted; World 1 published on Play |

#### Target dates and reasoning

- **Realistic "launch" (World 1 complete, verified on Fold7, 4K certified): Friday 2027-02-12, about 10.5 weeks.** Content comes from data at about one 10-level band per week. That matches the Nov foundation cadence of several device builds a day, plus one holiday buffer week. After content is complete (01-22), 3 weeks go to tuning, the T67 regression and T68/T69 native-4K certification, because visual and 4K approvals took weeks in the T05 history. There is no Google review week any more: the earlier Mon 2027-02-22 date included up to 7 days of Play production-access review, which is now off the critical path.
- **Stretch: Friday 2027-01-22 (about 7.5 weeks).** This needs no holiday slip, Kaleb approvals within 24 h, content complete by 01-15, and 4K passing on the first certification run.
- **Play release: TBD by Kaleb.** If he decides to publish, the closed test needs at least 14 more days (12 testers opted in continuously) plus Google's review, usually seven days or less. It can start any time after he decides; with a build-complete date of 02-12, the earliest Play date would be about 3 weeks after the closed test starts.

### Top risks and mitigations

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
