# World 1 camp layout, L1–L50

**Status** — proposed, awaiting Compass

## Inventory and sources

The layout uses metres. +X is east and +Z is south. Yaw is degrees around +Y, with a zero heading facing +Z. Positive yaw rotates +Z towards +X. Rectangles use local `[min_x, min_z, width, depth]` before yaw and translation. Coordinate precision is 0.01 m and yaw precision is 0.1°.

The campaign source is #143 at `068bdf777265deb4248839ca2670be4e5c8c5e5f`. It contains #137 at `c751336490b2c848c2005e244d555f01802c66cf`. Section C was absent, so this draft derives the proposed L2–L10 anchors and retains their pending status. #143 forked from the earlier #142 commit `53cb595c`. The re-fetched #142 head was `24171cbd66b0d0c0be78b15c8dc9eb0929158572`.

| Source | Inventory read |
| --- | --- |
| #118 at `7158f4be8ad7f4bdb18e02d984757de735dec126` | World 1 L11–L50 paid IDs, content steps, rev 7 CSV and level spec. #118 advanced from `2a94f59d` during review. The join provenance changed and the paid IDs and level rows matched. |
| #119 at `cf5061134d349b6cbefc7ed8f1fd5f9501747479` | World 1 L1–L10 design, visible pieces and programme timing. The re-fetched PR head matches the named branch. The brief's `b9f0d0fa1` is an older revision. |
| Forge at `6941b62512e2a406efce877d1999c4ddd4659718` | Storehouse shell, unchanged SITE, door dimensions and reshape calculation |
| Conveyor references at `be7754b0eedd79b41b787002d37ab254aa3f5fde` | Mouth transforms, reserved slots, markers, adapters and belt dimensions |
| T85 and Loom at `0c6ef5ea8c53ccd93e1936b3be4a1b3c1e5bb04a` | Rev 7 economy gates, past L10 references, asset provenance and undefined content |

There are 840 generic pads in the four late bands and 18 named L2–L10 projects. Repeated loader ID `survivor_recruit` is scoped by its purchase level. L1 keeps entries for every raw offer, including legacy aliases that the active campaign gates to later levels. Read the applicable purchase level and the L1 offer inventory separately when inspecting a snapshot. The L1 survivor rescue and optional owl are separate worksite payments with temporary floor markers. Their native centres come from `field_worksites.gd` and `field_crew.gd`.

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

Fixed proposal coordinates are the counter `(2.80, -9.00)`, cooker `(0.86, -6.20)`, drill `(-7.85, -1.55)`, second survivor `(1.90, 4.70)`, and storehouse SITE `(-3.05, -3.45)`. The selected Godot base independently reports cooker `(0.55, -6.20)` and drill `(-7.00, -1.55)`, and `setup_hauler()` uses the depot apron for the second survivor. The proposal uses the brief's fixed coordinates. The hearth, storehouse, cooker, saw, drill, watchtower and counter are movable by the player. These coordinates are defaults for the design. Saved transforms keep their runtime meaning.

Forge's west/east shell faces are −5.55/−0.55 and its rear/door faces are −5.70/−1.20. The +Z door is 1.65 m wide and 2.12 m high. It clears a 1.40 m path and the 1.90 m high, 0.31 m radius actor on a level approach. The reshaped GLB roof envelope is approximately X −5.78 to −0.32 and Z −5.96 to −0.91, with a maximum height of 3.57 m including the connected roof. The roof projection participates in planar clearance.

