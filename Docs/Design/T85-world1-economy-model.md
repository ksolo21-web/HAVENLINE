# T85 — World 1 economy model (L1–50 + post-L50 loop) and economy sim

Owner: Compass (game design). Status: **proposal for review**, docs and data only, no engine code. Warden: acceptance tests are in §8.

**Rev 3 (2026-11-30, after Kaleb's Q-A, Q-B, Q-C and his difficulty steering).**
- **Q-A "35-50 min of quiet time between raids":** the 2100–3000 s gap is the *quiet* time. Raid start to raid start is about 43–55 min (it adds the 300 s warning, the attack and the unattended wait). Decided; no value change.
- **Q-B "Keep rebuying at the Level 1 price":** decided; also under the equipment-level hook. No value change.
- **Q-C "Smooth it so L31-40 run up to about 55 min":** the L31–40 level-up guard is now 55 min (p90); L41–50 stays at 75. The L40 → L41 step is gone (+1.8 min, was +18). New guard S1.
- **Difficulty steering (verbatim):** "We need to make sure that L1-50 progressively get much more difficult. It cannot be to easy because people will complete it to fast. and the resource cost and type should help make that difficult too". New §3b: band-gated resource types and recipes, scarcer late materials, bigger raids, a rising failed-raid rate, and five guards (DC1–DC5) that each prove difficulty rises band over band. Two new materials (steel, reinforced frame) need new systems or art and are Kaleb choices (§9).
- **Total to L50: 31.3 h** (p50), slightly under the ~32 h Q-C estimate; see K6.

**Rev 2 (2026-11-30, after Kaleb's D1–D3).** Verified on his answer card in Alfred's chat:
- **D1 "Longer":** option (b). L41–50 levels run up to about 75 min each, for 30 h or more to L50. L1–10 and the FTUE are unchanged.
- **D2 "Raids every 35-50 min":** the raid gap is 2100–3000 s.
- **D3 "both A and B":** (A) raids are bigger now, scaled by band (§3); (B) later raids hurt more through equipment levels, spec'd as a hook in §3a with TBD values until T11 resumes.

Earlier softeners stay proposals only, not approved: the free-repair threshold, the 3300 s failed wait, the 3-wolf first raid and the 90 s unattended-wait model.
Code read: `HavenlineLevel1/` at `origin/alfred/t10-0108-save-regress-2026-11-30` @ `301f835a` (0.10.8). Branch: `compass/t85-economy-2026-11-30` from `main` @ `172d3b56`.

Files:
- `sim/economy_sim.py`: pure Python 3 stdlib. The default run (200 seeds) takes about 27 s and the full acceptance run about 36 s.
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
| Max time between level-ups | 45 min p90 in L1–30; **55 min p90 in L31–40** (Q-C, rev 3); **75 min p90 in L41–50** | D1 + Q-C |
| Smooth ramp (S1) | no level's p50 is > 3 min longer, or > 0.5 min shorter, than the one before (L3–50); L31–50 bills grow ≤ 1.15× per level | Q-C, new in rev 3 |
| Difficulty rises every band (DC1–DC5) | cost per level, resource mix and scarcity, raid damage per hour and time per level all strictly rise; the failed-raid rate never falls and stays ≤ 25% | difficulty steering, new in rev 3 |
| Raid gap (quiet phase) | **2100–3000 s** | D2, new guard R5 |
| Raid size | grows by band and never shrinks; L31–50 raids hit harder than L11–30 | D3(A), new guard R6 |
| No camp wipe | no natural raid destroys hearth+tower together, or every owned machine | new guard W1 |
| Recovery at $0 | the camp is fully repaired or rebought within 30 min of any raid | new guard W2 |
| Failed raids | ≤ 25% in every band, and non-decreasing band over band (DC4) | W3 + DC4 |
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
- **Minerals (rev 3):** coal 9, slate 7, metal 8 b per bank (field_harvest_yields.gd:4 DEPOSITS), same 3-strike fell time, plus a **proposed** walk overhead for the sparse, farther banks: coal 45 s, slate 40 s, metal 55 s (TBD-F1). With 3+ axes and no truck that is about 10.9 / 9.3 / 8.1 b/min.
- **Crude oil (rev 3):** proposed 5 b/min, from the oil well's 10-drum stock and 90 s return (field_fuel_salvage.gd:8-9) plus the walk (TBD-F17).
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
    - The bill is split across resource types gated by band (§3b). L1–3 stays wood/stone/meat.
    - Processed types are paid from raw stock through their recipe (§3b) and add handling seconds; the sim gathers whatever raw the next item needs most.
    - It is paid as 2, 3 or 4 build items. The count rises at L11 and L31, and each payment is an objective that resets the repeat-gathering clock.
  - The `minutes(L)` curve (rev 3): 12 → 19 min over L2–10, 21.5 → 27.5 → 32 over L11–20, 33.5 → 38.5 → 41 over L21–30, **43 → 49.5 over L31–40**, and **51.5 → 62.5 → 68.5 over L41–50**. Calibration: 24 passes, the first half against the deterministic model, the second half against the mean of 8 fixed-seed runs (seeds 900000+, never used by the checks), so a raid landing in one level or the next doesn't make the ramp jumpy. Bills round to 1 bundle per type.
  - Resulting bills (wood/stone/meat/planks/blocks/coal/fuel/slate/metal/steel/frame, bundles): L2 89/69/28; L10 136/97/35/30/20; L20 170/125/68/57/45/57/45; L30 210/151/84/76/67/76/59/67/59; L31 119/90/54/48/42/48/42/48/48/60; L40 137/102/61/55/48/55/48/55/55/68; L41 69/52/32/28/24/28/24/28/32/40/44; L50 89/68/42/37/31/37/31/37/42/52/58. L1–50 totals: wood 6,306, stone 4,711, meat 2,555, planks 2,162, blocks 1,816, coal 1,969, fuel 1,616, slate 1,424, metal 1,402, steel 1,115, frame 520.
  - Late bills have *fewer* bundles on the card than L30 but cost more raw (L30 849 raw; L50 918 raw) and far more effort: steel and frame are multi-step.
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
- **Raid size by band (D3(A) + difficulty steering, PROPOSED numbers).** Counts include the alphas; ≤ 10 raiders (R6).

  | Band | Raiders | Alphas | Raider HP | Gate HP | Rev 2 | Code today |
  |---|---|---|---|---|---|---|
  | L1–10 | 3 | 1 | 14 | 26 (code) | 4 / 1 | 3 first raid, then 4 / 1 |
  | L11–20 | 7 | 1 | 26 | 50 | 5 / 1 | 4 / 1, gate 26 |
  | L21–30 | 8 | 2 | 34 | 52 | 6 / 1 | 4 / 1, gate 26 |
  | L31–40 | 10 | 2 | 40 | 54 | 7 / 2 | 4 / 1, gate 26 |
  | L41–50 | 10 | 3 | 45 | 56 | 8 / 2 | 4 / 1, gate 26 |
  | Post-L50 | +1 raider every 4 h (cap 10), +1 alpha every 8 h (cap 3) | | | 56 | same | — |

  - **L1–10 at 3 raiders** is an FTUE grace (the code's first-raid size, field_raid_wave.gd:91). It keeps L1–10 failed raids at 7% so the fail rate can rise from there (K4).
  - **Gate reinforcement** (PROPOSED, F21, K3): without it, 7–10 raiders break a 26 HP gate in nearly every unattended raid and the fail rate tops 40%. The gate rises with the band so bigger raids stay a fight, not a coin flip. The sim doesn't price it separately; its cost sits inside that band's bill budget. Repairs stay wood `ceil(missing/4)` + stone `ceil(missing/12)`, so repair bills grow with the bigger gate.
  - Bite damage stays at code values. Code today allows at most 4 raiders, 1 alpha and 6 spawn lanes (field_raid_wave.gd:7-11, :91-95), so Forge needs F12.
  - **Gate/inner split** varies ±0.1 around 70% raid to raid (seeded runs only; PROPOSED model detail).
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

## 3b. Difficulty curve (rev 3; Kaleb: "L1-50 progressively get much more difficult")

Every band asks for more, of more kinds, of scarcer stuff, under heavier raids. Only existing game resources are used up to L30; two new materials arrive in L31–50.

**Resource types by band** (shares of each level's bill in display bundles; PROPOSED):

| Type | L1–3 | L4–10 | L11–20 | L21–30 | L31–40 | L41–50 | Source / status |
|---|---|---|---|---|---|---|---|
| wood | .48 | .38 | .30 | .24 | .20 | .17 | CODE kind |
| stone | .37 | .28 | .22 | .18 | .15 | .13 | CODE kind |
| meat | .15 | .14 | .12 | .10 | .09 | .08 | CODE kind |
| planks (1 wood, saw) | | .12 | .10 | .09 | .08 | .07 | CODE hand product, saw exists |
| blocks (1 stone, drill) | | .08 | .08 | .08 | .07 | .06 | CODE hand product, drill exists |
| coal | | | .10 | .09 | .08 | .07 | CODE kind (field_inventory.gd:24) |
| fuel (1 crude, refinery) | | | .08 | .07 | .07 | .06 | CODE kind + refinery (field_settlement.gd:10); ratio TBD-F18 |
| slate | | | | .08 | .08 | .07 | CODE kind |
| metal | | | | .07 | .08 | .08 | CODE kind |
| **steel** (2 metal + 1 coal, smelter) | | | | | .10 | .10 | **NEW system + art** (mining_resources.gd:2 names steel "a processed ingot", but no smelter exists). Forge/Loom TBD-F19, **Kaleb choice K1** |
| **reinforced frame** (1 steel + 2 planks + 1 blocks, workbench) | | | | | | .11 | **NEW recipe + icon**. Forge/Loom TBD-F20, **Kaleb choice K2** |

Handling seconds per bundle (PROPOSED): planks and blocks 1.5 s, fuel 2 s, steel 4 s, frame 6 s (on top of the inputs).

**Band curve (200 runs, seed 8501; from `python3 sim/economy_sim.py --failed-raid 25 --post-l50 10`):**

| Band | Cost / level (raw b) | Wood-eq effort / level | Types | Recipes | Scarcity idx | Raid (raiders/alphas) | Dmg / raid | Dmg / h | Gate HP | Failed raids | Time / level (p50) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| L1–10 | 234 | 287 | 5 | 2 | 1.23 | 3/1 | 19.7 | 23.3 | 26 | 6.8% | 15.3 min |
| L11–20 | 475 | 872 | 7 | 3 | 1.83 | 7/1 | 29.2 | 33.9 | 50 | 12.7% | 27.3 min |
| L21–30 | 729 | 1,399 | 9 | 3 | 1.92 | 8/2 | 38.4 | 45.0 | 52 | 16.7% | 38.0 min |
| L31–40 | 774 | 1,754 | 10 | 4 | 2.72 | 10/2 | 41.6 | 48.3 | 54 | 18.4% | 46.3 min |
| L41–50 | 831 | 2,128 | 11 | 5 | 4.47 | 10/3 | 46.7 | 54.2 | 56 | 20.5% | 60.6 min |

- **Cost / level** = raw bundles after expanding recipes. **Wood-eq effort** = bill bundles × scarcity, i.e. the bill priced in "bundles of wood you could have cut in the same time".
- **Scarcity index** = active seconds per bundle of that level's bill ÷ seconds per bundle of wood, at the same camp state.
- **Dmg / h** = site damage from natural raids per active hour in the band.
- Types and recipe counts are per band (the union over its levels); L1–3 alone is 3 types and 0 recipes.

**Guards (each must hold band over band; run on every acceptance run):**
- **DC1** cost per level strictly rises, in raw bundles *and* in wood-equivalent effort.
- **DC2** the type count and the scarcity index both strictly rise.
- **DC3** raid damage per hour strictly rises.
- **DC4** the failed-raid rate never falls and stays ≤ 25%.
- **DC5** time per level strictly rises (model and p50).
- **Must-fail:** a flat `minutes(L)` (E11) and a flat wood/stone/meat-only bill (E12) both fail.

**Player-first check:** no energy walls (levels never wait on a timer), no pay-to-skip (there is no purchase input), $0 always completes, no camp wipe (W1: 0 in 9,609 raids), worst recovery 5.5 min (W2). L1–3 FTUE stays wood/stone/meat with 3-wolf raids.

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
| Raid size by band | 3/7/8/10/10 raiders, 1/1/2/2/3 alphas; post-L50 to 10 and 3 | PROPOSED numbers for RULE D3(A) (code WAVE_LIMIT 4, 1 alpha) | §3, F12 |
| Equipment-level hook | all null, disabled | RULE D3(B), values TBD | §3a, F13–F16 |
| Fuel sink | 0 | CODE (no burn exists) | TBD-F6 |
| Coal / slate / metal yield per bank | 9 / 7 / 8 b | CODE | field_harvest_yields.gd:4 |
| Resource kinds in code | wood, stone, meat, coal, slate, metal, fuel, crude_oil | CODE | field_inventory.gd:22-26 |
| Oil well stock / return | 10 drums / 90 s | CODE | field_fuel_salvage.gd:8-9 |
| Refinery cycle | 1.65 s | CODE | field_settlement.gd:10 |
| Steel | named "a processed ingot"; no smelter | CODE gap | mining_resources.gd:2 → TBD-F19 |
| Mineral walk overhead | coal 45 s, slate 40 s, metal 55 s | PROPOSED | TBD-F1 |
| Crude hand rate | 5 b/min | PROPOSED | TBD-F17 |
| Band bill split, recipes, handling seconds | §3b | PROPOSED | F18–F20, K1–K2 |
| Gate HP by band | 26 / 50 / 52 / 54 / 56 | PROPOSED (code 26) | F21, K3 |

## 5. Results (rev 3)

From `python3 sim/economy_sim.py --failed-raid 25 --post-l50 10` (200 runs, seed 8501). All times are active play.

| Band | p50 | p90 | Model | Target | Rev 2 p50 |
|---|---|---|---|---|---|
| L1–10 | 2.55 h | 2.55 h | 2.54 h | 2–3 h | 2.49 h |
| L11–20 | 4.57 h | 4.58 h | 4.55 h | 3–5 h | 4.35 h |
| L21–30 | 6.33 h | 6.34 h | 6.30 h | 5–7 h | 6.17 h |
| L31–40 | 7.71 h | 7.71 h | 7.70 h | 6–9 h | 6.92 h |
| L41–50 | 10.11 h | 10.11 h | 10.09 h | 8–12 h | 10.85 h |
| **L1–50** | **31.26 h** | **31.28 h** | 31.18 h | ≥ 30 h (~32 h per Q-C) | 30.78 h |

**Per level, L31–50 (model / p50 / p90 minutes):** L31 43.0/43.0/43.2 · L32 44.2/44.2/44.2 · L33 44.3/44.5/44.5 · L34 45.0/45.2/45.2 · L35 45.3/45.5/45.5 · L36 46.3/46.5/46.5 · L37 47.5/47.7/47.7 · L38 48.2/48.2/48.2 · L39 48.7/48.7/48.7 · L40 49.5/49.7/49.7 · L41 51.3/51.5/51.5 · L42 53.3/53.5/53.5 · L43 55.7/55.8/56.0 · L44 58.0/58.2/58.3 · L45 60.0/60.0/60.2 · L46 62.5/62.5/62.7 · L47 63.7/63.7/63.8 · L48 65.3/65.5/65.5 · L49 67.0/67.0/67.0 · L50 68.7/68.8/68.8. Earlier levels: L1 14 · L10 19 · L11 22 · L20 32 · L21 34 · L30 41. Every level is in `sim/economy_w1_levels.csv` and the workbook.

**Checks: 29/29 PASS** (rev 2 had 22; new: G1 split into three keys, S1, DC1–DC5).
- **Bands** 5/5; **total** 31.26 h.
- **G1:** worst p90 41.5 min in L1–30 (L30), 49.7 in L31–40 (L40, limit 55), 68.8 in L41–50 (L50, limit 75).
- **S1:** largest step +2.7 min (L11), L40 → L41 +1.8 min, no dips; largest L31–50 bill ratio 1.100×.
- **G2** 9.7 min p90 (limit 20). **G3** 1.07.
- **R0** pass. **R1** 1.12 / 1.16 / 1.19 raids/h (p10/p50/p90). **R5** every drawn gap 2100–3000 s; start to start 43–55 min.
- **R2** repairs 1.0–2.5% of hourly wood+stone income. **R3** a truck rebuy is 2.9–4.3 min of income.
- **R6** sizes in §3; L11–30 averages 33.8 site damage per raid, L31–50 44.1.
- **W1** 0 wipes in 9,609 raids. **W2** recovery 0.3 / 1.8 / 5.5 min (p50/p90/worst). **W3** worst band L41–50 at 20.5%.
- **DC1–DC5:** see the §3b table.
- **R4** a worst-case failed raid at L25 costs 0.10 of a level; the L5/12/40/50 sweep gives 0.25 / 0.20 / 0.00 / 0.00.
- **P1** post-L50 repairs+rebuys 1.0% of income at p90, 1.20 raids/h. **P2** pass.

**Skill spread.** `--skill-sd 0.10` PASSES: 31.4 h p50, 33.9 h p90. Worst G1 43.7 (L1–30), 54.2 (L31–40, limit 55), 74.3 (L41–50, limit 75). DC4 there: 6.8 → 13.7 → 16.6 → 19.1 → 20.3%. This is what holds L40 at 49.5 and L50 at 68.5 model minutes.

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

**Rev 3 tuning (after Q-A/B/C and the difficulty steering):**
10. **minutes(L):** L31–40 now 43 → 49.5 and L41–50 51.5 → 68.5, with L11–30 fattened mid-band and L10 19 (was 18; "L1–10 may climb"). L1–3 unchanged. First tries with L40 at 52 or L50 at 70 failed `--skill-sd 0.10` (G1 55.2–56.2 and 75.7), so they were trimmed.
11. **Bills by type (§3b),** recipes expanded to raw plus handling time; the idle-gather fallback only cuts wood/stone/meat.
12. **Calibration:** 24 passes (damped 0.6), half against noisy-run means; 1-bundle rounding per type. Before this, 4-bundle quanta per type made 4-minute jumps (S1 failed at L41/L42).
13. **Raids:** sizes 3/7/8/10/10 with 1/1/2/2/3 alphas and gate HP 26/50/52/54/56. Without the gate ladder the fail rate ran 18/28/30/28/43% (W3 FAIL); without the L1–10 grace, L1–10 sat at 18–20% and left no room for DC4 to rise. Gate HP values were picked by a 100-run grid search under both the base and the 10% skill-spread runs.

## 7. Risks and findings

- **The L40 → L41 step is gone** (rev 2: 42 → 60 min; rev 3: +1.8 min).
- **Late raw cost rises more slowly than early cost** (raw +241 / +254 / +45 / +57 bundles per band step). The 55/75-min caps hold time per level, and steel and frames eat that time, so the late "steeper" comes from scarcity (1.92 → 2.72 → 4.47) and effort (wood-eq +355 / +374), not raw bundle count. See K5.
- **Fail-rate margins are thin late:** L31–40 18.4% vs L41–50 20.5% (base), 19.1 vs 20.3 (skill spread). The guards hold at 200 seeds; a Forge change to bite damage, gate HP or defence will need a re-tune.
- **Inside a band, a bill can dip a few percent** where a named unlock (tower L5 at L45) takes budget; band averages and level times still rise.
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
- **TBD-F12 (D3(A), values rev 3):** raid size by band. Raise WAVE_LIMIT from 4 to a band table (3/7/8/10/10 raiders), allow 2 alphas from L21 and 3 from L41, and add spawn lanes or staggered spawns past 6 (field_raid_wave.gd:7-11, :91-95). Post-L50: +1 raider every 4 h (cap 10), +1 alpha every 8 h (cap 3).
- **TBD-F13 (new, D3(B)):** price per equipment item level (repair level price; re-climb cost after a destruction).
- **TBD-F14 (new):** raid strength per average equipment level (k).
- **TBD-F15 (new):** raid strength cap (max multiplier).
- **TBD-F16 (new):** the camp's average equipment level, by level or read live from the save.
- **TBD-F17 (new, rev 3):** measured crude-oil gather rate (oil well, field_fuel_salvage.gd).
- **TBD-F18 (new):** refinery crude → fuel ratio (sim assumes 1:1, 2 s handling).
- **TBD-F19 (new, K1):** smelter: 2 metal + 1 coal → 1 steel, ~4 s. New station, art and icon (Loom).
- **TBD-F20 (new, K2):** reinforced frame: 1 steel + 2 planks + 1 blocks, ~6 s at a workbench. New recipe and icon (Loom).
- **TBD-F21 (new, K3):** gate HP by band 26 → 50 / 52 / 54 / 56 (field_raid_director.gd:12), as a reinforcement the player builds, plus its price.
- **TBD-F22 (new):** level bills must accept every kind above (the TBD-F2 table now has 11 bill columns).
- **Changed value (D2):** REPEAT_MIN_WAIT 2400 → 2100 and REPEAT_MAX_WAIT 3300 → 3000 (field_raid_director.gd:6-7). The save-restore bound at :148 uses REPEAT_MAX_WAIT, so it follows automatically.

## 8. Acceptance tests (Warden)

Run from the repo root with Python ≥ 3.8 and no packages. "Expected" lines must match exactly. The numbers can move only if `sim/economy_w1.json` changes, and every change to it must re-run these tests.

| # | Command | Expected |
|---|---|---|
| E1 | `python3 sim/economy_sim.py --failed-raid 25 --post-l50 10` | exit 0; **29** lines start with `PASS`, 0 with `FAIL`; last line `RESULT: PASS`; `L1-50` p50 ≥ 30 (recorded 31.26). Finishes in < 60 s (36 s recorded). |
| E2 | `python3 sim/economy_sim.py` | exit 0; `RESULT: PASS`; finishes in < 45 s (27 s recorded) |
| E3 | `python3 sim/economy_sim.py --skill-sd 0.10` | exit 0; `RESULT: PASS` |
| E4 | `for L in 5 12 40 50; do python3 sim/economy_sim.py --runs 60 --failed-raid $L; done` | every run exit 0, with an `R4 … PASS` line |
| E5 | Run E2 twice and `diff` the output | identical |
| E6 (negative) | `python3 sim/economy_sim.py --runs 100 --set proposed.raid.repeat_min_s=2400 --set proposed.raid.repeat_max_s=3300` | exit 1; `FAIL  R1` and `FAIL  R5` |
| E7 (negative) | `python3 sim/economy_sim.py --runs 50 --set 'targets.max_levelup_gap_min={"L1-30":45,"L31-40":45,"L41-50":75}'` | exit 1; `FAIL  G1 … (L31-40)` (the Q-C guard is what lets L31–40 pass) |
| E8 | `python3 sim/economy_sim.py --runs 20 --levels-csv /tmp/l.csv && diff <(cut -d, -f1-31 /tmp/l.csv) <(cut -d, -f1-31 sim/economy_w1_levels.csv)` | no diff (p50/p90 are the last two columns and vary with the run count) |
| E9 (pledge) | `grep -ci -E "purchase\|iap\|gem\|premium\|price_usd" sim/economy_w1.json` | `0` |
| E10 (negative) | `python3 sim/economy_sim.py --runs 50 --set 'proposed.raid.size_by_band=[{"from_level":1,"wolves":4,"alphas":1},{"from_level":11,"wolves":5,"alphas":1},{"from_level":21,"wolves":4,"alphas":1}]'` | exit 1; `FAIL  R6`, `FAIL  DC3` and `FAIL  DC4` |
| E11 (negative, flat curve) | `python3 sim/economy_sim.py --runs 50 --set 'proposed.bill.minutes_curve=[[2,30],[50,30]]'` | exit 1; `FAIL  DC1` and `FAIL  DC5` (also BAND, TOTAL, S1) |
| E12 (negative, flat mix) | `python3 sim/economy_sim.py --runs 50 --set 'proposed.bill.split_by_band=[{"from_level":1,"split":{"wood":0.48,"stone":0.37,"meat":0.15}}]'` | exit 1; `FAIL  DC2` |

## 9. Decisions for Kaleb

**Decided (rev 3):** Q-A "35-50 min of quiet time between raids" → the 2100–3000 s gap is quiet time; Q-B "Keep rebuying at the Level 1 price"; Q-C "Smooth it so L31-40 run up to about 55 min".

**Decided (rev 2):** D1 "Longer" → (b); D2 "Raids every 35-50 min" → a 2100–3000 s gap; D3 "both A and B".

**New choices (rev 3; Compass recommendations; route through Alfred):**
- **K1 — Steel in L31–40 (new smelter: 2 metal + 1 coal).** (a) Add it: a new station, art and icon (Forge F19, Loom). **Recommended:** the code already calls steel "a processed ingot", and it is the clearest "new, harder" material for L31+. (b) Skip steel and frames and lean on metal/slate/coal instead: tested, the scarcity index drops to 1.98 (L31–40) and 2.06 (L41–50) from 2.72 and 4.47, the type count stops at 9, and DC2 FAILS.
- **K2 — Reinforced frame in L41–50 (1 steel + 2 planks + 1 blocks).** (a) Add it as a recipe at an existing bench (one new icon). **Recommended:** a 4-input recipe is the "final act" material and needs no new station. (b) Skip it: L41–50 then has the same 10 types as L31–40 and DC2 fails.
- **K3 — Gate reinforcement by band (26 → 50 / 52 / 54 / 56 HP).** (a) Add it as a buildable gate upgrade. **Recommended:** in an earlier pass without it, bigger raids broke the 26 HP gate in most unattended raids (fail rates up to 43%, W3 FAIL). (b) Keep 26 HP and cap raids nearer rev-2 sizes; DC3/DC4 would then need another lever (e.g. tower ladder changes).
- **K4 — FTUE raid grace (L1–10 raids stay at 3 raiders).** (a) Keep 3 raiders, 1 alpha through L10. **Recommended:** it keeps L1–3 gentle and leaves room for the fail rate to climb (7% → 21%). (b) Use the code's 4 after the first raid: L1–10 fails ~17–20% and DC4 can't rise much.
- **K5 — "Steeper later" cost.** Raw bundles per level rise +241 / +254 / +45 / +57 per band; late difficulty comes from scarcity and effort instead. (a) Accept that. **Recommended:** keeps the 55/75-min caps he chose. (b) Make late raw costs climb faster by letting L41–50 run longer than 75 min, or by slowing late gathering further.
- **K6 — Total 31.3 h vs the ~32 h estimate.** The 10% skill-spread run pins L40 and L50 to their 55/75 guards. (a) Accept 31.3 h. **Recommended.** (b) Lengthen mid-band levels in L11–30 by ~1 min each for ~+0.5 h (needs a re-tune; G1 L1–30 at 43.7 of 45 under skill spread).

**Earlier questions (rev 2, now decided):**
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
