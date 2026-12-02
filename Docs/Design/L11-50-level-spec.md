# World 1, Levels 11–50 — T85 rev 7 level data

**Authored-data PR only.** The source is T85 rev 7 at `ca21ddd39b9c6659b492fc196e8892597fa8c4b6`. The generator uses its frozen calibrated bills; it does not rebalance or recalibrate the economy. Gameplay loading, save migration, device performance and player testing remain separate implementation work.

## Requirements and source precedence

The task is to regenerate PR #118 on `chatgpt/l11-50-level-data-2026-11-30`, keep L1–10 exactly as PR #119, and publish with a normal push. Do not merge or change `main`.

GitHub checked at task start on 2026-12-02: #118 was open/draft at `c6a9762c5a7735ae288234db6f108249043e7017`; #119 was open/unmerged at `18f8dc3b9a45c294867b45fdfe90a898d9d2b358`; main was `172d3b56efe86f0c3c1436f2428781d43639f0da`. The four inherited L1–10 files in #118 were older than #119, so they were refreshed byte-for-byte from that exact PR head. They have no local tuning changes.

Primary sources, all at the pinned rev 7 commit:

- [Model code](https://github.com/ksolo21-web/HAVENLINE/blob/ca21ddd39b9c6659b492fc196e8892597fa8c4b6/sim/economy_sim.py)
- [Model inputs](https://github.com/ksolo21-web/HAVENLINE/blob/ca21ddd39b9c6659b492fc196e8892597fa8c4b6/sim/economy_w1.json)
- [Published 50-level CSV](https://github.com/ksolo21-web/HAVENLINE/blob/ca21ddd39b9c6659b492fc196e8892597fa8c4b6/sim/economy_w1_levels.csv)
- [Economy design and decisions](https://github.com/ksolo21-web/HAVENLINE/blob/ca21ddd39b9c6659b492fc196e8892597fa8c4b6/Docs/Design/T85-world1-economy-model.md)
- [Loom content and cut list](https://github.com/ksolo21-web/HAVENLINE/blob/ca21ddd39b9c6659b492fc196e8892597fa8c4b6/Docs/Design/T85-rev6-loom-asset-list.md)

The JSON records all five SHA-256 pins. `Data/levels/t85_rev7_w1_l01_l50.csv` preserves the rev 7 header and all L11–50 cells. For L1–10 it overlays every one of PR #119’s 34 source columns, including `Source`, without changing any cell text. The eight extra rev 7 columns (rubber, typical day/minutes, offline/daily shares, new content, new demand types and demand types) have no PR #119 counterpart and retain their published rev 7 cells. The joined CSV has its own SHA-256, distinct from the raw rev 7 CSV pin. `t85_rev7_source_contract.json` is an independently extracted oracle containing exact source item-price hashes, content effects, work coefficients and reference values; the verifier pins its SHA-256. It is generated from the source model, not the candidate JSON or candidate generator. The old `t85_rev4_w1_l11_l50.csv` is superseded and retained only as historical evidence; no new generator or acceptance command reads it.

### Owner-resolved rev 7 CSV discrepancy

Kaleb explicitly selected PR #119 at `18f8dc3b9a45c294867b45fdfe90a898d9d2b358` as the gated L1–10 source on 2026-12-02. These ten timing cells disagree with the raw rev 7 CSV and are copied from PR #119 in the combined CSV. The designer should reconcile the upstream rev 7 CSV; this PR does not retune either source or modify the source branch.

| Level | Field | Raw rev 7 CSV | Authoritative PR #119 / combined CSV |
|---|---|---:|---:|
| L2 | Model min | 11.8 | 12.0 |
| L2 | p50 min | 11.8 | 12.0 |
| L2 | p90 min | 11.8 | 12.0 |
| L3 | Model min | 13.2 | 13.0 |
| L3 | p50 min | 13.2 | 13.0 |
| L3 | p90 min | 13.2 | 13.0 |
| L8 | p90 min | 18.0 | 18.2 |
| L10 | Model min | 20.0 | 20.8 |
| L10 | p50 min | 19.8 | 20.3 |
| L10 | p90 min | 20.2 | 20.8 |

The raw rev 7 CSV's L1–10 model-minute sum is **156.6**. PR #119 and this combined CSV sum to **157.4**, matching the rev 7 design document's L10-fold statement. PR #119's L10 `Source` text is also preserved verbatim. No other overlapping early numeric cell differs. `CSV-JOIN` verifies all **340** authoritative early cells, all **80** source-backed early extension cells, and every L11–50 source cell independently of the generator.

### Prior accepted PR #118 rules retained

1. **All repairs cost the current item-level price fraction.** Tools, truck, gates, fences and equipment use `ceil(0.35 × level_price × missing/max)`, separately per material. There is no free-repair threshold field. A positive amount of damage and a positive material price always produce a positive charge. An undamaged item has no repair to charge. The old gate/fence formula still present in the source simulation is not copied into the candidate. The previously accepted PR #118 universal formula is retained; no equipment prices are invented.
2. **World 1 remains playable after L50 at existing demand and raid settings.** Historical escalation parameters left in the source config are not copied. The pinned Loom cut list and prior PR #118 instruction remain in force.
3. **Daily rewards are five minutes.** The source's numeric `daily_goal_hands_on_min` is 5.0 and the current design agrees. Stale seven-minute explanatory text is not copied.

The source's raid-rate and calendar-simulation results used its older gate formula. They are not presented as a fresh simulation of this candidate's universal gate-repair rule. The tests here validate the authored data contract and arithmetic.

## What the generated data contains

- 40 levels, 949 paid item/build steps, 42 new content entries and 591 customer demands.
- 284,596 displayed bill pieces over L11–50. Every individual item price and its order match the frozen source model.
- Buildings use three paid steps; upgrades use two. Their final step owns the content ID and applies its effect. Content costs are carved from the existing budget, not added on top: 6%, except the L14 second customer lane at 7%.
- Content construction bills omit steel/frame. The L31 smelter and L41 frame workbench can therefore be built before their own outputs are required.
- Receipts use `(world_id, local_level, item_id)`, so recurring `survivor_recruit` IDs at different levels cannot collide. Every new level states its preceding completion, paid item IDs and fulfilled eligible-demand count.
- All 40 transitions into L11–50 preserve the preceding end state. The garage and truck are paid at L27; truck ownership is false through L27 start, true at L27 end, and its gather/raid effects begin at L28. Recruits at L14/22/30/38 reach three/four/five/six survivors; six is the cap. Nine axes arrive at L12. Tower ladder upgrades remain at L15/25/35/45. Separate gate/tower visual tiers have empty combat effects.

### L27 garage, truck and rubber

Both named purchases are absorbed into L27's existing level bill. L27 totals **4,547 displayed bundles**; no second surcharge is added.

| Purchase | Exact bill |
|---|---|
| `snow_garage` | 30 wood + 20 stone + 12 planks + 8 blocks |
| `snow_truck` | 32 metal + 24 fuel + 24 rubber + 12 coal |

`truck_level` comes from the pinned economy JSON's `proposed.unlocks.truck_level` (27). The published CSV's `Truck` column describes activity during a level: `no` through L27, `yes` from L28. JSON ownership records the purchase at L27 end. Every subsequent level starts with the preceding end state.

| Active level | Truck gather multiplier | Hand wood bundles/min | Hand stone bundles/min |
|---|---:|---:|---:|
| L11–27 | 1.0 | 18.1 | 27.8 |
| L28 | 1.08 | 19.5 | 30.0 |
| L29 | 1.16 | 21.0 | 32.2 |
| L30 | 1.25 | 22.6 | 34.7 |
| L31 | 1.38 | 24.9 | 38.3 |
| L32 | 1.44 | 26.0 | 40.0 |
| L33–50 | 1.5 | 27.1 | 41.7 |

These hand rates are the published one-decimal CSV values. The work calculations retain the full source coefficients. `BOOST` checks exact source multipliers and rates, the non-decreasing L28–33 ramp, and 1.5 throughout L33–50.

Rubber first appears in the L27 truck bill (24 bundles); every L31–50 bill includes the exact rev 7 rubber amount. L28–30 have none. The source's later resource mix assigns rubber 1% in place of 1% fuel: the L31 band target is 6% fuel and the L41 band target is 5%, with the source's existing split ramp and rounding preserved. Recipes, bills and all cached totals come from the pinned source, without recalibration.

Raid sizes are **6w/1a at L11–20**, **6w/2a at L21–27**, **8w/2a at L28–30**, then the unchanged later source bands. In source terminology, `w` is total raiders including the alphas; it is not an extra wolf count on top of `a`.

`NG1-L28` has no exemption. L27 to L28 total wood-equivalent rises from the exact source 7,653.934646721515 to 8,420.585969043686: **10.0164341310%**, below 12%. The inherited content-adjusted `NG1` subtracts L28's 469.34954336283585 of new-content work and yields **3.8842999409%** (the design document's rounded 3.9%). Both checks run; neither substitutes for the other.

### Production and returning-player rules

Offline production and daily goals start at L11. Built, owned stations produce at 0.5× their active rate. Source base and added station rates receive the 2.2 multiplier. Offline kinds are wood, stone, meat, coal, slate, metal and crude. The saw and drill are accounted as their raw inputs. The coal kiln works offline. Smelter/frame crafting, rubber production, customers, demands, building and raids remain active-only.

The cap is eight hours. Owning the fully paid L21 `storehouse_upgrade` raises it to twelve; reaching L21 alone does not. Away time causes no raids, damage or decay; the raid clock pauses, existing stock remains at the cap, and backward clock movement earns zero.

There are three optional daily goals, each worth five minutes of hands-on materials toward remaining needs. Missed goals bank for three days, at most nine goals. Goal content comes from the current level. There is no timer prerequisite. The source personas are retained exactly: typical two 20-minute sessions, casual one 25-minute session, and binge one three-hour session.

Recipes retain source accounting: refinery `1 crude → 1 fuel` in 2 seconds; smelter `2 metal + 1 coal → 1 steel` in 4 seconds; frame workbench/assembly station `1 steel + 2 planks + 1 blocks → 1 frame` in 6 seconds. The refinery has no coal input. Its new `fuel | rubber` recipe switch also supports `1 crude → 1 rubber` in 3.0 seconds, active only; rubber is never produced offline and one rubber bundle is 10 units. Jerky orders unlock at L11, caravan at L23, contract at L46. The existing food/customer counter gains its second lane at L14; its paid effect adds two slots and applies the source 0.6 arrival multiplier.

The launch cut list is enforced against authored content: forge, metal bench, separate material counter, truck dock, survivor 7 and post-L50 escalation. Ad mechanics, loot boxes, gacha, energy walls and mandatory purchases are prohibited. Existing historical repository material is not reinterpreted as active level content.

## The three monotonic guards

| Guard | Exact source meaning | Checked domain |
|---|---|---|
| M1 | Gross work minutes and wood-equivalent both strictly increase. Gross work uses direct-player work plus the source demand service cost; cached totals alone cannot pass. | 49 adjacent pairs, L1→L50 |
| M2 | Recipe-expanded raw project pile increases. Early pinned levels exclude one-off unlock purchases. From L11, named unlocks and content have been absorbed into the source project budget and count within that budget. | 48 pairs arriving at L3–L50, including L2→L3 |
| M3 | All actual item-bill pieces increase, counting each processed good as one displayed piece. No raw-equivalent substitution. | 49 adjacent pairs, L1→L50 |

The source measures M1 using **gross work**, not the per-level hands-on p50. Published p50 dips can occur when earned production or session timing changes. No guard was weakened to accommodate those dips. The inherited early verifier still checks PR #119's model and p50 minutes against its own pinned CSV.

L1–10 bills match the new source, while its ten conflicting timing cells are resolved below in favour of PR #119. The four early files remain byte-identical to that pin, and the combined CSV uses its early values. New L11–50 minutes and typical-persona pacing fields match the rev 7 CSV. The superseded 32–40-hour campaign acceptance band remains inactive. Published L11–50 p50 values sum to 12,087.2 minutes; that sum is not a simulated campaign median. Calendar, hands-on and gross-work quantities remain distinct.

## Per-level content and bill crosswalk

Full per-resource and per-step bills are in `Data/levels/world1_l11_l50.json`. Gross work is shown to three decimals here; the machine data retains full source precision.

| Level | New content | Displayed pieces | Gross work min | Wood-equivalent | Demands |
|---|---|---:|---:|---:|---:|
| 11 | `smokehouse` | 2,124 | 156.883 | 2,802.7 | 7 |
| 12 | `woodshed` | 2,125 | 159.419 | 2,852.4 | 8 |
| 13 | `fence_segment_1` | 2,356 | 179.647 | 3,232.9 | 8 |
| 14 | `customer_lane_2` | 2,592 | 203.265 | 3,711.6 | 8 |
| 15 | `tower_tier_2_fittings` | 2,625 | 210.256 | 3,852.4 | 9 |
| 16 | `smokehouse_racks` | 2,910 | 237.232 | 4,375.8 | 9 |
| 17 | `fence_segment_2` | 3,191 | 264.738 | 4,912.4 | 9 |
| 18 | `gate_visual_tier_1` | 3,192 | 266.096 | 4,948.7 | 10 |
| 19 | `woodshed_2` | 3,538 | 304.551 | 5,700.9 | 10 |
| 20 | `tower_visual_tier_1` | 3,971 | 308.499 | 5,771.9 | 10 |
| 21 | `storehouse_upgrade` | 4,220 | 353.598 | 6,650.8 | 11 |
| 22 | `survivor_4_cabin`, `fence_segment_3` | 4,542 | 354.724 | 6,778.3 | 11 |
| 23 | `caravan_post` | 4,543 | 381.078 | 7,334.7 | 11 |
| 24 | `greenhouse`, `workshop_tier_2` | 4,544 | 385.866 | 7,441.0 | 12 |
| 25 | `tower_tier_3_fittings` | 4,545 | 387.709 | 7,486.5 | 13 |
| 26 | `greenhouse_beds_2` | 4,546 | 390.554 | 7,561.3 | 13 |
| 27 | `caravan_wagon_bay`, `snow_garage`, `snow_truck` | 4,547 | 394.226 | 7,653.9 | 14 |
| 28 | `gate_visual_tier_2` | 5,062 | 406.180 | 8,420.6 | 14 |
| 29 | `workshop_yard` | 5,468 | 448.070 | 9,947.7 | 14 |
| 30 | `tower_visual_tier_2` | 6,436 | 488.170 | 11,759.7 | 15 |
| 31 | `smelter` | 6,959 | 490.872 | 12,887.8 | 15 |
| 32 | `coal_kiln` | 7,253 | 546.601 | 14,997.3 | 15 |
| 33 | `crew_cabin_1` | 7,904 | 596.261 | 17,005.4 | 16 |
| 34 | `expansion_zone` | 8,554 | 662.544 | 18,998.7 | 16 |
| 35 | `tower_tier_4_fittings` | 8,555 | 675.998 | 19,458.5 | 16 |
| 36 | `coal_kiln_2` | 8,799 | 711.833 | 20,561.3 | 17 |
| 37 | `expansion_zone_2` | 9,889 | 826.884 | 24,011.6 | 17 |
| 38 | `gate_visual_tier_3` | 10,243 | 863.604 | 25,596.1 | 17 |
| 39 | `crew_cabin_2` | 10,244 | 892.018 | 26,517.4 | 19 |
| 40 | `tower_visual_tier_3` | 10,256 | 892.985 | 26,611.2 | 19 |
| 41 | `frame_workbench` | 10,486 | 897.118 | 26,707.3 | 19 |
| 42 | `wall_segment_1` | 10,845 | 903.335 | 26,840.2 | 20 |
| 43 | `radio_tower_base` | 11,168 | 908.064 | 26,945.7 | 20 |
| 44 | `wall_segment_2` | 11,440 | 912.538 | 27,049.2 | 20 |
| 45 | `tower_tier_5_fittings` | 11,726 | 918.481 | 27,180.6 | 21 |
| 46 | `contract_board` | 12,020 | 924.431 | 27,308.1 | 21 |
| 47 | `radio_tower_mast` | 12,426 | 944.437 | 27,884.9 | 21 |
| 48 | `gate_visual_tier_4` | 12,677 | 948.423 | 27,958.1 | 22 |
| 49 | `wall_segment_3` | 12,919 | 952.122 | 28,041.9 | 22 |
| 50 | `radio_tower_signal` | 13,156 | 956.085 | 28,134.5 | 22 |

## Executable acceptance

Run from the repository root after making the pinned source commit available:

```sh
python3 Data/levels/generate_world1_l11_l50.py
sha256sum Data/levels/world1_l11_l50.json Data/levels/t85_rev7_w1_l01_l50.csv > /tmp/havenline-rev7-first.sha256
python3 Data/levels/generate_world1_l11_l50.py
sha256sum -c /tmp/havenline-rev7-first.sha256
python3 Data/levels/verify_world1_l01_l10.py
python3 Data/levels/verify_world1_l11_l50.py
python3 Data/levels/test_world1_l11_l50.py
python3 Data/levels/generate_world1_l11_l50.py --check
```

The first verifier is the exact PR #119 script. The new verifier and negative-control suite return 0 only if every mandatory check passes; any violation returns nonzero. Both accept `--report PATH` for a JSON evidence record (the early verifier is unchanged and has its original CLI).

The generator reads the five exact source files using `git show` at the pinned commit. If that commit is not present, fetch the immutable commit without changing a branch:

```sh
git fetch origin ca21ddd39b9c6659b492fc196e8892597fa8c4b6
python3 Data/levels/generate_world1_l11_l50.py --check
```

An alternative is `--source-dir PATH`, where PATH contains the five exact source files under their original paths. Every file must match its pinned hash. Default generation writes only the new JSON and the joined CSV; it verifies all four L1–10 identities first. `--check` writes nothing and fails on a missing, altered or stale generated output. The independent source contract is an immutable acceptance oracle and is not rewritten by this generator.

### Mandatory checklist

| Requirement | Evidence |
|---|---|
| Exact source and preserved L1–10 | SOURCE, PIN119, CSV-JOIN, ROWS, ITEMS; five immutable source hashes and four early file identities |
| All 40 new levels and their content | COVERAGE, SCHEMA, CONTENT, UNLOCKS, JOINS, RAIDS, EXIT |
| No bill or work regressions | M1, M2, M3; seven deliberately reintroduced historical M3 dip cases |
| Paid repair for every damage amount | REPAIR; tiny damage, partial/full damage, exact rounding and current-price cases for five categories |
| Source offline/daily/recipe rules | OFFLINE, DAILY, RECIPES, RUBBER, DEMANDS; ownership/cap/clock and prohibited offline-production fixtures |
| No prohibited mechanics or cut items | PLEDGE, CUT, PETS, TRUCK; individual must-fail fixtures |
| Accurate totals and source pacing | TOTALS, S1, NG1, NG1-L28, BOOST, UNITS; S1 uses published rows, not a claimed fresh simulation |
| Real process failure on violation | Negative suite requires nonzero exit, the named FAIL guard, a final FAIL result and no traceback |
| Reproducible generation | Two separate generator processes produce byte-identical JSON and joined CSV; generator --check also verifies the checked-in outputs |
| Independent review and final evidence | `L11-50-rev7-validation.json`, bound to candidate/test source hashes |

## Handoff and resumable checkpoint

The remaining dependency is runtime integration: an actual loader, durable transactions, save migration, physically attainable resource routes, offline/daily state persistence, universal paid repairs and device evidence. This data PR implements none of those engine systems and does not mark them approved. Test vectors validate the data rules and reference arithmetic only.

For resumption, read this spec, the validation receipt and the JSON source pins; compare the live #118/#119 heads before further changes. Re-run the generator reproducibility check, both verifiers and the regression suite after a relevant mutation. Preserve the current task scope and all earlier source evidence. A later defect reopens the affected acceptance. Publish three new commits in order: tooling/tests/contract, regenerated data, then docs/evidence. Keep verifier and data changes in separate commits. Publish only by normal fast-forward push to #118's existing branch; no merge, force-push or main update is part of this task.
