# Smokehouse r2 — independent retest

Reviewer: `/root/visual_critic`. Date: 2026-12-04. No candidate authoring or edits by this reviewer.

## Disposition

**FAIL — common projected geometry remains inconsistent. Limiting mandatory dimension: 9.0/10.** The score is a judgment, not measured percent similarity. Required strictly >9.0 and stronger applicable reference-sensitive gates remain unmet; no average is used.

The prior side-roof perspective defect is **fixed**: both sides now show rectangular roof planes with parallel vertical seams. This improvement is real. The prior common-height/landmark problem is not fixed. Known inconsistent geometry blocks approval.

## Reviewed evidence

- Candidate: `concepts/attempts/smokehouse-r2.png`, 1254 × 1254.
- SHA256: `3c02e40384309c46a0c77d9c4ac77abc54bec3a31ee09c76170cdaf82b4ebe20`.
- Full sheet, sibling edit prompt, all four view crops inspected. Crops: `smokehouse-r2-front.png`, `smokehouse-r2-back.png`, `smokehouse-r2-left.png`, `smokehouse-r2-right.png`.
- Original references and r1 report remain applicable context.

## Retest checklist

| Mandatory check | Result |
|---|---|
| Correct base asset/features; no L16 racks | PASS |
| Exact four captions; no on-object text | PASS |
| Four whole objects and clean isolation | PASS |
| Side roof rectangular orthographic projection | PASS — r1 F1 corrected |
| Same scale/common projected landmark geometry | **FAIL — r1 F2 remains** |
| Coherent roof/chimney/post details across all views | **FAIL — heights and visible ridge-end detail do not agree** |
| Camp color/material family and finished surfaces | PASS |
| No cast shadows, clutter, snow or slab | PASS at visible sheet scale |

## Measured remaining discrepancy

Panel origins are (0,0), (627,0), (0,627), (627,627). Values below are panel-relative pixel rows. Threshold-based image sampling was checked against the viewed crops; antialiased edges can vary by about one pixel. These are not meter measurements.

| Landmark | Front/back | Left/right | Side displacement |
|---|---:|---:|---:|
| Top of chimney cap | 24 | 33 | 9 down |
| Object/base bottom | 561 | 560 | 1 up |
| Blue roof highest row | 89 | 99 | 10 down |
| Blue roof lowest row | 249 | 243 | 6 up |
| Upper post strap dark face | 285–308 | 291–313 | ~5–6 down |
| Lower post strap dark face | 482–505 | 487–508 | ~3–5 down |

The front orange apex ornament reaches approximately y=82 and protrudes above the blue roof. The side-end orange detail does not currently project to that height. If this physical detail remains on the front/back gables, its profile must survive the side projection.

## Required correction

Use the front/back as the locked geometry. Move the side chimney cap and roof ridge to the same projected heights; extend the side roof's lower boundary to the corresponding front roof height; register post-band elevations and preserve the common bottom baseline. Reconcile fascia/ridge ornament thickness as physical parts across views. Preserve the newly corrected rectangular side roof and parallel seams. A uniform side-view scale change cannot simultaneously correct opposite-direction roof-boundary errors and post-band drift.

## Dimension scores and limits

- Identity, labels and base state: 10.0.
- Camp material language: 9.9.
- Cardinal camera/projection after roof repair: 9.9.
- Common geometry, heights and details: **9.0**, mandatory failure.
- Visible sheet presentation: 9.9.

No mesh, meters, UV/material maps, rigging, motion, actual engine camera or runtime performance is approved. Reinspect the actual next candidate and all common landmarks; unchanged work must not be rescored to force a pass.
