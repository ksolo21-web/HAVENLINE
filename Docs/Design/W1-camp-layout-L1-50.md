# World 1 camp layout, L1–L50

**Status** — proposed, awaiting Compass

## Inventory and sources

The layout uses metres. +X is east and +Z is south. Yaw is degrees around +Y, with a zero heading facing +Z. Positive yaw rotates +Z towards +X. Rectangles use local `[min_x, min_z, width, depth]` before yaw and translation. Coordinate precision is 0.01 m and yaw precision is 0.1°.

The campaign source is #143 at `068bdf777265deb4248839ca2670be4e5c8c5e5f`. It contains #137 at `c751336490b2c848c2005e244d555f01802c66cf`. Section C was absent, so this draft derives the proposed L2–L10 anchors and retains their pending status. #143 forked from the earlier #142 commit `53cb595c`. The re-fetched #142 head was `24171cbd66b0d0c0be78b15c8dc9eb0929158572`.

| Source | Inventory read |
| --- | --- |
| #118 at `2a94f59d1989a36f433c3e9a11d10bee1da7f0dc` | World 1 L11–L50 paid IDs, content steps, rev 7 CSV and level spec |
| #119 at `cf5061134d349b6cbefc7ed8f1fd5f9501747479` | World 1 L1–L10 design, visible pieces and programme timing. The re-fetched PR head matches the named branch. The brief's `b9f0d0fa1` is an older revision. |
| Forge at `6941b62512e2a406efce877d1999c4ddd4659718` | Storehouse shell, unchanged SITE, door dimensions and reshape calculation |
| Conveyor references at `be7754b0eedd79b41b787002d37ab254aa3f5fde` | Mouth transforms, reserved slots, markers, adapters and belt dimensions |
| T85 and Loom at `0c6ef5ea8c53ccd93e1936b3be4a1b3c1e5bb04a` | Rev 7 economy gates, past L10 references, asset provenance and undefined content |

There are 840 generic pads in the four late bands and 18 named L2–L10 projects. Repeated loader ID `survivor_recruit` is scoped by its purchase level. L1 keeps entries for every raw offer, including legacy aliases that the active campaign gates to later levels. Read the applicable purchase level and the L1 offer inventory separately when inspecting a snapshot.

The garage and truck are bought at L27. The garage bill is 30 wood, 20 stone, 12 planks and 8 blocks. The truck bill is 32 metal, 24 fuel, 24 rubber and 12 coal. Effects start at L28. The earlier #119 spec, older Loom revision and legacy Level 1 offer metadata refer to L10. The current #119 spec and Loom head both record the L27 ruling, while retaining historical L10 references. These source differences are logged for review.

## Questions for Compass

| ID | Level and loader IDs | Decision needed |
| --- | --- | --- |
| Q1 | L11–L50, every `Lnn_project_k` | What appears at each generic pad? Does paying it leave a physical piece? Each ID has a yard reservation of one common placeholder size. |
| Q2 | L11–L50, each `*_step1` and `*_step2` with its final content ID | Confirm that a multistep project has one payment pad and one retained finished-piece record. Confirm where repeated upgrades use the same structure. |
| Q3 | L13/17/22 `fence_segment_1/2/3`, L34 `expansion_zone`, L37 `expansion_zone_2`, L42/44/49 `wall_segment_1/2/3` | Confirm the court limits, expansion shapes and permanent runs. |
| Q4 | L11 onward, `oil_extractor`, `refinery`; L27 refinery switch | Confirm place, model, arrival gate, bill treatment and the rubber output mouth. The economy uses the machines before a paid machine item exists. |
| Q5 | L11 `smokehouse`, L12/19 `woodshed` / `woodshed_2`, L15/25/35/45 tower tiers and fittings, L16 `smokehouse_racks`, L21 `storehouse_upgrade`, L22/33/39 cabins, L23 `caravan_post`, L24 `greenhouse` / `workshop_tier_2`, L26 `greenhouse_beds_2`, L27 `caravan_wagon_bay`, L31 `smelter`, L32/36 kilns, L41 `frame_workbench`, L42/44/49 walls, L43/47/50 radio tower, L46 `contract_board` | Supply finished model bounds, roof and eave heights, and actual growth for shared upgrade sites. Placeholder dimensions reserve space and remain provisional. |
| Q6 | L11 coal and crude; L21 slate and metal; L28 truck routes | Confirm district choice, accessible approach, stock/count policy, winter road width and actual vehicle access. |
| Q7 | L14/22/30/38, `survivor_recruit`; L22 `survivor_4_cabin`, L33/39 `crew_cabin_1/2` | Supply survivor 3–6 spawns and cabin and bunk arrangements. |
| Q8 | Unscheduled, Tumbler and Midnight Man | Supply launch levels, if any, and whether either needs camp space. |
| Q9 | L1–L50 built paths and snow corridors; L28 truck blades | Confirm whether built paths will have an asset or construction mechanism and how snow routes persist. |
| Q10 | L10 `L10_project_1` and `L10_project_2`; L27 `snow_garage` and `snow_truck` | Confirm the fuel rack and crate apron locations and which garage/truck reservation to adopt. |
| Q11 | L9 bridge and all belts after L9 | Confirm native bridge geometry, future belt routes, storehouse port access and fittings. |

