# T85 — World 1 economy model (L1–50 + post-L50 loop) and economy sim

Owner: Compass (game design). Status: **proposal for review**, docs and data only, no engine code. Warden: acceptance tests are in §8.

**Rev 2 (2026-11-30, after Kaleb's D1–D3).** Verified on his answer card in Alfred's chat:
- **D1 "Longer":** option (b). L41–50 levels run up to about 75 min each, for 30 h or more to L50. L1–10 and the FTUE are unchanged.
- **D2 "Raids every 35-50 min":** the raid gap is 2100–3000 s.
- **D3 "both A and B":** (A) raids are bigger now, scaled by band (§3); (B) later raids hurt more through equipment levels, spec'd as a hook in §3a with TBD values until T11 resumes.

Earlier softeners stay proposals only, not approved: the free-repair threshold, the 3300 s failed wait, the 3-wolf first raid and the 90 s unattended-wait model.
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
| Active play to L50 at $0 | 24–36 h (rev 1) | replaced by D1: ≥ 30 h |
| L1–10 | 2–3 h | kept |
| L11–20 | 3–5 h | kept |
| L21–30 | 5–7 h | kept |
| L31–40 | 6–9 h | restored by D1 (rev 1 had narrowed it to 6–7.5 h) |
| L41–50 | 8–12 h | restored by D1 (rev 1 had narrowed it to 6.5–7.5 h) |
| Total to L50 | **≥ 30 h** (sim window 30–40 h) | D1, new in rev 2 |
| Max time between level-ups | 45 min p90 in L1–40; **75 min p90 in L41–50** | D1, new in rev 2 |
| Raid gap (quiet phase) | **2100–3000 s** | D2, new guard R5 |
| Raid size | grows by band and never shrinks; L31–50 raids hit harder than L11–30 | D3(A), new guard R6 |
| No camp wipe | no natural raid destroys hearth+tower together, or every owned machine | new guard W1 |
| Recovery at $0 | the camp is fully repaired or rebought within 30 min of any raid | new guard W2 |
| Failed raids | ≤ 25% in every band | new guard W3 (proposal) |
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
  - The `minutes(L)` curve (rev 2): 12 → 18 min over L2–10 (unchanged), 21 → 31 over L11–20, 33 → 41 over L21–30, 41 → 42 over L31–40, and **60 → 70 over L41–50**.
  - Resulting bills (w/s/m bundles): L2 90/70/28, L10 158/118/38, L20 330/255/105, L30 524/399/162, L40 552/424/172, L41 844/652/264, L50 944/728/296. L1–50 total: 22,495 wood, 17,355 stone, 7,026 meat.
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
- **Repeat gap:** code 2400–3300 s; **2100–3000 s per Kaleb's D2** (a Forge change).
- **Unattended trigger:** the code only fires a raid once the player is 24 m or more from camp (field_raid_wave.gd:28-36). The sim models this as an exponential wait with a mean of 90 s (proposed).
- **Wolf count (code):** 3 wolves in the first raid, then 4 (field_raid_wave.gd:7, :91). The first wolf in every raid is an alpha (field_raid_wave.gd:95).
- **Raid size by band (D3(A), PROPOSED numbers).** The first raid stays 3 wolves (code). Counts include the alphas.

  | Band | Raiders | Alphas | Raider HP | Code today |
  |---|---|---|---|---|
  | L1–10 | 4 | 1 | 17 | same (WAVE_LIMIT 4); FTUE unchanged |
  | L11–20 | 5 | 1 | 20 | 4 / 1 |
  | L21–30 | 6 | 1 | 23 | 4 / 1 |
  | L31–40 | 7 | 2 | 31 | 4 / 1 |
  | L41–50 | 8 | 2 | 34 | 4 / 1 |
  | Post-L50 | +1 raider every 4 h (cap 10), +1 alpha every 8 h (cap 3) | | | — |

  Bite damage stays at code values. "Bigger" comes from more raiders and a second alpha from L31. Code today allows at most 4 raiders, 1 alpha and 6 spawn lanes (field_raid_wave.gd:7-11, :91-95), so Forge needs F12.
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

## 3a. Equipment-level hook (D3(B); values TBD until T11 / COM-2 resumes)

Later raids hurt more through the camp's equipment levels. The sim carries the hook as `proposed.equipment_level_hook`, with `enabled: false` and every value `null`. While it is disabled, today's rules apply.
- **Repair cost scales with level.** The repair formula already uses the item's *level price*: `ceil(0.35 × level price(item level) × missing/max)`, free when ≤ 10% is missing. When the hook is on, `level price` comes from `upgrade_price_by_item_level[item][level]` (F13).
- **Destroyed items:** the rebuy stays at the **Level 1 price** (Kaleb's ruling), and the item drops to Level 1. The real cost of a destruction is re-climbing to the lost level, and that grows with the level: Σ upgrade prices from L2 up to the lost level (F13). *Question Q-B below:* if Kaleb instead wants the rebuy price itself to scale with level, that conflicts with "rebought at Level 1 prices".
- **Raid strength scales with camp equipment level:** `raiders = round(band raiders × min(max_mult, 1 + k × (avg equipment level − 1)))`. Here k is `raid_strength_per_avg_equipment_level` (F14), max_mult is `max_raid_strength_multiplier` (F15), and the average level comes from `equipment_level_by_level` (F16, or live from the save).
- **Guards still apply when the hook is on:** R2 (repairs ≤ 15% of income), W1 (no wipe), W2 (recovery ≤ 30 min) and R4 (a failed raid costs ≤ 1 level). Re-run E1 the day T11 values land.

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
| Raid repeat gap | 2100–3000 s | RULE (Kaleb D2; code 2400–3300) | §3 |
| Raid size by band | 4/5/6/7/8 raiders, 1/1/1/2/2 alphas; post-L50 to 10 and 3 | PROPOSED numbers for RULE D3(A) (code WAVE_LIMIT 4, 1 alpha) | §3, F12 |
| Equipment-level hook | all null, disabled | RULE D3(B), values TBD | §3a, F13–F16 |
| Fuel sink | 0 | CODE (no burn exists) | TBD-F6 |

## 5. Results (rev 2)

From `python3 sim/economy_sim.py --failed-raid 25 --post-l50 10` (200 runs, seed 8501). All times are active play.

| Band | p50 | p90 | Model | Target |
|---|---|---|---|---|
| L1–10 | 2.49 h | 2.49 h | 2.48 h | 2–3 h |
| L11–20 | 4.35 h | 4.36 h | 4.34 h | 3–5 h |
| L21–30 | 6.17 h | 6.18 h | 6.16 h | 5–7 h |
| L31–40 | 6.92 h | 6.92 h | 6.91 h | 6–9 h |
| L41–50 | 10.85 h | 10.86 h | 10.84 h | 8–12 h |
| **L1–50** | **30.78 h** | **30.79 h** | 30.72 h | ≥ 30 h |

**Per level (p50 / p90 minutes):**
- L1 14/14 · L10 18/19 · L20 31/31 · L30 41/41 · L40 42/42
- L41 60/60 · L45 65/65 · L50 70/70
- Every level is in `sim/economy_w1_levels.csv` and the workbook.

**Checks: 22/22 PASS.**
- **Bands:** 5/5, and the total of 30.78 h is ≥ 30.
- **G1:** worst p90 is 42.7 min in L1–40 (L37, limit 45) and 70.3 min in L41–50 (L50, limit 75).
- **G2:** the longest pure-gathering stretch is 14.5 min at p90 (worst 14.8, limit 20).
- **G3:** the worst level-to-model ratio is 1.07.
- **R0:** no raid before the tower exists.
- **R1:** raids per hour after the tower: p10 1.14, p50 1.17, p90 1.21.
- **R5:** every drawn gap falls within 2100–3000 s. Raid to raid, including the 300 s warning, the attack and the unattended wait, is 43–55 min (p10–p90). See Q-A.
- **R6:** average site damage per raid by band is 26 / 16 / 13 / 22 / 21, so L11–30 averages 14.7 and L31–50 averages 21.6.
- **W1:** 0 camp wipes in 9,451 natural raids.
- **W2:** recovery takes 0.3 min at p50, 1.2 at p90 and 5.2 at worst.
- **W3:** the worst band is L31–40, with 22.8% of raids failing (≤ 25%). By band: 18 / 16 / 7 / 23 / 20%.
- **R2:** an average raid's repairs are 0.4–1.2% of hourly income.
- **R3:** a truck rebuy takes 1.6–2.8 min of income.
- **R4:** a worst-case failed raid costs 0.10 of a level at L25; the sweep at L5, L12, L40 and L50 gives 0.04–0.24.
- **P1:** post-L50, repairs and rebuys are 0.7% of income at p90, with 1.10 raids/h.
- **P2:** the post-L50 loop keeps going.

**Skill spread.** `--skill-sd 0.10` still PASSES: 30.9 h at p50 and 33.2 h at p90, with the worst G1 at 45.0 (L1–40) and 74.0 (L41–50). It is right at both limits.

## 6. Tuning log (what changed, and why)

1. **Bills became a time budget.** A geometric bill curve (+5.45% per level) gave a 15.7 h total and bands that were too short. Bills are now derived from the `minutes(L)` curve, with 8 calibration passes against the deterministic model.
2. **L31–40 and L41–50 bands: 6–9 h → 6–7.5 h, and 8–12 h → 6.5–7.5 h.** 8–12 h over 10 levels means 48–72 min per level, which can't coexist with the ≤ 45 min level-up guard; neither can a 9 h L31–40. I kept the stricter, player-first guard and the 24–36 h total; the result is 25.7 h. "Hard fought" in L31–50 comes from bigger raids (+1 wolf at L21, L31 and L41), bigger demands (up to 5 goods each, 18 demands at L50) and four build items per level, not from longer levels. *(Superseded in rev 2: Kaleb chose D1 (b), "Longer".)*
3. **Late `minutes(L)` was lowered: L41–50 from 42 to 40–40.5 min.** At 42 min, `--skill-sd 0.10` gave a G1 p90 of 45.3 min, a FAIL. At 40.5 it is 43.5 min.
4. **Raid repeat gap: 2400–3300 s → 2100–3000 s (proposed code change).** With the code gap, the 300 s warning, the 105 s attack and the unattended wait, raids come 1.10/h at p50 and p10, right on the lower edge (the sim marks R1 FAIL). With 2100–3000 s it is 1.22/h. *(Decided in rev 2: Kaleb D2, "Raids every 35-50 min".)*
5. **Raid defence was weakened from the first guess.** The first guess (tower uptime 0.8, player present 60%, approach 6 s) let no bite land, so raids cost 0.0%. Now: uptime 0.6, player present 50%, approach 2.5 s, player 0.2 dps per tool. These remain proposals until TBD-F3 and TBD-F4 are measured.

**Rev 2 tuning (after D1–D3):**
6. **minutes(L):** L41–50 went from 40–40.5 to 60–70 min. L11–40 was lengthened slightly (21–31, 33–41, 41–42) so the total clears 30 h with a margin (30.78 h). L1–10 is unchanged. I first tried 72 min at L50 and 43–44 at L40; `--skill-sd 0.10` then broke G1 (76.3 / 46.0 min), so I trimmed them.
7. **Raid size:** the D3(A) table in §3.
8. **Repairs and rebuys are now paid before build items.** Before, partial build payments could starve repairs, and the worst-case recovery was 72 min. Now it is 5.2 min.
9. **New guards:** G1 split by band, R5, R6, W1, W2 and W3. The total target is now ≥ 30 h. The G2 gathering-stretch guard is unchanged at 20 min, with 14.5 min measured, so I saw no reason to touch it.

## 7. Risks and findings

- **There is a difficulty step at L40 → L41.** Level time jumps from 42 to 60 min, and the bill rises 53%. It comes straight from the two guards (≤ 45 min through L40, ≤ 75 in L41–50). See Q-C.
- **Raids are cheap in resources.**
  - L1 rebuy prices are flat, and only the tower has item levels, so repairs settle at 0.3–1.2% of income. A worst-case wipe costs about a quarter of a level.
  - That is well inside the guards, but raids then pressure through **time and defence**, not the economy.
  - D3(A) now makes raids bigger: more raiders, alphas from L31, and 20–23% failed raids in L31–50. Their resource bite stays small (≤ 1.2%) until the D3(B) hook gets T11 values.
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
- **TBD-F12 (new, D3(A)):** raid size by band. Raise WAVE_LIMIT from 4 to a band table (4/5/6/7/8), allow 2 alphas from L31, and add spawn lanes or staggered spawns past 6 (field_raid_wave.gd:7-11, :91-95). Post-L50: +1 raider every 4 h (cap 10), +1 alpha every 8 h (cap 3).
- **TBD-F13 (new, D3(B)):** price per equipment item level (repair level price; re-climb cost after a destruction).
- **TBD-F14 (new):** raid strength per average equipment level (k).
- **TBD-F15 (new):** raid strength cap (max multiplier).
- **TBD-F16 (new):** the camp's average equipment level, by level or read live from the save.
- **Changed value (D2):** REPEAT_MIN_WAIT 2400 → 2100 and REPEAT_MAX_WAIT 3300 → 3000 (field_raid_director.gd:6-7). The save-restore bound at :148 uses REPEAT_MAX_WAIT, so it follows automatically.

## 8. Acceptance tests (Warden)

Run from the repo root with Python ≥ 3.8 and no packages. "Expected" lines must match exactly. The numbers can move only if `sim/economy_w1.json` changes, and every change to it must re-run these tests.

| # | Command | Expected |
|---|---|---|
| E1 | `python3 sim/economy_sim.py --failed-raid 25 --post-l50 10` | exit 0; **22** lines start with `PASS`, 0 with `FAIL`; last line `RESULT: PASS`; `L1-50` p50 ≥ 30 (recorded 30.78). Finishes in < 60 s. |
| E2 | `python3 sim/economy_sim.py` | exit 0; `RESULT: PASS`; finishes in < 20 s |
| E3 | `python3 sim/economy_sim.py --skill-sd 0.10` | exit 0; `RESULT: PASS` |
| E4 | `for L in 5 12 40 50; do python3 sim/economy_sim.py --runs 60 --failed-raid $L; done` | every run exit 0, with an `R4 … PASS` line |
| E5 | Run E2 twice and `diff` the output | identical |
| E6 (negative) | `python3 sim/economy_sim.py --runs 100 --set proposed.raid.repeat_min_s=2400 --set proposed.raid.repeat_max_s=3300` | exit 1; `FAIL  R1` and `FAIL  R5` |
| E7 (negative) | `python3 sim/economy_sim.py --runs 50 --set 'targets.max_levelup_gap_min={"L1-40":45,"L41-50":60}'` | exit 1; `FAIL  G1 … (L41-50)` |
| E8 | `python3 sim/economy_sim.py --runs 20 --levels-csv /tmp/l.csv && diff <(cut -d, -f1-13 /tmp/l.csv) <(cut -d, -f1-13 sim/economy_w1_levels.csv)` | no diff |
| E9 (pledge) | `grep -ci -E "purchase\|iap\|gem\|premium\|price_usd" sim/economy_w1.json` | `0` |
| E10 (negative) | `python3 sim/economy_sim.py --runs 50 --set 'proposed.raid.size_by_band=[{"from_level":1,"wolves":4,"alphas":1},{"from_level":11,"wolves":5,"alphas":1},{"from_level":21,"wolves":4,"alphas":1}]'` | exit 1; `FAIL  R6` (shrinking raids are caught) |

## 9. Decisions for Kaleb

**Decided (rev 2):** D1 "Longer" → (b); D2 "Raids every 35-50 min" → a 2100–3000 s gap; D3 "both A and B".

**New questions (Compass recommendations; route through Alfred):**
- **Q-A — What "every 35-50 min" measures.**
  - With a 2100–3000 s quiet gap, raid start to raid start is 43–55 min, because the 300 s warning, the attack and the code's "camp unattended" trigger add time.
  - (a) Keep the gap at 2100–3000 s as briefed, about 1.2 raids/h. **Recommended:** it matches the brief and the 1.1–1.5/h target.
  - (b) If he meant 35–50 min raid to raid, use a gap of about 1700–2600 s, about 1.4 raids/h.
- **Q-B — Rebuy price under the equipment-level hook.**
  - (a) Keep the rebuy at the Level 1 price, and let the scaling come from losing the item's level. **Recommended:** it matches his ruling.
  - (b) Scale the rebuy price itself with the lost level.
- **Q-C — The L40 → L41 step (42 → 60 min per level).**
  - (a) Keep the step as a "final act" for World 1.
  - (b) Allow up to about 55 min in L31–40 to smooth the ramp, which lifts the total to about 32 h. **Recommended:** it avoids a sudden wall at L41.