| Clash | Evidence and proposed resolution |
| --- | --- |
| Storehouse apron | The 2.613 m-wide purchase bracket probes at 2.158 m deep on #143. At Z −1.18 its north edge is −2.26, overlapping the shell by 1.06 m. Move the apron lateral and south of the eave to leave the door axis clear. The Forge branch keeps the old apron constant. |
| Existing court | Stage 1's north and west runs cross the shell. Stage 2 still clips it at X −5.50 and Z −5.50. Keep the original Stage 1 gate datum and treat the house as a Stage 2 purchase. Widen Stage 2 north and west, and carry the revised north provision forward as the camp expands. |
| Cooker apron | The runtime cooker input apron is at `(-0.39, -5.04)` for the base cooker. Applying the fixed cooker offset puts it at `(-0.08, -5.04)` and still crosses the house. Separate the purchase platform and move the input approach east/south of the shell. |
| Cooker body, blocking | The fixed 2.82 × 1.34 m body meets the house's east face at X −0.55 over 0.17 m of Z. Shell distance is 0.00 m and the projected eave overlaps. The smallest shell-only translation is 0.30 m east. A 0.53 m east translation to `(1.39, -6.20)` clears the rounded roof envelope too. These are separate proposals and require Compass approval. The layout keeps the fixed cooker location. |
| Drill, saw and hearth | The fixed drill body has 0.96 m shell clearance and 0.73 m to the rounded eave. The base drill gives 0.11 m shell clearance. The saw body clears the eave by 0.63 m horizontally, but its approach needs a separate apron check. The hearth's measured envelope also participates. |
| Garage/truck | The old payment spots are `(4.20,4.00)` and `(3.00,2.80)`. The runtime fence garage origin is `(5.85,5.40)`, yaw 180°, with truck parked at `(5.85,2.68)`. Reserve the measured garage and parked-truck site from L10 and put the L10 projects beside it so they can remain after L27. |

## Reading a level and its evidence

`w1_camp_layout_l01_l50.json` uses stable, typed catalogs. A level lists its cumulative IDs in each catalog. Resolve those IDs against the same file to read one level without replaying the preceding levels. Offer keys are `Lnn/loader_id`; each row retains the exact loader ID and links its payment pad and finished piece, where there is one. Geometry for shared pieces appears once. Decorative changes to an existing object link to that object or to the relevant perimeter; values pending art keep the named reservation and its source. The record total sums the ten reference lists. It includes approaches and paths as well as paid geometry.

The active court gives the fence and opening geometry. The camp envelope includes outside service and project yards; the larger travel envelope includes deposits. Old fence stages remain in the history and their active runs change with the stage selector. Within L1 the court order is stage 1, 2 and 3 as the existing expansion purchases are earned. The L1 test measures the post-purchase camp using stage 3. The stage 1 gate centres are south `(0,4)` and east `(5,0)`; both have 2.40 m clear span through all applicable stages. Stage 2 moves the north and west walls to Z −7.50 and X −6.45. Stage 3 moves them to Z −10.75 and X −10.00 and moves the east and south runs to X 10.10 and Z 5.40. The west has separate 2.40 m saw and quarry entries. The added north work opening spans X −4.30 to −1.90. The added north work opening spans X −4.30 to −1.90. The added north work opening spans X −4.30 to −1.90. The active-court polygons are in the data.

The validator uses continuous GEOS polygon clearance and connectivity. A conservative 0.70 m erosion of floor space checks the 1.40 m traveler corridor. Round corners use 32 segments per quadrant with 0.25 mm inflation. The polygons include measured bodies, roof projections for planar spacing, and conservative native bank samples for travel. A same-build payment/finished pair, installed truck within its garage, fence corner joints and a belt's named machine terminal are designed connections. The validator measures all unrelated pairs. The plot red crosses correspond to the same failures the command prints and reports by ID.

`python tools/havenline/layout/check_camp_layout.py --chunk 1` tests L1–L10 and the shared controls. The full command tests all 50 records and the consecutive comparisons. The draft workflow uploads technical PNGs and machine-readable findings even when a case fails. L2–L10 anchors are derived into the existing fields and `layout_pending.json`. Runtime still uses the provisional pad placer until the design is approved.

## Chunk 1 · L1–L10

- Review the storehouse apron, the relocated payment aprons for the saw and drill, the west entries, and the hearth and cooker clearances.
- Review the meal line and the L9 supply candidates. The L9 drawing declares a 1.40 m clear bridge above the 0.66 m belt, with a 0.60 m deck and 1.90 m vertical clearance. Its model, ramps and landings require approval.
- Confirm the L10 depot projects beside the future garage and the L27 reservation.
- The fixed hearth/eave overlap is **0.01 m²** in plan. A separate shell-and-roof clearance proposal is to move the hearth 0.32 m south, from `(0.00,0.00)` to `(0.00,0.32)`, subject to the approach and payment layout. B01 retains the fixed cooker and reports the separate roof-inclusive alternative.
- L9 contains an unresolved bundle of supply-line clashes. The 0.72 m pitch leaves 0.06 m between 0.66 m belts and even less space between their 0.96 m corridors. Review the terminal clearance exception, separated routes or staged operation before fixing a native crossing. The belt drawings retain specific candidate geometries so tests can flag each collision.

