# Plan conflicts resolved — 2026-11-30 (Compass)

**Status:** proposed docs-only resolutions, pending Kaleb's merge approval. Where Kaleb's own words settle a conflict, it is marked **Decided** and quoted. Where they don't, it is a **Recommendation** with an **open question for Kaleb**, and it is not treated as decided.

## 1. Cosmetics at launch — Decided (revised): a few priced cosmetics ship at launch

**Kaleb, 2026-11-30: "Allow a few priced cosmetics at launch after all".** This reverses his earlier "No cosmetics at launch" for a **small set only**.

- **Graph:** a new proposed task **T88 "Launch cosmetics set (minimal)"** holds the minimal cosmetics scope pulled from T34/T36/T40 (`DEPENDENCY_GRAPH.json` → `world1_launch_recut_2026_11_30.cosmetics_decision` and `proposed_tasks.T88`). The edge T70←T88 puts it on the launch path, and it depends on T35 (store/billing) and T41 (receipt validation).
- **What moves into launch, and what stays post-launch:**
  - **T34:** only the idea of a priced cosmetic catalog entry with a saved entitlement moves into launch. The Gems premium currency and the server-authoritative economy stay post-launch. Launch cosmetics are bought directly with money, not with a currency.
  - **T36:** the VIP system stays post-launch. VIP is ongoing perks, which the launch set doesn't need.
  - **T40:** the weekly, seasonal, holiday and sales rotations stay post-launch. Rotations and sales imply timers and urgency, which the launch set forbids.
- **The pledge (updated Dec 1):** no energy walls, loot boxes, gacha or ads of any kind; priced cosmetics only; World 1 completable at $0. (Rewarded ads ruled out by Kaleb, Dec 1.)

### Launch cosmetics set — DECIDED (Q9)

Kaleb: "Ship the Ember and Spruce coats at $1.99, Aurora truck paint at $2.99 and Aurora garage paint at $0.99, no campfire flame". **T88 is four items, CS1–CS4, at the prices below.** The campfire flame tint was dropped.

Every item is purely cosmetic. **A camp flag/banner skin was considered but dropped:** 0.10.8 (301f835a) has no flag or banner asset to reuse, so it would need new art. None changes stats, speed, resources, damage, HP, capacity, raid behavior or progression. Each one reuses an existing kit as a recolor or trim, because Loom's art throughput is risk #2.

