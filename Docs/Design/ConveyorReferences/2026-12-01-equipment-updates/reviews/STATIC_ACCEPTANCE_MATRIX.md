# Independent static conveyor render acceptance

Reviewer: `/root/conveyor_revision_check`. Scope: new static reference renders only. No native gameplay, recipe or integration approval follows from these pictures.

## Current review checkpoint

7 of 7 groups and 43 of 43 mandatory static image checks pass. The 11-image local manifest, exact-byte copies and linked gallery pass the [package binding review](LOCAL_PACKAGE_BINDING_REVIEW.json). Final package approval is recorded in [FINAL_STATIC_REVIEW.json](FINAL_STATIC_REVIEW.json). Publication availability is a separate commit-bound receipt.

Policy: `havenline-reference-acceptance-2026-11-30`, pinned to `172d3b56efe86f0c3c1436f2428781d43639f0da`; SHA256 `92b77c7782c6ee7f9ac779fcb6a28cceff094506d8abe34bf490aeaca2f265e4`. Exact-10 reference gates, additional reference dimensions at least 9.9, other applicable dimensions at least 9.5. No averaging or upward rounding.

| ID | Group | Status | Review |
|---|---|---|---|
| V01 | Five-port warehouse and local handoffs | PASS_STATIC_REFERENCE | [WAREHOUSE_INTERIOR_R3_REVIEW.json](WAREHOUSE_INTERIOR_R3_REVIEW.json) |
| V02 | Manual oil collection and selected coal-fed refinery | PASS_STATIC_REFERENCE | [OIL_REFINERY_R2_REVIEW.json](OIL_REFINERY_R2_REVIEW.json) |
| V03 | Optional food receiver and simpler fallback | PASS_STATIC_REFERENCE | [FOOD_COUNTER_R3_REVIEW.json](FOOD_COUNTER_R3_REVIEW.json) |
| V04 | Material counter restock | PASS_STATIC_REFERENCE | [MATERIAL_COUNTER_R3_REVIEW.json](MATERIAL_COUNTER_R3_REVIEW.json) |
| V05 | Proposed advanced warehouse truck dock | PASS_STATIC_REFERENCE | [TRUCK_DOCK_R4_REVIEW.json](TRUCK_DOCK_R4_REVIEW.json) |
| V06 | Selected industrial multi-input adapters | PASS_STATIC_REFERENCE | [INDUSTRIAL_GROUP_RETEST_REVIEW.json](INDUSTRIAL_GROUP_RETEST_REVIEW.json) |
| V07 | Connected layout with access | PASS_STATIC_REFERENCE | [CONNECTED_CORE_GROUP_FINAL_REVIEW.json](CONNECTED_CORE_GROUP_FINAL_REVIEW.json) |

### V01 — Five-port warehouse and local handoffs

Required evidence: Front, rear, left and right exterior views of the same warehouse; Interior cutaway or detail views linking every aperture to its typed local store; Full/held gate depiction and clear manual/service access.

- [x] Exactly two utility mouths on left, two prepared-food mouths at rear, one raw-meat outlet on right; no front conveyor mouth
- [x] Port direction and resources visible; raw pink meat distinguished from cooked meals
- [x] Each external mouth has a supported aligned local transfer; utility receive/dispatch remain separate and do not short-circuit each other
- [x] Prepared-food shuttle separate from closed raw-food store; raw-meat path reaches its right-side outlet
- [x] Front apron, center aisle, right service/fuel access remain visibly clear
- [x] Preserve selected compact blue/orange snowy warehouse identity and scale; new fifth port is authored adaptation

### V02 — Manual oil collection and selected coal-fed refinery

Required evidence: Consistent oil-pump/refinery views revealing both inputs, output and rear/service side; Close detail of sealed crude coupling and separate clean-fuel outlet; Collection/manual access and full/held receiving/output state.

- [x] Preserve selected manual pump and coal refinery identities
- [x] Pump remains on-foot reachable with lever and detachable sealed crude drum
- [x] Selected refinery target visibly accepts crude_oil plus coal, outputs fuel; separate coal drawer
- [x] Crude drum and clean fuel can distinct by shape/symbol as well as color; no open liquid on rollers
- [x] Closed coupling, supported container cradle and accessible service/front controls
- [x] Current crude-only source discrepancy recorded explicitly; no new recipe balance, pipe economy, empty-container wallet or fuel bootstrap dependency

### V03 — Optional food receiver and simpler fallback

