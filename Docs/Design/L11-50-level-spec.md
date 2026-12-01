# World 1, Levels 11–50: level spec (T85 rev 4)

**DRAFT. Not wired to the game.** December 31, 2026 is a playable milestone, not the full World 1 ship date. This is a data-only draft, not gameplay or release approval.

## Sources

- [Compass L1–10 baseline: rev 4.2 M2, paid repairs, corrected axe starts](https://github.com/ksolo21-web/HAVENLINE/tree/d0515872ed6a13730dd75587ba605fa628c42b67/Data/levels)
- [T85 Rev 4 CSV](https://github.com/ksolo21-web/HAVENLINE/blob/75c1089e5615eddce6214eaeb17b86f8025af63d/sim/economy_w1_levels.csv) and [model inputs](https://github.com/ksolo21-web/HAVENLINE/blob/75c1089e5615eddce6214eaeb17b86f8025af63d/sim/economy_w1.json)
- [Pinned engine](https://github.com/ksolo21-web/HAVENLINE/tree/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1): read only; Continue currently implements 1→2, not a level-data loader.
- [Reference freeze](https://github.com/ksolo21-web/HAVENLINE/pull/116): read only. No models, icons, or layout edits in this draft.

## Kaleb’s decisions and ground rules

Earn levels in order without forcing every in-level action into that order. No elapsed-time gate, payment, optional companion, or forced ad can be required to progress. A released and attainable source must exist for each required good before a project or customer requests it. If the only producer is lost, verify that stock on hand or another reachable source can fund the replacement. Don’t require the lost producer’s unavailable output. Level-ups carry forward earned assets, materials, roster and raid clock. World 1 stays playable after L50; future travel is separately gated by content release.

The [JSON](../../Data/levels/world1_l11_l50.json) uses the L1–10 shape. The [CSV](../../Data/levels/t85_rev4_w1_l11_l50.csv) copies the source header and rows 11–50 byte for byte. Named quotes are subtracted first; the remaining amount per kind follows the simulator’s integer split across the listed project IDs. All 11 bill keys have units. New kinds use T85 bundle accounting, without guessing a display multiplier. Steel is 2 metal + 1 coal. The frame uses 1 steel + 2 planks + 1 block. T85’s fuel accounting is not a finalized refinery or tank implementation.

## Camp state, bands and unlocks

L11 starts from the L10 end state: 7 axes, 2 survivors, tower tier 1, second expansion, both conveyors and an earned truck. Every later start state matches its predecessor’s end state. Nominal ownership does not imply equipment is undamaged.

| Levels | Usable goods added at band start | Recipes | Raiders incl. alphas / alphas | Gate HP |
|---|---|---:|---:|---:|
| 11–20 | Coal and fuel | 3 | 7 / 1 | 50 |
| 21–30 | Slate and metal | 3 | 8 / 2 | 52 |
| 31–40 | Steel | 4 | 10 / 2 | 54 |
| 41–50 | Reinforced frame | 5 | 10 / 3 | 56 |

9 axes at L12; recruits at L14/22/30/38; tower tiers 2–5 at L15/25/35/45. Live raids have 2,100–3,000 seconds of quiet between them. First warning is 1,200 seconds after the watchtower is built and then lasts 300 seconds. No raids before the watchtower. Forced fixture warnings do not change this live schedule.

## Test harness

All level-specific headless and Fold7 checks below are **TO-BUILD**. Use seed `113000 + local_level` and an isolated profile that can actually load preceding completion. In each run, prove exact bill, customer demand eligibility, no repeated credit, and a cold reopen with retained assets, roster and raid timer. Record source, data, fixture and device capture hashes. Twice the model time is a QA envelope, not a playable gate. Fold7 targets: 1080×2520 capture, 16.6667 ms frame budget, 50.0 ms hard cap. No device or runtime approval is asserted.

## Level detail and acceptance tests

| Level / proposed outcome | Bill (b) | p50 / p90 min | Demands | Specific future check |
|---|---:|---:|---:|---|
| W1-L11 Open coal and fuel supply | 396 | 21.0 / 21.8 | 5 | Coal and fuel become reachable before any mandatory demand. |
| W1-L12 Equip nine orbit axes | 424 | 23.5 / 24.0 | 6 | Apply the nine-axe upgrade only once; keep prior purchase history. |
| W1-L13 Maintain a steady fuel reserve | 439 | 24.0 / 24.3 | 6 | Load, use and replenish fuel without duplicating cargo. |
| W1-L14 Recruit a third survivor | 501 | 25.2 / 25.5 | 6 | A distinct third survivor completes one assigned job. |
| W1-L15 Raise the watchtower to tier 2 | 519 | 26.5 / 27.0 | 7 | Tier 2 visibly improves actual tower capability. |
| W1-L16 Balance workshop stock and fuel | 529 | 27.3 / 27.7 | 7 | Workshop inputs stay distinct across old and new recipes. |
| W1-L17 Keep a truck-run reserve | 547 | 28.8 / 29.3 | 7 | An empty tank can be recovered without driving the empty truck. |
| W1-L18 Stage materials for off-camp trips | 549 | 29.7 / 30.2 | 8 | Earn the staged supplies using World 1 sources only. |
| W1-L19 Supply a full camp work order | 567 | 31.0 / 31.5 | 8 | The mixed bill charges once; all pending orders remain attainable. |
| W1-L20 Prove a reliable fuel supply cycle | 577 | 31.8 / 32.5 | 8 | Resupply fuel following a complete trip. |
| W1-L21 Open slate and metal supply | 587 | 33.0 / 33.5 | 9 | Slate and metal enter separate stock before dependent demands. |
| W1-L22 Recruit a fourth survivor | 664 | 34.1 / 34.5 | 9 | A fourth worker cannot double-claim a reserved input. |
| W1-L23 Bring mineral stock through the warehouse | 691 | 34.8 / 35.7 | 9 | Two mineral types stay distinct on deposit and withdrawal. |
| W1-L24 Supply the workshop from multiple routes | 696 | 35.9 / 36.3 | 10 | A blocked route leaves another attainable way to obtain input. |
| W1-L25 Raise the watchtower to tier 3 | 733 | 36.8 / 37.0 | 10 | Tier 3 improves measured tower behavior and preserves gate access. |
| W1-L26 Stage metal for the next production tier | 742 | 37.9 / 38.3 | 10 | Reserve metal without requiring steel before it is obtainable. |
| W1-L27 Restock the camp after an expedition | 750 | 39.0 / 39.3 | 11 | Mixed cargo invoices and passive stock changes reconcile. |
| W1-L28 Run a mixed-material work order | 775 | 40.0 / 40.3 | 11 | Interrupt a mixed bill and reconcile it on restart. |
| W1-L29 Maintain mineral and fuel reserves | 789 | 41.2 / 41.7 | 11 | Recover from an interrupted depot transfer without stranding demand. |
| W1-L30 Recruit a fifth survivor | 870 | 41.8 / 42.0 | 12 | A fifth distinct living worker and assignment survive cold reopen. |
| W1-L31 Smelt the first steel for a work order | 907 | 44.3 / 44.5 | 12 | Use two metal and one coal for the steel result before the steel bill. |
| W1-L32 Keep coal supplied across fuel and steel jobs | 900 | 45.2 / 45.7 | 12 | Fuel and steel jobs cannot spend shared input twice. |
| W1-L33 Maintain steel output through restocking | 910 | 47.8 / 48.0 | 13 | Production resumes after a real material shortage clears. |
| W1-L34 Use steel in a camp works order | 917 | 49.2 / 49.7 | 13 | A works order consumes actual steel, not its raw equivalent. |
| W1-L35 Raise the watchtower to tier 4 | 946 | 51.0 / 51.7 | 13 | Tier 4 visibly improves a named defended approach. |
| W1-L36 Build a resilient steel supply cycle | 905 | 53.0 / 53.3 | 14 | Recover access to steel after a sole smelter outage without a circular bill. |
| W1-L37 Coordinate truck cargo and production inputs | 917 | 54.7 / 55.0 | 14 | Truck and production receipts reconcile against shared reserves. |
| W1-L38 Recruit a sixth survivor | 944 | 56.3 / 56.7 | 14 | The sixth worker is distinct; no seventh worker is created. |
| W1-L39 Prepare processed stock for frame assembly | 929 | 58.3 / 58.5 | 15 | Planks, blocks and steel conserve their identities through a mixed batch. |
| W1-L40 Sustain the steel workshops and camp stock | 917 | 60.3 / 60.3 | 15 | Two workshop chains keep accurate output under contention. |
| W1-L41 Assemble the first reinforced frames | 920 | 62.0 / 62.2 | 15 | Frame assembly debits one steel, two planks and one block. |
| W1-L42 Supply frame work without starving the saw or drill | 913 | 63.7 / 63.7 | 16 | Competing requests cannot double-spend saw or drill output. |
| W1-L43 Stage steel and finished frames for construction | 916 | 65.7 / 65.8 | 16 | Steel and frames stay distinctly retrievable in shared storage. |
| W1-L44 Replenish frame inputs after a work order | 926 | 67.7 / 67.8 | 16 | Refill depleted frame inputs from reachable supply routes. |
| W1-L45 Raise the watchtower to tier 5 | 949 | 69.2 / 69.2 | 17 | Tier 5 changes actual defense behavior and carries Tier 4 ownership history. |
| W1-L46 Finish a mixed steel and frame work order | 919 | 71.0 / 71.2 | 17 | A multi-recipe bill posts once across restart. |
| W1-L47 Keep supplies available through camp disruption | 926 | 72.7 / 72.7 | 17 | One real outage still permits an attainable recovery path. |
| W1-L48 Maintain late-camp production and reserves | 918 | 74.3 / 74.5 | 18 | Check late production and a full roster on device. |
| W1-L49 Prepare the final Frozen Home Camp works | 924 | 76.7 / 76.8 | 18 | Fund the final works entirely within released World 1. |
| W1-L50 Complete the Frozen Home Camp milestone | 927 | 78.0 / 78.2 | 18 | Persist the milestone once, retain the camp, and reject unreleased travel. |

## Cross-level checks

Run `python3 Data/levels/verify_world1_l01_l10.py` and `python3 Data/levels/verify_world1_l11_l50.py`. Both pass on Compass’s updated base. All 50 records pass, including the L10→L11 seam: p50 20.3→21.0 min; wood-equivalent 417.4→617.6. The sum of joined per-level p50 estimates is **33.68 h**; this is not a simulated full-campaign median.

**Compass G-M2 passes:** its L3–L10 guard excludes one-off unlocks, and L3→L4 now rises from 198 to 200 project bundles. **Joined M2 also passes:** L3–L50 project piles rise with steel and frame costs expanded into their input bundles as specified by T85 rev 4. These are different from simply counting each finished item as one bundle; extending the unweighted count into the processed-material tiers shows seven dips. L1–10 is inherited unchanged. The L11–50 economy rows remain pinned to T85 rev 4 pending the retune. Shared rule metadata follows Compass: every repair costs; no free-repair threshold.


## Engine and art handoff

Forge still needs the loader, durable receipts, save migration, optional-companion exit logic and cross-level raid state. Anvil and Loom own the steel and frame pipeline and presentation. Later resource bands need actual reachable sources and typed receiving. T11 basic and Fold7 performance were not started. Neither Godot nor the economy simulation was run for this data-only task.
