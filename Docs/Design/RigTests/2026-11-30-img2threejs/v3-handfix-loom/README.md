# Character 1 Coat A — v3 hand fix (Loom, 2026-11-30)

**Verdict (self-estimate, Warden scores): improved, still NOT at the 9.9 bar.** The flat dark finger side walls and the left index cap flap are gone. Knuckle bands are cleaner on the left hand. There is still no tearing and every non-hand byte is unchanged (proved). Fist and two-handed grip are limited by the Meshy rig itself (thick 4.2 cm fingers, dorsal bone pivots, pinky joints about 15 mm too proximal), and the mesh is far over a mobile budget.

Scope: Kaleb approved only this job (08:30 ET). The work is copy-only. The original `Meshy_AI_Arctic_Aviator_20260817_texture.glb` was hash-checked before and after (sha256 a856ed67…3634, 49,634,344 bytes, unchanged). Alfred's v2 files are read-only inputs. Only free local tools were used: no Meshy credits, no paid API. No bones were moved, because the walk/run clips carry translation tracks for every bone.

## What changed (`tools/build_handfix.py`, `bake_walls.py`, `write_glb.py`)
1. **Old flat cap fans removed.** That is 318 triangles and 338 cap-only vertices, which were textured with a single leather texel and rendered flat and dark.
2. **Spur fill.** 5 zig-zag spurs and pockets on the slit boundary were closed with 7 triangles. This removes the left index flap and a tiny right middle–ring cap.
3. **New rounded side walls.** There are 12 walls, one per finger side (1,797 triangles, 1,168 vertices), in a 2nd primitive with material `GloveSideWall`. Each is a 6-row grid between the finger's dorsal and palmar slit edges, with a gentle outward bulge of up to 1 mm. The bulge is clamped to 30% of the local gap to the facing wall, so walls never cross at rest. Normals are welded per finger side and blended into the glove over 8 mm, which gives a rounded look and removes the white grazing-angle slivers.
4. **Wall texture.** The 1024² base, MR and normal atlas is baked from a clean pebbled-leather patch of the glove's own 8K texture. Its colour is matched per wall, and it blends over the first 20% of wall height into the exact texels along the slit edge, so there is no colour seam. The 3 original JPEG textures are byte-identical.
5. **Knuckle weights.** The MCP blend is smoothstep(-0.5→0.45 phalanx) into the palm weights, PIP/DIP blends are ±0.35, and there are 6 graph-smoothing passes for u<0.6. A **web blend** then makes vertices within 4–12 mm of where two fingers meet fade to 0.4 palm + 0.3/0.3 of the two adjacent proximal bones. This removed a 14× edge stretch at the middle–ring web. The narrower weight set was measured and rejected (`evidence/metrics_after_narrow_weights_rejected.json`).

## Non-hand unchanged proof (`tools/prove_unchanged.py` → `evidence/prove_unchanged.json`) — PASS for rigged, walking, running
- Every bufferView outside prim0 is byte-identical: 4/4 for rigged and 197/197 for walking/running, covering IBMs, all animation data and the 3 original images.
- The glTF JSON for nodes, skins, animations, samplers, scenes, original images, textures, the material and all other accessors is identical.
- prim0: 98,499 of 100,827 vertices are byte-identical in P/N/UV/J/W. 1,990 changed (normals 746, joints/weights ≤1,954; **0 positions, 0 UVs**) and 338 were removed. **All 2,328 touched vertices are hand-bone-dominant vertices; 0 are outside the hands.**
- All 177,113 triangles that touch no changed vertex are present unchanged.
- The 3 original images also equal the images inside the untouched Meshy source GLB.

## Counts
| | before (v2) | after (v3) |
|---|---|---|
| Triangles | 180,850 | 182,336 (180,539 prim0 + 1,797 walls) |
| Vertices | 100,827 | 101,657 |
| Bones | 66 (40 finger) | 66 (unchanged) |
| Textures | 3 (8K base JPEG, 4K normal, 4K MR) | 3 unchanged + 3 × 1024² PNG for walls (≈371 KB) |
| Draw calls (mesh) | 1 | 2 (wall material) |

**Mobile budget:** this is far over the 20–30k triangle / ≤2K texture target. That budget needs a retopo/decimate + bake pass, which was outside this job.