| Level | New paid IDs | New piece or named reserve IDs | Record total | Route evidence |
| --- | ---: | --- | ---: | --- |
| L01 | 11 | center_hearth, storehouse, camp_cooker, saw_bench, north_counter | 138 | 0 walk / 0 crossing findings |
| L02 | 4 | quarry_drill, watchtower, log_stack_storehouse, stone_pile_quarry_path | 160 | 0 walk / 0 crossing findings |
| L03 | 2 | meat_drying_rack, hearth_firewood_ring | 168 | 0 walk / 0 crossing findings |
| L04 | 3 | plank_stack_saw, block_stack_drill | 177 | 0 walk / 0 crossing findings |
| L05 | 2 | palisade_reinforcement_south, cargo_crate_stack | 185 | 0 walk / 0 crossing findings |
| L06 | 3 | crew_lean_to, crew_work_table | 197 | 0 walk / 0 crossing findings |
| L07 | 3 | meal_crate_stack_counter, lantern_posts_north_path | 209 | 2 walk / 0 crossing findings |
| L08 | 3 | axe_rack, gate_iron_fittings | 218 | 2 walk / 0 crossing findings |
| L09 | 3 | storeyard_bay, storehouse_hatches | 242 | 3 walk / 2 crossing findings |
| L10 | 2 | fuel_canister_rack, truck_apron_crates, vehicle_bay | 251 | 3 walk / 2 crossing findings |




## Chunk 2 · L11–L20

- Review the first generic yard, shared building pads, rail clearances, smokehouse and woodshed reservations, survivor 3 and counter lane 2.
- At L11–L26, carry coal to the storehouse door and crude from the manual well to the depot intake. The current indoor refinery consumes the stored crude balance. Q4 still covers the eventual separate pump and refinery, and the switch to rubber at L27.
- The coal delivery line is 146.73 m one way from the nearest detected coal bank to the depot, roughly 293 m for a loaded leg and an equivalent return. That distance needs a Compass decision for repeat hand hauling. The crude line is 27.78 m to the door, plus the 0.93 m depot-side handoff. The exact checker uses 1.40 m planar access. Snow grade, streamed source collisions and actual elapsed trip time need native confirmation under Q6.
- The coal bank comes from generated district `[1,0]` at `(116.14,58.53)`, with five generated banks of the same kind in that district. The crude source is the existing manual well at `(13.15,-12.10)`, one site with a maximum stock of ten. No commercial deposit or production gate is assumed.

| Level | New paid IDs | New piece or named reserve IDs | Record total | Route evidence |
| --- | ---: | --- | ---: | --- |
| L11 | 15 | smokehouse, oil_extractor, refinery | 323 | 3 walk / 2 crossing findings |
| L12 | 16 | woodshed | 369 | 3 walk / 2 crossing findings |
| L13 | 14 | fence_segment_1 | 413 | 3 walk / 2 crossing findings |
| L14 | 16 | customer_lane_2 | 464 | 3 walk / 2 crossing findings |
| L15 | 15 | tower_tier_2_fittings, tower_L2 | 507 | 3 walk / 2 crossing findings |
| L16 | 14 | smokehouse_racks | 551 | 3 walk / 2 crossing findings |
| L17 | 14 | fence_segment_2 | 595 | 3 walk / 2 crossing findings |
| L18 | 14 | gate_visual_tier_1 | 639 | 3 walk / 2 crossing findings |
| L19 | 14 | woodshed_2, woodshed_2 | 684 | 3 walk / 2 crossing findings |
| L20 | 14 | tower_visual_tier_1 | 725 | 3 walk / 2 crossing findings |




## Chunk 3 · L21–L30

