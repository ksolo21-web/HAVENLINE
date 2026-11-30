# T85 — World 1 economy model (L1–50 + post-L50 loop) and economy sim

Owner: Compass (game design). Status: **proposal for review**, docs and data only, no engine code. Warden: acceptance tests are in §8.
Code read: `HavenlineLevel1/` at `origin/alfred/t10-0108-save-regress-2026-11-30` @ `301f835a` (0.10.8). Branch: `compass/t85-economy-2026-11-30` from `main` @ `172d3b56`.

Files:
- `sim/economy_sim.py`: pure Python 3 stdlib. The default run takes about 8 s and the full acceptance run about 25 s.
- `sim/economy_w1.json`: every input. Each value is tagged as **CODE** (file:line), **RULE** (a Kaleb ruling) or **PROPOSED** (Compass tuning).
- `sim/economy_w1_levels.csv`: the per-level table the sim derives. It is the same data as the workbook's "Economy W1" sheet.

## 1. Rulings honoured (Kaleb, verbatim where quoted)

- **World 1 is a looping sandbox.** "its a looping sandbox. the user can just keep playing. more customer demands and challenges and raids. the road to level 50 for the user will be a hard fought battle and take a while". There is no finale, and the post-L50 run (§5) keeps generating demands and raids.
- **Player-first.**
  - No energy walls, loot boxes, gacha or forced ads.
  - The store sells cosmetics only (T88).
  - **No number in this model depends on spending.** The sim has no purchase input at all, so World 1 is completable at $0 by construction.
- **Repairs.** "Repairs cost wood and stone by damage, free for small damage".
  - Formula: `ceil(0.35 × level price × missing/max)`, and free when 10% or less of max HP is missing.
  - Destroyed equipment is rebought at Level 1 prices: hearth 20w; cooker 12w+8s; saw 14w+6s; drill 10w+12s; tower 12w+10s; truck 24w+16s.
  - Gates and fences are repair-only, at wood `ceil(missing/4)` + stone `ceil(missing/12)` (field_raid_director.gd:86-87).
- **No World 1 raid before the watchtower has been built once.** This is the reconcile doc's "World 1 raid gate". Today's code still arms the raid clock when the tower offer opens (field_raid_wave.gd:105), so the gate needs a Forge change that is already specced in the reconcile doc, item 6.
- **Tower ladder L1–5** comes from the workbook's Tower ladder sheet.
- **Survivors heal at the hearth** at +3 HP/s, capped at 18 (field_opening.gd:27-28; field_crew.gd:7). The economy sim doesn't model survivor HP loss, so healing costs no resources.
- **Q5:** "Yes, sims plus my Fold7 spot checks; full human no-spend runs continue afterward". This sim is the "sims" half of that answer.

## 2. Targets (all PROPOSED by Compass, not owner-approved)

| Target | Value | Status after tuning |
|---|---|---|
| Active play to L50 at $0 | 24–36 h | kept |
| L1–10 | 2–3 h | kept |
| L11–20 | 3–5 h | kept |
| L21–30 | 5–7 h | kept |
| L31–40 | 6–9 h | **changed to 6–7.5 h** (see §6) |
| L41–50 | 8–12 h | **changed to 6.5–7.5 h** (see §6) |
| Max time between level-ups | ~45 min (p90, every level) | kept |
| Max pure repeat gathering | 20 min (no build paid, no demand served, no raid) | kept |
| Any level vs its modelled time | ≤ 2× | kept |
| Raids after the tower is built | 1.1–1.5 per hour | kept (raid timer re-tuned, §6) |
| Average raid repair | ≤ 10–15% of the band's hourly wood+stone income | kept |
| One rebuy (worst case: truck 24w+16s) | ≤ 20–30 min of band income | kept |
| A failed raid | costs ≤ 1 level of progress | kept |
| Post-L50 | demands and raids scale slowly, and repairs stay affordable (≤ 15% of income) | kept |

## 3. The model

