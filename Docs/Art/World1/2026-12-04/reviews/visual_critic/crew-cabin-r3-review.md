# Crew Cabin — Survivor 4 r3 — independent cross-check

Reviewer `/root/visual_critic`; 2026-12-04; no candidate authoring or edits.

**FAIL on one remaining mandatory detail: repeated window dimensions. Limiting consistency score: 9.4/10.** A score above 9 does not override a failed mandatory check or the stronger reference-sensitive floor. The successful roof/base work remains accepted.

Candidate: `concepts/attempts/crew-cabin-r3.png`, 2172 × 724. SHA256 `608f3dc461e42264a0ac1bab193e2a07909f6b12f1c61d241bcc1f0ed7d10eda`.

Inspected full actual sheet, sibling repair prompt, four view crops, and equal-size 3× front/rear/side window closeups. Evidence files in this directory use `crew-cabin-r3-front/back/left/right.png` and `crew-cabin-r3-front-window.png`, `crew-cabin-r3-back-window.png`, `crew-cabin-r3-side-window.png`.

## Complete mandatory concept checklist

| Check | Result | Evidence |
|---|---|---|
| Correct L22 cabin identity and clean base | PASS | One door, front/back two windows each, one per side; no chimney/porch/later interior attachments. |
| Four exact captions in margin | PASS | Exact Crew Cabin — Survivor 4 name and four view labels. |
| Whole asset in each view, clear separation | PASS | No clipping or missing view. |
| Cardinal horizontal orthographic projection | PASS | Side roof planes rectangular, seam lines parallel, no yaw/visible front face on sides. |
| Shared ridge/base and scale convention | PASS within bevel/raster ambiguity | Front/back ridge y92, sides y94; all base bottoms y537. Two pixels at the rounded roof cap are not treated as geometry drift. |
| Shared corner-post bands and roof/eave construction | PASS within visible occlusion | Common lower straps y488–516; upper strap face visibility differs about 2–4px where blue eave overlaps it, consistent with bevel/occlusion rather than demonstrated part-height change. |
| Same repeated window geometry | **FAIL** | Trim and glazing widths systematically increase by view; detail below. |
| Camp material family/polished finish | PASS | Saturated cobalt roof/door, orange timber, dark fittings, amber windows. |
| Uniform light-gray isolated presentation, no cast shadows/clutter | PASS at visible sheet scale | No environment, floor slab, scenery or background window glow. |
| No unsupported state/upgrade props | PASS | Clean reusable base shell. |

## Remaining window defect

The locked design requests identical windows. Approximate native-image outer trim widths are:

| View | Outer trim width | Approximate height |
|---|---:|---:|
| Front | 115–116 px | 130 px |
| Back | 122 px | 130 px |
| Each side | 125–126 px | 130 px |

Equal-scale closeups make the change visible: glazing panes and mullion spacing widen along with the trim. The roughly ten-pixel front-to-side width difference is not an antialiased edge or bevel highlight. It is a different aspect ratio.

**Required local repair:** Preserve the front windows as the authoritative module. Narrow the two rear windows and one on each side around their existing centers until outer trim, glazing, mullion spacing and thickness match the front window. Keep vertical heights/positions and all other geometry. Do not widen front windows: their trim is already close to the door frame.

The separate `/root/independent_critic` independently confirmed this same width drift in its own inspection and withdrew its preliminary concept pass before final approval. This report remains the judgment of `/root/visual_critic`; no shared authorship of the candidate occurred.

## Retest and limits

Reinspect changed window modules at native scale, whole sheet and the preserved roof/base landmarks. No native mesh, meter dimensions, architecture calculations, PBR maps, rigs, motion, engine state or performance is approved. This failed candidate must not be rescored unchanged to force a pass.
