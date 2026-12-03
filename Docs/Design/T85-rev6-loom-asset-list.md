# T85 rev 6 Loom asset list (updated for rev 7)

**Rev 7 (Dec 2, Kaleb):** the snow garage and truck move from L10 to **L27** (truck 32 metal + 24 fuel + 24 rubber + 12 coal; garage 30w + 20s + 12 planks + 8 blocks), and **rubber** is a new resource made at the refinery. Rev 7 items are in the table just below; everything else is unchanged from rev 6.

## Rev 7 additions and changes

| Item | Reuse vs new | Notes | Priority |
|---|---|---|---|
| Rubber icon (HUD price text, inventory, bill line) | NEW icon | Same style and size as the coal / fuel / metal icons. Reads as a rolled sheet or bale of dark rubber, distinct from coal (black lump) and fuel (can). | later (first in the L27 bill) |
| Belt-scale rubber prop | NEW prop | A small rolled bale, about 0.40 m long × 0.30 m diameter (PROPOSED), so it clears the proposed 0.56 m belt with room to spare, like coal at 0.53 m. Stored in the storehouse; no belt dispatch in rev 7. | later |
| Refinery recipe switch | NEW small UI + a prop state on the refinery | Two-way toggle **fuel \| rubber**: an icon plate on the refinery (fuel can / rubber bale) and a short output change (can vs bale comes out). Active only: idle visual when the player is away. | later |
| Snow garage | existing model, **unlock moves to L27** | No art change needed for the move. The L27 caravan wagon bay reuses this shell, and both now arrive at L27. | later |
| Snow truck | existing model, **unlock moves to L27** | Optional (TBD, Kaleb): metal plating and rubber tyre detail to match the new bill. No new animation; the gather-speed ramp L28–33 is numbers only. | later |

World 1 L11–50 content for launch, plus the existing machines the economy uses. Gate and tower upgrades are **visual tiers only** (new look, same combat stats). Survivor 7 is not in the launch set.

Priority **Dec 31** means needed for the first playable stretch past L10 (L11–15 content plus the L10 intro and daily/offline UI). Everything else is later, still in the launch model.

## Machines Loom should build (some already started in PR #121 renders)

| Item | Reuse vs new | Notes | Priority |
|---|---|---|---|
| Oil pump (`oil_extractor`) | NEW model | Crude in the world; in L11+ bills as fuel's raw input | later (in world from L11) |
| Refinery | NEW model or reuse existing station if one is already blocked out | **Crude in; fuel or rubber out** (rev 7 recipe switch). No coal input. | later (fuel is 5–8% of every L11+ bill; rubber from L27) |
| Smelter | NEW model | Steel = 2 metal + 1 coal, **active only** (makes nothing offline). Unlocks L31. | later |
| Assembly station (used as the frame workbench) | NEW model | Frame = 1 steel + 2 planks + 1 blocks, **active only**. Unlocks L41. | later |
| Food counter | reuse the L1 customer counter if it already exists; otherwise NEW | Second lane at L14 is a reuse of this counter + a lane floor | Dec 31 (lane 2) / existing (L1 counter) |

## Machines Loom should skip for launch (cut list)

- **Forge** — not in the model.
- **Metal bench** — not in the model.
- **Separate material counter** — not in the model; the food / customer counter covers orders.
- **Truck dock** — not in the model. The snow garage + truck unlock at **L27** (rev 7; was L10), and the L27 caravan wagon bay reuses the garage shell.
- **Survivor 7** — cut. It alone drove the failed-raid rate too high for DC4. Survivors stay at 6, last recruit at L38. Crew cabin II (L39) is bunks + mess for survivors 5–6 only.
- **Post-L50 escalation art** — out of this list; the post-L50 loop stays on existing demands and raids.

## L10 intro and daily / offline UI (Dec 31)

| Item | Reuse vs new | Icons | Priority |
|---|---|---|---|
| End-of-L10 intro card (offline production + daily goals start at L11) | NEW UI card | — | Dec 31 |
| Daily-goals panel (3 goal cards + a 3-day bank counter) | NEW UI | goal-complete tick | Dec 31 |
| Offline "while you were away" summary card | NEW UI | — | Dec 31 |
| Storehouse upgrade 12 h badge (shown when the L21 upgrade is owned) | NEW icon / badge | offline-cap 12 h | later (L21) |

## L11–50 build and upgrade list

