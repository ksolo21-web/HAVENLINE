# Smokehouse r3 — targeted independent retest

Reviewer `/root/visual_critic`; 2026-12-04; no candidate authoring.

**FAIL. Limiting common-geometry score: 8.8/10.** Mandatory agreement still fails; no averaging or weaker gate is applied.

Candidate `concepts/attempts/smokehouse-r3.png` is 2172 × 724. SHA256 `7cd7515b8f437a2c383fa3c2809188e606ab801c0675f6b4c1c83c8c9badf00e`.

Inspected full actual one-row sheet, sibling prompt and all four detail crops (`smokehouse-r3-front/back/left/right.png` in this review directory). Earlier defect reports are retained; this report records the changed evidence only.

## Improvements verified

- All four chimney cap tops align at global y=48.
- All four base bottoms align at global y=611.
- All lower post bands align at approximately y=532–554.
- Both side roof planes remain rectangular with parallel vertical seams.
- Exact labels, door/vent counts, base-state scope, camp palette and clean light-gray isolation remain correct.

## Remaining measured geometry defect

| Physical landmark | Front/back global y | Left/right global y | Needed side correction |
|---|---:|---:|---|
| Blue roof ridge/top | 116 | 144 | Up 28 pixels |
| Blue roof lowest row | 283 | 292 | Up 9 pixels |
| Upper corner strap dark face | 318–343 | 340–364 | Up about 22 pixels |
| Chimney cap top | 48 | 48 | Preserve |
| Lower corner strap | 532–554 | 532–554 | Preserve |
| Base bottom | 611 | 611 | Preserve |

Pixel measurements are image evidence with about one-pixel edge uncertainty, not meters. Since the roof ridge sits 28 pixels lower in the sides but the chimney cap/body top are aligned, the side chimney acquires a visibly longer body. Raising the ridge should naturally hide the extra body length. The front/back orange apex ornament reaches roughly y=108; if retained physically, its thin side-end profile must reach the same height.

Do not shift or rescale the entire side object: that would undo verified cap/base/lower-band alignment. Repair only the roof/upper-wall landmark geometry while preserving the accepted rectangle projection. The one-row layout improved registration but does not itself guarantee consistent internal structure.

## Gate and limits

Identity/labels/base state: 10.0. Material family: 9.9. Cardinal projection: 9.9. Common geometry: **8.8 and mandatory FAIL**. Visible isolation/framing: 9.9. Stronger reference-sensitive requirements remain unmet. No native mesh, true scale, PBR maps, rigging, animation or engine behavior is approved. A new actual candidate must be reinspected rather than rescoring this unchanged one.