Units are **bundles** (1 bundle = 10 raw units, field_progression.gd:114) and **active seconds**. The sim steps every 10 s and plays one modelled player.

**Income (faucets).**
- **Hand gathering**, derived from code:
  - Fell time = `max(3 strikes × 0.32 s cooldown, 3 × lap(n)/n)`, where `lap(n) = 1/lerp(1/0.89, 1/0.60, (n−1)/9)` (weapon_orbit.gd:10-12, :119-120).
  - Wood: 3 b per tree. Stone: 6 b per rock.
  - Each source also carries a **proposed** walk, carry and deposit overhead: wood 9 s, stone 12 s.
  - Result:
    - 1 axe: wood 15.4 b/min, stone 24.5 b/min.
    - 3 axes or more: 18.1 / 27.8 b/min.
    - With the truck (proposed ×1.5): 27.1 / 41.7 b/min.
- **Meat:** proposed 5.5 b/min. A stag gives 4 b and returns after 36 s (field_wildlife.gd:10; field_harvest_yields.gd:6), plus about 8 s of walking.
- **Survivors:** proposed 2.2 b/min passive each, split 45% wood, 35% stone, 20% meat.
- **Unlock schedule** (proposed):
  - Axes: 3 at L1, 5 at L4, 7 at L8, 9 at L12. Prices come from the axe-ladder offers, field_progression.gd:13-18.
  - Survivors: 1 → 6 at L1, 6, 14, 22, 30 and 38.
  - Conveyors at L7 and L9 (code prices).
  - Garage and truck at L10 (code prices).
  - Tower L2–L5 at L15, 25, 35 and 45 (ladder prices).

**Sinks.**
- **Level bills.**
  - L1 is the real 0.10.8 Level 1: all 11 offers that `ready_to_continue` needs (field_settlement.gd:229-235) plus the survivor plot. That is **128 wood, 64 stone and 9 meat**.
  - L2–50 is a **time-budget bill**. The design knob is `minutes(L)`. The sim derives each level's bill from it:
    - It scales the bill until the deterministic model spends `minutes(L)` on that level.
    - The bill is split 48% wood, 37% stone and 15% meat.
    - It is paid as 2, 3 or 4 build items. The count rises at L11 and L31, and each payment is an objective that resets the repeat-gathering clock.
  - The `minutes(L)` curve: 12 → 18 min over L2–10, 20 → 29 over L11–20, 31 → 38.5 over L21–30, 39 → 40 over L31–40, and 40 → 40.5 over L41–50.
- **Customer demands.**
  - Count per level: L1 needs 1 (code: `served > 0`). L2+ needs `2 + floor(L/3)`.
  - Goods per demand: `1 + floor(L/12)`.
  - Each good costs 1 raw bundle through the saw, drill or cooker (field_settlement.gd:18 cycles).
  - Demands arrive every 70 s (proposed), and the counter holds 3 at once (field_counter.gd:16).
  - Service takes 18 s + 2.5 s per good (proposed).
  - Cash at code prices (meal 1, planks 2, blocks 2; field_market.gd:7) is tallied, but it has no sink in 0.10.8 (TBD-F7).
- **Repairs and rebuys:** exactly as in the §1 rulings. "Level price" is the L1 price for every item except the tower, which uses its ladder level price (TBD-F8).
- **Fuel:** 0. There is no fuel burn in 0.10.8 (TBD-F6).

**Raids.**
- **Clock (code):** first warning 1200 s after the tower is built, then a 300 s warning, then an attack of up to 105 s. A failed raid waits 3300 s.
- **Repeat gap:** code 2400–3300 s; **proposed 2100–3000 s** (§6).
- **Unattended trigger:** the code only fires a raid once the player is 24 m or more from camp (field_raid_wave.gd:28-36). The sim models this as an exponential wait with a mean of 90 s (proposed).
- **Wolf count (code):** 3 wolves in the first raid, then 4 (field_raid_wave.gd:7, :91). The first wolf in every raid is an alpha (field_raid_wave.gd:95).
- **Proposed scaling:**
  - +1 wolf from L21, then +1 every 10 levels, up to 7 wolves in World 1.
  - Post-L50: +1 wolf every 4 h, up to 9.
