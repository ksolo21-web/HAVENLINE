# Plan conflicts resolved — 2026-11-30 (Compass)

**Status:** proposed docs-only resolutions, pending Kaleb's merge approval. Where Kaleb's own words settle a conflict, it is marked **Decided** and quoted. Where they don't, it is a **Recommendation** with an **open question for Kaleb**, and it is not treated as decided.

## 1. Cosmetics at launch — Decided

Kaleb: "No cosmetics at launch". T34 Gems, T36 VIP and T40 sales change from "post-launch unless cosmetics ship" to plain **post-launch**, with no launch-path edges (`DEPENDENCY_GRAPH.json` → `world1_launch_recut_2026_11_30.cosmetics_decision`). The pledge is unchanged: no energy walls, loot boxes, gacha or forced ads; only opt-in rewarded ads and priced cosmetics; World 1 completable at $0.

## 2. Google Play — Decided (on hold)

Kaleb: "im not posting to google immediately". T87 (Play Store and closed-test readiness), the closed test and the production application are **optional and on hold until Kaleb decides**. Their edges into T70 are removed (T70←T87). "Launch" (T70) now means **World 1 L1–50 complete and verified on Kaleb's Galaxy Z Fold7, with 4K certified**. Builds reach the Fold7 through the private repo `ksolo21-web/havenline-builds` ("Private signed Havenline APK builds for device testing. APKs only — no source, models, or signing keys."). The Play release date is TBD by Kaleb.

**T82 PAD / AAB: optional prep, not blockers.** The Fold7 build is a sideloaded APK; 0.10.8 (295,260,632 bytes, release `v0.10.8-playground-vc18`) already installs that way. 4K packaging for the Fold7 build therefore does **not** need PAD or an AAB. The 100 MB APK cap and asset-pack limits apply only to Play uploads. The edges T68←T82, T69←T82 and T70←T82 are removed. The milestone dates (12-11, 12-18, 01-08, 01-15, 01-22) are unchanged; see [the schedule](WORLD1_SCHEDULE_2026-11-30.md).

## 3. CD11 "complete Level 100 ending" — Decided (move), plus a Recommendation (World 1 finale)

- **Decided:** Kaleb: "Yes, 10 worlds x 50 levels is final" and "First release is all of World 1, levels 1-50". There is no Level 100 in the structure. The complete campaign ending moves to **World 10 Level 50**: post-launch, owned by T52, with campaign acceptance in T62 for that update. `WHOLE_GAME_COMPLETENESS.json` CD11 is marked superseded. Its status string stays unchanged because `completeness.py` requires it.
- **Recommendation — World 1 Level 50 finale at launch ("Hold the Frozen Home Camp"):**
  1. *Entry:* L49 complete. The camp is fully restored in its World 1 form, the watchtower is built (raids already exist under the no-raids-before-watchtower rule), and the dog and owl are available.
  2. *Capstone:* one telegraphed final raid led by the existing Alpha wolf (`AlphaWolf`, `field_encounters.gd` / `field_enemy.gd` on `alfred/t10-0108-save-regress-2026-11-30`). It uses the normal raid template and keeps the full 300 s warning. The player defends with their own camp, tower ladder, truck and pets. It adds no new enemy type, which honours "don't pull PR #109's extra enemies into launch".
  3. *Fail-safe:* the existing rules apply. Damaged items keep their level and are repaired by damage (free for small damage); only equipment at 0 HP is rebought at L1; gates and fences are repair-only. A failed finale can be retried after the normal repair. There is no lockout, no timer to pay past, and no ad.
  4. *Win:* a "Frozen Home Camp restored" celebration, a World 1 completion record, and a **"More worlds coming"** hook: a locked World 2 signpost or map card with no purchase, no countdown and no date promise. Free play continues in World 1 afterwards.
  5. *$0 check:* T63's full World 1 pass must include the finale.
- **Does it need Kaleb?** Yes. It is the player-facing ending of the release, and no ruling of his covers it. See **Q1**.

## 4. VC01 / VC02 vehicle conflicts — Recommendation (today's rulings don't settle them)

