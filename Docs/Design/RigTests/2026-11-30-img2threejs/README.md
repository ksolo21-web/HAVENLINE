# Character 1 Coat A — Meshy auto-rig test (img2threejs pipeline), 2026-11-30

> **Update (v2, 2026-11-30 ~8:20 AM ET):** Kaleb chose to repair the glove and rig again. The fingers were separated on a copy, re-rigged once by Meshy (5 credits) and the finger weights cleaned locally. Finger isolation went from 15–51 mm of neighbour drift to **0.0 mm**. Visual issues remain (flat side walls show when fingers curl). Estimated ~8/10, still not approved. See [`v2-separated-fingers/README.md`](v2-separated-fingers/README.md).

**Verdict (v1): NOT APPROVED. Below the 9.9 bar.** The body rig and the Meshy walk/run clips import and play in Godot 4.7.2 with no seam tearing. The new finger bones exist, but the glove geometry is webbed: index, middle, ring and pinky do not move independently. Only the thumb is clean. This is a test copy only; nothing here replaces `Character1.glb`.

## What the linked pipeline actually does
The post (<https://x.com/NickDevFE/status/2095497040205631919>) shows img2threejs v1.5.2: image → TripoAI/Hyper3D → rigging → animation → VFX → Three.js. img2threejs itself has **no auto-rigger for an existing mesh** (auto-rig is on its v2.4 roadmap). Its character plugin only reads, measures and gates a skeleton that is already in the GLB. The rigging step is a hosted service. We used **Meshy's Rigging API** for that step.

## Input (copy only)
- Coat A, Meshy web task `01a011c7-d13a-74a3-aff4-45e8890012d9`. The file was downloaded from Kaleb's Meshy workspace: `Meshy_AI_Arctic_Aviator_20260817_texture.glb`, 49,634,344 bytes, SHA-256 `a856ed67…3634` (matches the recorded source). It has 100,351 vertices, 180,532 triangles and 3 textures.
- The original file was untouched. A copy was sent as a base64 data URI (66.2 MB, below Meshy's 100 MB data-URI limit). Nothing was hosted publicly.

## Meshy job
- Settings: `POST /openapi/v1/rigging` with `animation_type=biped`, `skeleton_template=mixamo`, `include_fingers=true`, `height_meters=1.901645`.
- Task `01a22c82-7dc8-745d-8084-d108292cb428`: **SUCCEEDED in ~100 s, 5 credits** (balance 6975 → 6970). There were no retries.
- Earlier the same morning, two GitHub Actions attempts sent no chargeable job (expired source link → 403; web task id rejected with 400). They used 0 credits.
- Outputs are the rigged GLB and FBX, plus walking and running GLBs with skin and the armature-only GLBs. They are **kept on the Alfred box only** (`/workspace/c1-rig-test/meshy/`), not in this public repo. Their hashes are in `evidence/provenance.json`.

## Results
| Check | Result |
|---|---|
| Skeleton | 66 joints: 26 Mixamo body bones (incl. `headfront`) + **40 finger bones** (Thumb/Index/Middle/Ring/Pinky 1–4, both hands). See `evidence/bones.json`. |
| Bind | Rest pose reproduces the source to 2 µm. All 100,351 vertices and 180,532 triangles are kept. |
| Finger weights | Every finger has weighted vertices, but the distribution is uneven (e.g. RightHandMiddle1 = 0, LeftHandMiddle2 = 0, LeftHandRing1 = 2 dominant verts). |
| Finger independence (CPU skinning, 60°/joint curl) | **Thumb independent** (neighbours ≤1 mm). **Index/Middle/Ring/Pinky fused:** curling one drags the adjacent finger 22–49 mm (p95), and hand edges stretch 3.5–9.1×. See `evidence/finger_test.txt` and `renders/rigged_index_curl_*`. |
| Mesh tearing | 0.000 mm max gap across 19,704 seam vertices in all tests. No tearing. |
| Walk/Run stretch | Max edge stretch 4.7× (walk) / 5.8× (run). It is concentrated in the Spine/coat-belt region and at the shoulders/hands. Not visibly broken at gameplay distance in the renders, but it needs a garment-level review. |
| Godot 4.7.2 | Headless `--import` OK for all three GLBs. Runtime load OK: 66 bones, 40 finger bones. Clips `Armature|walking_man|baselayer` (1.03 s) and `Armature|running|baselayer` (0.63 s) play. Godot renames bones `mixamorig:X` → `mixamorig_X`. |

## Renders (Godot 4.7.2, gl_compatibility, llvmpipe)
`renders/sheet_body.jpg` (walk front/side, run front/side, T-pose front/back), `renders/sheet_hands.jpg` and the individual hand close-ups. The full-resolution PNGs are on the box at `/workspace/c1-rig-test/renders/`.

## Quality verdict vs REFERENCE_ACCEPTANCE_STANDARD (≥9.9)
- Body rig + basic locomotion: promising (est. 8.5–9.0). It still needs garment/belt deformation review and gameplay-specific clips (chop, mine, carry, idle).
- Hands/fingers: **fails**. The fingers share webbed geometry, so independent finger poses (two-handed tool grip) deform the neighbouring fingers. Weights alone cannot fix this. It needs a **hand mesh repair** (separate the finger surfaces) followed by a re-rig or reweight.
- Recommendation: use this rig as the body base, then repair the glove geometry and re-run one rig job (5 credits). Or keep the hands posed as one closed-grip piece for survivors' tools.

## Reproduce
`tools/rig_submit.py` (reads `MESHY_API_KEY` from the environment and never prints it), `tools/skin.py` + `tools/finger_test.py` + `tools/stretch_where.py` (numpy/scipy/pygltflib), and `tools/render.gd` + `tools/project.godot` (run with `godot --path . --rendering-driver opengl3 -s render.gd` under Xvfb).
