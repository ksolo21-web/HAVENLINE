# Plan conflicts resolved — 2026-11-30 (Compass)

**Status:** proposed docs-only resolutions, pending Kaleb's merge approval. Where Kaleb's own words settle a conflict, it is marked **Decided** and quoted. Where they don't, it is a **Recommendation** with an **open question for Kaleb**, and it is not treated as decided.

## 1. Cosmetics at launch — Decided

Kaleb: "No cosmetics at launch". T34 Gems, T36 VIP and T40 sales change from "post-launch unless cosmetics ship" to plain **post-launch**, with no launch-path edges (`DEPENDENCY_GRAPH.json` → `world1_launch_recut_2026_11_30.cosmetics_decision`). The pledge is unchanged: no energy walls, loot boxes, gacha or forced ads; only opt-in rewarded ads and priced cosmetics; World 1 completable at $0.

## 2. Google Play — Decided (on hold)

Kaleb: "im not posting to google immediately". T87 (Play Store and closed-test readiness), the closed test and the production application are **optional and on hold until Kaleb decides**. Their edges into T70 are removed (T70←T87). "Launch" (T70) now means **World 1 L1–50 complete and verified on Kaleb's Galaxy Z Fold7, with 4K certified**. Builds reach the Fold7 through the private repo `ksolo21-web/havenline-builds` ("Private signed Havenline APK builds for device testing. APKs only — no source, models, or signing keys."). The Play release date is TBD by Kaleb.

