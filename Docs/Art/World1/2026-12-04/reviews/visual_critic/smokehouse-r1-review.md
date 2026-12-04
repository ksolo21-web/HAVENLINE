# Smokehouse r1 — independent static concept review

Reviewer: `/root/visual_critic`. Date: 2026-12-04. The reviewer did not author or modify the candidate.

## Disposition

**FAIL — correction required. Limiting mandatory dimension: 8.0/10.** This is a reviewer judgment about the submitted 2D sheet, not a percentage similarity measurement. The required strictly-above-9 gate and stronger reference-sensitive 9.9/exact-10 gates are not met. No averaging is used.

The camp identity and clear basic object are successful. The sheet cannot be accepted as a consistent cardinal modeling reference because both side roofs contain perspective convergence and the top/bottom views do not preserve the same total height at their common panel baselines.

## Candidate and evidence

- Candidate: `concepts/attempts/smokehouse-r1.png`, 1254 × 1254 pixels.
- SHA256: `b237a57d746ae1a1a16c95e5f6bd77bfed1290162ce15bc9b610d70f47c06b61`.
- Read sibling generation prompt, shared sheet contract, B01 brief, and preparation reference evidence.
- Inspected complete sheet, enlarged front roof/chimney and side roof/chimney crops, back detail, and right-side detail. Front door and side louvers were also inspected in the full sheet.
- Inspection crops in this directory: `smokehouse-r1-roof_front.png`, `smokehouse-r1-roof_side.png`, `smokehouse-r1-back_detail.png`, `smokehouse-r1-right_detail.png`. These are review evidence, not revised artwork.

## Mandatory checks

| Check | Result | Evidence |
|---|---|---|
| Exact asset identity and clean L11 base | PASS | Enclosed smoking hut, one blue door, one short chimney, no later exterior rack or production clutter. |
| Exact four margin captions | PASS | Smokehouse - front/back/left side/right side; no text on object. |
| All four whole-object views present | PASS | No cropping; separated panels. |
| True cardinal orthographic projection | **FAIL** | Both side roof planes converge toward the ridge; see F1. |
| Same scale, baseline and camera convention | **FAIL** | Side chimney tops are about 9 pixels lower relative to equally sized panels while bases align; see F2. |
| Cross-view shape and feature consistency | **FAIL** | Door, rear cladding and bilateral vents are broadly coherent, but projected roof geometry and vertical landmarks do not reconstruct one locked object at the same scale. |
| Camp visual language and material separation | PASS | Saturated cobalt, orange timber, dark bolted bands, rounded finished forms and readable wood/metal separation. |
| Plain light-gray presentation; no cast shadow/clutter | PASS at visible sheet scale | No background floor shadow, scenery, watermark or loose ground elements. Background sampling shows minor low-amplitude generated pixel variation; no visible gradient or environmental shading. |
| Correct base state without future modules | PASS | No L16 rack; no snow/ground slab/people. |

## Defects and correction directions

### F1 — Side roof projection is not orthographic

In the lower-left panel, the blue roof's ridge endpoints are approximately x=98–528 while the eave endpoints are approximately x=74–554. Standing seams spread outward from ridge to eave. The lower-right panel repeats this pattern. For the locked rectangular/square-plan gabled roof, viewed horizontally from the exact side, the ridge and eave must have matching longitudinal endpoints and the ridge-to-eave seam lines must project vertically and parallel. The observed trapezoid is conventional perspective roof rendering.

**Required fix:** Re-render both side elevations as true parallel projection with camera horizontal, no elevation/yaw/foreshortening, equal ridge/eave extent along the building depth, and vertical parallel seams. Preserve the authored door, vents, chimney, palette and clean state. Do not fix this by relabeling the existing view or inventing a tapered roof after the fact.

### F2 — Common-height and landmark registration drift

The top-row chimney caps begin around y=24; lower-row caps begin around y=660, which is local y=33 after subtracting the 627-pixel panel height. Foot/base bottoms are around local y=560 in both rows. Thus lower-row total height is about 9 pixels shorter. Eave and post-band landmarks also do not align exactly in local coordinates. These values are approximate pixel observations, not meter claims.

**Required fix:** Use one common projected landmark schedule for the base bottom, base top, both post-band heights, wall/eave height, ridge and chimney cap. Reconstruct the views from one locked design. Uniformly resizing side panels alone would alter hardware and sill dimensions while leaving the roof projection defect.

## Dimension scores

| Dimension | Score | Interpretation |
|---|---:|---|
| Identity, base-state scope and labels | 10.0 | Required static elements are present without later modules. |
| Camp material language | 9.9 | Strong match to observed family; authored unseen building shape remains art direction. |
| Camera/projection | 8.0 | Mandatory orthographic rule fails. |
| Cross-view shape and common scale | 8.6 | Mostly coherent feature identity, but roof and height differences remain. |
| Visible sheet presentation | 9.9 | Clean light-gray isolation and full framing. |

## Retest and limits

Reinspect the complete revised sheet and roof/chimney/post-band details in every view; verify common projected heights and seam direction. Keep this r1 result failed even if a later version passes. No actual mesh, meters, material-map correctness, movable-part separation, rigging, animation, engine integration or performance has been verified by this still-image review.
