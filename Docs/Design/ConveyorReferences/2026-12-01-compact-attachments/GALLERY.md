# Havenline · compact conveyor attachment gallery

December 1, 2026 · five machines and one storehouse clearance study.

**Independent static review passed: 6/6 groups and 66/66 mandatory checks.** Every applicable image dimension scored 9.9–10.0 after repair and retest. These are static design references. Native meshes and gameplay are outside this handoff.

[Requirements](REQUIREMENTS.md) · [Exact port targets](PORTS.json) · [Coordinate drawing](PORTS.svg) · [PBR targets](PBR_MATERIAL_TARGETS.json) · [Selected image hashes](SELECTED_RENDER_MANIFEST.json) · [Independent review](reviews/FINAL_STATIC_REVIEW.json) · [Source hashes](sources/SOURCE_IMAGES.json) · [Checkpoint](CHECKPOINT.md)

## Selected sheets

| Sheet | Contents |
|---|---|
| [Oil extractor](selected/05-oil-extractor.png) | Existing pump, crude O1 out; compact belt at 0.45 m. |
| [Refinery](selected/06-refinery.png) | Crude I1 in and fuel O1 out, both 0.45 m; no coal. |
| [Smelter · L31](selected/07-smelter-L31.png) | 2 metal + 1 coal → steel; three distinct 0.45 m ports. |
| [Frame workbench · L41](selected/08-frame-workbench-L41.png) | Steel + planks + blocks → frame; four 0.45 m ports. |
| [Food counter · L14 second lane](provided/02-food-counter-cutaway.webp) | One shared counter; I1 0.45 m, S1/S2 0.90 m. |
| [Storehouse doorway](provided/04-storehouse-clearance.webp) | 1.688 m → 2.120 m opening; same 1.90 m figure, 0.220 m headroom. |

The compact belt modules come from the pinned November 28 selection. PR #121 supplies machine appearance only. The current recipes supersede its older coal-refinery and drive-assembly labels.

### Oil extractor

Existing pump, crude O1 out; compact belt at 0.45 m.

![Oil extractor](selected/05-oil-extractor.png)

### Refinery

Crude I1 in and fuel O1 out, both 0.45 m; no coal.

![Refinery](selected/06-refinery.png)

### Smelter · L31

2 metal + 1 coal → steel; three distinct 0.45 m ports.

![Smelter · L31](selected/07-smelter-L31.png)

### Frame workbench · L41

Steel + planks + blocks → frame; four 0.45 m ports.

![Frame workbench · L41](selected/08-frame-workbench-L41.png)

### Food counter · L14 second lane

One shared counter; I1 0.45 m, S1/S2 0.90 m.

![Food counter · L14 second lane](provided/02-food-counter-cutaway.webp)

### Storehouse doorway

1.688 m → 2.120 m opening; same 1.90 m figure, 0.220 m headroom.

![Storehouse doorway](provided/04-storehouse-clearance.webp)

## Port positions and heights · metres

**Authored attachment targets, not native measurements.** Each machine uses its own floor-centred origin: +X right from the service front, +Y up, +Z rear. Inputs travel inward; S1/S2 are serving pickup surfaces. All external belt surfaces are 0.45 m.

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

See [PORTS.svg](PORTS.svg) for the X/Z plan and [REQUIREMENTS.md](REQUIREMENTS.md) for the full convention and selected-source boundary.

## Four supplied originals

All four files are retained byte-for-byte. The gallery uses 02 and 04 as the current counter and doorway interpretations. Earlier 01 and 03 remain supporting provenance and are not alternate instructions.

- [01-food-counter.webp](provided/01-food-counter.webp) — earlier counter annotation.
- [02-food-counter-cutaway.webp](provided/02-food-counter-cutaway.webp) — selected counter.
- [03-doorway-clearance.webp](provided/03-doorway-clearance.webp) — earlier doorway datum.
- [04-storehouse-clearance.webp](provided/04-storehouse-clearance.webp) — selected doorway.

The forge, metal bench, truck dock and material counter are excluded. Publication is restricted to the new art branch; no PR to main or merge is part of this work.

## Review and recovery

The selected images above are the current references. [Repair history](HISTORY.md) preserves the rejected full sheets through pinned Git commits; they are removed from the current package. Actual review closeups and raw rejection/retest records remain under `reviews/`. The full generation prompts are under `prompts/`, with selected-attempt mapping under `provenance/`.
