# Woodshed r2 — independent retest

Reviewer: `/root/visual_critic`. Date: 2026-12-04. No candidate authoring/editing by this reviewer.

## Disposition

**FAIL. Limiting mandatory dimension: 8.7/10.** The side roof perspective is corrected. Front contents still contain perspective, and shared projected geometry remains inconsistent. No averaging or forced passing score; stronger applicable reference-sensitive requirements remain unmet.

## Candidate and inspected evidence

- `concepts/attempts/woodshed-r2.png`, 1536 × 1024 pixels.
- SHA256 `bf481d4aa0ce091b24ca0e28830c02233d91e6eb268af2dc9ffdc77fe37ce90f`.
- Inspected actual full sheet, sibling edit prompt and all four review crops (`woodshed-r2-front.png`, `woodshed-r2-back.png`, `woodshed-r2-left.png`, `woodshed-r2-right.png`).
- Source style/brief and r1 defect ledger remain in force.

## Retest results

| Mandatory check | Result |
|---|---|
| Correct clean L12 identity, two bays and eight log ends | PASS |
| Four full views and exact margin captions | PASS |
| Side roofs rectangular; seams parallel | PASS — r1 F1 fixed |
| Front contents use same horizontal orthographic camera | **FAIL — r1 F2 reduced but remains** |
| Common scale, height landmarks and baseline | **FAIL — r1 F3 remains** |
| Camp material family and no future loft | PASS |
| Light-gray isolation, no cast shadow/environment/clutter | PASS at visible sheet scale |

## Remaining defects

### F2 — Residual front perspective

The log bark still extends behind end faces toward the image center, although less than r1. More decisively, cradle/floor depth edges remain diagonal toward the back of each bay with top surfaces exposed. The front opening and its contents are still not one horizontal parallel projection. Show true end-on cylinders and cradles under the same camera. Preserve eight circles/two stacks and all accepted building identity.

### F3 — Landmark geometry drift

Panel origins are (0,0), (768,0), (0,512), (768,512). Approximate image sampling (about one pixel edge tolerance) gives:

| Landmark | Front/back local y | Left/right local y |
|---|---:|---:|
| Highest orange apex ornament | 32 | Absent as matching side-end profile |
| Blue roof highest row | 41 | 35 |
| Blue roof lowest row | 184–185 | 168 |
| Upper corner-strap dark face | 188–217 | 189–210 |
| Lower corner-strap dark face | 421–449 | 413–439 |
| Base/object bottom | 449 | 439 |

The side blue ridge is too high by about six pixels while its eave is about 17 pixels too high; the base and lower strap are roughly ten pixels too high, and the upper strap has different thickness. A uniform resize cannot reconcile these different errors. Align actual corresponding physical landmarks. Do not confuse the front orange finial top at y=32 with the blue roof ridge at y=41; if the ornament remains, its thin side profile should appear at each roof end at the proper height.

## Scores and retest

- Identity/labels/base scope: 10.0.
- Camp material language: 9.9.
- Side projection: 9.9 after repair.
- Whole-sheet camera consistency: **8.7**.
- Common projected geometry: **8.8**.
- Visible presentation: 9.9.

Reinspect all actual revised views, especially front cradle edges and corresponding roof/strap/base landmarks. A single horizontal row may make common baselines easier to maintain but does not itself resolve perspective or repeated-part consistency. No native mesh, real dimensions, separability, material maps, motion or engine behavior is verified by this review.
