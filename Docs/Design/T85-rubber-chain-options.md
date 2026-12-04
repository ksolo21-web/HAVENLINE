# T85: rubber chain options (design only, draft for Kaleb)

- Author: Compass (design). Date: Thu 2026-12-03, ET.
- Base: `main` @ `c7749caf` (contains T85 rev 7 via #122, and the L11–50 data via #118).
- Status: **proposal. Nothing here is approved.** Only Kaleb approves. No code, no bill data and no ChatGPT-owned L11–50 files are changed by this doc.
- Ask (Kaleb, via Alfred, Dec 3, 9:51 PM ET): the rev 7 rubber source is too easy. Propose 2–3 deeper rubber chains with several processing steps.
- Guard numbers below are **analytic estimates, not simmed.** They add or remove rubber seconds on the published "Typical active min (p50)" column and recompute S1 on that series. No 20-run or 200-run sim was run (usage cap).

## 1. What rev 7 does today

| Item | Rev 7 | Source |
|---|---|---|
| Recipe | 1 crude → 1 rubber at the refinery, 3.0 s, **active only**; refinery switch fuel \| rubber | T85-world1-economy-model.md §5 (rev 7) "Rubber"; L11-50-level-spec.md:96 |
| Bundle | 1 bundle = 10 units | field_progression.gd:114 |
| Crude rate | 5 b/min hand, including the walk (12 s per bundle); × truck boost from L28 | economy_w1.json `crude_hand_rate_bpm`; `truck_boost_by_level` |
| Truck boost | 1.08 (L28), 1.16, 1.25, 1.38, 1.44, 1.5 from L33 | same |
| Where rubber is billed | L27 truck 24 rubber (truck price 32 metal + 24 fuel + 24 rubber + 12 coal); 1% share of every L31–50 bill, taken from fuel | T85 §5 (rev 7) |
| Rubber bundles L31–50 | **1,290** (L31 6 … L40 97 … L50 66) | `Data/levels/world1_l11_l50.json` |
| Code | rubber has no gameplay source; not in `Inventory.KINDS` | field_carry.gd:589 (per brief) |
| Garage | 30 wood + 20 stone + 12 planks + 8 blocks (no rubber) | rev 7 |

**Modelled rev 7 rubber time per bundle** = crude seconds + 3 s craft:

| Level | Crude s/bundle | Rev 7 rubber s/bundle |
|---|---:|---:|
| L27 | 12.0 | **15.0** → 24 bundles = **6.0 min** |
| L31 | 8.7 | 11.7 |
| L40–50 | 8.0 | 11.0 |

L31–50 rev 7 rubber ≈ 236 min of typical active time (analytic).

**Why it reads as too easy:** one input, one station, one 3 s craft, and the only choice is a switch position. Nothing is carried between stations and nothing is planned ahead.

**Published rev 7 guards (200 runs, seed 8501), the baseline:**
- S1: worst 5-level rolling **+7.0% ending L32** (limit 7.1%); largest single step **+11.4% at L31** (limit 12%); tightest drop −4.3 min at L50.
- NG1: worst +11.4% at L37; L27→L28 +3.9%.
- R3: truck rebuy 6.4 / 7.4 / 8.3 / 9.3 / 8.4 min of band income (target 20, limit 30).

My analytic S1 on the published CSV gives rolling +6.98% and single +11.40%, which matches the published baseline closely.

## 2. The budget for "deeper": how much time can rubber gain?

Adding seconds to every rubber bundle raises L27 and L31–50 together. The tight guard is the S1 5-level rolling average ending L35.

| Extra serial seconds per rubber bundle | Worst rolling S1 | Largest single step | L27 rubber min (24 b) | L31–50 change |
|---:|---:|---:|---:|---:|
| 0 (rev 7) | +6.98% end L28 | +11.40% L31 | 6.0 | 0 |
| +1.0 | +7.02% end L35 | +11.50% L31 | 6.4 | +21.5 min |
| **+1.5** | **+7.07% end L35** | +11.55% L31 | 6.6 | +32 min |
| +2.0 | **+7.12% end L35: FAIL** | +11.59% L31 | 6.8 | +43 min |
| +5.0 | +7.43% end L35: FAIL | +11.88% L31 | 8.0 | +107 min |

**Finding:** with the bills as they are, rubber can gain at most about **+1.5 s per bundle** (+10%) before S1 fails. So the depth has to come from **more steps, a new raw input, carrying between stations and planning**, not from a much longer clock. A longer chain is possible only with a bill rebalance (§6).

Also: a serial step that makes the player stand and wait is dead time on mobile. Every option below makes station steps **overlapped**: the player loads the station and can do other work while it runs, but it only advances during an active session.

## 3. Three options

All options: no forge, metal bench, material counter or truck dock. Nothing paid, no timers sold, no energy. Truck and garage prices unchanged. Rubber bill counts unchanged unless §6 says otherwise.

### Option A (RECOMMENDED): pine resin + crude → latex → rubber, on the refinery and the smokehouse racks

**Chain (3 player steps, 2 existing stations, 1 new raw input):**

| Step | Where | Recipe | Time | Offline? |
|---|---|---|---|---|
| 1. Tap resin | 3 marked resin pines outside the palisade (east treeline) | tap → 1 resin bundle per bucket | bucket fills in 90 s while in session; collection visit ≈ 3 s per bundle | **No.** Buckets fill only during active sessions (see below). |
| 2. Blend latex | existing **refinery** (third switch position: fuel \| rubber \| **latex**) | 1 crude + 1 resin → 1 latex | 3 s | No |
| 3. Cure | existing **smokehouse racks** (L16 upgrade; rubber curing rack slot) | 1 latex → 1 rubber | 8 s rack time, **overlapped**; player load ≈ 1 s | No |

- If every step were serial, one rubber bundle at L27 would cost tap 3 + crude 12 + blend 3 + cure 8 = 26 s (+11 s vs rev 7), which fails S1.
- **Pacing model used here:** the resin bucket fills while the player does other work (about 3 s of visits per 3 bundles, so ≈ 1 s per bundle), and the rack cure overlaps with other work (load ≈ 0.5 s). Modelled serial cost **+1.5 s per bundle**.

**Stations, unlocks, prices:**
- No new building. The refinery gains a third switch position; the smokehouse racks gain a curing slot.
- **Tap kit** (spouts and buckets for 3 pines): unlock **L26**, so the player learns tapping one level before rubber is billed at L27. Proposed price **20 wood + 10 stone**, **paid inside L26's existing named item** (`greenhouse_beds_2`) with no added bundles. If Kaleb wants it as its own offer, it must swap an equal number of bundles out of L26 projects (ChatGPT-style delta; not applied).

**Offline:** all three rubber steps stay **active only**, as in rev 7. Crude can still bank offline from the oil extractor, but it is not rubber. Resin buckets do not fill while away and racks do not cure while away. Reason: letting any step run offline would make rubber cheaper in active minutes than rev 7, the opposite of Kaleb's concern.

**Tree scale-up check (2026-12-03):** resource trees go from 2.24 m to about **5.0 m** (4.8–5.5 m). Tap hardware sits at **1.0–1.2 m** on the trunk, reachable by the 1.90 m lead. Trunk collision width stays at today's size, so walking paths are unchanged. Resin pines are outside the palisade, so they do not crowd the yard.

**Loom (carry and visuals):**
- Carried items: **resin bucket** (amber, lidded), **latex tray** (pale, milky), **rubber bundle** (dark sheets). All stay under the carry `PACK_TOP` 1.86 m.
- Tree: diagonal bark cut, spout, hanging bucket; full bucket shows a resin line.
- Refinery: third switch lever position and a latex output tray.
- Smokehouse racks: rubber sheets hanging on one rack tier, with a light smoke wisp while curing.
- Worker anims: tap-and-hang bucket, pour bucket into refinery, hang sheets on racks. Reuse existing carry and pour cycles where possible.

**Effect on bills:**
- L27 truck 24 rubber: **6.0 → about 6.6 min** modelled (+1.5 s/bundle). The 24-bundle count is unchanged.
- Garage: unchanged (no rubber).
- L31–50: bundle counts unchanged; **about +32 min** typical active across L31–50 (analytic, +1.5 s/bundle).

**Guards (analytic):** S1 rolling **+7.07%** (limit 7.1%), single **+11.55%** (limit 12%): **PASS, thin**. Drops unchanged (−4.3 min L50). NG1: rubber's wood-eq rises about 10%, and rubber is 1% of L31+ bills, so NG1 moves about +0.1%: **PASS**. R3: the 24 rubber in a rebuy add about 0.6 min, still far under 20: **PASS**.

**Acceptance tests:**
1. **AT-A1 tap active-only.** Start a session, hang 3 buckets, end the session for 2 h (inside the offline cap). Pass: all 3 buckets are empty or at the level they had at session end. Fail: any resin gained while away.
2. **AT-A2 blend ratio.** Load 1 crude + 1 resin, run latex. Pass: −1 crude, −1 resin, +1 latex, 3 s. Fail: latex from crude alone or resin alone.
3. **AT-A3 cure active-only and overlapped.** Load latex on the racks, leave. Pass: no rubber while away. In session, the player can move and pay pads while the rack cures, and 1 latex gives 1 rubber after 8 s.
4. **AT-A4 truck bill.** At L27 the truck offer reads 32 metal + 24 fuel + 24 rubber + 12 coal, and rubber can only be paid from cured rubber.
5. **AT-A5 pacing.** Recompute S1 on typical active minutes with the chain. Pass: rolling ≤ 7.1%, single ≤ 12%.
6. **AT-A6 tap reach.** With trees at 5.0 m, the tap and bucket are between 1.0 and 1.2 m high and the trunk collision radius is unchanged.

**Risks:**
- S1 headroom is only about 0.03 points. If play tests show players standing at the racks, the modelled seconds rise and S1 fails.
- A third refinery switch position can confuse players; needs clear icons.
- Resin pines outside the fence are exposed during raids; decide if taps can be damaged (proposal: no, taps are not raid sites).
- Rubber is still not in `Inventory.KINDS` or saves; Forge ask stays.

### Option B: refinery two-pass, crude → latex → rubber (no new raw input, no new art beyond trays)

**Chain (2 station passes at one existing station):**

| Step | Where | Recipe | Time | Offline? |
|---|---|---|---|---|
| 1. First pass | refinery, switch position **latex** | 1 crude → 1 latex | 4 s | No |
| 2. Carry | refinery output tray → refinery input | move 1 latex tray | ≈ 2 s | n/a |
| 3. Second pass | refinery, switch position **rubber** | 1 latex → 1 rubber | 2 s | No |

- Per bundle at L27: crude 12 + 4 + 2 + 2 = **20 s (+5 s)**. If the carry is skipped by belts at higher levels, +3 s.
- Depth comes from the intermediate and the switch, but there is **no new raw source**. It is the shallowest answer to "too easy".

**Stations, unlocks, prices:** none new. Refinery switch gets a latex position. No price.

**Offline:** both passes active only, same as rev 7.

**Loom:** latex tray (pale), refinery switch with 3 icons, rubber output. No tree work, no worker anims beyond existing refinery use.

**Effect on bills:** counts unchanged. L27 rubber **6.0 → 7.2 min** (+5 s). L31–50 **about +65 min**.

**Guards (analytic):** S1 rolling **+7.22% end L35: FAIL**; single +11.69%. NG1 about +0.05%: pass. R3 pass.
**Rebalance to pass:** cut the L31–40 rubber share from 1% to about 0.5% (delta for ChatGPT), or make the second pass overlapped. With the L31–40 share halved, the earlier attended case passed at +7.02%. DC2 type count still rises because rubber stays above zero.

**Acceptance tests:**
1. **AT-B1:** latex cannot be used as rubber in any bill.
2. **AT-B2:** second pass needs latex in the refinery input; crude alone in rubber position does nothing.
3. **AT-B3:** neither pass advances while away.
4. **AT-B4:** S1 recompute after the L31–40 share delta: rolling ≤ 7.1%.

**Risks:** least depth; S1 fails without a bill change; moving trays inside one station can feel like busywork.

### Option C: resin-only chain, tap → coagulate → cure (crude drops out of rubber)

**Chain (3 steps, new raw from trees, smokehouse):**

| Step | Where | Recipe | Time | Offline? |
|---|---|---|---|---|
| 1. Tap resin | 3 marked resin pines | tap → 1 resin bundle | ≈ 9 s per bundle including the walk | No |
| 2. Coagulate | existing **smokehouse** (L11) | 2 resin → 1 latex | 3 s | No |
| 3. Cure | existing **smokehouse racks** (L16) | 1 latex → 1 rubber | 6 s rack, overlapped; load ≈ 1 s | No |

- Uses **2 resin bundles per 1 rubber bundle**, which doubles tap trips. That is where the depth comes from.
- Per bundle at L27 with both taps: about 18 s + 3 + 1 ≈ 22 s if serial; with boosted, overlapped tapping about **14–15 s**.

**Stations, unlocks, prices:** tap kit as in A (L26, inside existing L26 item). No new building.

**Offline:** all active only.

**Loom:** as A, plus a coagulating vat look on the smokehouse; no refinery change.

**Effect on bills:** counts unchanged. L27 rubber about **5.6–6.0 min**. Because tapping does not get the truck boost unless we give it one, L31–50 can be **slower than rev 7 by up to about +20 to +85 min** depending on whether the truck boost applies to tapping.

**Guards (analytic):** with truck-boosted tapping, S1 rolling **+7.07%**: pass, thin. Without the boost: **+7.30%: FAIL**. NG1 pass. R3 pass.

**Acceptance tests:**
1. **AT-C1:** 2 resin → 1 latex at the smokehouse; 1 latex → 1 rubber on racks.
2. **AT-C2:** no rubber from crude.
3. **AT-C3:** tapping and both smokehouse steps do not advance while away.
4. **AT-C4:** if the truck is owned, check whether tap yield rises; the design says **no** unless Kaleb wants it.

**Risks:** decouples rubber from oil, so the oil well loses a late sink. Needs a ruling on truck boost for tapping. Two resin per rubber is a lot of tree trips late (L40 has 97 rubber = 194 resin).

## 4. Comparison

| | A resin + crude (rec.) | B refinery two-pass | C resin-only |
|---|---|---|---|
| Player steps | 3 | 2–3 | 3 |
| New raw input | resin | none | resin |
| Stations used | refinery + smokehouse racks (existing) | refinery (existing) | smokehouse + racks (existing) |
| New buildings | none | none | none |
| L27 rubber min (modelled) | ≈ 6.6 | ≈ 7.2 | ≈ 5.6–6.0 |
| L31–50 typical active change | ≈ +32 min | ≈ +65 min | 0 to +85 min |
| S1 (analytic) | PASS +7.07% | FAIL +7.22% without rebalance | PASS +7.07% only if tapping gets truck boost |
| NG1 / R3 | PASS / PASS | PASS / PASS | PASS / PASS |
| Offline | all active only | all active only | all active only |

## 5. Recommendation

**Option A.** It answers Kaleb's "too easy" with a new raw input (tapped resin), a second input (crude) and a second station (smokehouse racks), while keeping the refinery in the chain. It needs no new building and no cut-list item. With overlapped curing and batched tapping it stays inside S1 by a small margin, and no bill counts change, so ChatGPT has nothing to re-pin unless Kaleb wants the longer variant.

## 6. If Kaleb wants rubber to take clearly longer

Analytic: an attended cure (+5 to +6 s per bundle) fails S1 (rolling +7.4% to +7.5%). It passes if the **L31–40 rubber share drops from 1% to 0.5%**, with the removed bundles returned to fuel. That is a **delta for ChatGPT** to apply in the L11–50 data; this doc does not edit those files. DC2 still rises because rubber remains a billed kind. Needs a 20-run check before it is published.

## 7. Open questions for Kaleb

1. Is depth from more steps enough, or should rubber also cost more minutes (needs the §6 delta)?
2. Should resin pines be raid-proof (proposal: yes)?
3. Tap kit as part of an existing L26 item, or its own small offer with an equal swap?

## 8. Sources

- `Docs/Design/T85-world1-economy-model.md` (rev 7, rubber, guards)
- `Docs/Design/L11-50-level-spec.md:96` (recipes, active-only rubber)
- `Data/levels/world1_l11_l50.json` (rubber bundles per level, station item sizes)
- `/workspace/havenline-audit/c1-scale-vs-reference-2026-12-03.md` (tree target 4.8–5.5 m)