- **Wolves and bites:** wolf HP 3, alpha 8. Bites do 2 and 4, doubled against sites (field_enemy.gd:8-11; field_raid_wave.gd:305).
- **Site HP:** gate 26, fence 30, hearth 36, cooker 28, saw 24, drill 30, tower 34 (field_raid_director.gd:11-16). Truck 80 (field_snow_truck.gd:20).
- **Defence:**
  - Tower damage ÷ interval from the ladder × 0.6 uptime.
  - The player 50% of the time, at 0.2 dps per orbit tool.
  - Truck blades 50% of the time at 3 dps (VC02: blades can cut raiding wolves).
  - Survivors at 0.3 dps each.
- **Bites (proposed):** wolves land on the wall after 2.5 s and bite every 2.0 s ±25%. 70% of site damage goes to the entrance gate and the rest to random owned equipment.
- **Failed raid:** a site at 0 HP marks the raid failed (field_raid_director.gd:72-73).

**Failed-raid scenario** (`--failed-raid L`): the raid lands early in level L. The gate drops to 0, and the hearth, tower, cooker and truck are all destroyed and rebought at L1. This deliberately stacks more destruction than the code can produce in one raid.

**Post-L50 loop** (`--post-l50 H`):
- No level bill.
- 30 demands per hour, with goods per demand +1 every 5 h.
- Raids scale as above.

## 4. Sources table

| Value | Number | Status | Source |
|---|---|---|---|
| Bundle size | 10 units | CODE | field_progression.gd:114 |
| Wood / stone yield per source | 3 / 6 b | CODE | field_harvest_yields.gd:4 |
| Meat: wolf / stag / alpha | 2 / 4 / 5 b | CODE | field_harvest_yields.gd:5-7 |
| Strikes to fell a tree or break a rock | 3 | CODE | resource_tree.gd:110; resource_rock.gd:90 |
| Contact cooldown | 0.32 s | CODE | resource_tree.gd:12; resource_rock.gd:9 |
| Regrow | 5.0 s | CODE | resource_tree.gd:14; mining_resources.gd:4 |
| Orbit lap: 1 tool / 10 tools | 0.89 / 0.60 s | CODE | weapon_orbit.gd:10-12, :119-120 |
| Stag return | 36 s | CODE | field_wildlife.gd:10 |
| Saw / drill / cooker cycle | 1.45 / 1.45 / 1.65 s | CODE | field_settlement.gd:18 |
| Counter capacity / exchange | 3 / 0.88 s | CODE | field_counter.gd:16, :20 |
| Cash prices: meal / planks / blocks | 1 / 2 / 2 | CODE | field_market.gd:7 |
| L1 offers (11) and later offers | see JSON | CODE | field_progression.gd:13-18, :118-129 |
| L1 exit condition | the 11 offers plus served, processed, owl and rescue | CODE | field_settlement.gd:229-235 |
| Level system beyond L2 | none (L1 → L2 preview only) | CODE gap | field_settlement_loop.gd:391-394 → TBD-F2 |
| Customer order size | 1 meal; 2 on every 3rd order once served ≥ 8 | CODE | field_settlement_loop.gd:266-267 |
| Survivor recruit | 8 wood | CODE | field_progression.gd:116 |
| Raid timers | 1200 / 300 / 105 / 2400–3300 / 3300 s | CODE | field_raid_director.gd:4-9 |
| Raid size | 3 wolves, then 4; first wolf is an alpha | CODE | field_raid_wave.gd:7, :91, :95 |
| Wolf and alpha HP / bite | 3 and 8 / 2 and 4 | CODE | field_enemy.gd:8-11 |
| Site damage multiplier | ×2 | CODE | field_raid_wave.gd:305 |
| Site max HP | gate 26 … tower 34 | CODE | field_raid_director.gd:11-16 |
| Truck max HP | 80 | CODE | field_snow_truck.gd:20 |
| Hearth heal | 3 HP/s | CODE | field_opening.gd:27-28 |
| Repair formula and free threshold | 0.35 / 10% | RULE (numbers are Compass tuning) | t11-vs-t10-reconcile.md row 22 |
| L1 rebuy prices | see §1 | RULE | reconcile row 22 |
| Gate and fence repair | ceil(m/4) w + ceil(m/12) s | CODE + RULE | field_raid_director.gd:86-87 |
| Tower ladder L1–5 | 3/1.65 … 4/1.00 | RULE (L1 approved, L2–5 proposed) | workbook Tower ladder; reconcile row 23 |
| Gather overhead per source | 9 s wood, 12 s stone | PROPOSED | TBD-F1 |
| Meat hand rate | 5.5 b/min | PROPOSED | TBD-F11 |
| Truck gather multiplier | ×1.5 | PROPOSED | TBD-F1 |
| Survivor passive yield | 2.2 b/min | PROPOSED | TBD-F5 |
| Unlock schedule | §3 | PROPOSED | feeds T11/COM-2 (paused) |
| minutes(L) curve, bill split, item counts | §3 | PROPOSED | this doc |
| Demand count, size, arrival, service | §3 | PROPOSED | TBD-F9 |
| Raid defence and bite parameters | §3 | PROPOSED | TBD-F3, TBD-F4 |
| Raid repeat gap | 2100–3000 s | PROPOSED (code 2400–3300) | §6 |
| Wolves above 4 (L21+, post-L50) | 5 → 7, then 9 | PROPOSED (code WAVE_LIMIT 4) | §6 |
| Fuel sink | 0 | CODE (no burn exists) | TBD-F6 |

