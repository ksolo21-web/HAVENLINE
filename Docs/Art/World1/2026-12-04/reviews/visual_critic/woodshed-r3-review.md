# Woodshed r3 — targeted independent retest

Reviewer `/root/visual_critic`; 2026-12-04; no candidate authoring.

**FAIL. Limiting common-geometry score: 8.9/10.** The remaining mandatory geometry mismatch blocks all applicable passing gates. No averaging is used.

Candidate `concepts/attempts/woodshed-r3.png`, 2172 × 724, SHA256 `ee80f4c86bde2dc3411c8826ebda4088cbb0ea9f90d0b2acba6a6cc0baf95da0`.

Inspected full actual one-row sheet, sibling prompt and all four crops (`woodshed-r3-front/back/left/right.png` in this review directory). This report records changed evidence rather than repeating the old ledger.

## Repairs verified

- **Front content projection now passes.** Eight end-on circular log ends with thin bark rims, no visible receding log cylinders, and frontal rectangular cradles. Earlier front-perspective defect is fixed.
- Side roof rectangles and parallel seams remain correct.
- Base bottoms and lower bands align to within one antialiased pixel across the row.
- Identity, exact labels, no loft/extra props, blue/orange material family and clean isolated presentation remain correct.

## Remaining upper geometry defect

| Landmark | Front/back global y | Left/right global y | Required change |
|---|---:|---:|---|
| Orange apex ornament top | 111 | Matching thin end-profile absent | Preserve physical detail in side projection at 111 |
| Blue roof ridge/top | 122 | 140 | Raise side ridge 18 pixels |
| Blue roof lowest row | 256–257 | 267 | Raise side eave about 10 pixels |
| Upper band dark face | 268–300 | 289–311 | Raise top ~21 pixels and restore ~33-pixel height |
| Lower band dark face | 510–541 | 510–540 | Preserve; one-pixel edge uncertainty |
| Base bottom | 541 | 540 | Preserve shared baseline |

The upper side bands are not merely low; they are roughly ten pixels thinner vertically than the front bands. Shift and restore their height to the same physical band. Moving the whole side panel would undo the validated base/lower-band alignment. These pixel observations do not establish metric dimensions.

## Dimension scores and retest

- Identity, labels and correct stocked base: 10.0.
- Material family: 9.9.
- Whole-sheet cardinal camera/projection: 9.9 after front-content fix.
- Common geometry: **8.9, mandatory FAIL**.
- Visible isolation/framing: 9.9.

Retest only a changed actual candidate; preserve accepted log/cradle projection and lower geometry while repairing roof/upper bands. No mesh, real-world scale, state separability, maps, rigs, animation or engine behavior is approved by this still-image review.
