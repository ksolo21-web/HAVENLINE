# Bot handoff — updated conveyor connections

Start with [GALLERY.md](../GALLERY.md), the selected image manifest and the independent static review. Kaleb explicitly requested these updated renders and visibility for the Grok bots. The team-role routing below follows [WORLD1_SCHEDULE_2026-11-30.md](../../../../Production/WORLD1_SCHEDULE_2026-11-30.md). It is a handoff, not a claim that any bot has read or implemented it.

Use the 11 images in [SELECTED_RENDER_MANIFEST.json](../SELECTED_RENDER_MANIFEST.json) as the current selection. Kaleb subsequently requested removal of unused rejected renders. The current package excludes 27 rejected or invalidated images and one superseded preview; none is an implementation candidate. Their historical review paths resolve at the pre-cleanup commit, as explained in the [cleanup record](../cleanup/README.md). Keep the unchanged selected renders and their source references.

## Routing

| Role | Concrete next work |
|---|---|
| Loom / art | Use the selected PNGs and pinned predecessor references to author native adapters and updated equipment. Preserve the selected silhouettes, materials, orange/blue conveyor system and ordinary cargo unit scale. Use the current Character 1 source height rule for native scale. |
| Forge / engine | Reconcile the interface table below against the actual live gameplay branch and owner before editing. Preserve current purchase/path gates, manual/helper delivery and save constraints. Implement only authorized features and keep proposed features explicit. |
| Warden / QA | Recheck the exact imported candidate at gameplay camera and close views; test full transport cycles, wrong-item/full stops, recovery, inventory conservation, save/reload and clearances. Static art review does not close these gates. |
| Compass / level data, economy and tuning | Keep the selected art versus current code discrepancies visible in the data and economy contracts. Reconcile recipe/feature decisions without inventing new tuning or discarding selected forward designs because they are absent from the inspected runtime. |

## Source authority

Selected visual baseline: [art commit b3da3c6](https://github.com/ksolo21-web/HAVENLINE/tree/b3da3c639c068aeb4b19f037a602d5d5f6ba5aee/Docs/Design/ConveyorReferences/2026-11-27-reference-scale).

Observed equipment code: [3d1bf517 on alfred/t10-0110-fails-2026-11-30](https://github.com/ksolo21-web/HAVENLINE/tree/3d1bf517c7e650437b529c994dc9477cba1bfd30/HavenlineLevel1). Resolve the actual live head and ownership before implementing. This package changes no gameplay source selector.

Detailed evidence: [source audit at 56292de](https://github.com/ksolo21-web/HAVENLINE/tree/56292de1bd51ec6d06eda2622a93cbf4d55baa83/Docs/Design/ConveyorReferences/2026-12-01-equipment-review). Its source review is not a runtime test.

## Required interfaces and discrepancies

| Equipment | Connection target | Implementation boundary |
|---|---|---|
| Warehouse | Utility IN and OUT on left; prepared-food IN and OUT at rear at higher shelf height; raw-meat OUT on right. Every aperture needs a supported, typed local store transfer. | Five ports are code-defined but gated. Keep sliding front doors, front apron and service access open. Check raw-meat versus closed fuel bay clearance in native geometry. |
| Manual oil pump | Reachable hand lever and detachable closed crude drum; manual bootstrap remains available. | Current salvage emits physical crude. Do not make initial fuel depend on a fuel-powered pickup or invent an empty-drum wallet. |
| Coal refinery | Selected forward design uses distinct crude-oil and coal inputs, closed coupling, clean fuel output and held/full states. | Inspected runtime converts stored crude to fuel without coal or physical belt ports. The discrepancy requires reconciliation; this render preserves the selected coal-fed target and does not silently approve a new recipe balance. |
| Food counter | Optional receiver has two elevated meal inlets and exactly eight shared positions, two columns by four rows; preserve simpler fallback. | Source inlet offsets are ±0.59, meaning 1.18 center-to-center. These are authored source constants, not measurements of generated imagery. Cooker meals and stored meals keep separate feeds. |
| Material counter | Separate typed plank and block buffers/lanes, supported tabletop handoffs, independent cash tray and open manual/customer access. | New material belts are proposed. Current code restocks materials by player/helper transfer. Never use a cash conveyor or add a register/permanent clerk. Future orders can expand to eligible unlocked processed goods; reject impossible orders. |
| Truck dock | Selected truck at a proposed supported mixed-cargo receiving dock, typed storage destinations, clear driver and vehicle exit. | Current automatic banking requires warehouse tier 3, valid parked state, HP > 0, stationary at least 0.34 seconds, nonempty cargo and persistence not blocked. It is not an existing physical conveyor dock. Retain these gates. |
| Smelter | High ore input, separate low coal input, iron-bar cooling output. | Preserve distinct industrial smelter identity; do not turn the camp hearth into this machine. |
| Metal bench | Iron input; separate sheet and parts outlets for selected alternative modes. | One machine, alternative products; the sheet and gear routes must not mix. |
| Forge | Iron bars plus coal, steel output. | Do not substitute raw ore for iron bars. Keep fire-door access. |
| Assembly | Three ingredient bays: steel + parts + sheets for drive assembly; steel + parts + planks for traction kit. Wider supported output cradle and clear hoist/operator access. | Preserve selected recipe targets, output identity and scale. No whole vehicle, battery or electronics recipe is added. |
| Connected workcell service access | A proposed raised stored-meal span starts at the existing rear MEALS OUT, rises over an outside-to-service walking path, then rejoins the stored-meal route to the receiver. | This is a walk-under span, not a lift gate. Keep the original five warehouse mouths and endpoint topology. The overview and reverse/detail sheet must agree. Prove actual head/shoulder and carried-load clearance, support placement, slopes and collision in native geometry; no numeric height is approved by the picture. |

The inspected logistics source lists eight supported lanes (wood, stone, meat, planks, blocks, meal, stored_meal, meal_to_store). Listing a lane does not prove that it is purchased, connected or active in a particular save. Preserve the broader selected industrial forward designs.

No new hearth, repair-material or tower ammunition belt endpoint is established by the inspected code. The user's fuel-loop requirement remains a reconciliation item, not a discarded requirement.

## Native integration evidence still required

For the actual engine candidate, show ordinary gameplay and close views from both sides, complete load/receive/produce/unload cycles, full and wrong-item rejection with recovery, pause/resume and save/reload, inventory conservation, operator/customer/vehicle collision clearance, and all purchase/storage gates. Use exact imported meshes and current reference policy. Native geometry, timed behavior and performance are untested by this static package.

## Handoff receipt

Publication proves availability in the repository and review queue. A bot acknowledgement or implementation commit must be recorded separately; none is inferred from uploading PNGs.