- Review the second project yard, the slate and metal district approaches and the greenhouse, workshop and cabin slots. The dry route to the selected slate bank stays south of the world river. The metal bank is `(-110.28,80.06)` in district `[-2,0]` with five metal banks. The slate bank is `(-136.59,-34.01)` in district `[-2,-1]` with two slate banks.
- The L27 garage adds a south fence opening from X 3.40 to 8.30. The candidate keeps the installed truck park and the reserved wagon bay. B08 flags the inherited orbit pad inside the garage footprint, plus the truck nose obstructing the garage doorway at 1.40 m clearance. Buy and retain the garage and truck at L27 in the data. A separate proposal is to move the park 0.36 m north for the doorway alone, and place the garage east of the orbit pad with its centre at X 11.36 or farther. A shifted garage would require a new south opening and a full turning and neighboring-pad check.
- All four 2.36 m truck corridor lines pass the planar checks in L28–L33. At L34–L50 the metal route still passes. The expanded fence blocks the surveyed coal, crude and slate lines. Their routes still need dedicated vehicle gates or new approaches under Q6. All loaded turns and streamed terrain remain pending. L28 begins truck effects. It does not establish a persistent cleared or built path.
- The save test runs separate Godot processes. An earned legacy Level 2 truck loads wood and coal, closes through the game's normal save path and reopens still owned with its cargo and damage state. A funded new-purchase probe stays locked through L26 and can open at L27.

| Level | New paid IDs | New piece or named reserve IDs | Record total | Route evidence |
| --- | ---: | --- | ---: | --- |
| L21 | 20 | storehouse_upgrade | 801 | 3 walk / 2 crossing findings |
| L22 | 24 | survivor_4_cabin, fence_segment_3 | 873 | 3 walk / 2 crossing findings |
| L23 | 21 | caravan_post | 936 | 3 walk / 2 crossing findings |
| L24 | 23 | greenhouse, workshop_tier_2 | 1004 | 3 walk / 2 crossing findings |
| L25 | 21 | tower_tier_3_fittings, tower_L3 | 1068 | 3 walk / 2 crossing findings |
| L26 | 20 | greenhouse_beds_2 | 1133 | 3 walk / 2 crossing findings |
| L27 | 22 | snow_garage, snow_truck, caravan_wagon_bay | 1215 | 7 walk / 2 crossing findings |
| L28 | 20 | gate_visual_tier_2 | 1281 | 7 walk / 2 crossing findings |
| L29 | 20 | workshop_yard | 1343 | 7 walk / 2 crossing findings |
| L30 | 21 | tower_visual_tier_2 | 1409 | 7 walk / 2 crossing findings |




## Chunk 4 · L31–L40

- Review the third generic yard, the smelter lips, kiln and cabin reservations, the shared kiln upgrade and survivors 5–6.
- L34 `expansion_zone` expands the fenced court to X −14.00 through 16.00 and Z −13.40 through 15.00. All four outer runs move. The proposal applies `fence_segment_1` to the west segments and `fence_segment_2` to the north segment west of the service opening. The south and east gate centres become `(0,15)` and `(16,0)` and the east yard opening is at Z 9.00–12.40. The earlier garage stays at its fixed origin, inside the expanded court.
- L37 `expansion_zone_2` extends the runs to X −16.00 through 17.00 and Z −15.00 through 22.00. It carries the respective north and west segment roles forward, moves the east-of-gate south run for `fence_segment_3`, and moves the south and east gates to `(0,22)` and `(17,0)`. The four annex rectangles for each expansion are in the JSON.
- Confirm the connection from the storehouse to the L31 smelter. Mouth transforms reserve the ports. Q11 keeps future routing and any additional crossings open.

| Level | New paid IDs | New piece or named reserve IDs | Record total | Route evidence |
| --- | ---: | --- | ---: | --- |
| L31 | 27 | smelter | 1504 | 7 walk / 2 crossing findings |
| L32 | 27 | coal_kiln | 1588 | 7 walk / 2 crossing findings |
| L33 | 27 | crew_cabin_1 | 1669 | 7 walk / 2 crossing findings |
| L34 | 27 | expansion_zone | 1768 | 6 walk / 2 crossing findings |
| L35 | 27 | tower_tier_4_fittings, tower_L4 | 1850 | 6 walk / 2 crossing findings |
| L36 | 26 | coal_kiln_2, coal_kiln_2 | 1934 | 6 walk / 2 crossing findings |
| L37 | 26 | expansion_zone_2 | 2033 | 7 walk / 2 crossing findings |
| L38 | 27 | gate_visual_tier_3 | 2117 | 7 walk / 2 crossing findings |
| L39 | 27 | crew_cabin_2 | 2201 | 7 walk / 2 crossing findings |
| L40 | 26 | tower_visual_tier_3 | 2281 | 7 walk / 2 crossing findings |




