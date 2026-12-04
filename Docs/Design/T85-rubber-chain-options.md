# T85: rubber chain, Option A with the split cure: CHOSEN design (design only, built after the World 1 test build)

- Author: Compass (design). Updated: Fri 2026-12-04, ET.
- Branch `compass/rubber-chain-options-2026-12-03`, draft PR #149. Design and sim overlay only. No engine code, no bill data, no ChatGPT-owned L11–50 files and no published sim files (`sim/economy_sim.py`, `sim/economy_w1.json`, `sim/economy_w1_levels.csv`) are changed.
- **Kaleb's picks (his question card in Alfred's chat, 9:57 PM ET, Dec 3):**
  1. **Option A:** tap pine resin, mix it with crude at the refinery to make latex, cure the latex on the smokehouse racks.
  2. Rubber should also take longer: add the **attended cure, +5 to +6 s per bundle**; cut the **L31–40 rubber share from 1% to about 0.5%** so S1 passes.
  3. **Raids CAN hit the resin pines.** Spec damage and repair inside the existing R2/W3 rules.
  4. The **tap kit goes inside an existing L26 item**, with no bundles added.
- **Result in one line: the CHOSEN design (§0: Option A, visible 6.0 s cure with +0.75 s hands-on, 0.5% L31–40 cut, tap raids) PASSES S1, NG1, R2, R3 and W3** at 20 runs and at 200 runs (seed 8501), with a thin S1 single-step margin of about 0.1 points (§5.4). The earlier fully attended +5 to +6 s cure failed S1: the extra attended time at L27 moves the typical player's offline and daily-goal credit between L29 and L30, making the L29→L30 typical step **+28%** (limit 12%).

## 0. CHOSEN design (Kaleb, 11:01 PM ET, Dec 3)

**Kaleb's answer on Alfred's question card:** "5-6 s visible cure, only 0.75 s hands-on (Compass's pick)". This is §6 option 3. **Status: design only. It is built after the World 1 test build.**

