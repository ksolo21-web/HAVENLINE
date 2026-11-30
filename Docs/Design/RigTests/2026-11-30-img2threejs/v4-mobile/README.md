# Character 1 Coat A: mobile LOD (v4-mobile)

**Verdict (self-estimate only; Warden gives the real score): the mobile LOD is within budget and holds the v3 hand fixes. It is still NOT at the 9.9 hand bar.**
- One mesh with 24,998 triangles, one material and one draw call.
- Textures are 2048 + 1024 + 1024, the 66-bone rig is unchanged, and the walk and run clips are intact.
- Seams show 0.0 mm tearing in every pose. The side walls are still rounded and the index flap is still gone.
- The hands now use Blender bone-heat weights on the same Meshy skeleton. This smooths curl and fist stretch by about 25–45%.
- Still left: fist poke-through, a hook/drape grip instead of a full wrap, and pinky joint placement. By Kaleb's decision there was no hand retopology or joint fix.

Kaleb's decisions applied:
- No hand retopology or joint fix.
- Height stays 1.90 m.
- The belt stays.
- The orange trim is recoloured to the coat blue.
- The GLBs stay on the box only. Their hashes are in `manifest.json`.

## Binding
- **Candidate commit:** the commit that adds this folder. `SCORE_BINDING.json` is in the next commit. It records that SHA, the GLB hashes and the policy.
- **Policy:** `havenline-reference-acceptance-2026-11-27`, REFERENCE_ACCEPTANCE_POLICY.json sha256 `c34c0cbe5b6d473be40ee5f0f0e08aab8f6ff42f97cfe2e7c93b2694e4dbaf43` (blob 1b4e9417).
- **Standard:** REFERENCE_ACCEPTANCE_STANDARD.md sha256 `02c42688…` (blob 4cf642b3).
- **Budgets:** PERFORMANCE_BUDGETS.json sha256 `caacf4c7…` (blob 4099a551).
- **Repo state read:** origin/main `a4e643ae`. The branch parent is `c174cdd7` (v3).
- **Source:** the original Meshy source (a856ed67…) was verified unchanged at the start and the end and was not used. The inputs were Alfred's v3 `after_{rigged,walking,running}.glb` box copies.

## Measured from the exported GLBs (`evidence/measured_glb.json`, `evidence/godot_runtime_perf.jsonl`)
| file | bytes | triangles | vertices | primitives/draw calls | materials | textures | bones | clip |
|---|---|---|---|---|---|---|---|---|
| c1_coatA_mobile_rigged.glb | 3,253,308 | 24,998 | 18,338 | 1 | 1 | 2048² JPEG base, 1024² JPEG MR, 1024² PNG normal | 66 | none |
| c1_coatA_mobile_walking.glb | 3,410,128 | 24,998 | 18,338 | 1 | 1 | same | 66 | walking_man 1.033 s |
| c1_coatA_mobile_running.glb | 3,379,432 | 24,998 | 18,338 | 1 | 1 | same | 66 | running 0.633 s |
| v3 after_walking.glb (before) | 52,282,496 | 182,336 | 101,657 | 2 | 2 | 8192², 3×4096², 3×1024² | 66 | walking_man |

Godot 4.7.2 runtime check: one actor, ortho 6.5 game camera, 1024×1024, opengl3 on llvmpipe, no shadows.

| | mobile | v3 |
|---|---|---|
| Draw calls | 1 | 2 |
| Primitives in frame | 24,998 | 45,580 (Godot auto-LOD) |
| Texture memory over an empty scene | +25.2 MB | +415 MB |
| Uncompressed RGBA8 + mips estimate | 32 MiB | 528 MiB |