The storehouse remesh, crew lean-to, lantern posts and axe rack remain separate art follow-ups.

## Fixed geometry and clash decisions

Fixed proposal coordinates are the counter `(2.80, -9.00)`, cooker `(0.86, -6.20)`, drill `(-7.85, -1.55)`, second survivor `(1.90, 4.70)`, and storehouse SITE `(-3.05, -3.45)`. The selected Godot base independently reports cooker `(0.55, -6.20)` and drill `(-7.00, -1.55)`, and `setup_hauler()` uses the depot apron for the second survivor. The proposal uses the brief's fixed coordinates. The hearth, storehouse, cooker, saw, drill, watchtower and counter are movable by the player. These coordinates are defaults for the design; existing save transforms keep their runtime meaning.

Forge's west/east shell faces are −5.55/−0.55 and its rear/door faces are −5.70/−1.20. The +Z door is 1.65 m wide and 2.12 m high. It clears a 1.40 m path and the 1.90 m high, 0.31 m radius actor on a level approach. The reshaped GLB roof envelope is approximately X −5.78 to −0.32 and Z −5.96 to −0.91, with a maximum height of 3.57 m including the connected roof. The roof projection participates in planar clearance.

| Clash | Evidence and proposed resolution |
| --- | --- |
| Storehouse apron | The 2.613 m-wide purchase bracket probes at 2.158 m deep on #143. At Z −1.18 its north edge is −2.26, overlapping the shell by 1.06 m. Move the apron lateral and south of the eave to leave the door axis clear. The Forge branch keeps the old apron constant. |
| Existing court | Stage 1's north and west runs cross the shell. Stage 2 still clips it at X −5.50 and Z −5.50. Keep the original Stage 1 gate datum and treat the house as a Stage 2 purchase. Widen Stage 2 north and west, and carry the revised north provision forward as the camp expands. |
| Cooker apron | The runtime cooker input apron is at `(-0.39, -5.04)` for the base cooker. Applying the fixed cooker offset puts it at `(-0.08, -5.04)` and still crosses the house. Separate the purchase platform and move the input approach east/south of the shell. |
| Cooker body, blocking | The fixed 2.82 × 1.34 m body meets the house's east face at X −0.55 over 0.17 m of Z. Shell distance is 0.00 m and the projected eave overlaps. The smallest shell-only translation is 0.30 m east. A 0.53 m east translation to `(1.39, -6.20)` clears the rounded roof envelope too. These are separate proposals and require Compass approval. The layout keeps the fixed cooker location. |
| Drill, saw and hearth | The fixed drill body has 0.96 m shell clearance and 0.73 m to the rounded eave. The base drill gives 0.11 m shell clearance. The saw body clears the eave by 0.63 m horizontally, but its approach needs a separate apron check. The hearth's measured envelope also participates. |
| Garage/truck | The old payment spots are `(4.20,4.00)` and `(3.00,2.80)`. The runtime fence garage origin is `(5.85,5.40)`, yaw 180°, with truck parked at `(5.85,2.68)`. Reserve the measured garage and parked-truck site from L10 and put the L10 projects beside it so they can remain after L27. |
