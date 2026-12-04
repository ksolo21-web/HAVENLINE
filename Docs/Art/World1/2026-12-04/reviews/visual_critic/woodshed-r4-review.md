# Woodshed r4 — targeted independent retest

Reviewer `/root/visual_critic`; 2026-12-04; no candidate authoring or edits.

**FAIL — narrow residual upper geometry mismatch. Limiting geometry score: 9.3/10.** Although this numerical score exceeds 9, the mandatory common-geometry check and stronger reference-sensitive floor do not pass. No averaging is allowed.

Candidate: `concepts/attempts/woodshed-r4.png`, 2172 × 724, SHA256 `e1c2f793b13dbc0ed6dd5f4a7eab66b3ea75eb9eadf863d11f4318b641857ad5`.

Inspected full actual sheet, sibling repair prompt and four detail views. Evidence crops in this directory use `woodshed-r4-front/back/left/right.png`.

## Mandatory checks

| Check | Result |
|---|---|
| Correct base identity; two bays/eight log ends/no loft | PASS |
| Exact four captions and full silhouettes | PASS |
| True end-on front logs and cradles | PASS, preserved from r3 |
| Rectangular side roofs, parallel seams | PASS |
| Common base and lower-band geometry | PASS within normal one-pixel edge ambiguity |
| Common ridge/upper-band geometry | **FAIL**, residual measurements below |
| Camp material family and clean light-gray isolation | PASS |
| No cast shadows, environment or clutter | PASS at visible sheet scale |

## Remaining local correction

| Landmark | Front/back y | Side y | Residual |
|---|---:|---:|---|
| Orange apex profile top | 111 | 116 | Side 5 pixels too low |
| Blue ridge/top | 122 | 128 | Side 6 pixels too low |
| Blue eave | approximately 257 | 257 | Corrected |
| Upper strap dark face | 268–299 | 275–302 | Side top 7 pixels low and face shorter |
| Lower strap/base | approximately 510–541 | approximately 510–540 | Preserve |

The small orange end profiles are now present and the eave is corrected. The residual ridge offset is a systematic top-edge change across both sides, beyond antialiasing. The upper strap top/bottom similarly disagree as whole faces rather than just beveled highlight pixels.

**Required fix:** Raise only the side ridge and orange end-profile tops by the stated amount, preserving the eave. Extend side upper strap tops upward to y268 and match bottom near y299; preserve width/bolts. Keep everything else, especially the front discs/cradles, lower bands and baseline.

No native mesh, meters, separable state geometry, PBR maps, rigging, motion or runtime behavior is verified. Retest the changed candidate; do not rescore this unchanged image to force approval.