| Level | Item | Kind | Reuse vs new | Icons | Priority |
|---|---|---|---|---|---|
| 11 | smokehouse | building | NEW model | jerky icon (new good) | Dec 31 |
| 12 | woodshed | building | NEW model | — | Dec 31 |
| 13 | fence_segment_1 | upgrade | reuse fence piece | — | Dec 31 |
| 14 | customer_lane_2 | building | reuse counter + lane floor | — | Dec 31 |
| 15 | tower_tier_2_fittings | upgrade | reuse tower tier kit (ladder L2 at L15; fittings only) | — | Dec 31 |
| 16 | smokehouse_racks | upgrade | reuse smokehouse + racks | — | later |
| 17 | fence_segment_2 | upgrade | reuse fence piece | — | later |
| 18 | gate_visual_tier_1 | upgrade | reuse gate + metal-band decal; **visual tier, same stats** | — | later |
| 19 | woodshed_2 | upgrade | reuse woodshed + loft | — | later |
| 20 | tower_visual_tier_1 | upgrade | reuse tower + lens prop; **visual tier, same stats** | — | later |
| 21 | storehouse_upgrade | upgrade | reuse storage house + extension | offline-cap 12 h badge | later |
| 22 | survivor_4_cabin | building | NEW model (crew cabin; L33 and L39 reuse this shell) | — | later |
| 22 | fence_segment_3 | upgrade | reuse fence piece | — | later |
| 23 | caravan_post | building | NEW model | caravan-order icon | later |
| 24 | greenhouse | building | NEW model | food / greenhouse icon | later |
| 24 | workshop_tier_2 | upgrade | NEW model or reuse workshop + yard kit | — | later |
| 25 | tower_tier_3_fittings | upgrade | reuse tower tier kit (ladder L3 at L25) | — | later |
| 26 | greenhouse_beds_2 | upgrade | reuse greenhouse + beds | — | later |
| 27 | snow_garage + snow_truck (rev 7) | unlock | existing models | rubber icon (new) | later |
| 27 | caravan_wagon_bay | upgrade | reuse truck garage shell | — | later |
| 28 | gate_visual_tier_2 | upgrade | reuse gate + decal; **visual tier, same stats** | — | later |
| 29 | workshop_yard | upgrade | reuse stockpile pads | — | later |
| 30 | tower_visual_tier_2 | upgrade | reuse tower + lens prop; **visual tier, same stats** | — | later |
| 31 | smelter | building | NEW model | steel icon (exists from the rev 4 list) | later |
| 32 | coal_kiln | building | NEW model | coal icon (exists) | later |
| 33 | crew_cabin_1 | building | reuse L22 crew cabin | — | later |
| 34 | expansion_zone | building | NEW model | — | later |
| 35 | tower_tier_4_fittings | upgrade | reuse tower tier kit (ladder L4 at L35) | — | later |
| 36 | coal_kiln_2 | upgrade | reuse coal kiln | — | later |
| 37 | expansion_zone_2 | upgrade | reuse expansion props | — | later |
| 38 | gate_visual_tier_3 | upgrade | reuse gate + decal; **visual tier, same stats** | — | later |
| 39 | crew_cabin_2 | building | reuse L22 crew cabin + bunks / mess dressing | — | later |
| 40 | tower_visual_tier_3 | upgrade | reuse tower + lens prop; **visual tier, same stats** | — | later |
| 41 | frame_workbench | building | NEW model (the assembly station) | frame icon (exists from the rev 4 list) | later |
| 42 | wall_segment_1 | upgrade | NEW model | — | later |
| 43 | radio_tower_base | building | NEW model | — | later |
| 44 | wall_segment_2 | upgrade | reuse wall piece | — | later |
| 45 | tower_tier_5_fittings | upgrade | reuse tower tier kit (ladder L5 at L45) | — | later |
| 46 | contract_board | building | NEW model | contract icon (2-session badge) | later |
| 47 | radio_tower_mast | upgrade | reuse radio base + mast | — | later |
| 48 | gate_visual_tier_4 | upgrade | reuse gate + decal; **visual tier, same stats** | — | later |
| 49 | wall_segment_3 | upgrade | reuse wall piece | — | later |
| 50 | radio_tower_signal | upgrade | NEW model / FX on the L43 base | World 2 teaser card art | later |

**New models (launch):** smokehouse, woodshed, survivor_4_cabin / crew cabin, caravan_post, greenhouse, workshop_tier_2 (if not a reuse), smelter, coal_kiln, expansion_zone, frame_workbench (assembly station), wall_segment_1, radio_tower_base, contract_board, radio_tower_signal, plus oil pump, refinery, and the food counter if the L1 counter is not already a finished model.

**Reuse:** fence segments, customer lane 2, tower-tier fittings, smokehouse racks, woodshed loft, all gate and tower *visual* tiers, storehouse extension, greenhouse beds, caravan wagon bay (garage shell), workshop yard, second coal kiln, expansion zone II, crew cabins at L33 and L39, later wall segments, radio mast.

File in the repo: `Docs/Design/T85-rev6-loom-asset-list.md`.