| ID | Item | Reuses (existing kit) | Art work (Loom) | Price (USD, Kaleb) |
|---|---|---|---|---|
| CS1 | **Character 1 coat colorway "Ember"** (deep red cloth, the same orange trim) | Character 1 18617 coat. The mesh, silhouette, belt, hip pouch and rig are unchanged; only the cloth albedo is recolored | 1 texture variant | $1.99 |
| CS2 | **Character 1 coat colorway "Spruce"** (forest-green cloth, cream shearling kept) | Same as CS1 | 1 texture variant | $1.99 |
| CS3 | **Snow truck paint job "Aurora"** (teal/violet body paint, white trim stripe) | Existing `HavenlineLevel1/assets/snow_truck/snow_truck.glb` (texture `snow_truck_Image_0.jpg`) on 301f835a. Damage decals and the HP readout stay visible on top | 1 texture variant | $2.99 |
| CS4 | **Snow garage paint "Aurora"** (matching roof and trim colors for the truck's garage) | Existing `HavenlineLevel1/assets/snow_truck/snow_garage.glb` and its roof texture on 301f835a. Only the texture is recolored | 1 texture variant | $0.99 |

Rules for every item:
- **The default Character 1 look stays free.** It is the Nov 26 bright blue 18617 coat with belt and hip pouch (§11).
- **Colorways keep the identity.** The silhouette, belt, pouch and face stay the same. The colors must stay readable against snow (no white-on-white).
- **Each item is a direct purchase.** There are no loot boxes, gacha, random rewards, bundles with hidden contents, timers, countdowns, "limited time" labels, fake discounts or urgency.
- **The price is shown clearly before buying.** The store shows the local price from Play's product details, and Play's own confirmation dialog is the only purchase step.
- **Every gameplay item stays earnable at $0.** The store sells nothing that affects gameplay.
- **A bought item can be switched on and off freely** in a wardrobe/garage menu, and the default look is always selectable.

### Store and billing plan for the launch set (T35 + T41 + T88)

- **Products:** Google Play Billing, **one-time non-consumable** in-app products, one product ID per item (for example `cos_c1_coat_ember`). No subscriptions, consumables or currency.
- **Grant flow:**
  - Grant only when the purchase state is PURCHASED. A PENDING purchase (for example a cash payment or a parent's approval) shows "pending" and grants nothing yet.
  - **Acknowledge** every purchase promptly. Play automatically refunds purchases that aren't acknowledged within 3 days.
- **Entitlements:**
  - Saved locally in the save file as a set of product IDs plus purchase tokens. Adding this needs a save-version step through T84 and Forge's migration.
  - **Restored from Play's purchase history** (a query of owned purchases) at every launch and from a "Restore purchases" button. Restore is idempotent: an entitlement is a set keyed by product ID, so restoring twice never grants twice.
- **T41, scoped to receipt validation only** (§8):
  - Verify the purchase signature against the app's Play public key, and check the token and product ID.
  - Acknowledge correctly, never double-grant on restore, and handle refunds.
  - Refund handling: if the owned-purchases query no longer returns an item (refunded or revoked), remove the entitlement and fall back to the free default look. Nothing else in the save changes.
  - Server-side validation through the Play Developer API and the voided-purchases feed needs a server. That is deferred with T34 and is **not** needed for an offline single-player game.
- **Parental clarity and refunds:**
  - The store is a menu the player opens. It never pops up, is never part of onboarding, and never appears mid-raid.
  - Each item shows a preview, the exact local price and "Cosmetic only — no gameplay effect".
  - Play's own purchase dialog handles authentication and parental purchase approval for supervised (Family Link) accounts.
  - A "Purchases & refunds" line links to Google Play's refund page.
  - There are no prices in fake currency.
- **Testing — DECIDED (Q10).** Kaleb: "Keep Play fully on hold and test billing with a fake stand-in until I publish".
  - Every billing test runs **only against the fake billing adapter**. It has the same interface as Play Billing, with scripted product details (prices), PURCHASED, PENDING, cancelled, error, refunded/revoked and owned-purchases (restore) responses, and a signature verifier fed test keys.
  - **No Play Console, no internal test track and no licence testers until Kaleb publishes.** Play is fully on hold (also "im not posting to google immediately").
  - Real-Play verification runs **post-publish** only (CS-P1).
  - Prices stay visible before every purchase, and the default look stays free.

### Acceptance tests (Warden)

| ID | Test | Pass |
|---|---|---|
| CS-A1 | Each of CS1–CS4 applied vs the default: compare every gameplay stat (speed, HP, damage, capacity, cargo, raid timings, prices) across a scripted 10-min run | Identical logs; only render materials differ |
| CS-A2 | The fake adapter's product details feed the store; the store screen shows each item's price before the purchase step | CS1 $1.99, CS2 $1.99, CS3 $2.99, CS4 $0.99 visible before buying; no countdown, "limited" label or random element anywhere in the store |
| CS-A3 | Fake adapter returns PURCHASED | Entitlement granted once; the adapter's acknowledge call recorded once |
| CS-A4 | Fake adapter: PENDING, then later PURCHASED | Nothing granted while pending; granted once on completion |
| CS-A5 | Fake adapter: cancelled / error | No grant, no crash, the store returns to browse |
| CS-A6 | Fake adapter owned-purchases query, run twice (at launch and from the Restore button) | Entitlement set unchanged; no duplicate grant |
| CS-A7 | Fake adapter: refund/revoke (the owned query no longer lists the item) | Entitlement removed; look falls back to the free default; rest of the save unchanged |
| CS-A8 | Fake adapter: bad signature against the test key / mismatched product ID | Rejected; no grant |
| CS-A9 | Save round-trip and migration from the previous SAVE_VERSION, with fake-granted entitlements | Entitlements persist; older saves load with an empty set |
| CS-A10 | World 1 $0 run (T63) with the store never opened | Every level and gameplay item is reachable |
| CS-A11 | The free default 18617 look is selectable at all times, and CS1–CS4 toggle on and off (fake-granted) | Passes on the Fold7 cover and inner screens (sideloaded APK) |
| CS-A12 | Fake adapter, an unknown product ID or an empty catalog | The store lists only CS1–CS4 and doesn't crash; no grant for unknown IDs |
| CS-P1 *(post-publish only, after Kaleb publishes)* | Real Play Billing purchase, refund and restore on a Play-installed build | Same results as CS-A3, A6 and A7 |

*Superseded 2026-11-30:* Kaleb's earlier "No cosmetics at launch" (T34/T36/T40 plain post-launch) is kept for the record and now applies only to everything outside the T88 set.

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

The truck rulings still apply: at 0 HP the truck is rebought at L1 for 24 wood + 16 stone, and a damaged truck is repaired by damage. **Free repair: DECIDED NO.** Every repair costs ceil(0.35 × level price × missing/max HP) in wood and stone, tools and the truck included; there is no free threshold for small damage. (Kaleb's earlier "Repairs cost wood and stone by damage, free for small damage" is superseded on the free part.) The pinned 10x50 contract still lists VC01/VC02 as unresolved, because it is hash-pinned by T12 and isn't edited here. **This document is the decision record.**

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

## 7. T35 store and billing at launch — Kaleb: "Keep the store and billing in launch"; resolved by "Allow a few priced cosmetics at launch after all"

T35 stays in launch. *(Background: this section was written when Kaleb had said "No cosmetics at launch"; that has since been revised, see the resolution at the end of this section.)* Under the pledge, the store may only sell **clearly priced cosmetics**; there are no ads (rewarded ads ruled out by Kaleb, Dec 1). It may not sell energy, loot boxes or gacha, or sell pay-to-progress items (resources, skips, boosts, levels, VIP power). **Tension (historical, from when cosmetics were still off the launch list):** with no cosmetics at launch, the store had almost nothing pledge-compliant to sell. A no-gameplay-effect supporter pack was a candidate; a "no ad prompts" option is mooted because there are no ads. **A second tension:** with Play on hold, Google Play Billing can't be tested end to end on a sideloaded APK; it needs a Play-distributed build (internal testing or later). So T35 can be built and unit-tested, but live purchase testing waits on Kaleb's Play decision. → **Q4, answered:** "Allow a few priced cosmetics at launch after all". The store sells the T88 set (§1, CS1–CS4), and billing is tested on the fake adapter until Kaleb publishes (Q10).

## 8. T41 anti-cheat at launch — Recommendation: scope down to receipt validation

Havenline's World 1 is offline and single-player, with no leaderboards, trading or PvP, and T34's server-authoritative premium economy is post-launch. Cheating only hurts the cheater, so full anti-cheat isn't needed at launch. **Recommendation:**
- Scope T41 at launch to **purchase integrity only**: verify the Play Billing purchase signature and token, acknowledge or consume correctly, keep entitlements idempotent so a restore can't grant twice, and recover safely from refunds.
- Tolerate save edits without punishing them, and keep the T84 save suite's checks.
- Defer economy-security, server and anomaly work to post-launch with T34.
- With Q4 answered (a few priced cosmetics at launch), T41's receipt work ships at launch with T35 and T88. Acceptance tests CS-A3 to CS-A9 (fake adapter) are in §1.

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

## 10. World 1 by Dec 31 — Decided (Q8): signed Fold7 build with L1–50 playable, some systems basic; 4K/60 certified in a later build (decided)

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
  - Won't fit at today's pace (full scope): band L31–40, and L41–50 with the post-L50 loop. These become At risk with basic allowed (below).
  - **Later build, not a cut:** 4K/60 certification (T68/T69). Kaleb: "Dec 31 counts as World 1 done; certify 4K/60 in a later build".
  - The full table is in [the schedule](WORLD1_SCHEDULE_2026-11-30.md#capacity-reality-added-2026-11-30-from-forges-input-via-alfred).
- **No Kaleb ruling is cut by default.** 4K ("4k need to be part of launch"), the store ("Keep the store and billing in launch"), a few priced cosmetics ("Allow a few priced cosmetics at launch after all") and the looping sandbox stay in. Any reduction is an option for Kaleb, never a default. Kaleb has since chosen to certify 4K/60 in a later build ("Dec 31 counts as World 1 done; certify 4K/60 in a later build"). This is a timing change, not a cut.
- "What must be true", the ranked risks and the accelerated $0 balance-sim plan are in [the schedule](WORLD1_SCHEDULE_2026-11-30.md#what-must-be-true-to-hit-dec-31). Q5–Q7 apply to whichever target Kaleb picks in Q8.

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


## 11. Look reference targets — Decided by Kaleb (relayed via Alfred, 2026-11-30)

- **Character 1.** Kaleb: "Character 1 is the Nov 26 bright blue 18617 look with belt and hip pouch" (1.90 m). This is the free default look, and the CS1/CS2 colorways recolor only its cloth. The design README describes it as a royal-blue winter jacket, orange trim, cream shearling, navy scarf and right hip pouch. Files:
  - Owner source and selected turnaround, on branch `art/character-1-2026-11-26`, pinned at commit `74817145ed7be6e8b9aef7eab1369d1e70112a64`:
    - `Docs/Design/CharacterTurnarounds/2026-11-26/character-1-design-18617/sources/18617-original.jpg`
    - `Docs/Design/CharacterTurnarounds/2026-11-26/character-1-design-18617/selected/character-1-cardinal.png`
    - `Docs/Design/CharacterTurnarounds/2026-11-26/character-1-design-18617/selected/character-1-oblique.png`
    - `README.md` (the same folder)
  - The same image, copied into QA on `alfred/t10-0108-save-regress-2026-11-30` @301f835a: `Docs/QA/Character-1-Fidelity-2026-11-26/References/18617-original.jpg`. The pin list is in `Docs/QA/Beta-T06-Character1-2026-11-28/Character-reference.json`.
- **Character 1 (pointer).** The target is `18617-original.jpg` (sha256 `d73c3860d5aca2cdf92a7c337c9a720acdda477c08f5b54dd1695dd7f312447c`) at **1.90 m adult proportions**, the approved adaptation of its chibi silhouette. The upcoming reference-freeze PR pins it by sha256. The same bytes are in two places:
  - `Docs/QA/Character-1-Fidelity-2026-11-26/References/18617-original.jpg` on `alfred/c1-coatA-handfix-2026-11-30`
  - `Docs/Design/CharacterTurnarounds/2026-11-26/character-1-design-18617/sources/18617-original.jpg`, added in c983e2fe (on `art/character-1-2026-11-26`)
- **Survivors C2–C4 — DECIDED.** Kaleb (answer card): "Nov 27 Meshy faces and outfits, built tall" (relayed by Alfred as "Use the Nov 27 Meshy faces and outfits but build characters 2-4 tall"). This combines with his earlier "the tall characters 2-4 is what i want just without the backpacks".
  - **Face, hair and outfit** come from the Nov 27 Meshy fronts on `alfred/t10-0108-save-regress-2026-11-30` @301f835a:
    - C2: `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C2/front.png`, sha256 `f5169be8a00dc9a298d46f7497a3d5778ba9fab871217d16cacb1774754296fa`
    - C3: `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C3/front.png`, sha256 `f36afabcd187ca4091f3900f0802a12cb1a81cdfc9ec979a62d0cf4575d88b4d`
    - C4: `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/C4/front.png`, sha256 `c99c4c3e4aeefdae9a96a8967a1c83c629a4a45282b0d834b37b183cc15afab6`
    - Combined sheet: `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/Derived-roster-fronts.png`, sha256 `942d9c96a1babf240ef50c939ea1c090c829055af138e8609a8178b260f6460b`
    - Each front's sha256 matches its `input_sha256` in `Docs/QA/Camp-Field-2026-11-27/References/Owner-identity/Meshy/Generation-receipt.json`.
  - **Built at 1.90 m adult proportions, the same as Character 1, on the Coat A rig/hand template.** Height is measured to the top of the hair, and hats may go above it. Kaleb: "1.90 m, same as Character 1" (relayed as "Make survivors 2-4 1.90 m, same as Character 1"), which supersedes the earlier 1.75 m. The fronts are not a proportion target.
  - **No backpacks**, including the wood/stone carry pack worn in the field.
  - **The Nov 24 sheets** (`Docs/Design/CharacterTurnarounds/2026-11-24/reference-style-01/selected/character-2/3/4-*` on main) are proportion context only, not the target.
  - The Meshy `.glb` files in that folder are model binaries. Per Kaleb's security rule, they are cited, not copied into the public repo.
- **Tools.** Kaleb: "Yes, make the attack tools the same size as the carried tools". The axe is **0.85 m at uniform S 0.446644** and the pickaxe is **0.98 m at uniform S 0.515017**, everywhere: hand, back and orbit/attack. The hit anchors are in model space, so reach doesn't change. The spec is `Docs/Design/tool-lengths-2026-11-30.md` on `compass/tool-lengths-2026-11-30` @be2221bf. The orbit-only alternative in that spec (0.7466 / 0.8375) is now withdrawn.
- **Reference videos and lock:** `Docs/Design/ReferenceVideoLock/REFERENCE_VIDEO_LOCK.md` (on main and on 301f835a), plus the locked sequences in `Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/` (`A-fishing-upgrade.mp4`, `B-axe-upgrade.mp4`, `B-camp-purchase.mp4`) on 301f835a. See also the schedule's Visual target list.

## Open questions for Kaleb

Q1–Q3 were answered on 2026-11-30 (quoted in §3 and §4).

- **Q4 — answered by Kaleb: "Allow a few priced cosmetics at launch after all".** The hidden-store option below is withdrawn. The cosmetics list and the store/billing plan are in §1. Original question, kept for the record: **Launch store with no cosmetics (T35):** What should the store offer at launch? (a) Build and test the store and billing, but keep it hidden until cosmetics ship *(recommended)*; (b) one "Supporter pack" tip with no gameplay effect; (c) a "no ad prompts" option (only if opt-in rewarded ads ship; rewarded ads ruled out by Kaleb, Dec 1); (d) allow a few priced cosmetics at launch after all.
- **Q8 — DECIDED.** Kaleb: "Keep Dec 31 for a signed Fold7 build with L1-50 playable; some systems ship basic, polish and 4K certification follow". The Dec 31 bands M0–M6 are the active plan, and "basic" is defined in §10. *(Original options (a)–(d) kept for the record. Kaleb picked (a); Compass had recommended (d).)*
  - Original question: **Q8 — What should "World 1 done" mean, given Forge's estimate?** (Forge estimates about 1 engineer-year, which at today's pace lands around late April 2027 at the midpoint, not Dec 31.)
    - (a) Keep Dec 31 as the target for a signed Fold7 build with L1–50 playable. Some systems ship basic (simple level templates, simple loop scaling), and polish and 4K certification follow.
    - (b) Make Dec 31 a "World 1 L1–20 complete" milestone on your Fold7. Full L1–50 moves to the Feb 12 fallback, which is still below Forge's estimate and at risk.
    - (c) Keep Dec 31 for L1–50 and drop specific features that you name. The store, cosmetics, 4K and the looping sandbox stay in unless you name them.
    - (d) Move "done" to a realistic date from capacity, about Thu 2027-04-29 (range late Feb to early Aug 2027), and keep Dec 31 as a Fold7 checkpoint for L1–20.
    - *Recommended: (d).* It is the only option that keeps every ruling you've made (4K, the store, a few cosmetics, all 50 levels, the looping sandbox) without asking the team to hit a date the numbers don't support. Dec 31 stays a real challenge milestone for L1–20.
- **Q5 — DECIDED.** Kaleb: "Yes, sims plus my Fold7 spot checks; full human no-spend runs continue afterward". *(Original: **Q5 — Pacing proof (for whichever "done" date you pick in Q8):** Is it OK if the 24–36 h $0 pacing is proven by automated balance sims plus your Fold7 spot checks, with full human $0 playthroughs continuing afterwards as data-only tuning? (a) Yes. (b) No, a full human $0 run must finish before "done". *Recommended: (a). Answer (b) adds roughly a week of play time before "done".*)*
- **Q6 / 4K — DECIDED.** Kaleb: "Dec 31 counts as World 1 done; certify 4K/60 in a later build". *Superseded history:* Kaleb first answered Q6 "Slip done until 4K/60 passes", which conflicted with Q8, and the quote above resolves it. *(Original: **Q6 — If native 4K/60 isn't certified by the "done" date you pick in Q8:** (a) Slip "done" until 4K passes. (b) Count World 1 done and certify 4K in a follow-up build. *Recommended: (a), since 4K is part of launch per your ruling.*)*
- **Q7 — DECIDED.** Kaleb: "Fold7 checks on Dec 11, 15, 21, 23 and 28-30". *(Original: **Q7 — Fold7 checks over the holidays:** Which days can you check builds on your Fold7 in December? (a) Dec 11, 15, 21, 23 and Dec 28–30 as planned. (b) Fewer, combining the late-December checks into one check on Mon Dec 28. *Recommended: (a). Under Q8 (b) or (d), the December checks cover L1–20.*)*
- **Q9 — DECIDED.** Kaleb: "Ship the Ember and Spruce coats at $1.99, Aurora truck paint at $2.99 and Aurora garage paint at $0.99, no campfire flame". T88 = CS1–CS4.
- **Q10 — DECIDED.** Kaleb: "Keep Play fully on hold and test billing with a fake stand-in until I publish". Billing tests run on the fake adapter only, and real-Play verification (CS-P1) is post-publish.
