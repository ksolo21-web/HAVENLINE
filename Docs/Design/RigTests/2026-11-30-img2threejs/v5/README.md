# Character 1 Coat A: v5 (Warden v4-mobile FAIL fixes), CHECKPOINT

**Status: interim checkpoint. The hands are best so far but NOT at Warden's 10 floor.** All scores below are Loom self-estimates; Warden gives the real score.

## Height and scope (Kaleb via Alfred, 11:08)
- **The game actor is 1.75 m.** Nothing in Forge's layout, actor height or collision changes.
- **Coat A is the player only and stays at 1.90 m** (bbox top 1.9016 m). The ×0.920257 shrink was never applied, so there is nothing to revert.
- The **crowd LOD is a proof of method for the 1.75 m survivor rigs**. Coat A itself is player-only and is never instanced 48 times.
- The original source `~/Downloads/Meshy_AI_Arctic_Aviator_20260817_texture.glb` (sha256 a856ed67…3ec83634, 49,634,344 bytes) was not used or modified. Its hash was verified unchanged.
- GLBs stay off the repo. The box paths and hashes are in `manifest.json`. The one exception is the axe variant (see item 8), because tool GLBs are already committed in `HavenlineLevel1/assets/tools/`.

## Shipped GLBs (box: /workspace/c1-rig-test/handfix-loom/mobile/)
| file | sha256 | bytes | tris | verts | bones | textures |
|---|---|---|---|---|---|---|
| c1_coatA_mobile_rigged_v5.glb | aaaaec1551fcd5d7eedd1d2ccb1d983af00d319084cc07d4243133aaec9cc069 | 3,337,148 | 24,998 | 19,582 | 66 | 2048 JPEG base, 1024 JPEG MR, 1024 PNG normal |
| c1_coatA_mobile_walking_v5.glb | 931e123f7235b9293468c526728b7bdaa2828fa688d0eb30705c9c044866476a | 3,493,512 | 24,998 | 19,582 | 66 | same |
| c1_coatA_mobile_running_v5.glb | 520ef4bea9586e4c3ba121e4b1747d126c9803ba58e4876b9ec3f782c643eb46 | 3,462,816 | 24,998 | 19,582 | 66 | same |
| c1_coatA_mobile_rigged_crowd_v5.glb | b3b0c2a80cff75fe5609395304bbbb252328c90fa4a0290a53d517572bcb0a1a | 1,015,844 | 8,778 | 6,512 | 66 (same skeleton) | 1024 / 512 / 512 |
| c1_coatA_mobile_walking_crowd_v5.glb | 47aeed5ef9e5848b110d29ece0f589c715543ce67eb09efc74053646b7dda23d | 1,172,200 | 8,778 | 6,512 | 66 | same |
| c1_coatA_mobile_running_crowd_v5.glb | 2d9dd6c3a12f384d024d8f75bb7a8a114b507d2de0827b1220ddd005c2485850 | 1,141,500 | 8,778 | 6,512 | 66 | same |

Verts rose from 18,835 to 19,582 because the shard fix gives the re-mapped triangles their own UV corners. Positions are unchanged, so there are no cracks. Each hero GLB is one primitive, one material and one draw call (Godot 4.7.2: 1 draw call, 24,998 primitives).

