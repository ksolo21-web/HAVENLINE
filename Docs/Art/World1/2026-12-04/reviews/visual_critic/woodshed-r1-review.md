# Woodshed r1 — independent static concept review

Reviewer: `/root/visual_critic`. Date: 2026-12-04. Candidate authoring/editing: none.

## Disposition

**FAIL — correction required. Limiting mandatory dimension: 7.8/10.** The score is a review judgment, not a numerical similarity measurement. Mandatory orthographic projection, common scale/landmarks and cross-view consistency fail. Neither the user gate nor inherited stronger reference-sensitive gates are met; no averaging is used.

## Candidate and evidence

- Candidate: `concepts/attempts/woodshed-r1.png`, 1536 × 1024 pixels.
- SHA256: `60eac981a60ce3ba39a434423d5c1e56159800a2c3f54cd5e7cd12d5475ba10d`.
- Read sibling generation prompt and B02/shared delivery contract.
- Inspected full sheet and meaningful detail crops for all four views: front logs/cradles, side roof, back, right side.
- Crops saved in this review directory as `woodshed-r1-front_logs.png`, `woodshed-r1-left_roof.png`, `woodshed-r1-back.png`, `woodshed-r1-right.png`. They are inspection evidence only.

## Mandatory checklist

| Check | Result | Evidence |
|---|---|---|
| L12 Woodshed identity and base state | PASS | Open front, stocked logs in two cradles, strong roof, no L19 loft. |
| Exact labels in panel margins | PASS | Woodshed - front/back/left side/right side. |
| Four full cardinal-facing views present | PASS for presence/framing | No truncation; actual front/back/side faces represented. |
| True orthographic projection with horizontal cameras | **FAIL** | Side roof convergence and front log/cradle perspective; F1 and F2. |
| Common scale, camera and relative baseline | **FAIL** | Roof tip and base heights drift by row; F3. |
| Single coherent projected object | **FAIL** | Projection and size differences block acceptance despite coherent main feature counts. |
| Camp palette and finished material family | PASS | Cobalt roof, orange timber, dark bolted straps, natural tan/brown log ends and bark. |
| Plain light-gray isolation and no cast shadow/clutter | PASS at visible sheet scale | No floor/environment or background shadow; clean margin labels. |
| No added loft, ladder, external tool/pile or ground slab | PASS | Clean completed stocked base. |

## Defects

### F1 — Both side roofs use perspective convergence

In the lower-left panel, the ridge span is about x=178–590 while the eave span is about x=148–620. Seams fan outward toward the eave. The lower-right panel repeats the trapezoid. A constant-section gabled roof viewed from an exact horizontal side camera has equal longitudinal ridge/eave extents, vertical parallel roof seam projections, and no trapezoid convergence.

**Fix:** Re-render side roofs as rectangular projected elevations with parallel seams and vertical gable-end boundaries. Retain the material quality and established walls/posts.

### F2 — Front logs and cradles are rendered with a different camera model

The eight log ends are correctly counted, but long bark surfaces recede behind them toward the sheet center: the left bay exposes bark above/right and the right bay above/left. Cradle depth edges also converge and expose top faces. These cannot be the end-on projection of aligned horizontal logs extending straight backward under the specified horizontal orthographic front camera. The body is presented as an elevation while its contents use a perspective/elevated view.

**Fix:** Show eight circular end faces with only genuine round bevel/bark thickness visible at their rims. Keep cylinders parallel to the depth axis and cradles under the same horizontal parallel-projection camera. Do not change the specified two stacks of four or add logs outside the shed.

### F3 — Height and baseline drift across rows

Front/back roof tips are around local y=32 and base bottoms around y=449. Side ridge tops are around local y=41 and base bottoms around y=440 after subtracting the 512-pixel lower-row origin. The side views are about 18 pixels shorter and float around 9 pixels higher at the base. Roof rise and eave/band positions also differ. These are approximate image measurements, not dimensions in meters.

**Fix:** Lock projected heights for roof tip/ridge, eave, top strap, bottom strap and base bottom across every view. Apply the same camera scale to the entire asset. Do not stretch one panel to conceal inconsistent components.

## Dimension scores

| Dimension | Score | Reason |
|---|---:|---|
| Identity, labels and base-state scope | 10.0 | All specified prominent static features/counts are present. |
| Material family | 9.9 | Strong observed camp palette and surface separation. |
| Camera/projection | 7.8 | Two independent perspective failures. |
| Cross-view common scale/geometry | 8.4 | Repeated main identity, but measurable projected height drift. |
| Sheet isolation/framing | 9.9 | Clean, complete and legible. |

## Required retest and limits

Inspect a revised full sheet plus front log/cradle and side roof closeups; compare common height landmarks across all four equal panels. Native mesh, actual metric scale, material maps, separable log state meshes, rigging, engine integration and runtime readability remain outside this static concept review. This r1 result remains failed if a later version passes.