## 5. Results

From `python3 sim/economy_sim.py --failed-raid 25 --post-l50 10` (200 runs, seed 8501). All times are active play.

| Band | p50 | p90 | Model | Target |
|---|---|---|---|---|
| L1–10 | 2.49 h | 2.49 h | 2.47 h | 2–3 h |
| L11–20 | 4.09 h | 4.10 h | 4.08 h | 3–5 h |
| L21–30 | 5.79 h | 5.81 h | 5.79 h | 5–7 h |
| L31–40 | 6.59 h | 6.59 h | 6.58 h | 6–7.5 h |
| L41–50 | 6.70 h | 6.71 h | 6.69 h | 6.5–7.5 h |
| **L1–50** | **25.66 h** | **25.68 h** | 25.62 h | 24–36 h |

**Per level (p50 / p90 minutes):**
- L1 14/14 · L5 14/15 · L10 18/19 · L15 24/25 · L20 29/29 · L25 35/35
- L30 39/39 · L35 40/40 · L40 41/41 · L45 41/41 · L50 40/41
- Every level is in `--levels-csv` and the workbook.

**Checks (all PASS):**
- **G1:** worst level-up gap p90 is 41.3 min (L48), against a 45 min limit.
- **G2:** the longest pure-gathering stretch is 11.0 min at p90 (11.2 min worst), against a 20 min limit.
- **G3:** the worst level-to-model ratio is 1.19, against 2.0.
- **R0:** no raid fired before tower + 1200 s, in any run.
- **R1:** raids per hour after the tower: p10 1.18, p50 1.22, p90 1.25.
- **R2:** the average raid repair is 1.2% of hourly income in L1–10 and 0.3–0.4% after that.
- **R3:** a truck rebuy takes 2.8 min of income in L1–10 and 1.7 min in L41–50.
- **R4:** a worst-case failed raid at L25 costs 8.8 min at p90, which is 0.25 of a level. The sweep at L5, L12, L40 and L50 gives 0.22–0.31 of a level.
- **P1:** post-L50 repairs and rebuys are 0.4% of income at p90.
- **P2:** the post-L50 loop keeps going: 1.20 raids/h and 30 demands/h.
- **Natural failure rate:** 2.5% of raids fail without the scenario forcing it.

