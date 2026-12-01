# World 1, Levels 11–50 — T85 rev 6 level data

**Authored-data PR only.** The source is T85 rev 6 at `dab2daa4f01222995bf5d2537ef71c0f877588e3`. The generator uses its frozen calibrated bills; it does not rebalance or recalibrate the economy. Gameplay loading, save migration, device performance and player testing remain separate implementation work.

## Requirements and source precedence

The task is to regenerate PR #118 on `chatgpt/l11-50-level-data-2026-11-30`, keep L1–10 exactly as PR #119, and publish with a normal push. Do not merge or change `main`.

GitHub checked at task start on 2026-12-01: #118 was open/draft at `fdd03ff288d5984347769a8860b15ab208654283`; #119 was open/unmerged at `b9f0d0fa193c31da07866762814622d1c93581bf`; main was `172d3b56efe86f0c3c1436f2428781d43639f0da`. The four inherited L1–10 files in #118 were older than #119, so they were refreshed byte-for-byte from that exact PR head. They have no local tuning changes.

Primary sources, all at the pinned rev 6 commit:

- [Model code](https://github.com/ksolo21-web/HAVENLINE/blob/dab2daa4f01222995bf5d2537ef71c0f877588e3/sim/economy_sim.py)
- [Model inputs](https://github.com/ksolo21-web/HAVENLINE/blob/dab2daa4f01222995bf5d2537ef71c0f877588e3/sim/economy_w1.json)
- [Published 50-level CSV](https://github.com/ksolo21-web/HAVENLINE/blob/dab2daa4f01222995bf5d2537ef71c0f877588e3/sim/economy_w1_levels.csv)
- [Economy design and decisions](https://github.com/ksolo21-web/HAVENLINE/blob/dab2daa4f01222995bf5d2537ef71c0f877588e3/Docs/Design/T85-world1-economy-model.md)
- [Loom content and cut list](https://github.com/ksolo21-web/HAVENLINE/blob/dab2daa4f01222995bf5d2537ef71c0f877588e3/Docs/Design/T85-rev6-loom-asset-list.md)

The JSON records all five SHA-256 pins. `Data/levels/t85_rev6_w1_l01_l50.csv` is a byte-for-byte copy of the complete published CSV. `t85_rev6_source_contract.json` is an independently extracted oracle containing exact source item-price hashes, content effects, work coefficients and reference values; the verifier pins its SHA-256. It is generated from the source model, not the candidate JSON or candidate generator. The old `t85_rev4_w1_l11_l50.csv` is superseded and retained only as historical evidence; no new generator or acceptance command reads it.

### Three source conflicts resolved by the current instruction

1. **All repairs cost the current item-level price fraction.** Tools, truck, gates, fences and equipment use `ceil(0.35 × level_price × missing/max)`, separately per material. There is no free-repair threshold field. A positive amount of damage and a positive material price always produce a positive charge. An undamaged item has no repair to charge. The old gate/fence formula still present in the source simulation is not copied into the candidate. This task's explicit universal formula controls; no equipment prices are invented.
2. **World 1 remains playable after L50 at existing demand and raid settings.** Historical escalation parameters left in the source config are not copied. The current Loom cut list and task instruction control.
3. **Daily rewards are five minutes.** The source's numeric `daily_goal_hands_on_min` is 5.0 and the current design agrees. Stale seven-minute explanatory text is not copied.

The source's raid-rate and calendar-simulation results used its older gate formula. They are not presented as a fresh simulation of this candidate's universal gate-repair rule. The tests here validate the authored data contract and arithmetic.

## What the generated data contains

- 40 levels, 947 paid item/build steps, 42 new content entries and 591 customer demands.
- 292,569 displayed bill pieces over L11–50. Every individual item price and its order match the frozen source model.
- Buildings use three paid steps; upgrades use two. Their final step owns the content ID and applies its effect. Content costs are carved from the existing budget, not added on top: 6%, except the L14 second customer lane at 7%.
- Content construction bills omit steel/frame. The L31 smelter and L41 frame workbench can therefore be built before their own outputs are required.
- Receipts use `(world_id, local_level, item_id)`, so recurring `survivor_recruit` IDs at different levels cannot collide. Every new level states its preceding completion, paid item IDs and fulfilled eligible-demand count.
- All 40 transitions into L11–50 preserve the preceding end state. The truck is inherited from L10. Recruits at L14/22/30/38 reach three/four/five/six survivors; six is the cap. Nine axes arrive at L12. Tower ladder upgrades remain at L15/25/35/45. Separate gate/tower visual tiers have empty combat effects.

### Production and returning-player rules

Offline production and daily goals start at L11. Built, owned stations produce at 0.5× their active rate. Source base and added station rates receive the 2.2 multiplier. Offline kinds are wood, stone, meat, coal, slate, metal and crude. The saw and drill are accounted as their raw inputs. The coal kiln works offline. Smelter/frame crafting, customers, demands, building and raids remain active-only.

The cap is eight hours. Owning the fully paid L21 `storehouse_upgrade` raises it to twelve; reaching L21 alone does not. Away time causes no raids, damage or decay; the raid clock pauses, existing stock remains at the cap, and backward clock movement earns zero.

There are three optional daily goals, each worth five minutes of hands-on materials toward remaining needs. Missed goals bank for three days, at most nine goals. Goal content comes from the current level. There is no timer prerequisite. The source personas are retained exactly: typical two 20-minute sessions, casual one 25-minute session, and binge one three-hour session.

Recipes retain source accounting: refinery `1 crude → 1 fuel` in 2 seconds; smelter `2 metal + 1 coal → 1 steel` in 4 seconds; frame workbench/assembly station `1 steel + 2 planks + 1 blocks → 1 frame` in 6 seconds. The refinery has no coal input. Jerky orders unlock at L11, caravan at L23, contract at L46. The existing food/customer counter gains its second lane at L14; its paid effect adds two slots and applies the source 0.6 arrival multiplier.

The launch cut list is enforced against authored content: forge, metal bench, separate material counter, truck dock, survivor 7 and post-L50 escalation. Ad mechanics, loot boxes, gacha, energy walls and mandatory purchases are prohibited. Existing historical repository material is not reinterpreted as active level content.

## The three monotonic guards

| Guard | Exact rev 6 meaning | Checked domain |
|---|---|---|
| M1 | Gross work minutes and wood-equivalent both strictly increase. Gross work uses direct-player work plus the source demand service cost; cached totals alone cannot pass. | 49 adjacent pairs, L1→L50 |
| M2 | Recipe-expanded raw project pile increases. Early pinned levels exclude one-off unlock purchases. From L11, named unlocks and content have been absorbed into the source project budget and count within that budget. | 48 pairs arriving at L3–L50, including L2→L3 |
| M3 | All actual item-bill pieces increase, counting each processed good as one displayed piece. No raw-equivalent substitution. | 49 adjacent pairs, L1→L50 |

Rev 6 explicitly measures M1 using **gross work**, not the per-level hands-on p50. Published p50 dips can occur when earned production or session timing changes. No guard was weakened to accommodate those dips. The inherited early verifier still checks PR #119's model and p50 minutes against its own pinned CSV.

L1–10 bills match the new source, but a few early timing metadata values differ. Those files stay exactly as PR #119. New L11–50 minutes and typical-persona pacing fields match the rev 6 CSV. The superseded 32–40-hour campaign acceptance band is removed. Published L11–50 p50 values sum to 11,954.5 minutes; that sum is not a simulated campaign median. Calendar, hands-on and gross-work quantities remain distinct.

## Per-level content and bill crosswalk

Full per-resource and per-step bills are in `Data/levels/world1_l11_l50.json`. Gross work is shown to three decimals here; the machine data retains full source precision.

| Level | New content | Displayed pieces | Gross work min | Wood-equivalent | Demands |
|---|---|---:|---:|---:|---:|
| 11 | `smokehouse` | 2,237 | 133.600 | 3,483.8 | 7 |
| 12 | `woodshed` | 2,281 | 138.437 | 3,612.5 | 8 |
| 13 | `fence_segment_1` | 2,291 | 139.950 | 3,663.9 | 8 |
| 14 | `customer_lane_2` | 2,658 | 166.448 | 4,373.1 | 8 |
| 15 | `tower_tier_2_fittings` | 2,728 | 173.830 | 4,577.3 | 9 |
| 16 | `smokehouse_racks` | 3,072 | 198.208 | 5,252.1 | 9 |
| 17 | `fence_segment_2` | 3,483 | 227.796 | 6,072.2 | 9 |
| 18 | `gate_visual_tier_1` | 3,515 | 230.188 | 6,148.0 | 10 |
| 19 | `woodshed_2` | 3,860 | 260.073 | 6,982.5 | 10 |
| 20 | `tower_visual_tier_1` | 4,348 | 261.202 | 7,040.9 | 10 |
| 21 | `storehouse_upgrade` | 4,632 | 301.024 | 8,129.1 | 11 |
| 22 | `survivor_4_cabin`, `fence_segment_3` | 4,780 | 302.013 | 8,224.2 | 11 |
| 23 | `caravan_post` | 4,972 | 332.374 | 9,079.5 | 11 |
| 24 | `greenhouse`, `workshop_tier_2` | 5,039 | 341.253 | 9,333.0 | 12 |
| 25 | `tower_tier_3_fittings` | 5,208 | 354.191 | 9,701.0 | 13 |
| 26 | `greenhouse_beds_2` | 5,241 | 358.193 | 9,833.2 | 13 |
| 27 | `caravan_wagon_bay` | 5,263 | 361.832 | 9,943.6 | 14 |
| 28 | `gate_visual_tier_2` | 5,609 | 388.163 | 10,702.9 | 14 |
| 29 | `workshop_yard` | 6,526 | 451.311 | 12,498.6 | 14 |
| 30 | `tower_visual_tier_2` | 7,264 | 489.544 | 13,738.6 | 15 |
| 31 | `smelter` | 7,346 | 491.655 | 13,852.1 | 15 |
| 32 | `coal_kiln` | 7,461 | 546.970 | 15,528.0 | 15 |
| 33 | `crew_cabin_1` | 7,689 | 580.004 | 16,535.3 | 16 |
| 34 | `expansion_zone` | 8,228 | 637.009 | 18,255.5 | 16 |
| 35 | `tower_tier_4_fittings` | 8,553 | 676.784 | 19,481.3 | 16 |
| 36 | `coal_kiln_2` | 8,966 | 724.372 | 20,924.7 | 17 |
| 37 | `expansion_zone_2` | 9,948 | 830.611 | 24,118.7 | 17 |
| 38 | `gate_visual_tier_3` | 9,967 | 838.893 | 24,851.2 | 17 |
| 39 | `crew_cabin_2` | 10,116 | 884.731 | 26,302.7 | 19 |
| 40 | `tower_visual_tier_3` | 10,276 | 893.239 | 26,613.9 | 19 |
| 41 | `frame_workbench` | 10,506 | 897.423 | 26,711.9 | 19 |
| 42 | `wall_segment_1` | 10,861 | 903.191 | 26,830.1 | 20 |
| 43 | `radio_tower_base` | 11,186 | 908.817 | 26,964.7 | 20 |
| 44 | `wall_segment_2` | 11,457 | 912.748 | 27,050.9 | 20 |
| 45 | `tower_tier_5_fittings` | 11,740 | 918.829 | 27,188.5 | 21 |
| 46 | `contract_board` | 12,033 | 924.277 | 27,299.9 | 21 |
| 47 | `radio_tower_mast` | 12,436 | 944.047 | 27,869.3 | 21 |
| 48 | `gate_visual_tier_4` | 12,691 | 948.888 | 27,969.9 | 22 |
| 49 | `wall_segment_3` | 12,933 | 952.782 | 28,058.4 | 22 |
| 50 | `radio_tower_signal` | 13,169 | 956.754 | 28,151.4 | 22 |

## Executable acceptance

Run from the repository root:

```sh
python3 Data/levels/verify_world1_l01_l10.py
python3 Data/levels/verify_world1_l11_l50.py
python3 Data/levels/test_world1_l11_l50.py
python3 Data/levels/generate_world1_l11_l50.py --check
```

The first verifier is the exact PR #119 script. The new verifier and negative-control suite return 0 only if every mandatory check passes; any violation returns nonzero. Both accept `--report PATH` for a JSON evidence record (the early verifier is unchanged and has its original CLI).

The generator reads the five exact source files using `git show` at the pinned commit. If that commit is not present, fetch the immutable commit without changing a branch:

```sh
git fetch origin dab2daa4f01222995bf5d2537ef71c0f877588e3
python3 Data/levels/generate_world1_l11_l50.py --check
```

An alternative is `--source-dir PATH`, where PATH contains the five exact source files under their original paths. Every file must match its pinned hash. Default generation writes only the new JSON and full source CSV; it verifies all four L1–10 identities first. `--check` writes nothing and fails on a missing, altered or stale generated output. The independent source contract is an immutable acceptance oracle and is not rewritten by this generator.

### Mandatory checklist

| Requirement | Evidence |
|---|---|
| Exact source and preserved L1–10 | SOURCE, PIN119, ROWS, ITEMS; five immutable source hashes and four early file identities |
| All 40 new levels and their content | COVERAGE, SCHEMA, CONTENT, UNLOCKS, JOINS, RAIDS, EXIT |
| No bill or work regressions | M1, M2, M3; seven deliberately reintroduced historical M3 dip cases |
| Paid repair for every damage amount | REPAIR; tiny damage, partial/full damage, exact rounding and current-price cases for five categories |
| Source offline/daily/recipe rules | OFFLINE, DAILY, RECIPES, DEMANDS; ownership/cap/clock and prohibited offline-production fixtures |
| No prohibited mechanics or cut items | PLEDGE, CUT, PETS, TRUCK; individual must-fail fixtures |
| Accurate totals and source pacing | TOTALS, S1, NG1, UNITS; S1 uses published rows, not a claimed fresh simulation |
| Real process failure on violation | Negative suite requires nonzero exit, the named FAIL guard, a final FAIL result and no traceback |
| Reproducible generation | Generator --check; exact JSON and source CSV bytes |
| Independent review and final evidence | `L11-50-rev6-validation.json`, bound to candidate/test source hashes |

## Handoff and resumable checkpoint

The remaining dependency is runtime integration: an actual loader, durable transactions, save migration, physically attainable resource routes, offline/daily state persistence, universal paid repairs and device evidence. This data PR implements none of those engine systems and does not mark them approved. Test vectors validate the data rules and reference arithmetic only.

For resumption, read this spec, the validation receipt and the JSON source pins; compare the live #118/#119 heads before further changes. Re-run the four commands after any mutation. Preserve the current task scope and all earlier source evidence. A later defect reopens the affected acceptance. Publish only by normal fast-forward push to #118's existing branch; no merge, force-push or main update is part of this task.