Required evidence: Two distinct elevated meal feeds and visible receiving guide; Full 2-column by 4-row eight-slot capacity view; Simpler no-receiver fallback and full/held/resume design state.

- [x] Exactly eight stock positions in twin receiver, not eight per inlet
- [x] Both inlets feed receiving surface without unsupported intersection
- [x] Optional selection and fallback are visibly or companion-text identified
- [x] Meals retain selected ordinary unit scale and raw food is not mixed in
- [x] Access and supported transition/guide clearance depicted
- [x] Authored source offsets ±0.59 mean 1.18 center-to-center if dimensions are labeled; scene-unit constants not claimed measured new geometry

### V04 — Material counter restock

Required evidence: Plank and block restock views with manual/customer approach; Receiving buffer detail; Wrong-item/full hold and resumed/ready state.

- [x] Planks and blocks have distinct typed destinations; no raw wood substituted for planks
- [x] Finite staged goods and stopped upstream cargo depicted when full/wrong
- [x] Cash remains on physically separate tray and never enters goods belt
- [x] Register-free selected self-service identity preserved
- [x] Manual/helper delivery and customer approach remain open
- [x] New material belt connections identified as proposed; current three products do not cap future eligible unlocked processed goods or imply new unlocks

### V05 — Proposed advanced warehouse truck dock

Required evidence: Selected truck parked at proposed dock with exit and player path visible; Supported typed cargo handoff closeup; Ready plus movement/damage/full/persistence hold design states.

- [x] Preserve selected truck and warehouse identity; dock explicitly proposed
- [x] Advanced tier-3 warehouse, valid parking, stationary positive-HP nonempty cargo and persistence conditions retained in companion specification
- [x] Cargo keeps form and size through supported unloading interface
- [x] No new automatic conveyor route represented as already implemented
- [x] Exit, doors, vehicle clearance and independent manual delivery remain accessible

### V06 — Selected industrial multi-input adapters

Required evidence: Distinct smelter/metal bench/forge/assembly interfaces from meaningful opposed views; Recipe-specific input/output closeups; Large assembly output clearance, front operator/manual access and blocked output state.

- [x] Smelter ore and coal inputs separate, iron bars output; distinct from camp hearth
- [x] One hand metal bench accepts bars and has separate sheet/parts outputs for selected modes
- [x] Forge accepts bars plus coal and outputs steel, not raw ore
- [x] Assembly uses steel+parts+sheet OR steel+parts+planks in three separated ingredient bays, with broad output cradle
- [x] No invented resource IDs, battery/electronics/rubber/factory or whole-vehicle output
- [x] Selected industrial references remain forward design; no live producer/recipe claim from image
- [x] Manual controls and service access preserved; no unapproved machinery redesign

### V07 — Connected layout with access

Required evidence: Whole connected layout from readable gameplay-like oblique angle; Opposing/detail views of critical crossing, warehouse and counter connections; At least one blocked/full branch with safe upstream hold and a clear operating branch.

- [x] Machine ports match reviewed local studies; same cargo preserves unit scale along path
- [x] No unsupported gaps, pass-through machine bodies or mixed incompatible lane destinations
- [x] Doors, central approach, service/repair routes, customer access and vehicle exit remain open
- [x] Crossings, rise/fall transitions, corner sweeps, stops and wide assemblies have depicted supported clearance
- [x] Current supported/gated routes distinguished from selected forward or proposed additions
- [x] No invented hearth/ammunition automation; existing fuel-loop requirement preserved for reconciliation
- [x] Prior approved references retained immutable; scope static design only

## Reopened approval history

The industrial R3 approval was reopened after dangling support feet were identified. Matching grounded-rack repairs passed fresh front, reverse and open-input R4 retests. See [invalidation history](INDUSTRIAL_SUPPORT_INVALIDATION.json) and [replacement group review](INDUSTRIAL_GROUP_RETEST_REVIEW.json). Prior images and raw receipts remain unchanged.

## Native boundary

Static pictures do not establish native geometry, collision, transport execution, timing or inventory behavior. These remain separate implementation gates; no static approval authorizes runtime integration.

## Delivery boundary

- [x] Final selected manifest and gallery checked against the completed visual matrix.
- Final static package verdict: see [FINAL_STATIC_REVIEW.json](FINAL_STATIC_REVIEW.json).
- Remote GitHub commit, image bytes, gallery and bot handoff availability are verified in a separate publication receipt.

A repository upload does not prove bot acknowledgement or implementation.