**Skill spread.** `--skill-sd 0.10` gives each run a ±10% lognormal gathering-skill factor. It still PASSES: L1–50 is 25.8 h at p50 and 27.6 h at p90, and the worst G1 p90 is 43.5 min. At sd 0.15 or more, G1 starts to fail in L41–50 (see §7).

## 6. Tuning log (what changed, and why)

1. **Bills became a time budget.** A geometric bill curve (+5.45% per level) gave a 15.7 h total and bands that were too short. Bills are now derived from the `minutes(L)` curve, with 8 calibration passes against the deterministic model.
2. **L31–40 and L41–50 bands: 6–9 h → 6–7.5 h, and 8–12 h → 6.5–7.5 h.** 8–12 h over 10 levels means 48–72 min per level, which can't coexist with the ≤ 45 min level-up guard; neither can a 9 h L31–40. I kept the stricter, player-first guard and the 24–36 h total; the result is 25.7 h. "Hard fought" in L31–50 comes from bigger raids (+1 wolf at L21, L31 and L41), bigger demands (up to 5 goods each, 18 demands at L50) and four build items per level, not from longer levels. **This is a decision for Kaleb (D1).**
3. **Late `minutes(L)` was lowered: L41–50 from 42 to 40–40.5 min.** At 42 min, `--skill-sd 0.10` gave a G1 p90 of 45.3 min, a FAIL. At 40.5 it is 43.5 min.
4. **Raid repeat gap: 2400–3300 s → 2100–3000 s (proposed code change).** With the code gap, the 300 s warning, the 105 s attack and the unattended wait, raids come 1.10/h at p50 and p10, right on the lower edge (the sim marks R1 FAIL). With 2100–3000 s it is 1.22/h. **This is a decision for Kaleb (D2)**, because Alfred's brief quotes 2400–3300 s.
5. **Raid defence was weakened from the first guess.** The first guess (tower uptime 0.8, player present 60%, approach 6 s) let no bite land, so raids cost 0.0%. Now: uptime 0.6, player present 50%, approach 2.5 s, player 0.2 dps per tool. These remain proposals until TBD-F3 and TBD-F4 are measured.

## 7. Risks and findings

- **Raids are cheap in resources.**
  - L1 rebuy prices are flat, and only the tower has item levels, so repairs settle at 0.3–1.2% of income. A worst-case wipe costs about a quarter of a level.
  - That is well inside the guards, but raids then pressure through **time and defence**, not the economy.
  - When COM-2 (T11 item levels) resumes, "level price" grows with item level, and R2 should be re-run. Optional **D3**: add a lower bound (for example, an average raid costs ≥ 2% in L31–50) so raids stay meaningful.
- **Axe upgrades past 3 don't speed up gathering.** With 3 or more tools the 0.32 s per-source contact cooldown (resource_tree.gd:12) is the limit, so 5, 7 and 9 axes give the same 18.1 b/min of wood. Upgrades 5–9 only help in combat. Either accept that, or have Forge scale the cooldown (or yield per strike) with the tool count. The sim would show the effect.
- **Player-skill spread.** The model player is average. At `--skill-sd 0.15`, slower players exceed 45 min per level in L41–50. Kaleb's Fold7 checks (Dec 11, 15, 21, 23, 28–30) should time real levels against the per-level model minutes.
- **Low variance.** Without skill spread, p90 ≈ p50, because economy variance only comes from raids. Real variance needs the TBD-F1 telemetry.
- **Cash has no sink** in 0.10.8. If cash later buys anything that speeds progress, the model must count it as income (TBD-F7). Under the pledge it must never be purchasable.
- **The level system doesn't exist yet past L2 (TBD-F2).** This model is the spec for its data.
- **Post-L50 stockpiles grow without limit**, because there is no bill after L50. That is harmless but makes repairs trivially affordable. Sandbox projects (T11/COM-2) can add an optional sink later; it must never be a gate.