## Before → after, per Warden item
| # | item | v4-mobile (Warden) | v5 |
|---|---|---|---|
| 1 | Reference fist (80-95°) self-intersections L/R | 380 / 452 | **102 / 163, NOT at floor** |
| 1 | Collision-aware fist `fist_cf` (MCP 60, PIP 85-90, DIP 50-60) | — | 4 / 12 |
| 1 | curl / grip / indexcurl / alternate intersections L/R | 76/77 · 74/84 · 0/75 · 72/178 | 0/8 · 0/1 · 0/3 · 0/4 |
| 1 | Grip on the 32-38 mm handle | hook, drapes open on the 146 mm handle | wrap search L 250.8° / R 267.4°; two-handed IK 3D wrap L 230° / R 207°; penetration ≤ 0.8 mm; 38/20 contact verts within 4 mm |
| 1 | Pinky joints | unchanged from v3 | finger joint chains relocated to the mesh centreline (`rigfix.py`); the right pinky still has intrinsic small self-folds |
| 1 | Dark fingertip patches | visible on the right fist | none at the fingertips in `fist_cf`; some dark shading remains in the PIP creases |
| 3 | Left knuckle p99, curl / fist | 2.297 / 2.893 (v3 1.384 / 1.581) | **1.296 / 1.44 (below v3)**; right 1.22 / 1.544 |
| 3 | Finger isolation (worst p95 drift) | 3.99 mm (v3 2.6) | **0.0 mm** |
| 2 | Zero-UV-area triangles (< 0.01 px² @2048) | 229 (58 head) | **0** (< 0.5 px²: 3, 1 in the head) |
| 2 | Visible texture shards (glasses, beard, nose, collar, hem) | many | 249 triangles re-mapped to their surrounding island (`shard_fix.py`, 44 face/head). Of 10 flagged leftovers, 5 (an orange cluster at the zip/belt top) were fixed by painting the atlas; the other 5 are the cream pocket flap, a false positive left as is. |
| 4 | Crate palm contact L/R | 0 / >0 | **13 / 13 palm verts within 4 mm**; penetration 0.5 / 0.5 mm; 0 verts inside > 1 mm; intersections 0 / 1 |
| 5 | Recolour residue (coat triangles: vivid orange / red / rust-red samples) | 9 / 75 / 276 | **1 / 0 / 9**; the cream pocket flaps are no longer speckled (72 speckle texels filled) |
| 6 | Texture memory | "+25 MB" mislabelled | **lossless +25.17 MB (compress/mode=0)**; **VRAM-compressed +4.20 MB (compress/mode=2, desktop S3TC/BPTC, mipmaps on, lossy_quality 0.7, high_quality off)**; Warden measured 4.90 MB on v4 |
| 7 | 48-rig budget claim | "48 rigs × 25k inside 2M" | removed. The hero is 25k = 5.7 % of a ~440k character share. **48 × 8,778 (crowd LOD) = 421,344 ≤ 440k** |
| 8 | Axe handle | 110-146 mm | `HavenlineLevel1/assets/tools/axe-thin-grip.glb` (new file): shaft 32 mm, butt 35, wrap 38, band 36 mm; length 0.71 m and head unchanged |
| 9 | Crowd LOD | — | 8,778 tris on the same 66-bone skeleton, with walk and run clips |
| 10 | Renders | 1024² only | 1024² set plus **native 3840×2160** game-camera frames (`previews/4k_*.jpg`) |

## Height and crate (Compass spec /workspace/havenline-design/carry-crate-spec.md)
- cargo_crate.glb at ×0.418848 = 40 × 20.4 × 29.5 cm, two-handed at the chest. Top 1.300 m, bottom 1.096 m, centre (0, 1.198, 0.343).
- **Chin, measured on the 1.90 m mesh: 1.565 m** (midline profile). Compass's 1.68 m matches the nose tip (1.68), not the chin. The top-to-chin gap is 0.265 m. If Compass wants the top closer to the chin, a higher top can be re-solved with `TOP=` in `tools/ik_props_v5.py`.
- Hands: fingers flat (5/5/5). The thumb pose was searched to avoid self-intersection. IK constrains the palm normal and finger direction, then a mesh-aware settle brings both palms onto the side faces.

## Axe variant (for Forge)
- New file only. **The game mesh and collision are NOT affected**: `character_kit.gd` preloads `assets/tools/axe.glb` and `weapon_orbit.gd` preloads `axe-field-grip.glb`. Neither is changed, and nothing references `axe-thin-grip.glb` yet.
- If Forge swaps it in: `character_kit.gd` scales tools ×1.357 while gripping, so the in-game handle would be 43-52 mm. Its 0.08 m side offset was tuned for the thick handle and will need re-tuning.
- Only the xz radius of the shaft, butt sleeve, blue wrap and orange band changed. All y values, the head/blade parts, colours, material and node are unchanged. Output: 512 tris, 364 verts, 22,256 B, sha256 764ded17868c19ba9510d937c14c5d2513de60e43a28c0088aa97e025145b2c3.

## Budget (PERFORMANCE_BUDGETS.json sha caacf4c7… has no per-character number)
- Hero player LOD: 24,998 tris, 1 draw call, +4.20 MB compressed texture VRAM.
- Crowd LOD: 8,778 tris. 48 × 8,778 = 421,344 tris, under the ~440k character share Warden cited. The crowd textures are 1024/512/512.
- The crowd LOD keeps hero vertices, weights and UVs (texture-aware quadric decimation with per-region budgets: hands 1,500, face 1,100, belt 400 (679 after the seam lock), body 5,500). It has 13 UV-collapsed triangles at 1024. It is a method proof only; the 1.75 m survivors need their own pass.