## Chunk 5 · L41–L50

- Review the fourth generic yard, L41 frame workbench transforms, the radio base with its retained mast and signal steps, and the contract board reservation.
- At L42 `wall_segment_1` covers the western stage 5 runs. L44 `wall_segment_2` covers the northern run west of the north work opening. L49 `wall_segment_3` covers the east run north of the gate. These are same-line replacement proposals with model width and height awaiting Compass. All affected run IDs and the retained reservations are in the data.
- Decide the workshop and future rail routes, whether the proposed yard can remain outside the fenced court, and how many of the 840 projects leave furniture. Revalidate the occupied lane arrangements before accepting the yard.

| Level | New paid IDs | New piece or named reserve IDs | Record total | Route evidence |
| --- | ---: | --- | ---: | --- |
| L41 | 33 | frame_workbench | 2396 | 7 walk / 2 crossing findings |
| L42 | 32 | wall_segment_1 | 2497 | 7 walk / 2 crossing findings |
| L43 | 33 | radio_tower_base, radio_tower_base | 2600 | 7 walk / 2 crossing findings |
| L44 | 32 | wall_segment_2 | 2701 | 7 walk / 2 crossing findings |
| L45 | 33 | tower_tier_5_fittings, tower_L5 | 2804 | 7 walk / 2 crossing findings |
| L46 | 33 | contract_board | 2906 | 7 walk / 2 crossing findings |
| L47 | 32 | radio_tower_mast | 3007 | 7 walk / 2 crossing findings |
| L48 | 32 | gate_visual_tier_4 | 3108 | 8 walk / 2 crossing findings |
| L49 | 32 | wall_segment_3 | 3209 | 8 walk / 2 crossing findings |
| L50 | 32 | radio_tower_signal | 3310 | 8 walk / 2 crossing findings |




## Q1 · Yard capacity and density

| Level band | Slots | Gross yard area (m²) |
| --- | ---: | ---: |
| L11–L20 | 120 | 894.30 |
| L21–L30 | 180 | 1,316.70 |
| L31–L40 | 240 | 1,739.10 |
| L41–L50 | 300 | 2,161.50 |
| Total | 840 | 6,111.60 |

Each 1.40 × 1.40 m slot occupies 1.96 m². Generic slots require 1,646.40 m² before aisles. The 2.10 × 3.20 m grid allocates 5,644.80 m² before yard-edge circulation. The gross density is 0.1374 generic slots per m² if all become permanent pieces. With the 18 early project payments, a persistent-piece policy approaches 860 project objects before the separately named assets. Q1 reserves the slots and leaves the piece IDs unset until Compass determines what the projects leave behind.

## Compass release gates

Every level fails the 0.30 m layout gate while the fixed cooker and hearth overlap the storehouse projection. The draft remains proposed. Review the body clearance and the roof-inclusive alternatives before choosing the registerable geometry.

The checker also reports unreachable stations and pads from the specific levels in the chunk tables. The recurring checks cover the cooker quadrant, crew table or meal-side apron, the fixed approach and fence moves around the garage, and the occupied orbit site. Failures include the target ID and the coordinates in the JSON findings. Compass can approve alternate approaches or revise the affected subdivisions.

L9 and later records preserve the two failing crossing candidates where the supply bridge meets the planks and stored-meal lanes. The active belt graph also carries the 21 or more overlap measurements beginning at L9. The 0.72 m mouth pitch, 0.66 m belt and 0.96 m corridor conflict with 0.30 m inter-lane clearance. A bridge raised over one lane cannot approve its neighbors.

The four negative controls pass by rejecting the seeded faults. The independent late paid-ID inventory and the consecutive-level checks pass. The Level 1 loader passed 692/692. The new save test passed its cold restart with a previously owned truck and cargo and confirmed the new purchase gate at L27.