**TBDs Forge must expose:**
- **TBD-F1:** gather telemetry, i.e. live tree and rock counts and the average walk, carry and deposit seconds per source, by region. Log it from field_forest.gd / field_lifecycle.gd streaming plus the deposit events.
- **TBD-F2:** a level-data table for L2–50 (bills, demand counts and sizes, unlocks). Today there is only `enter_next_level` at field_settlement_loop.gd:391-394. The format is `sim/economy_w1_levels.csv`.
- **TBD-F3:** wolf bite cadence against structures, as a named constant. Today it is implicit in field_enemy.gd strike timing.
- **TBD-F4:** tower uptime and targeting during raids, and how often the player is in camp when a raid lands (unattended rule, field_raid_wave.gd:28-36).
- **TBD-F5:** survivor field yield per minute (FIELD_SHIFT_SECONDS 38 and WORK_WAIT_BUNDLES 12, field_survivor.gd:83-84).
- **TBD-F6:** fuel burn. There is none in code; confirm that is intended.
- **TBD-F7:** a cash sink, or an explicit "score only".
- **TBD-F8:** equipment item levels and their prices (COM-2, paused).
- **TBD-F9:** customer arrival interval and demand size for L2+.
- **TBD-F10:** survivor cap and recruit cadence.
- **TBD-F11:** measured meat rate (stag plus wolves).

## 8. Acceptance tests (Warden)

Run from the repo root with Python ≥ 3.8 and no packages. "Expected" lines must match exactly. The numbers can move only if `sim/economy_w1.json` changes, and every change to it must re-run these tests.

| # | Command | Expected |
|---|---|---|
| E1 | `python3 sim/economy_sim.py --failed-raid 25 --post-l50 10` | exit 0; 16 lines start with `PASS`, 0 with `FAIL`; last line `RESULT: PASS`; `L1-50` p50 between 24 and 36 (recorded 25.66). Finishes in < 60 s. |
| E2 | `python3 sim/economy_sim.py` | exit 0; `RESULT: PASS`; finishes in < 20 s (recorded ~8 s) |
| E3 | `python3 sim/economy_sim.py --skill-sd 0.10` | exit 0; `RESULT: PASS` |
| E4 | `for L in 5 12 40 50; do python3 sim/economy_sim.py --runs 60 --failed-raid $L; done` | every run exit 0, with an `R4 … PASS` line |
| E5 | Run E2 twice and `diff` the output | identical (seeded and deterministic) |
| E6 (negative) | `python3 sim/economy_sim.py --runs 100 --set proposed.raid.repeat_min_s=2400 --set proposed.raid.repeat_max_s=3300` | exit 1; `FAIL  R1` (shows the raid-rate guard works and why the gap was re-tuned) |
| E7 (negative) | `python3 sim/economy_sim.py --runs 50 --set targets.max_levelup_gap_min=30` | exit 1; `FAIL  G1` |
| E8 | `python3 sim/economy_sim.py --runs 20 --levels-csv /tmp/l.csv && diff <(cut -d, -f1-13 /tmp/l.csv) <(cut -d, -f1-13 sim/economy_w1_levels.csv)` | no diff. The checked-in level table matches the data file. |
| E9 (pledge) | `grep -ci -E "purchase\|iap\|gem\|premium\|price_usd" sim/economy_w1.json` | `0`. No spend input exists. |

## 9. Decisions for Kaleb

- **D1 — Late bands vs the 45-minute level-up guard.**
  - (a) Keep the guard: L31–40 is 6–7.5 h and L41–50 is 6.5–7.5 h, for about 26 h total. **Recommended.**
  - (b) Keep 8–12 h for L41–50 and allow up to about 75 min between level-ups there, for about 30 h total.
- **D2 — Raid gap.**
  - (a) 2100–3000 s for about 1.2 raids/h. **Recommended.**
  - (b) Keep 2400–3300 s and accept about 1.1/h, on the edge of the target.
- **D3 (optional) — Make raids bite harder in resources once item levels exist.**
  - (a) Later, with COM-2. **Recommended.**
  - (b) Now, via bigger raids.