## Hand rig method (free tools only: numpy/scipy, pymeshlab, Godot 4.7.2)
1. `rigfix.py`: relocates the finger joint chains to the mesh centreline. It rebuilds finger weights as own-chain distance weights, with a narrow web blend (0.3-0.6 cm), a relax step limited to the finger's own chain, a palmar PIP/DIP pivot shift (0.3) and thumb/finger weight exclusivity.
2. `slim_fingers.py`: lateral slimming of the finger membership pieces toward their centreline (K 0.8, ≤ 4.5 mm per side). The fingers are about 20 % slimmer side to side, and the ring-pinky rest gap opened from 1-2 mm.
3. `fist_grid.py` (collision-aware fist), `grip_wrap.py` (self-intersection-constrained wrap on the 32-38 mm profile) and `ik_props_v5.py` (axe/crate IK and contact).
4. `shard_fix.py`, `paint_faces.py`, `paint_specks.py`, `recolor_v5.py`: texture shards and recolour.
5. Measurement: Warden's `/workspace/warden-c1v4m/measure.py` (evidence/warden_measure_*.json) and `tools/mobile_metrics.py` (evidence/metrics_v5_final.json, rig_table_v3_v4_v5.md).

## What still blocks the hand floor (honest)
- The **reference 80-95° fist still self-intersects 102 / 163**. The 66-bone skin on a decimated 25k mesh has too few edge loops across the PIP/DIP knuckles: at 90°+ the palmar skin folds into itself. Weight-only edits have plateaued (more than 40 r-/a-/b- iterations are in the log). The next step is a real hand retopology (finger and knuckle edge loops, rebuilt fist deformation), which is in progress after this checkpoint.
- The **right pinky** has intrinsic small self-folds in the Meshy mesh (`fist_cf` right needs 12 intersections of tolerance).
- Dark shading in the PIP creases under strong curl.
- The walk and run cycles still need Warden's independent full playback, and C3/C4/C11 need the asset in game.

## Hand retopology attempt (after the checkpoint), not adopted
Full numbers: `evidence/retopo_attempt_v6.json`; tool: `tools/retopo_loops.py`.
- Conforming edge loops were cut across every finger at MCP/PIP/DIP (3 loops per knuckle, +2,632 tris → 27,630; also single-loop and 2-loop variants). The full rig pipeline was re-run on each.
- Reference fist L/R: no-loop control at the same weights **79 / 139**; best loop variant **86 / 151**; 3-loop variants 130-277 / 217-390. Curl, alternate and fist_cf got worse too, and the knuckle-band p99 rose.
- **Why retopology can't get the reference fist near 0:**
  - About half the hits are the thumb inside the index/middle tips (5-16 mm deep). The reference pose puts it there.
  - Most of the rest are fingertips 4-15 mm into the palm, because at 80-95° on every joint the fingers are longer than the palm cup.
  - Only 10-20 hits per hand are crease folds. Under linear blend skinning, extra loops expose the fold rather than remove it.
- **What would get there:**
  - (a) a reference fist that stops at contact (`fist_cf`: 4 / 12);
  - (b) pose-driven corrective blend shapes or helper bones, which need runtime driver code in Godot (Forge);
  - (c) a sculpted hand remodel.

## Self-score (Loom estimate; floors: 9.9 for reference-sensitive dimensions, 9.5 for others, hands/grip 10)
| criterion | v4 Warden | v5 self |
|---|---|---|
| C1 fidelity | 8.6 | 9.0 (shards gone; the decimated face still shows faceted beard edges at close range) |
| C1 palette | 8.4 | 9.3 (orange/red residue cleared; a few rust specks remain on the chest pocket) |
| C1 silhouette | 9.7 | 9.7 |
| C1 framing | 9.5 | 9.6 (native 4K game-camera frames now provided) |
| C2 contact | 7.8 | 9.2 (both palms on the crate, 0 verts inside > 1 mm; axe wrap 207-230°) |
| C2 seams | 8.0 | 9.4 (0 zero-UV triangles) |
| C5 hands | 8.2 | **8.9: FAIL (reference fist 102/163)** |
| C5 grip | 6.5 | **9.0: FAIL vs the 10 floor** (closed wrap on the thin handle, but only on a new variant the game doesn't use yet) |
| C6 performance | 9.2 | 9.6 (25k hero; VRAM labelled; crowd 48 × 8.8k ≤ 440k) |
| C3 / C4 / C11 | blocked | blocked (need in-game integration) |

## Folder
- `evidence/`: Warden measure (hero and crowd), UV collapse, metrics, rig table, VRAM logs plus import settings, recolour residue, shard/paint/recolour/crowd/IK/axe reports, poses.
- `previews/`: 1024 sheets plus native-4K game-camera JPGs (full PNG sets on the box: /workspace/c1-rig-test/handfix-loom/renders/v5/main1024, main4k).
- `tools/`: every script used.
