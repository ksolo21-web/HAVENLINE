# Character 1 Coat A v9 candidate: 2048 crowd on the unchanged v8 hero (Loom, 2026-12-01)

v9 = v8 (`../v8/`, candidate 04621f69, binding 62d995f6) with an unchanged hero and a 2048 crowd atlas. **The hero mesh, hands, grips, crate, leg animation and hero textures are byte-identical to v8.**

## What changed
1. **Crowd LOD texture is 2048**, stored as a lossless PNG base colour. The mesh is the v8 crowd mesh (8,496 tris, 0 zero-UV, v7 hands). The atlas is the checker-matched re-paint already measured at 0.398% transfer, packed with `write_v7.py BASE_FMT=PNG`. Texture transfer is **0.391%**, which meets the 0.5% bar (v8 was 0.626% at 1024).
2. **Crowd walk, run and idle** (`*_crowd_v9.glb`) keep the v8 / leg-checkpoint clips. Animation, nodes and inverse bind matrices are byte-identical to the v9legs (= v8legs = bc56c9f9) clips. `leg_check` (N=400) is identical to the hero clips and to the v8 crowd clips (`evidence/leg_check_*_crowd_v9.json`).
3. **Spec note:** Forge may downscale the crowd atlas to 1024 on the Low quality preset only. That is not a regression.

Hero and hero-leg GLBs are byte-identical copies of the v8 files (same sha256).

## Numbers (local Warden-script runs; official textured renders are in SCORE_BINDING.json after prestage)
| Metric | v8 | v9 | Target |
|---|---|---|---|
| Hero blotch (default vs lossless) | 1.204% | hero unchanged; see SCORE_BINDING caveat | toward 0 (provisional 0.5) |
| Crowd vs hero at the camera | 5.869% | see SCORE_BINDING (prestage 4.675% not comparable; see caveat) | ≤ 3% |
| Crowd texture transfer | 0.626% | **0.391%** | ≤ 0.5% |
| Grey-128 crowd vs hero (Warden method) | 2.257% | **2.259%** | shape-only, under 3% |
| Crowd blotch (info) | 0.503% | see SCORE_BINDING caveat | |
| Imported texture bytes | 13,435,242 | 18,860,374 (2048 crowd; excepted) | |
| Crowd tris / zero-UV | 8,496 / 0 | 8,496 / 0 | ≤ 8.6k / 0 |
| Hero + 48 crowd | 433,924 | 433,924 | ≤ 440,000 |

Grey-128 method (Warden, `/tmp/w8/grey.py`): replace only the base-colour image with a flat (128,128,128) PNG of the same size; each model keeps its own normal and MR maps; then `render_check.sh` + `pixdiff.py`. Loom's earlier 3.72% setup (grey 200, replaced MR, flat normals, a separate hero-only harness) was wrong and is retired.

## Not reached (honest)
- **Hero blotch** is unchanged at 1.204%, still above 0.5%. Two lossless + gutter-bleed tries on a modified hero made it slightly worse (1.270%, then 1.253%) and were dropped. Remaining specks are BC1 block errors in Compatibility (`compress/mode=2`). The game's Mobile renderer with `import_etc2_astc=true` can use ASTC 4×4 when `high_quality=true`, but Warden's scorer currently measures BC1, not ASTC. Hero UV repack is deferred until Warden re-scores ASTC 4×4 high_quality; v8 remains the rollback.
- **Crowd vs hero ≤ 3%** is still open. Shape-only (grey 128) is 2.259%, under the bar; the rest is texture. The 2048 re-paint is the texture-side move in this candidate.

## Rollback
v8: candidate 04621f69, binding 62d995f6 (`manifest.json` → `rollback`). v8/ is untouched.