| Part | Chosen value |
|---|---|
| Chain | **Option A:** tap pine resin → 1 crude + 1 resin → 1 latex at the refinery → cure on the smokehouse racks |
| Visible cure on the racks | **6.0 s per bundle** (exact value chosen from Kaleb's 5–6 s) |
| Hands-on part of the cure | the player loads the latex and turns the sheets once: **+0.75 s** of active time per bundle, counted on top of rev 7 |
| Background part of the cure | **5.25 s**, which runs while the player does other work **in the same session** |
| Background cure while the game is closed | **No.** Session only, as rev 7 rubber was active only. If the session ends mid-cure, the cure pauses at its progress and resumes in the next session. |
| L31–40 rubber share | **1% → 0.5%**: 510 rubber → 255, and 255 moved to fuel (§3). A **delta for ChatGPT**; this PR does not edit ChatGPT's files. |
| Raids | raids **can** hit the resin taps, under the repair rules in §4 (unchanged) |
| Tap kit | inside the existing L26 item `greenhouse_beds_2`, **no bundles added** (unchanged) |

**Sim config for this design:** overlay `--extra 0.75 --share 0.5 --tap-raids` (hands-on +0.75 s per rubber bundle, L31–40 share halved, tap raids on). The 5.25 s background part adds no hands-on time, so it is not in the sim's time. Confirmation run in §5.4.

## 1. Rev 7 baseline (unchanged)

| Item | Rev 7 | Source |
|---|---|---|
| Recipe | 1 crude → 1 rubber at the refinery, 3.0 s, active only; refinery switch fuel \| rubber | T85-world1-economy-model.md §5 (rev 7); L11-50-level-spec.md:96 |
| Bundle | 1 bundle = 10 units | field_progression.gd:114 |
| Crude rate | 5 b/min by hand, including the walk (12 s per bundle); × truck boost from L28 (1.08, 1.16, 1.25, 1.38, 1.44, 1.5 from L33) | economy_w1.json |
| Where rubber is billed | L27 truck 24 rubber (truck 32 metal + 24 fuel + 24 rubber + 12 coal); 1% share of every L31–50 bill, taken from fuel | rev 7 |
| Rubber bundles L31–50 | 1,290 (L31 6 … L40 97, L41 93 … L50 66); L31–40 = 510 | sim = `Data/levels/world1_l11_l50.json` |
| Code | rubber has no gameplay source yet; not in `Inventory.KINDS` | field_carry.gd:589 |

Published rev 7 guards, re-run here at 200 runs, seed 8501: S1 worst 5-level rolling +7.0% ending L32 (limit 7.1%), largest single +11.4% at L31 (limit 12%), tightest drop −4.3 min at L50 (allowed up to max(3%, 5 min)); NG1 worst +11.4% at L37; R2 worst 2.7%; R3 6.4–9.3 min; W3 worst 20.5%. Totals: typical 82.15 active h, hands-on 204.06 h.

## 2. Option A: CHOSEN. Pine resin + crude → latex → rubber

### 2.1 Chain

| Step | Station | Recipe | Time per bundle | Attended? | Offline? |
|---|---|---|---|---|---|
| 1. Tap resin | 3 marked resin pines outside the palisade (east treeline), fitted with the L26 tap kit | tap → 1 resin bundle per bucket | bucket fills in 90 s of active session; collection visit ≈ 3 s per bucket (≈ 1 s per bundle when the 3 buckets are collected together) | visit only | **No** |
| 2. Blend latex | existing **refinery** (switch: fuel \| **latex**) | 1 crude + 1 resin → 1 latex | 3.0 s (the rev 7 rubber craft time, kept) | yes | **No** |
| 3. Cure | existing **smokehouse racks** (L16 upgrade), rubber curing tier | 1 latex → 1 rubber | **visible 6.0 s**: +0.75 s hands-on (load and turn the sheets), then 5.25 s in the background while the player works elsewhere in the session | hands-on for 0.75 s only | **No** (session only) |

- **Rev 7 rubber seconds per bundle** (crude + 3 s craft): L27 15.0 s → 24 bundles = **6.0 min**.
- **Option A attended, +5 s:** 20.0 s per bundle → L27 truck rubber **8.0 min**. **+6 s:** 21.0 s → **8.4 min**. (Resin visit ≈ 1 s is counted inside the +5 to +6 s, not on top.)
- The refinery's old "rubber" switch position is replaced by **latex**; rubber comes only from the racks. No new building. Nothing from the cut list (no forge, metal bench, material counter, truck dock).

### 2.2 Stations, unlocks, prices

| Station | Unlock | Price |
|---|---|---|
| Refinery (latex position) | already built before L26 | none |
| Smokehouse racks (curing tier) | L16 (existing) | none |
| **Tap kit** (spouts + buckets for 3 pines) | **L26**, one level before rubber is billed at L27 | **inside the existing L26 item `greenhouse_beds_2`** (65 wood + 48 stone + 27 meat + 23 planks + 20 blocks + 23 coal + 18 fuel + 12 slate + 10 metal across its 2 steps). **No bundles added** (Kaleb pick 4). |

Repair basis for the taps: the tap kit's design price **20 wood + 10 stone** (§4). It is a repair basis only, not a bill.

### 2.3 Offline rules

All three steps are **active only**, as rev 7 rubber is. Resin buckets fill only in an active session, the refinery blends only in session, and the racks cure only in session, including the 5.25 s background part of the 6.0 s cure. Crude can still bank offline from the oil extractor, but it is not resin or rubber. If any step ran offline, rubber would cost fewer active minutes than rev 7, the opposite of Kaleb's pick 2.

### 2.4 Loom: carry and visuals

- Carried items: **resin bucket** (amber, lidded), **latex tray** (pale, milky), **rubber bundle** (dark sheets). All under the carry `PACK_TOP` 1.86 m.
- Resin pines: with the tree scale-up (target about 5.0 m, 4.8–5.5 m), the tap hardware sits at **1.0–1.2 m** on the trunk, reachable by the 1.90 m lead. Trunk collision width stays at today's size. Diagonal bark cut, spout, hanging bucket; full bucket shows a resin line. **Damaged tap:** cracked bucket, resin drip on the trunk (§4).
- Refinery: latex switch position with its icon, latex output tray.
- Smokehouse racks: rubber sheets on one rack tier, light smoke wisp while curing, a progress ring for the 6.0 s visible cure that keeps filling after the player walks away in session, and a "cured" look when done.
- Worker anims: tap and hang bucket, collect bucket, pour into refinery, hang and turn sheets on the racks (0.75 s hands-on). Reuse existing carry and pour cycles.

## 3. L31–40 rubber share delta for ChatGPT (0.5%)

Kaleb pick 2: cut the L31–40 rubber share from 1% to about 0.5%, returning the removed bundles to fuel. **This is a delta for ChatGPT to apply in #118 and the L1–10/L11–50 plan. This PR does not edit those files.** L27 truck (24 rubber) and L41–50 are unchanged.

Rule used in the sim overlay: for each level L31–40, move `round_half_to_even(level rubber × 0.5)` rubber bundles to fuel, spread over the level's items in proportion to their rubber (largest remainder). Displayed level totals do not change.

| Level | Rubber now | Rubber after | Moved to fuel | Fuel now | Fuel after |
|---|---:|---:|---:|---:|---:|
| L31 | 6 | 3 | 3 | 423 | 426 |
| L32 | 15 | 7 | 8 | 493 | 501 |
| L33 | 24 | 12 | 12 | 529 | 541 |
| L34 | 34 | 17 | 17 | 565 | 582 |
| L35 | 42 | 21 | 21 | 550 | 571 |
| L36 | 52 | 26 | 26 | 555 | 581 |
| L37 | 69 | 35 | 34 | 623 | 657 |
| L38 | 80 | 40 | 40 | 619 | 659 |
| L39 | 91 | 45 | 46 | 616 | 662 |
| L40 | 97 | 49 | 48 | 585 | 633 |
| **L31–40** | **510** | **255** | **255** | | |

Per item (rubber before→after; each moved bundle is added to that item's fuel). Item ids match `Data/levels/world1_l11_l50.json`:

- L31: L31_project_1 1→0; L31_project_2 1→0; L31_project_3 1→0
- L32: coal_kiln_step1 1→0; L32_project_1..7 1→0
- L33: crew_cabin_1_step1 1→0; L33_project_1..11 1→0
- L34: expansion_zone_step1 1→0; expansion_zone_step2 1→0; L34_project_1..8 2→1; L34_project_9..15 1→0
- L35: tower_tier_4_fittings_step1 2→1; tower_tier_4_fittings 1→0; L35_project_1..15 2→1; L35_project_16..19 1→0
- L36: coal_kiln_2_step1 2→1; coal_kiln_2 1→0; L36_project_1 3→2; L36_project_2..24 2→1
- L37: expansion_zone_2_step1 2→1; expansion_zone_2 2→1; L37_project_1..8 3→1; L37_project_9..17 3→2; L37_project_18..24 2→1
- L38: gate_visual_tier_3_step1 3→1; gate_visual_tier_3 2→1; L38_project_1..3 4→2; L38_project_4..13 3→1; L38_project_14..24 3→2
- L39: crew_cabin_2_step1 2→1; crew_cabin_2_step2 2→1; crew_cabin_2 1→0; L39_project_1..14 4→2; L39_project_15..19 3→1; L39_project_20..24 3→2
- L40: tower_visual_tier_3_step1 3→1; tower_visual_tier_3 3→1; L40_project_1..19 4→2; L40_project_20 3→1; L40_project_21..24 3→2

Note: because the band splits ramp over 10 levels, editing `split_by_band` for L31 would also move L41–50. The delta above is applied per level to L31–40 only, which is what the sim overlay did.

## 4. Raids on the resin pines (Kaleb pick 3)

**What a raid does**
- From L26 (tap kit built) the 3 resin taps outside the palisade are exposed. A raid takes **10% of its gate-side damage** (gate share 0.7 of site damage, ±0.1 jitter) and puts it on the tap set. That slice is **moved off the gate**, so total raid damage per raid is unchanged.
- **The pine itself is never damaged or felled.** Only the tap hardware (spout + bucket) takes damage.
- Tap set HP: **24** (same as the saw). Damage does not carry over between raids in the sim; a repaired tap starts whole.

**Repair cost** (existing equipment formula, no free repair):
`ceil(0.35 × 20 wood × missing/24)` wood + `ceil(0.35 × 10 stone × missing/24)` stone.

| Tap damage | Wood | Stone |
|---|---:|---:|
| 25% (6 HP) | 2 | 1 |
| 50% (12 HP) | 4 | 2 |
| 100% (broken, 24 HP) | 7 | 4 |

A broken tap is **repaired** with this formula, not rebought at full price.

**Resin in progress**
- Resin already collected (carried or in stock) is kept.
- Latex in the refinery and rubber on the racks are kept (both are inside the palisade).
- The resin in a **broken** tap's bucket spills and is lost (at most 1 bundle per tap, 3 bundles for the set). A damaged but not broken tap keeps its bucket.

**W3:** a broken tap is **not** a failed-raid site. W3 still counts only the gate and owned camp equipment at 0 HP. The tap is a gathering fixture outside the fence, not a defensive structure.

**No softlock**
- The pine stays, so after the tap is repaired it fills again.
- Tap repair costs only wood and stone, which can always be gathered.
- The L27 truck's 24 rubber can always be produced. In the 200-run sims the tap set never reached 0 HP (0 broken of about 140,000 L26+ raids), because 10% of the gate-side damage is far below 24 HP.

**Sim result with tap raids (§5):** R2 rises from 2.7% to 3.0% in L31–50 (limit 15%); W3 falls from 20.5% to 13.6–14.3% because the gate takes less. Both pass.

## 5. Real sim results (replaces the earlier analytic estimates)

**How it was modelled.** `sim/rubber_chain/rubber_chain_overlay.py` imports the unchanged published sim and patches an in-memory copy after the model is built:
- adds the extra attended seconds to the handling time of every item that shows rubber (L27 truck, L31–50 bills);
- moves half of each L31–40 level's rubber to fuel (§3);
- optionally moves 10% of gate-side raid damage to the taps (§4).

With all switches off it reproduces the published checks exactly (20 runs and 200 runs). The published sim files, the L1–10 pins and #122's data are untouched. Seed 8501. 20-run sampled pass first, then 200-run. No other heavy jobs were running.

### 5.1 Guards, 200 runs

| Case | S1 rolling (≤7.1%) | S1 single (≤12%) | S1 drop | NG1 (≤12%) | R2 worst (≤15%) | R3 worst (≤30) | W3 worst (≤25%) | Verdict |
|---|---|---|---|---|---|---|---|---|
| Rev 7 baseline | +7.0% end L32 (margin 0.1) | +11.4% L31 (0.6) | −4.3 min L50 (1.7) | +11.4% L37 (0.6) | 2.7% (12.3) | 9.3 (20.7) | 20.5% (4.5) | PASS |
| **+5 s, 0.5% cut, tap raids** | **+9.7% end L34 (−2.6)** | **+28.0% L30 (−16.0)** | −7.3 min L48 (−1.1) | +11.5% (0.5) | 3.0% (12.0) | 9.3 (20.7) | 14.3% (10.7) | **FAIL S1** |
| **+6 s, 0.5% cut, tap raids** | **+9.7% end L34 (−2.6)** | **+27.2% L30 (−15.2)** | −4.5 min L29 (0.5) | +11.5% (0.5) | 3.0% (12.0) | 9.3 (20.7) | 14.2% (10.8) | **FAIL S1** |
| +5 s, 0.5% cut, no tap raids | +9.7% | +28.0% L30 | −6.8 min L48 (−0.7) | +11.5% | 2.7% | 9.3 | 20.2% | FAIL S1 |
| +6 s, 0.5% cut, no tap raids | +9.7% | +27.2% L30 | −4.5 min L29 | +11.5% | 2.7% | 9.3 | 20.4% | FAIL S1 |
| 0 s, 0.5% cut only | +7.0% | +11.4% | **−12.2 min L45 (−6.3)** | +11.4% | 2.7% | 9.3 | 20.5% | FAIL S1 (drop) |
| **+0.5 s, 0.5% cut** | +7.0% (0.1) | +11.8% (0.2) | −4.5 min (1.6) | +11.4% | 2.7% | 9.3 | 20.5% | PASS |
| **+0.75 s, 0.5% cut** | +7.0% (0.1) | +12.0% (0.05) | −5.3 min (0.8) | +11.4% | 2.7% | 9.3 | 20.5% | **PASS (largest passing)** |
| +1.0 s, 0.5% cut | +7.0% | **+12.1% L31 (−0.1)** | −5.2 min | +11.4% | 2.7% | 9.3 | 20.4% | FAIL S1 |
| +0.75 s, 0.5% cut, tap raids | +7.0% (0.1) | +12.0% (0.05) | −4.7 min (1.4) | +11.4% (0.6) | 3.0% (12.0) | 9.3 (20.7) | 13.8% (11.2) | **PASS** |
| +1.0 s, no cut (20 runs) | +7.3% (−0.2) | +12.2% (−0.2) | −4.2 min | +11.4% | 2.7% | 9.3 | 19.0% | FAIL S1 |

The 20-run sampled pass gave the same picture: +5 s and +6 s with the 0.5% cut fail S1 (rolling +9.7%, single +28.1% / +27.4% at L30). The 20-run pass had +1.0 s passing; the 200-run confirmation shows +1.0 s fails (single +12.1%), so the passing ceiling is +0.75 s.

### 5.2 Why +5 to +6 s fails

- Hands-on (no offline, no dailies) stays smooth. L29 and L30 hands-on p50 do not move (226.2 and 242.2 min).
- The **typical** player (2 × 20 min sessions a day, offline production, daily goals) shows typical L29 **100.8 → 88.0 min** and L30 **103.5 → 112.7 min**. The extra 2 min at L27 shifts when sessions end, so the offline stock and daily-goal credit that used to land in L29 now land in L30. S1 is measured on typical active minutes, so the L29→L30 step reads +28%.
- The 0.5% cut cannot fix this: L29 and L30 have no rubber. Tested at 20 runs, +5 s fails S1 with the L31–40 rubber share cut by 0%, 25%, 50% and 75% (single +28.1% in all four).
- The cut on its own also fails the S1 drop at L45 (−12.2 min), so the cut helps only together with a small extra.

### 5.3 Minutes and totals (200 runs)

| Case | L27 truck rubber (24 b) | L27 level, typical | L31–50 typical delta | L31–50 hands-on delta | Total typical active | Total hands-on |
|---|---|---|---|---|---|---|
| Rev 7 baseline | 6.0 min | 88.5 min | 0 | 0 | 82.15 h | 204.06 h |
| +5 s, 0.5% cut | **8.0 min** (+2.0) | 90.5 (+2.0) | +20.9 min | +65.2 min | 82.45 h | 205.17 h |
| +6 s, 0.5% cut | **8.4 min** (+2.4) | 91.0 (+2.5) | +4.8 min | +79.3 min | 82.18 h | 205.41 h |
| +0.75 s, 0.5% cut | 6.3 min (+0.3) | 88.8 (+0.3) | +4.1 min | +7.3 min | 82.21 h | 204.19 h |

The typical L31–50 delta is smaller than the hands-on delta because offline and daily credit absorb part of the extra time, and it moves between levels.

### 5.4 Chosen design confirmation (visible 6.0 s cure, +0.75 s hands-on, 0.5% cut, tap raids)

Overlay switches: `--extra 0.75 --share 0.5 --tap-raids`, seed 8501. The 5.25 s background part of the cure adds no hands-on time and is not counted in the sim. Published sim files and pins untouched.

| Guard | Rev 7 baseline, 200 runs | Chosen, 20 runs | Chosen, 200 runs | Limit | Margin (200 runs) |
|---|---|---|---|---|---|
| S1 rolling | +7.0% end L32 | +7.0% end L28 | **+7.0% end L35** | 7.1% | 0.1 |
| S1 single | +11.4% L31 | +11.9% L31 | **+12.0% L31** (11.92%) | 12% | 0.08 |
| S1 drop | −4.3 min L50 | −4.6 min L48 | **−4.7 min L49** | max(3%, 5 min) ≈ 6.1 | 1.4 min |
| NG1 | +11.4% L37 | +11.4% L37 | **+11.4% L37** | 12% | 0.6 |
| R2 worst | 2.7% | 3.0% | **3.0%** | 15% | 12.0 |
| R3 worst | 9.3 min | 9.3 min | **9.3 min** | 30 (target 20) | 20.7 |
| W3 worst | 20.5% | 12.7% | **13.8%** | 25% | 11.2 |
| Verdict | PASS | PASS | **PASS** | | |

| Minutes | Rev 7 baseline | Chosen (200 runs) |
|---|---|---|
| L27 truck rubber (24 bundles, hands-on) | 6.0 min | **6.3 min** (+0.3) |
| L27 level, typical | 88.5 min | 88.8 min (+0.3) |
| L31–50 typical delta | 0 | **+4.0 min** |
| L31–50 hands-on delta | 0 | **+10.5 min** |
| Total typical active | 82.15 h | **82.21 h** |
| Total hands-on | 204.06 h | **204.25 h** |

Bills: L31–40 rubber 510 → 255, fuel 5,558 → 5,813 (+255); L27 truck 24 rubber and L41–50 rubber (780) unchanged. Tap raids: 0 broken taps of 139,193 L26+ raids.

## 6. Cure decision (resolved)

Kaleb's pick 2 (+5 to +6 s attended cure with the 0.5% cut) fails S1. Options, smallest change first:

1. **Smallest passing value: attended cure +0.75 s per bundle, with the 0.5% L31–40 cut.** All guards pass at 200 runs (S1 single +12.0%, margin 0.05 points, thin). L27 truck rubber 6.0 → 6.3 min. Rubber gets deeper through the 3 steps and the new resin input, but barely longer.
2. **Keep +5 to +6 s attended and accept an S1 exception** for the L29→L30 typical step (+28%). Hands-on pacing stays smooth; only the typical player's offline/daily timing shifts. This needs Kaleb's explicit exception.
3. **Keep +5 to +6 s, but make the cure attended only in part:** for example the player loads and turns the sheets once (≈ 0.75 s attended) and the rest of the 5–6 s cures while the player does other work in session (still active only). Same guard result as option 1 for pacing, while the rack shows a 5–6 s cure.

My recommendation: **option 3**, because it keeps Kaleb's visible longer cure and his 3-step chain while passing the guards.

**Resolved: Kaleb picked option 3 (11:01 PM ET, Dec 3): "5-6 s visible cure, only 0.75 s hands-on (Compass's pick)".** Locked as the chosen design in §0: visible cure **6.0 s**, of which **+0.75 s** is hands-on and 5.25 s runs in the background in the same session (not while the game is closed), with the 0.5% L31–40 cut.

## 7. Acceptance tests (pass/fail per mechanic)

| ID | Mechanic | Test | Pass | Fail |
|---|---|---|---|---|
| AT-1 | Tap unlock | Reach L26 and build `greenhouse_beds_2` | Tap kit appears on the 3 resin pines; L26 bill bundles unchanged from rev 7 | Kit missing, or L26 bundles increased |
| AT-2 | Tap active-only | Hang 3 buckets, end session for 2 h (inside offline cap) | Buckets at the level they had at session end | Any resin gained while away |
| AT-3 | Blend ratio | Load 1 crude + 1 resin at the refinery latex position | −1 crude, −1 resin, +1 latex, 3 s | Latex from one input alone |
| AT-4 | No rubber shortcut | Try to get rubber from the refinery | Refinery has no rubber position; rubber only from racks | Rubber made at the refinery |
| AT-5 | Cure session-only | Load latex on the racks, close the game for 2 h (inside the offline cap), reopen | Cure progress is exactly where it was at close; no rubber gained while closed | Any cure progress while the game is closed |
| AT-6 | Visible cure time | Time from loading latex to the rubber being ready, player staying or leaving in session | **6.0 s** visible | Other value |
| AT-15 | Visible vs hands-on split | Load latex on the racks, then walk away and do other work in the same session; measure the player's busy time at the racks and the time until the rubber is ready | Player busy at the racks **≤ 0.75 s**; rubber ready **6.0 s** after loading; the player can move, gather and pay pads during the 5.25 s background part | Player held at the racks for more than 0.75 s, rubber ready before 6.0 s, or the background part stops when the player walks away in session |
| AT-7 | Truck bill | L27 truck offer | 32 metal + 24 fuel + 24 rubber + 12 coal; rubber paid only from cured rubber | Different bill |
| AT-8 | Share delta | L31–40 bills after ChatGPT applies §3 | Rubber and fuel per level match the §3 table; level totals unchanged; L27 and L41–50 unchanged | Any other level changed |
| AT-9 | Raid hits taps | Let a raid reach the east treeline from L26 | Tap set takes 10% of gate-side damage; pine trunk undamaged | Pine felled, or taps never hit |
| AT-10 | Tap repair | Damage the taps to 50% and to broken | Repair 4 wood + 2 stone (50%), 7 wood + 4 stone (broken); no free repair; broken tap repaired, not rebought | Free repair or rebuy |
| AT-11 | Resin in progress | Break a tap with a full bucket; hold resin in stock | Bucket resin lost; stock, latex and rack rubber kept | Stock lost |
| AT-12 | No softlock | Break all 3 taps before buying the L27 truck | Taps repairable with gathered wood/stone; truck rubber still obtainable | Rubber unreachable |
| AT-13 | W3 | Count failed raids | Broken taps not counted; W3 ≤ 25% per band | Tap counted as failed site, or W3 > 25% |
| AT-14 | Pacing | 200-run sim with the chosen cure value | S1 rolling ≤ 7.1%, single ≤ 12%, drop within max(3%, 5 min); NG1 ≤ 12%; R2 ≤ 15%; R3 ≤ 30; W3 ≤ 25% | Any guard fails |

## 8. Rejected alternatives (brief)

- **Option B, refinery two-pass (crude → latex → rubber, no new raw input):** rejected by Kaleb's pick of A. Shallowest; no new source; +5 s fails S1 without a bill change.
- **Option C, resin-only (2 resin → latex → rubber, crude drops out):** rejected by Kaleb's pick of A. Decouples rubber from oil, doubles tree trips late, and needs a ruling on truck boost for tapping.

## 9. Sources

- `Docs/Design/T85-world1-economy-model.md` (rev 7), `Docs/Design/L11-50-level-spec.md:96`
- `Data/levels/world1_l11_l50.json` (rubber per item, L26 `greenhouse_beds_2`)
- `sim/economy_sim.py`, `sim/economy_w1.json`, `sim/economy_w1_levels.csv` (published rev 7 sim, unchanged)
- `sim/rubber_chain/rubber_chain_overlay.py` (this PR's sim overlay)
- `/workspace/havenline-audit/c1-scale-vs-reference-2026-12-03.md` (tree target 4.8–5.5 m)