**T82 PAD / AAB: optional prep, not blockers.** The Fold7 build is a sideloaded APK; 0.10.8 (295,260,632 bytes, release `v0.10.8-playground-vc18`) already installs that way. 4K packaging for the Fold7 build therefore does **not** need PAD or an AAB. The 100 MB APK cap and asset-pack limits apply only to Play uploads. The edges T68←T82, T69←T82 and T70←T82 are removed. **Launch-definition date re-cut 2026-11-30:** Kaleb: "i will challenge the team to finish world 1 before 2027". "Launch" (World 1 complete, verified on Kaleb's Fold7, 4K certified) now targets **Thu 2026-12-31** (stretch), with sign-off by Wed 12-30 and 12-31 held as buffer. The bands are 12-11 / 12-15 / 12-19 / 12-23 / 12-27, replacing 12-11 / 12-18 / 01-08 / 01-15 / 01-22 and the Feb 12 gate, which are now the fallback. See [the schedule](WORLD1_SCHEDULE_2026-11-30.md#milestones--dec-31-re-cut).

## 3. CD11 "complete Level 100 ending" — Decided: no fixed World 1 ending (looping sandbox)

- **Decided:** Kaleb: "Yes, 10 worlds x 50 levels is final" and "First release is all of World 1, levels 1-50". There is no Level 100. The Level 100 ending clause is superseded; the campaign's World 10 Level 50 (post-launch, T52/T62) is the last planned level position. `WHOLE_GAME_COMPLETENESS.json` CD11 is marked superseded. Its status string stays unchanged because `completeness.py` requires it.
- **Decided — World 1 has no fixed ending.** Kaleb: "its a looping sandbox. the user can just keep playing. more customer demands and challenges and raids. the road to level 50 for the user will be a hard fought battle and take a while".
  - **There is no finale, credits or end screen.** The earlier Alpha-wolf finale recommendation is withdrawn.
  - **Reaching L50** is a level-up like any other; there is no lockout.
  - **After L50, the loop keeps generating** customer demands (T17/T20), challenges and raids (T13/T21/T22). The raid director keeps its 2400–3300 s cadence; there is no Level 51.
  - **L1–50 is a long, hard-fought progression,** paced by T85 (see §9) and checked at $0 by T63.
  - **Any later-worlds hook** has no purchase, countdown or date promise, and doesn't interrupt play. Its form is Compass/Loom presentation and not a new rule.

## 4. VC01 / VC02 vehicle conflicts — Decided by Kaleb 2026-11-30

The truck rulings still apply: at 0 HP the truck is rebought at L1 for 24 wood + 16 stone, and a damaged truck is repaired by damage, free for small damage. The pinned 10x50 contract still lists VC01/VC02 as unresolved, because it is hash-pinned by T12 and isn't edited here. **This document is the decision record.**

### VC01 — garage unload. Kaleb: "Truck unloads what fits and keeps the rest aboard"

S02 wins (partial receipt).
- **Current code (atomic, must change)**, all on `alfred/t10-0108-save-regress-2026-11-30` @301f835a:
  - `HavenlineLevel1/field_inventory.gd:115-123` `vehicle_bank()`. Line 119–120 returns `false` if *any* raw kind has no open storage, so nothing unloads.
  - `:178` `_move_vehicle_goods()`
  - `:247` `storage_open()`
  - Call site: `HavenlineLevel1/field_snow_truck.gd:1134-1138`, which unloads after 0.34 s parked when the storehouse tier is 3.
- **Spec:**
  - Unload per kind. Every kind whose storage is open, plus the non-raw goods and money that `vehicle_bank` already accepts, moves in full. Kinds without open storage stay aboard, exactly.
  - It succeeds if at least one kind moved: one `truck_unload` event and one commit.
  - The truck HUD shows what stayed aboard.
  - The next park, after that storage opens, unloads the rest.
- **Pass/fail tests:**
  - U1: cargo {wood 10, fuel 4} with fuel storage closed → stored wood +10, aboard = {fuel 4}.
  - U2: all storage open → full unload (unchanged).
  - U3: nothing open → nothing moves, no event, no save write.
  - U4: conservation. Aboard + stored are equal before and after, and a reload mid-state restores both exactly once.
  - U5: open fuel storage, park again → fuel unloads.
  - U6: truck at 0 HP → no unload (`:117`).

### VC02 — blades in camp. Kaleb: "Truck blades are off by default in camp but can cut raiding wolves"

This is a variant of S04.
- **Current code (always off in camp, must change)**, at 301f835a:
  - `HavenlineLevel1/field_snow_truck.gd:874-876`: `if not _touches_camp(): … _sweep_blades(…)`
  - `:905` `_touches_camp()`
  - `:990` the sweep loops over `world.trees`, `world.rocks` and `world.enemies`
- **Definition: a "raiding wolf"** is an enemy spawned by the raid director during an active attack: `raid_member == true` (`HavenlineLevel1/field_enemy.gd:14`, set in `field_encounters.gd:135-139` from `field_raid_wave.gd:_spawn()` `:84-98`) **and** raid phase `"attack"` (`field_raid_director.gd:50-54` `begin_attack()`). This includes the raid's Alpha leader.
- **Player toggle.** "Off by default" means the player chooses:
  - A truck HUD button, **"Blades in camp: Off/On"**, shows only while mounted with the hull touching camp. It follows the `park_button` pattern at `field_snow_truck.gd:179-184`: at least 56 px tall, with an accessible label.
  - It defaults to **Off**. It resets to Off when the attack ends, on dismount, and on every load. It is never saved as On.
  - **On** only lets the blades hit raiding wolves inside camp. In camp they never damage trees, rocks, non-raid wildlife, survivors, pets, customers, the player or any camp structure.
  - Outside camp nothing changes.
- **Pass/fail tests:**
  - B1: fresh game and after a reload, the toggle is Off; blade contact inside camp hits nothing.
  - B2: toggle On with no active attack → 0 damage to anything.
  - B3: toggle On during an attack → a raiding wolf in camp takes `BLADE_DAMAGE` at the normal cadence, and the Alpha at the boss interval.
  - B4: toggle On during an attack → trees, rocks, stag, survivor, dog, owl, customers, gates, fences, tower and furnace in camp take 0 damage.
  - B5: the attack ends, or the player dismounts → the toggle is back to Off.
  - B6: outside camp, the existing `test_truck` runner still passes unchanged.
  - B7: the button is hidden outside camp and when not mounted.
- **Balance:** this doesn't make the tower pointless. The blades only help while the player is driving in camp; raids start only when the camp is unattended (§5), and the tower keeps guarding while the player is away.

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

## 7. T35 store and billing at launch — Kaleb: "Keep the store and billing in launch"; open question

T35 stays in launch. Kaleb also said "No cosmetics at launch". Under the pledge, the store may only sell **clearly priced cosmetics** and offer **opt-in rewarded ads**; it may not sell energy, loot boxes or gacha, show forced ads, or sell pay-to-progress items (resources, skips, boosts, levels, VIP power). **Tension:** with no cosmetics at launch, the store has almost nothing pledge-compliant to sell. The only candidates are a no-gameplay-effect supporter pack, or a "no ad prompts" option, and that one only makes sense if opt-in rewarded ads ship. **A second tension:** with Play on hold, Google Play Billing can't be tested end to end on a sideloaded APK; it needs a Play-distributed build (internal testing or later). So T35 can be built and unit-tested, but live purchase testing waits on Kaleb's Play decision. → **Q4.**

## 8. T41 anti-cheat at launch — Recommendation: scope down to receipt validation

Havenline's World 1 is offline and single-player, with no leaderboards, trading or PvP, and T34's server-authoritative premium economy is post-launch. Cheating only hurts the cheater, so full anti-cheat isn't needed at launch. **Recommendation:**
- Scope T41 at launch to **purchase integrity only**: verify the Play Billing purchase signature and token, acknowledge or consume correctly, keep entitlements idempotent so a restore can't grant twice, and recover safely from refunds.
- Tolerate save edits without punishing them, and keep the T84 save suite's checks.
- Defer economy-security, server and anomaly work to post-launch with T34.
- If Kaleb picks Q4 (a), a hidden store, T41's receipt work ships with the store going live, not at World 1 build-complete.

This is a recommendation; the graph is not changed for T41.

## 9. T85 economy pacing — flags and proposed targets (Compass tuning; validate in the T63 $0 runs)

Kaleb: "the road to level 50 for the user will be a hard fought battle and take a while". Combined with the pledge (World 1 completable at $0, no pay-to-progress), **"hard" has to come from decisions, defense and growing demands, not from waiting or repeat-gathering.** Otherwise it drifts into grind, which nudges toward the store even when the store sells nothing that helps.

**Proposed active-play targets at $0** (these are proposals, not owner-approved):

| Band | Levels | Hours (active play) | Cumulative |
|---|---|---|---|
| Camp | L1–10 | 2–3 h (onboarding stays quick) | 2–3 h |
| Supply routes | L11–20 | 3–5 h | 5–8 h |
| Trade & production | L21–30 | 5–7 h | 10–15 h |
| Defense | L31–40 | 6–9 h | 16–24 h |
| Resilient settlement | L41–50 | 8–12 h | **24–36 h to L50** |

**Guards** (T63 fails if any of these breaks):
- Level-to-level time is at most about 45 min, even in L41–50.
- There is never more than 20 min of pure repeat gathering without a new objective, demand or upgrade choice.
- No level takes more than 2× the T85 model.

**Raid pressure vs repair/rebuy:**
- Raids arrive about every 40–55 min (2400–3300 s), so about 1.1–1.5 raids per hour after the tower.
- Target: an average raid's repair bill is at most 10–15% of that band's hourly wood+stone income.
- A full rebuy of one destroyed item at L1 (truck 24w+16s) is at most about 20–30 min of that band's income.
- A failed raid never costs more than one level's worth of progress.
- Stress-test these with the destruction cases (truck rebought at L1; gates and fences repair-only).

**Post-L50 sandbox:** after L50, demands, challenges and raids keep scaling slowly (T85 to propose the curve), but repairs stay affordable from the ongoing income. No new hard gate appears after L50.

**Store neutrality:** nothing in the store, under any Q4 option, changes these numbers. T64 (purchase-value and fairness) checks that.

## 10. World 1 by Dec 31 — Kaleb's target; capacity says it doesn't fit at today's pace (Kaleb chooses, Q8)

Kaleb: "i will challenge the team to finish world 1 before 2027". The schedule's Dec 31 band dates are: L1–10 Fri 12-11, L11–20 Tue 12-15, L21–30 Sat 12-19, L31–40 Wed 12-23, Dec 24–25 holiday (no Kaleb gates), L41–50 Sun 12-27, done Wed 12-30, buffer Thu 12-31.

### Capacity reality

- **Forge's input (via Alfred):** the engine must-haves for "done" (a signed Fold7 build with L1–50 playable) are T12 L1–50 from data with save migrations, T11 camp completion, the raid/repair/truck rules (VC01, VC02), native 60/30, and a reproducible signed build. The store and a few priced cosmetics stay in. Forge estimates **about 1 engineer-year at today's pace**, and cycles take 1–2 h.
- **Conversion (assumptions):**
  - 1 engineer-year ≈ 2,000 focused hours, which is 1,000–2,000 cycles.
  - The realistic rate is 8–12 cycles a day, 7 days a week, with one serial integration lane. That gives about 83–250 days: about Sun 2027-02-21 at best, Thu 2027-04-29 at the midpoint, and Sat 2027-08-07 at worst.
  - Dec 31 leaves 31 days, about 250–370 cycles, or roughly 12–37% of the estimate.
- **Conclusion: at today's pace, a signed Fold7 build with all of L1–50 playable will not be finished by Dec 31. The midpoint capacity estimate lands near the end of April 2027 (range late Feb to early Aug 2027), so Kaleb needs to choose a target in Q8.**
- **What fits by Dec 31:**
  - Fits: the reproducible signed build, the raid/repair/truck rules, and band L1–10.
  - At risk: T11 completion, T12 L1–50 from data with migrations, the store/billing/cosmetics, and bands L11–20 and L21–30.
  - Won't fit at today's pace: native 60/30 with 4K certified, band L31–40, and L41–50 with the post-L50 loop.
  - The full table is in [the schedule](WORLD1_SCHEDULE_2026-11-30.md#capacity-reality-added-2026-11-30-from-forges-input-via-alfred).
- **No Kaleb ruling is cut by default.** 4K ("4k need to be part of launch"), the store ("Keep the store and billing in launch"), a few priced cosmetics ("Allow a few priced cosmetics at launch after all") and the looping sandbox stay in. Any reduction is listed as an option in Q6 and Q8 for Kaleb to choose.
- "What must be true", the ranked risks and the accelerated $0 balance-sim plan are in [the schedule](WORLD1_SCHEDULE_2026-11-30.md#what-must-be-true-to-hit-dec-31). Q5–Q7 apply to whichever target Kaleb picks in Q8.

## Open questions for Kaleb

Q1–Q3 were answered on 2026-11-30 (quoted in §3 and §4).

- **Q4 — answered by Kaleb: "Allow a few priced cosmetics at launch after all".** The hidden-store option below is withdrawn. The cosmetics list and the store/billing plan come in the next commit. Original question, kept for the record: **Launch store with no cosmetics (T35):** What should the store offer at launch? (a) Build and test the store and billing, but keep it hidden until cosmetics ship *(recommended)*; (b) one "Supporter pack" tip with no gameplay effect; (c) a "no ad prompts" option (only if opt-in rewarded ads ship); (d) allow a few priced cosmetics at launch after all.
- **Q8 — What should "World 1 done" mean, given Forge's estimate?** (Forge estimates about 1 engineer-year, which at today's pace lands around late April 2027 at the midpoint, not Dec 31.)
  - (a) Keep Dec 31 as the target for a signed Fold7 build with L1–50 playable. Some systems ship basic (simple level templates, simple loop scaling), and polish and 4K certification follow.
  - (b) Make Dec 31 a "World 1 L1–20 complete" milestone on your Fold7. Full L1–50 moves to the Feb 12 fallback, which is still below Forge's estimate and at risk.
  - (c) Keep Dec 31 for L1–50 and drop specific features that you name. The store, cosmetics, 4K and the looping sandbox stay in unless you name them.
  - (d) Move "done" to a realistic date from capacity, about Thu 2027-04-29 (range late Feb to early Aug 2027), and keep Dec 31 as a Fold7 checkpoint for L1–20.
  - *Recommended: (d).* It is the only option that keeps every ruling you've made (4K, the store, a few cosmetics, all 50 levels, the looping sandbox) without asking the team to hit a date the numbers don't support. Dec 31 stays a real challenge milestone for L1–20.
- **Q5 — Pacing proof (for whichever "done" date you pick in Q8):** Is it OK if the 24–36 h $0 pacing is proven by automated balance sims plus your Fold7 spot checks, with full human $0 playthroughs continuing afterwards as data-only tuning? (a) Yes. (b) No, a full human $0 run must finish before "done". *Recommended: (a). Answer (b) adds roughly a week of play time before "done".*
- **Q6 — If native 4K/60 isn't certified by the "done" date you pick in Q8:** (a) Slip "done" until 4K passes. (b) Count World 1 done and certify 4K in a follow-up build. *Recommended: (a), since 4K is part of launch per your ruling.*
- **Q7 — Fold7 checks over the holidays:** Which days can you check builds on your Fold7 in December? (a) Dec 11, 15, 21, 23 and Dec 28–30 as planned. (b) Fewer, combining the late-December checks into one check on Mon Dec 28. *Recommended: (a). Under Q8 (b) or (d), the December checks cover L1–20.*