## Budget table (PERFORMANCE_BUDGETS.json `required_per_candidate`)
| field | value |
|---|---|
| candidate_commit | see SCORE_BINDING.json |
| scene_state | one Character 1 actor, rest/walk, empty scene, game camera ortho 6.5 at actor+(7,11,11) |
| resolution | 1024×1024 render viewport (not native 4K) |
| renderer | Godot 4.7.2, opengl3 (Compatibility), Mesa llvmpipe (software) |
| draw_calls | 1 per actor (no shadow pass); v3 was 2 |
| triangles_or_primitives | 24,998 per actor. ~~48-rig claim withdrawn~~ (Warden v4 FAIL #7: 48 × 25k = 1.2 M is about 2.7× the ~440k character share, not a fit). Coat A is player-only; see ../v5/README.md for the crowd LOD (48 × 8,778 = 421k). |
| materials | 1 (v3: 2) |
| texture_memory_if_measurable | about 25 MB per unique character in Godot (VRAM-compressed import) |
| cpu_frame_time_if_measurable | not measured (software renderer; meaningless) |
| gpu_frame_time_if_measurable | not measured (no GPU) |
| physics_body_count | 0 added |
| animation_count | 1 clip per GLB (walk or run), same as v3 |
| population_count | 1 |
| process_memory_if_measurable | Godot static memory 36.7 MB in the test harness (not a game measurement) |
| storage_delta | mobile GLBs are 3.25–3.41 MB each, v3 is 52 MB (GLBs not committed) |
| measurement_method | `tools/measure_glb.py` parses the GLBs. Runtime numbers come from the `perf` job in `tools/handfix.gd` (RenderingServer viewport render info). |
| known_unmeasured_fields | cpu/gpu frame time, physical-device memory, the shadow pass with game lights, mobile GPU texture compression format (ETC2/ASTC) size |

Note on the triangle count: PERFORMANCE_BUDGETS.json has no per-character triangle number, so the brief's 20–30k range was used. The target was 25k, split as follows:

| region | triangles |
|---|---|
| body | 16,800 |
| face | 2,600 |
| belt | 1,199 |
| hands | 4,399 |

## How it was built (`tools/`)
- **`mobile_build.py`:**
  - Welds by position and skin weights, so UV seams become wedges and the finger slit twins stay separate.
  - Decimates per region with pymeshlab's texture-aware quadric (`optimalplacement=False`), so every kept vertex is an original v3 vertex with its original weights.
  - Builds a 2048 atlas. The main texture is squeezed into the top 1920 px and the 1024 glove-wall texture is repacked into the bottom strip, so there is one material.
- **`recolor_trim.py`:** recolours the orange trim to coat blue (179,241 texels).
- **`write_mobile.py`:** copies Alfred's v3 nodes, skin, inverse bind matrices and animations byte-for-byte, and replaces only the mesh accessors.
- **`blender_heat.py` + `make_heat_variant.py`:** variant B. Blender 4.2.9 automatic (bone-heat) weights on the same skeleton, used for the 2,888 hand vertices only.

## Rig tool comparison (free Blender only; no AccuRIG/Mixamo per Alfred)
Full table: `evidence/rig_table.md`. Highlights (L/R):

| pose / metric | v3 full-res (before) | A: Meshy skeleton + v3 weights | **B: same skeleton + Blender bone-heat hands (PICK)** |
|---|---|---|---|
| curl, hand p99 stretch | 2.35 / 2.39 | 2.28 / 2.32 | **1.68 / 1.68** |
| curl, max stretch | 5.39 / 6.02 | 5.39 / 6.02 | **2.91 / 2.40** |
| curl, self-intersections | 351 / 377* | 187 / 154 | **76 / 77** |
| fist, hand p99 stretch | 2.90 / 3.10 | 2.77 / 3.03 | **2.12 / 2.12** |
| fist, max stretch | 6.58 / 6.99 | 6.58 / 6.99 | **3.73 / 3.37** |
| fist, self-intersections | 909 / 1024* | 566 / 631 | **380 / 452** |
| grip, hand p99 | 1.55 / 1.62 | 1.52 / 1.64 | **1.36 / 1.39** |
| grip, handle penetration (mm) | 0.97 / 0.45 | 0.97 / 0.0 | **0.76 / 0.0** |
| knuckle band p99, curl | 1.38 / 1.70 | **1.34 / 1.62** | 2.30 / 1.61 |
| knuckle band p99, fist | 1.58 / 2.08 | **1.51 / 1.77** | 2.89 / 2.06 |
| finger isolation, worst neighbour p95 (mm) | **2.6** | 3.25 | 3.99 |
| tear (mm), all poses | 0.0 | 0.0 | 0.0 |

\* v3 has about 2× the triangles, so its intersection counts are not like-for-like.

**Pick: B.**
- B is clearly better on whole-hand stretch, peak stretch, self-intersections and grip penetration, and it looks rounder in the fist (`previews/closeups_*.jpg`).
- It costs some sharpness in the left knuckle band and about 0.7 mm of neighbour-finger drift.
- Rigify was not used because it would replace the 66-bone Mixamo skeleton, which the walk and run clips depend on. Data-transfer rebind on the same skeleton is what variant A already is.
- **AccuRIG/Mixamo:** not used (sign-up, Windows-only; Alfred said no). Neither would likely fix the real limits either: the thick 4.2 cm fingers and the pinky joint placement come from the mesh and skeleton, not the weighting tool.

## Props at the real game camera (`previews/props_*.jpg`, `previews/gamecam.jpg`)
Both hands are posed with a fast arm-chain IK (`tools/ik_props.py`; report in `evidence/ik_props_report.json`). The props are attached to LeftHand in Godot (`tools/handfix.gd` `props` job). Shots: ortho 13 and 6.5 at actor+(7,11,11) looking at the actor, a zoomed shot along the same direction, and close-ups. Each is shown for v3 (before) and mobile (after).

**Axe (`assets/harvesting_v1/axe.glb`):**
- Authored scale 1.0 and the game's tool palette material.
- Hands sit 16 cm apart, matching the catalog `grip_socket` y −0.10 / `second_hand_socket` y −0.26. Axis error 0.01°.
- Penetration 0.82 mm (L) / 0.0 mm (R). 15 / 24 contact vertices within 4 mm.
- The authored handle is about 142 mm thick, so the gloves rest on it with an open grip (`grip_axe`) and cannot wrap it. This is an asset-proportion mismatch to decide on (see blockers).

**Crate (`assets/stations_v2/cargo_crate.glb`):**
- The 1.70 m station crate is scaled ×0.199 (0.339 m wide) to the measured inner hand span for a two-hand carry.
- Penetration 0.0 mm on both sides. Contact: 12 vertices within 4 mm on the right; the left palm sits about 4 mm off the face.

## Self-score (SELF-ESTIMATE ONLY; unrounded where computed; Warden scores)
| criterion | v3 | mobile |
|---|---|---|
| Tearing | 10 | 10 (0.0 mm measured, all poses) |
| Side walls rounded and textured, no flap | 8.5 | 8.3 (walls merged into atlas; same look at 2048) |
| Knuckle deformation, curl / index curl | 8.3 | 8.5 (smoother, softer knuckle definition) |
| Knuckle deformation, fist | 7.0 | 7.5 (rounder; poke-through remains) |
| Two-hand axe grip (game asset) | n/a | 6.5 (no penetration, open grip on an over-thick handle) |
| Two-hand crate carry | n/a | 8.0 (clean contact, scaled crate) |
| Body/face/belt silhouette vs v3 | 10 | 9.0 (25k; small face/teeth smears, belt zipper slightly jagged) |
| Trim recolour (Kaleb: no orange) | n/a | 8.5 (faint orange fringe at buckle, pale pocket accents, thin red cuff line) |
| Game camera (ortho 13 / 6.5) | 9 | 9 (no visible loss at gameplay size) |
| Mobile budget | 3 | 9.5 (25k tris, 1 material, 1 draw call, ~25 MB textures is the LOSSLESS import; VRAM-compressed is ~4.2-4.9 MB, see ../v5) |
| Walk/run clips | 9 | 9 (unchanged clips; checked in `previews/walk_run.jpg`) |
| **Hands overall** | **≈8.2** | **≈8.3** |

## Remaining blockers
1. **Hands are below 9.9.** Fist poke-through, the hook/drape grip and pinky joints that sit too far toward the palm are all unchanged, per Kaleb's no-retopology decision.
2. **Axe handle vs glove size.** `axe.glb` has a 142 mm handle, so these gloves cannot wrap it. This needs a decision: thin the axe handle, scale the axe, or accept an open-hand hold.
3. **Crate.** No authored carry scale was found for `cargo_crate.glb`, so it was scaled for the test only. A real carry prop or scale is needed.
4. **Atlas/UV residue.**
   - A faint orange fringe near the belt buckle, pale pocket accents and a red cuff line.
   - 20 faces have UV stretch over 5,000 px/m (3 on the original): at the arm seam, the boot tops and 3 in the hands.
   - Small face/teeth smears.
5. **Frame time.** CPU/GPU frame times are unmeasured (software renderer only). T68/T69 physical-device certification is still required.

## Files on the box only
- **GLBs:** `/workspace/c1-rig-test/handfix-loom/mobile/`. These are the PICK (no suffix) plus `*_meshyweights.glb` (variant A).
- **Full PNG renders and mp4s:** `/workspace/c1-rig-test/handfix-loom/renders/mobile/{main,props,run,sheets}/`.
