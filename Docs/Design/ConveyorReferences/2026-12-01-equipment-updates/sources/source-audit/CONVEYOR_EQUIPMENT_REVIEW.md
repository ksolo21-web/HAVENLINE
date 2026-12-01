# Havenline conveyor equipment review — December 1, 2026

## Result and scope

The conveyor references need a source-aligned connection update. Preserve the selected orange/yellow frames, dark rollers, blue bases, ordinary resource scale, and existing straight/corner/ramp family. The confirmed changes concern equipment ports, the oil/refinery workflow, warehouse connections, counter restocking, and the conditions under which automation is available.

This is a source comparison and a concrete revision specification. It does not approve new art, native conveyor operation, recipe changes, performance, or game integration. No existing render, recipe, gameplay file, approval record, or active branch is changed by this review.

## Sources and branch identity

- **Inspected bot-authored runtime:** [alfred/t10-0110-fails-2026-11-30](https://github.com/ksolo21-web/HAVENLINE/tree/3d1bf517c7e650437b529c994dc9477cba1bfd30), pinned at `3d1bf517c7e650437b529c994dc9477cba1bfd30`. Its inspected recent commits are authored by Forge; the tip is dated November 30, 2026, 4:34 p.m. America/New_York.
- **Conveyor art baseline:** [November 28 selected gallery](https://github.com/ksolo21-web/HAVENLINE/blob/b3da3c639c068aeb4b19f037a602d5d5f6ba5aee/Docs/Design/ConveyorReferences/2026-11-27-reference-scale/GALLERY.md), pinned at `b3da3c639c068aeb4b19f037a602d5d5f6ba5aee`.
- **Team ownership:** [World 1 schedule](https://github.com/ksolo21-web/HAVENLINE/blob/172d3b56efe86f0c3c1436f2428781d43639f0da/Docs/Production/WORLD1_SCHEDULE_2026-11-30.md) identifies Forge, Loom, Warden, Compass and Beacon.
- The remote inventory contained no branch literally named Grok. Mapping the user's nickname “Grok Bots” to this Forge runtime line is an inference. All findings below are explicitly bound to the inspected commit.
- `alfred/level-1-replacement` at `b35a9a65afa6b651116899603a48229928b30fc2` is older, dated November 26. The newer inspected runtime is under `HavenlineLevel1/`; the legacy `HavenlineGodot/` tree is not substituted for it.

## Verified current behavior

The source declares **eight supported conveyor route IDs**, serving three processing families: wood → planks, stone → blocks, and meat → meal. Purchase state and successful path planning determine which routes operate. Oil refining is a separate fourth processing behavior outside those lanes.

Supported IDs: `wood`, `stone`, `meat`, `planks`, `blocks`, `meal`, `stored_meal`, `meal_to_store`.

This is a targeted production/transport-interface inventory, not an exhaustive census of every building, actor, defense, or unlock in the game. The inspected progression table has 18 purchase IDs; these include upgrades and expansions rather than 18 different machines. The oil well and refinery are implemented outside that purchase table.

| Equipment/interface | What the inspected source implements | Conveyor/reference adjustment |
|---|---|---|
| Camp cooker | Meat input, meal output; warehouse feed and meal delivery toward warehouse/counter when purchased and routable. | Preserve the selected cooker identity and physical input/output orientation. Recheck port fit and service access in the updated connected layout. |
| Saw bench | Wood input, planks output; product route ends at warehouse. | Keep its current inbound/outbound adapter; include the later warehouse-to-material-counter route as a separate proposed connection. |
| Quarry drill/stone processor | Stone input, blocks output; product route ends at warehouse. | Keep a clearly typed raw-stone inlet and block outlet. A proposed parked drill dock remains a proposal until its physical transfer is implemented and demonstrated. |
| Oil well | Contact-bound lever cycle produces a physical crude-oil drum for collection. | Define a sealed-drum collection/receiving interface. Preserve initial player collection and access; do not silently automate the lever or require fuel before first crude/fuel production. |
| Camp oil refinery | At an active camp with an available storehouse and permitted transactions, directly converts one stored crude-oil unit into one stored fuel unit; no coal input. | Highest-priority reconciliation: selected forward art specifies crude + coal → fuel. Preserve that target alongside the current crude-only evidence. A current-source interface study must be labelled as observed behavior; settle the target recipe before final art or runtime integration. |
| Storehouse | Eight inventory materials and three finished-product balances; five distinct code-defined conveyor connection points. | Refresh exterior and cutaway views for utility IN/OUT, prepared-food IN/OUT, and the right-side raw-meat OUT. Add explicit separate crude/fuel handling designs without claiming those routes already exist. |
| Self-service counter | Market accepts meal, planks and blocks. Belt terminals deliver meals; material products currently use player/helper transfers. | Add typed plank and block restock connections while preserving player/helper delivery, customer access, and separate cash. |
| Optional meal receiver | Planner can select a two-inlet, eight-slot receiver, or fall back to a simpler arrangement. | Review both layouts. The larger receiver is not guaranteed to be installed in every valid camp layout. |
| Snow truck/garage | Automatic cargo banking requires valid parking at an advanced (tier-3) warehouse, positive truck HP, at least 0.34 seconds stationary, nonempty cargo, and unblocked persistence. | A visible loading/transfer dock is a proposed addition, not an existing conveyor route. Preserve these conditions and independent manual/player delivery. |
| Hearth, watchtower, fences and gates | Build/repair material sinks; inspected repair paths consume player/helper carried stock. Hearth activation follows build/damage state; inspected tower firing has no ammunition debit. | Preserve supply and repair access. No continuous fuel or ammunition conveyor endpoint is established by this source review. Reconcile existing fuel-loop requirements explicitly instead of removing them or inventing new consumption rules. |

Primary code: [Logistics](https://github.com/ksolo21-web/HAVENLINE/blob/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1/field_logistics.gd), [machine/counter terminals and warehouse ports](https://github.com/ksolo21-web/HAVENLINE/blob/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1/field_conveyor_network.gd), [refinery](https://github.com/ksolo21-web/HAVENLINE/blob/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1/field_depot.gd), [oil well](https://github.com/ksolo21-web/HAVENLINE/blob/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1/field_fuel_salvage.gd), [warehouse](https://github.com/ksolo21-web/HAVENLINE/blob/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1/field_storage_house.gd), [market](https://github.com/ksolo21-web/HAVENLINE/blob/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1/field_market.gd), [player/helper exchange](https://github.com/ksolo21-web/HAVENLINE/blob/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1/field_goods_exchange.gd), [receiver](https://github.com/ksolo21-web/HAVENLINE/blob/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1/field_conveyor_receiver.gd), [truck](https://github.com/ksolo21-web/HAVENLINE/blob/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1/field_snow_truck.gd).

## Specific mismatches to resolve

### 1. Refinery recipe and visible transfer

The earlier processing-machine/conveyor reference specifies a coal refinery accepting crude oil and coal. Current `field_depot.gd` decrements stored crude oil and increments stored fuel, with no coal consumption. It exposes no refinery conveyor inlet/outlet through the supported lane table.

The current-source connection study can document crude-only behavior, but this observation does not supersede the selected coal-fed forward design. Preserve both records and explicitly reconcile the target recipe before finalizing art or integration. Any implementation change needs its recipe/balance/save consequences checked; neither a drawing nor an existing code path silently grants a new design approval.

Crude and fuel should remain distinguishable sealed containers or sealed couplings. Open liquid on rollers, a new camp pipe network, an empty-container economy, and automatic operation of the field lever are not inferred requirements.

### 2. Warehouse gained a separate raw-food connection

The old static package enumerated four external ports: utility IN/OUT and prepared-food IN/OUT. The inspected runtime defines five different endpoint coordinates and five independent connection-visibility conditions, adding a right-side raw-meat outlet.

These are code-defined, gated connection points, not a newly observed five-port render. Updated views need to show the raw-meat path and all local handoffs, while checking its clearance from the fuel bay, doors, service space and player routes. Port presence alone does not prove a clear or functioning transfer.

### 3. Broader inventory does not automatically create broader conveyor support

Current inventory also contains `coal`, `slate`, `metal`, `crude_oil`, and `fuel`; the eight-lane conveyor registry contains none of those five.

Give each proposed route an actual eligible source and destination. A material having a bay or model does not prove it has an implemented consuming machine. Preserve existing carrying, truck, storage and other transport behaviors; “no conveyor route” does not mean “no transport.”

### 4. Counter diagrams and implementation differ

Selected art already studies material-counter restocking, but current plank/block belt terminals stop at the warehouse. A complete material sale route therefore needs a new explicit warehouse-to-counter path, a receiving buffer, capacity/stock ownership, blocked/full behavior, and exactly-once transfer accounting.

Cash stays physically and logically separate. The existing meal feeds and material restocking must preserve customer approach and player/helper access.

The three current sale products are an observed implementation boundary, not a permanent ceiling. Preserve the user's forward requirement for requests drawn from unlocked eligible processed goods, with no impossible orders. Future counter ports should consult that eligibility instead of activating an item merely because it has a belt or a reference drawing.

### 5. Receiver and cargo clearance are conditional design checks

The optional receiver source uses width 2.48, length 4.93, inlet offsets ±0.59 (1.18 center-to-center), row pitch 0.61, and capacity eight. These are authored scene-unit values, not measurements of newly approved assets. The planner includes fallbacks without this receiver.

Current conveyor gauge constants include socket 0.484, freight 0.984, and food 1.184. Additional resource forms and drums require matched-model clearance checks at sockets, turns, slopes, crossings and stops. This source review does not establish that an existing active route clips.

## Existing industrial references remain useful forward work

The November 28 package already contains six industrial machine identities: coal smelter, hand metal bench, steel forge, assembly bench, manual oil pump, and coal refinery. These remain selected forward design material, not discarded or optional simply because implementation is incomplete. Their presence in reference art does not prove that this six-machine chain is implemented in the inspected gameplay source. Oil extraction and refining already exist under the different current implementation described above. Smelting, metal forming, steel forging and industrial assembly remain unproved as operating producers in the code inspected.

Preserve their distinct ports: ore versus coal, bar input versus sheet/parts output, multi-ingredient assembly magazines, and a wide finished-assembly cradle. Reconcile each recipe against the implementation when activated. Fish/wheat studies remain separately scoped; this review does not add fish to Level 1 or activate the reserved food-assembly recipe.

Sources: [prior function contract](https://github.com/ksolo21-web/HAVENLINE/blob/b3da3c639c068aeb4b19f037a602d5d5f6ba5aee/Docs/Design/ConveyorReferences/2026-11-27-reference-scale/integration/CONVEYOR_FUNCTION_CONTRACT.md), [prior 36-cell render matrix](https://github.com/ksolo21-web/HAVENLINE/blob/b3da3c639c068aeb4b19f037a602d5d5f6ba5aee/Docs/Design/ConveyorReferences/2026-11-27-reference-scale/plan/REQUIRED_CONVEYOR_RENDER_MATRIX.md), [industrial machine map](https://github.com/ksolo21-web/HAVENLINE/blob/b3da3c639c068aeb4b19f037a602d5d5f6ba5aee/Docs/Design/ProcessingMachines/2026-11-27/PROCESSING_MACHINE_MAP.json).

Non-production supply evidence: [hearth activation](https://github.com/ksolo21-web/HAVENLINE/blob/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1/field_opening.gd), [hearth visual state](https://github.com/ksolo21-web/HAVENLINE/blob/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1/field_hearth_fire.gd), [repair transfer](https://github.com/ksolo21-web/HAVENLINE/blob/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1/field_raid_sites.gd), and [tower firing](https://github.com/ksolo21-web/HAVENLINE/blob/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1/field_defense_tower.gd).

## Proposed interface standard

Each equipment connection should identify:

1. Equipment ID, upgrade stage, and port ID.
2. Accepted resource IDs and visible cargo/container form.
3. Input/output direction and an actual model-local position/orientation.
4. Measured deck height, opening width, load envelope and required turn/overhead clearance.
5. Source buffer, destination capacity, and the single owner of a unit while in transfer.
6. Purchase/unlock, damage, pause, full, wrong-item and unavailable-state rules.
7. Manual/player/helper fallback, service apron and repair access.
8. Exactly-once departure/arrival receipts, interruption recovery, save/reload, and relayout behavior.

The standard is proposed documentation. It is not a claim that a generalized port registry has been implemented. Keep the approved visual scale; measure incompatibilities before changing adapters, clearance, or equipment layout.

## Revision sequence and acceptance

| Priority | Concrete reference package | Required views/states |
|---|---|---|
| 1 | Current oil-well drum, warehouse refinery, and fuel handoff | Both sides, rear, coupling detail, receiving/output full, player collection/service access. |
| 2 | Five-connection warehouse exterior plus internal transfers | Front/rear/left/right, cutaway, distinct raw/prepared/utility paths, crude/fuel proposals clearly labelled, access preserved. |
| 3 | Food receiver and material-counter restocking | Two meal inputs when selected, simpler fallback, separate plank/block stock, cash separation, full/held/resume states. |
| 4 | Vehicle docking compatibility | Parked advanced-warehouse condition, typed cargo transfer, movement/damage/persistence hold, unobstructed exits; explicitly proposed until implemented. |
| 5 | Industrial upgrade interfaces and complete connected layouts | Per-recipe input/output isolation, large assembly clearance, multiple machines operating, upgrade/relayout and blocked-route cases. |

Reuse the original selected renders as immutable baselines. Add a new revision set and source map; do not overwrite the preserved approved set.

**Required before implementation acceptance:** actual model port measurements; source-bound multi-angle/in-use renders; continuous loading/unloading, wrong/full/blocked/resume evidence; inventory conservation; interrupted/save/reload/relayout checks; preserved purchase and recipe prerequisites; independent visual/function review meeting current Havenline thresholds. No test or native acceptance is claimed in this audit.

## Review checklist and resumption checkpoint

- [x] Pin the exact inspected gameplay and art commits.
- [x] Record the “Grok Bots” nickname mapping as inferred, not confirmed.
- [x] Compare supported lane IDs, processors, warehouse ports, oil/fuel, counters and truck conditions.
- [x] Distinguish existing implementation, selected reference art, and proposed changes.
- [x] Preserve selected art scale, style, prior files and established gameplay.
- [x] Correct supported-versus-active, optional receiver, and advanced-warehouse truck qualifications.
Independent final-document retest: see [INDEPENDENT_REVIEW.json](INDEPENDENT_REVIEW.json)
Publication target: isolated documentation branch containing this report, matrix, evidence source index and review receipt.

**Next executable work:** preserve the selected coal-fed target and document the current crude-only discrepancy, then prepare the priority-1 oil/refinery comparison and priority-2 warehouse connection studies using the pinned machine identities; follow with the priority-3 counter package. Freeze the refinery target before final art or runtime integration. Actual art generation and runtime integration remain separate work, with the above acceptance evidence.

This review was requested to determine necessary conveyor adjustments. It makes no merge, deletion, runtime repair, art completion, or release claim.

