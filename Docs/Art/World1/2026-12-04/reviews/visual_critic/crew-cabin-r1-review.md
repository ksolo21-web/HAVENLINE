# Crew Cabin — Survivor 4 r1 — independent static concept review

Reviewer: `/root/visual_critic`. Date: 2026-12-04. No candidate authoring or editing by this reviewer.

## Disposition

**FAIL — projection, common heights and repeated-window dimensions need repair. Limiting mandatory dimension: 8.2/10.** This is a reviewer judgment; scores are not percent similarity and are not averaged. Required strict >9 and stronger reference-sensitive 9.9/exact-10 gates remain unmet.

The cabin identity, window counts, palette and presentation are clear. These successes do not compensate for a noncoherent four-view modeling reference.

## Candidate and evidence

- Candidate: `concepts/attempts/crew-cabin-r1.png`, 1254 × 1254 pixels.
- SHA256: `73f642b7cc9841a6981775f84ed0ee12959dfa844c41770e27499bd2fd19ec1e`.
- Read actual sibling prompt, B12 and shared contract.
- Inspected complete sheet plus actual front/back/left/right detail crops in this directory (`crew-cabin-r1-front.png`, `crew-cabin-r1-back.png`, `crew-cabin-r1-left.png`, `crew-cabin-r1-right.png`).

## Mandatory checks

| Check | Result | Observation |
|---|---|---|
| Exact cabin identity and clean L22 base | PASS | Clear cobalt entrance, warm windows, reusable enclosed shell. |
| Four exact margin captions | PASS | Crew Cabin — Survivor 4, with front/back/left side/right side. |
| Four whole-object views | PASS | No truncation or missing view. |
| True orthographic cardinal projections | **FAIL** | Both side roofs taper/converge toward ridge. |
| Same scale, common baseline and camera | **FAIL** | Side roof and wall landmarks differ in height from front/back. |
| Same repeated geometry/details across views | **FAIL** | Windows change width and roof/strap geometry changes. |
| Correct authored feature counts | PASS | Front door + two windows; back two windows; one window each side; no chimney. |
| Camp family and polished grounded surfaces | PASS | Cobalt, orange-brown timber, dark bolted fittings, warm amber windows. |
| Flat light-gray isolation; no cast shadows or clutter | PASS at visible sheet scale | No scenery, floor slab, snow, people or visible background glow. |
| No later bunk/mess/porch attachments | PASS | Correct clean base shell. |

## F1 — Side roof perspective remains

Both side roof planes are trapezoids. The top horizontal extent is narrower than the eave by roughly 15–20 pixels, and seams near the ends tilt outward rather than remaining vertical. This is a milder version of the same projection defect observed in the first Smokehouse/Woodshed attempts. Use a rectangular projected roof plane with equal ridge/eave extents and parallel vertical seams. Preserve the front/back gable geometry and roof material.

## F2 — Common height/scale does not agree

Panel origins are (0,0), (627,0), (0,627), (627,627). Approximate pixel sampling, checked against actual crops:

| Landmark | Front/back local y | Left/right local y |
|---|---:|---:|
| Blue roof ridge/top | 86 | 93 |
| Blue roof lowest row | 282 | 256 |
| Upper corner-strap dark face | 273–311 | 256–290 |
| Lower corner-strap dark face | 479–508 | 465–494 |
| Base/object bottom | 529 | 516 |

The side roof is vertically compressed, while its walls/base are shifted upward. Approximate one-pixel antialiasing uncertainty cannot explain these 7–26-pixel differences. Use one physical landmark schedule; do not uniformly scale a panel to conceal multiple differing errors.

## F3 — Supposedly identical windows change width

The prompt specifies identical window size and common sill/lintel heights. Approximate outer trim widths are 114 pixels on the front, 122 pixels on the back and 128 pixels on the sides, while the heights are broadly similar. The side window is visibly broader than the front ones. Window vertical placement also shifts with the side wall. Reuse one exact projected window module for all straight-on elevations, including trim thickness, cross mullions and warm glazing. Match the selected front-window template unless the author deliberately revises all windows together.

## Scores and required retest

| Dimension | Score |
|---|---:|
| Identity, clean base and labels | 10.0 |
| Camp material family | 9.9 |
| Cardinal camera/projection | **8.2** |
| Common geometry, repeated windows and scale | **8.3** |
| Visible sheet isolation and framing | 9.9 |

Retest full revised sheet and all four detail views; inspect roof parallelism, common pixel heights, identical window module geometry and exact labels. A one-row sheet may aid shared-height registration but still needs all these checks. No native mesh, exact meters, structural engineering, PBR maps, rig, animation, engine state or phone performance is verified by still-image review.
