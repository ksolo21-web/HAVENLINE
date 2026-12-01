# Compact conveyor attachment requirements

December 1, 2026 · **five machine groups, 13 ports, one storehouse clearance study**.

## Scope and authority

This package defines static attachment references for the existing oil extractor, refinery, smelter, assembly station used as the frame workbench, and food counter. It also records the storehouse lintel change. The current continuation brief controls recipes, unlocks and exclusions.

The compact conveyor is pinned to [`b3da3c639c068aeb4b19f037a602d5d5f6ba5aee`](https://github.com/ksolo21-web/HAVENLINE/tree/b3da3c639c068aeb4b19f037a602d5d5f6ba5aee/Docs/Design/ConveyorReferences/2026-11-27-reference-scale). Preserve its belt pieces, corners, adapters, diverters and merges, including low orange/yellow frames, dense dark rollers, rounded silver end plates and blue side details. Machine attachments adapt to that conveyor. Do not widen, stretch or redesign a conveyor module for a machine or output unit.

Machine appearance comes from [PR #121 at `49fc94f64fd9486cfc05a5de7a0adf72b743378d`](https://github.com/ksolo21-web/HAVENLINE/tree/49fc94f64fd9486cfc05a5de7a0adf72b743378d/Docs/Design/ConveyorReferences/2026-12-01-equipment-updates). Its older recipe labels and elevated conveyors are historical inputs. The explicit recipes below supersede them. The forge, metal bench, truck dock and material counter are outside this package.

Exact source images, paths and hashes are in [SOURCE_IMAGES.json](sources/SOURCE_IMAGES.json). The four user-supplied sheets are retained unchanged under `provided/`, with their original identities in [PROVIDED_IMAGES.json](sources/PROVIDED_IMAGES.json).

## Required machine behavior depicted

| Machine | Required depiction |
|---|---|
| Existing oil extractor | Crude **out** through O1. Closed crude-container transfer; keep the existing manual lever reachable. |
| Refinery | Crude **in** at I1; fuel **out** at O1. **No coal input**, coal lane or coal recipe. Preserve the recognizable two-vessel refinery. |
| Smelter · L31 | **2 metal + 1 coal → steel**. Separate I1 metal and I2 coal inputs; O1 steel output. Preserve the upright blue/stone furnace, gauge and stack. |
| Assembly station / frame workbench · L41 | **Steel + planks + blocks → frame**. Three independent inputs and one compact frame output. Preserve the blue/timber workbench and orange gantry. Input and output quantities are unspecified. |
| Food counter | One existing counter, shared I1 meal inlet, S1 serving lane and **L14 S2 serving lane**. Meals and cash stay separate; no register. S1/S2 are customer pickup surfaces. |

Ordinary cargo remains at the compact source scale. Crude and fuel travel in closed containers. The frame output fits the unchanged ordinary belt; it is not an enlarged chassis. Machine-side cassettes or internal lifts may connect the low belt to higher internal mechanisms. Their unseen internals are authored design.

## Metre convention and port contract

**All coordinates below are authored attachment design targets, not measurements of native meshes.** The frozen conveyor's measurement ledger records native dimensions as pending. The supplied food-counter sheet establishes this package's common **0.45 m roller/transfer surface** and **0.90 m serving surface** targets.

Each machine has its own local origin at the centre of its body on the walking-floor datum. **+X** is right when looking at the service front, **+Y** is up, and **+Z** points to the rear; the service front faces **−Z**. Coordinates name the centre of the transfer lip at the cargo-support surface. Input cargo moves inward; output cargo moves outward. Face directions are outward normals, not input-flow arrows. S1/S2 identify pickup points and customer access, not downstream belts.

| Machine | Port | Transfer | X (m) | Y / height (m) | Z (m) | Machine face |
|---|---|---|---:|---:|---:|---|
| Oil extractor | O1 | OUT · crude | -0.80 | 0.45 | 0.00 | Left (-X) |
| Refinery | I1 | IN · crude | -1.05 | 0.45 | 0.00 | Left (-X) |
| Refinery | O1 | OUT · fuel | 1.05 | 0.45 | 0.00 | Right (+X) |
| Smelter · L31 | I1 | IN · metal | -0.80 | 0.45 | 0.40 | Left (-X) |
| Smelter · L31 | I2 | IN · coal | -0.80 | 0.45 | -0.40 | Left (-X) |
| Smelter · L31 | O1 | OUT · steel | 0.80 | 0.45 | 0.00 | Right (+X) |
| Frame workbench · L41 | I1 | IN · steel | -1.20 | 0.45 | 0.70 | Left (-X) |
| Frame workbench · L41 | I2 | IN · planks | -1.20 | 0.45 | 0.00 | Left (-X) |
| Frame workbench · L41 | I3 | IN · blocks | -1.20 | 0.45 | -0.70 | Left (-X) |
| Frame workbench · L41 | O1 | OUT · frame | 1.20 | 0.45 | 0.00 | Right (+X) |
| Food counter | I1 | IN · meals | -1.20 | 0.45 | 0.00 | Left (-X) |
| Food counter | S1 | PICKUP · meals | -0.45 | 0.90 | -0.35 | Front (-Z) |
| Food counter | S2 | PICKUP · meals · L14 | 0.45 | 0.90 | -0.35 | Front (-Z) |

The precise machine-readable specification is [PORTS.json](PORTS.json). The matching [PORTS.svg](PORTS.svg) plots exact X/Z targets and labels Y heights; schematic body outlines are illustrative. `tools/render_ports.py` regenerates the SVG from the JSON.

Every external conveyor-to-machine support surface is **0.45 m** above its local floor. Transfer lips must be flush in the illustrations, with no floating cargo, step or open gap. Food I1 rises inside the counter to S1/S2 at **0.90 m**. The compact belt modules remain unchanged.

## Storehouse doorway

| Dimension | Target |
|---|---:|
| Before: lowest overhead obstruction above walking floor | 1.688 m |
| Minimum permitted clear opening | 2.100 m |
| Selected after clear opening | **2.120 m** |
| Lintel / lowest-obstruction raise | **0.432 m** |
| Same figure's standing height in both comparisons | **1.900 m** |
| Before: standing-height deficit | 0.212 m |
| After: headroom | **0.220 m** |

The comparison measures to the lowest overhead obstruction, including the sliding-door track. Raise the opening in the same blue/orange, snow-capped, stone-base style. Keep the figure's height unchanged. Before shows the figure ducking; after shows upright passage in the front and side views. [04-storehouse-clearance.webp](provided/04-storehouse-clearance.webp) is the selected static reference. These figures are design targets; the raster does not prove native collision clearance or a complete animated walk cycle.

## Supplied-sheet selection

| Supplied original | Role in this package |
|---|---|
| [01-food-counter.webp](provided/01-food-counter.webp) | Preserved earlier variant. Its lower panel says rear input while showing the side geometry. Use 02 for port interpretation. |
| [02-food-counter-cutaway.webp](provided/02-food-counter-cutaway.webp) | Selected food-counter sheet: side I1 and internal lift, S1 and L14 S2. |
| [03-doorway-clearance.webp](provided/03-doorway-clearance.webp) | Preserved earlier variant with an ambiguous before standing-height datum. Use 04 for clearance interpretation. |
| [04-storehouse-clearance.webp](provided/04-storehouse-clearance.webp) | Selected storehouse comparison with the corrected before datum and 2.120 m after target. |

## Materials and visual checks

Use the source's polished stylized PBR appearance: painted blue/orange metal, restrained steel highlights, dark rubber rollers, warm wood, rounded stone and soft snow. [PBR_MATERIAL_TARGETS.json](PBR_MATERIAL_TARGETS.json) records authored roughness, metallic and material suggestions for later native work. It does not claim exported shaders or material maps.

Required inspection covers full sheets, opposing three-quarter views and meaningful attachment closeups. Check machine identity, unchanged compact-conveyor form, recipe labels, input/output arrows, cross-view consistency, flush belt-height joins, support/contact, ordinary cargo scale and readable metre labels. Review actual selected files and exact hashes. The current [reference acceptance standard](../../../Production/REFERENCE_ACCEPTANCE_STANDARD.md) requires every applicable reference-sensitive dimension to reach at least **9.9 unrounded**, retaining stronger existing exact-10 requirements. Every mandatory check must pass; missing evidence blocks approval.

## Delivery boundary

Publish this package on **`art/compact-conveyor-attachments-2026-12-01`**, a new branch based on main `172d3b56efe86f0c3c1436f2428781d43639f0da`. Include the four supplied originals, four new machine sheets, this requirements file, the gallery, port specification, prompts, source hashes and independent review evidence. Verify the remote commit and file identities. Do not open a PR to main or merge anything.

This is a static reference-art handoff. It does not approve imported geometry, runtime recipes, collision, resource accounting, animations, game integration or a release. Those claims need their own evidence on the eventual native candidate.