Today's truck rulings are **unchanged and decided**. Kaleb: "A destroyed snow truck is rebought from level 1" and "Repairs cost wood and stone by damage, free for small damage". The truck is equipment: at 0 HP it is rebought at L1 for 24 wood + 16 stone, and a damaged truck is repaired by damage, free for small damage. VC01 and VC02 cover different questions, so these rulings don't settle them. They stay recorded as unresolved in the pinned 10x50 contract, which this PR doesn't edit (its sha256 is pinned by T12).

- **VC01 — garage deposit when storage can't accept all cargo.** S02 permits a partial receipt with the rest left aboard; S04 requires an atomic whole load, or HOLD. *Current code* (`field_inventory.gd` `vehicle_bank()` on 301f835a): if any cargo kind has no open storage, nothing unloads and the load stays aboard. That is S04 behaviour. **Recommendation: S04, whole load or hold.** It never strands part of a load, it is simple to read and test, and it already ships. → **Q2**.
- **VC02 — blades inside camp.** S02 has blades off inside camp; S04 has blades off by default with deliberate defense against eligible hostiles. *Current code* (`field_snow_truck.gd` on 301f835a): blades sweep only while `not _touches_camp()`. That is S02 behaviour. **Recommendation: S02, blades always off inside camp.** Camp defense belongs to the watchtower ladder Kaleb asked for ("Add a guard tower upgrade ladder now"), the player and the pets. This keeps the camp a sanctuary and the tower meaningful. → **Q3**.

## 5. PR #109's 5-minute raid warning vs the 1200 s timer — Decided: no conflict

Code on `alfred/t10-0108-save-regress-2026-11-30` @301f835a (`HavenlineLevel1/field_raid_director.gd`, `field_raid_wave.gd`) has two separate timers, counted in active simulation time: `FIRST_WARNING_AFTER := 1200.` and `WARNING_SECONDS := 300.`. PR #109's "five minutes of active-play warning before camp damage" is the 300 s timer, so the two don't conflict. Sequence:

1. **Watchtower built.** Kaleb: "No World 1 raids before the watchtower exists". Today the clock is enabled at perimeter stage ≥3 when the watchtower is *offered or* complete (`field_raid_wave.gd:105`). Forge's fix, already handed over in reconcile v3 @ca4619b9, changes this to *complete*.
2. **1200 s quiet countdown** in active play, only while raids are enabled.
3. The warning starts only when the countdown has reached 0 **and** the camp is unattended (the player and the owl are away from the camp court, `_camp_unattended()`).
4. **300 s warning** (the `raid_warning` event, using the `boss_arrival` cue).
5. **Attack**, up to 105 s (`ATTACK_SECONDS`).
6. **2400–3300 s quiet** before the next warning, chosen at random; a failed raid (a breach) waits 3300 s. Then steps 3–6 repeat.

PR #109 also has the warning name the threatened camp. That is not the "raid warning names what's at risk" softener Kaleb didn't pick, so this PR adds nothing beyond the 300 s warning.

## 6. T11 mixed statuses in WORKSTREAM_REGISTRY — Fixed

Seven `next_action` strings said "T11 PREPARED", while the T11 row and the notes said APPROVED. All now read the same: lifecycle APPROVED (historical, HavenlineGodot 2026-09-22), with current work being the port onto 0.10.8 per `T11/CURRENT_STATUS_2026-11-30.md`. Validators: unchanged from baseline.

## Open questions for Kaleb (one plain multiple-choice question each)

- **Q1 — World 1 Level 50 finale:** How should World 1 end at launch? (a) A final Alpha-wolf raid on your fully built camp, then a "camp restored" celebration and a "More worlds coming" card *(recommended)*; (b) no fight: finishing the last big camp upgrade triggers the celebration and the card; (c) something else (tell us).
- **Q2 — Truck unloading at the garage (VC01):** If one type of cargo can't be stored yet, should the truck (a) keep the whole load aboard until everything fits *(recommended; current behaviour)*, or (b) unload what fits and keep the rest aboard?
- **Q3 — Truck blades inside camp (VC02):** Should the truck blades (a) always be off inside camp, with the tower, you and the pets defending it *(recommended; current behaviour)*, or (b) be off by default but able to cut raiding wolves inside camp?