## Metrics (`tools/metrics.py`; evidence/metrics_{before,after}.json; edge stretch = posed/rest length)
| pose (L/R) | hand p99 stretch | knuckle-band p99 | knuckle-band max | tri self-intersections | tear |
|---|---|---|---|---|---|
| rest | 1.00→1.00 | 1.00→1.00 | 1.0→1.0 | L 0→0, R 10→3 | 0 |
| spread | 1.07/1.10→1.20/1.16 | 1.11/1.09→1.20/1.34 | 1.1/1.1→1.2/1.8 | 0/11→0/4 | 0 |
| curl | 2.27/2.36→2.35/2.39 | 1.98/1.31→1.38/1.70 | 2.3/1.5→1.5/2.0 | 415/476→351/377 | 0 |
| fist | 2.97/3.27→2.90/3.10 | 2.80/1.34→1.58/2.08 | 3.3/1.7→1.9/2.4 | 809/975→909/1024 | 0 |
| grip | 1.65/1.62→1.54/1.62 | 1.11/1.08→1.19/1.16 | 1.2/1.1→1.3/1.3 | 144/147→178/182 | 0 |
| index curl | 1.40/1.50→1.58/1.49 | 1.28/1.31→1.29/1.28 | — | 80/195→67/198 | 0 |
| index+ring | 1.83/2.35→1.97/2.03 | 2.31/1.47→1.40/1.51 | — | 285/460→347/512 | 0 |

- Grip handle penetration: L 0.97 mm, R 0.45 mm (r = 20 mm).
- Finger isolation: worst neighbour p95 went 0.0 → 2.6 mm. This is intentional: with the web blend, web skin is shared by both fingers.
- The after counts include the new wall triangles, so self-intersection counts are not strictly like-for-like. They are mostly palmar folding of the thick fingers under linear blend skinning. In the fist, fingertips also poke through the back of the hand, the same as before.

## Self-score per criterion (SELF-ESTIMATE ONLY — Warden gives the real score)
| criterion | before | after |
|---|---|---|
| Finger side walls rounded, textured, no dark seams | 6.5 | 8.5 (serrated zig-zag slit edge still visible very close up, also present before; faint highlight remnants near ring–pinky tips) |
| Left index cap flap | 7 | 9.5 |
| Knuckle deformation, curl / index curl | 7.5 | 8.3 |
| Knuckle deformation, fist | 6.5 | 7 (palmar folding, fingertip poke-through, pinky joints misplaced by rig) |
| Two-handed tool grip | 6 | 6.5 (hook/drape grip with ≤1 mm penetration; a full power wrap is geometrically impossible with these fingers and pivots — `tools/grip_scan.py` found max ~75° wrap) |
| Tearing | 10 | 10 |
| Coat/belt/trim/body unchanged | 10 | 10 (byte proof) |
| Game camera (ortho 13 / 6.5) | 9 | 9 (hands are a few pixels; no visible difference) |
| Mobile budget | 3 | 3 |
| **Hands overall** | **≈7.5** | **≈8.2** |

## What would get the hands to 9.9 (decisions for Kaleb)
- **Rig:** move the pinky joints and lower the finger pivots toward the finger centre, and re-author the finger translation tracks in walk/run. Or re-rig a slimmer-glove mesh. Bone changes were out of scope.
- **Mesh:** a hand retopo with thinner fingers, a palm crease and a real web would fix fist/grip folding and the serrated edge. It would also feed the mobile LOD (20–30k triangles, 2K textures).
- **Open design calls:** keep the belt? Orange trim? Height 1.90 m as-is or scale to 1.75 m? Is the extra wall material/draw call acceptable, or should the wall atlas be merged into the main texture at the LOD bake?

## Renders (all Godot 4.7.2; full PNG set, mp4s and GLBs stay on the box at `/workspace/c1-rig-test/handfix-loom/renders/`)
- `renders/contact_closeups_{Left,Right}_{three4_front,top_under}.jpg` show rest, spread, curl, fist, grip, index curl and index+ring, before vs after.
- `renders/contact_gamecam.jpg` and `contact_gamecam_6p5_pixelzoom.jpg` use ortho 13.0 and 6.5 at actor+(7,11,11), with look_at the actor, for rest, grip and walk.
- `renders/strip_motion_{curl,grip}_{L,R}.jpg` are motion frame strips (rest→fist→rest, rest→grip).
- The mp4 clips are on the box only.
- Key single frames are `renders/{before,after}_*.jpg`, plus wall atlas previews.
- Evidence: `evidence/manifest.json` has the SHAs read, input/output hashes and parameters. The `evidence/` folder also holds the build/bake reports, poses, handle and grip solve.
