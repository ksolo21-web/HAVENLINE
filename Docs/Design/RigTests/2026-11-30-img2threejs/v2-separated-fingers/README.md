# Character 1 Coat A — v2: separated glove fingers + second Meshy rig (2026-11-30)

**Verdict: big improvement, still NOT APPROVED vs the 9.9 bar.** Fingers now bend independently: neighbour drift is **0.0 mm** on all 8 non-thumb fingers, down from 15–51 mm. But two things are visible in close-ups. When a finger curls, the neighbour's new side wall shows as a flat, dark leather surface, and the left index cap leaves a small flap. The body/walk/run results are unchanged from v1.

## What was done (copy only; `coatA_copy.glb` and the downloaded original are untouched)
1. **Glove repair** (`tools/separate_fingers.py`): finger regions were taken from the first rig's finger bones. Index–middle, middle–ring and ring–pinky were each cut along the crease down to the knuckle (finger joint 1) on both hands: 3 slits per hand. The cut line was straightened, and each new side wall was closed with its own cap. The caps use their own vertices, textured with a glove-leather texel so no other texture is pulled in. Slit walls are inset 1.2 mm toward their own finger.
   - Checks: 0 open boundary edges, 0 non-manifold edges (welded), 180,850 triangles (+318; Meshy limit 380,000) and 100,815 vertices.
   - All four fingers on each hand are now separate surface pieces beyond 0.3 of the first phalanx.
   - Silhouette, coat, belt and trim are unchanged. The pre-upload check render is `renders/pre_upload_static_before_after.jpg`.
2. **One Meshy rig job** with the same settings (Mixamo, `include_fingers=true`, 1.901645 m, base64 data URI). Task `01a22c92-e9b3-7692-a1e1-d3964c2ae2cd`: SUCCEEDED, **5 credits** (6970 → 6965), no retry. The result has 66 joints / 40 finger bones.
3. **Finding:** Meshy's raw weights still bleed across the 2.4 mm slits. It weights by proximity, so with raw weights neighbours still move 21–77 mm. A geometric cut alone does not fix this.
4. **Finger weight cleanup** (`tools/reweight_fingers.py`, free, local, applied to rigged/walking/running): this affects 880 (L) + 1,011 (R) vertices. Each separated finger piece is weighted only to its own Finger1–3 chain, with smooth 0.15-phalanx blends at the joints, and blended back into Meshy's weights near the knuckle (s 0.3→0.6). Palm, thumb and body weights are untouched.

## Finger isolation (curl one finger 60°/joint; p95 movement of the *other* fingers, mm; membership = true separated finger pieces)
| Finger | v1 (original mesh, rig 1) | v2 raw Meshy weights | **v2 cleaned** |
|---|---|---|---|
| L Index | 15.5 | 51.5 | **0.0** |
| L Middle | 50.9 | 47.3 | **0.0** |
| L Ring | 36.6 | 40.3 | **0.0** |
| L Pinky | 19.0 | 41.6 | **0.0** |
| R Index | 34.5 | 36.1 | **0.0** |
| R Middle | 38.0 | 77.2 | **0.0** |
| R Ring | 45.2 | 53.9 | **0.0** |
| R Pinky | 35.8 | 50.2 | **0.0** |

Other checks:
- Hand edges stretched >1.5× per finger curl fell from 140–350 to 55–106. A max local stretch of 3.4–5.9× remains at the knuckle blend.
- Tearing: 0.000 mm seam gap in all poses and in walk/run.
- Walk/run stretch is unchanged from v1 (body/coat region, not hands).
- Thumbs were already independent (≤4 mm).

Files: `evidence/finger_iso_*.json`, `evidence/tearing_reweighted.txt`.

## Godot 4.7.2
Headless import worked for the cleaned rigged, walking and running GLBs, plus v1 for comparison. All load with 66 bones / 40 finger bones. Walk (1.03 s) and run (0.63 s) play. See `evidence/godot_report.json`.

## Renders
- `renders/sheet_hands_before_after_{Right,Left}.jpg`: rows = rest, index curl, index+ring curl, fist. Columns = v1 top, v2 top, v1 side, v2 side.
- `renders/cmp_index_right_v1_vs_v2.jpg` and `renders/sheet_body_v2.jpg`.
- Full-res PNGs are on the Alfred box only, at `/workspace/c1-rig-test/renders_v2/`.

## Score vs REFERENCE_ACCEPTANCE_STANDARD (≥9.9) — honest estimate
- Finger independence: functionally solved (0.0 mm drift).
- Hand appearance in finger poses: ~7.5/10. Flat, dark inner side walls show when a neighbour curls, there is a small cap flap on the left index, and the knuckle-blend stretch is visible on close-ups.
- Body + walk/run: ~8.5–9.0, as in v1. Garment stretch and game clips (idle/chop/mine/carry) are still untested.
- **Overall: ~8/10. Not approved.**

Next fixes, needing no Meshy credits:
- Round and re-texture the finger side walls (subdivide the caps and bulge them; sample a mid-tone leather texel or bake from the neighbouring surface).
- Trim the left-index cap flap.
- Widen the knuckle blend.

Then re-run this test. A 9.9 hand will likely also need an artist-quality sculpt or a regenerated glove with modelled finger gaps.

## Model files
No GLB/FBX is committed. The repaired mesh, Meshy outputs and cleaned-weight GLBs are kept on the Alfred box (`/workspace/c1-rig-test/repair/`, `/workspace/c1-rig-test/meshy2/`). Hashes are in `evidence/provenance_v2.json`.
