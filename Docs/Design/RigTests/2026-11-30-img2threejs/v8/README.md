# Character 1 Coat A v8 candidate: cleanup on v7 (Loom, 2026-11-30)

v8 = v7 (`../v7/`, candidate a836f213, binding 9ca9d50b) plus the paused cleanup items. **Nothing about the hero mesh, hands, grips, crate or leg animation changed.**

## What changed
1. **Hero VRAM blotches.** About 95% of the blotch pixels come from BC1 compression of the base-colour atlas (`evidence/cleanup_metrics_v8.json`). Texels that no UV triangle uses (38.6% of the atlas) now hold a smooth push-pull average of nearby used texels instead of hard smeared colours. Used texels are unchanged. Hero GLB, mesh, skin, UVs, MR and normal maps are byte-identical to v7; only the base-colour image differs.
2. **Crowd LOD rebuilt from the v7 hero.** It is decimated from the v7 arrays with the same tool and the v5b budgets: 8,496 tris, 0 zero-UV tris. It has the v7 hand vertices and weights. Its 1024 atlas is re-baked with the same closest-surface lookup Warden's crowd check uses, from the v8 hero texture, with a 5-sample consensus per texel and push-pull gutters.
3. **Crowd walk, run and idle** (`*_crowd_v8.glb`, idle is new) use the leg-checkpoint clips. Animation, nodes and inverse bind matrices are byte-identical to the v7legs (= bc56c9f9) clips. leg_check (N=400) is identical to the hero clips (`evidence/leg_check_*_crowd_v8.json`).
4. **Spec nits from Warden's v7 report:** §2b now follows §2a, and the binding table marks f07bfef3 as superseded.

## Numbers (local runs of Warden's scripts; the prestage numbers are in SCORE_BINDING.json)
| Metric | v6 | v7 | v8 | Target |
|---|---|---|---|---|
| Hero blotch (default vs lossless) | 1.456% | 1.486% | **1.204%** | toward 0 (provisional 0.5) |
| Crowd vs hero at the camera | 6.066% | 6.094% | **5.869%** | ≤ 3% |
| Crowd texture transfer | 0.918% | 0.908% | **0.626%** | ≤ 0.5% |
| Crowd blotch (info) | 0.594% | 0.594% | 0.503% | |
| Imported texture bytes | 15,967,418 | 15,934,048 | 13,435,242 | |
| Crowd tris / zero-UV | 8,496 / 0 | 8,496 / 0 | 8,496 / 0 | ≤ 8.6k / 0 |
| Hero + 48 crowd | 432,806 | 433,924 | 433,924 | ≤ 440,000 |

## Not reached (honest)
- **Hero blotch** is down 19% but not near 0. The remaining specks are BC1 block errors where islands of very different colours (blue coat, orange belt, navy) sit next to each other in the Meshy atlas. Removing them needs a different atlas layout or import settings, not more padding. The hand outlines did not improve: 104 px, v7 106, v6 75.
- **Crowd vs hero ≤ 3%** is not reachable with texture work. With identical flat grey textures, the 8.5k-tri crowd already differs 3.72% from the 26k-tri hero (silhouette plus vertex-normal shading). A baked hero-normal map for the crowd made it worse (5.1%) both ways and was dropped after two tries.
- **Crowd transfer ≤ 0.5%** is reached only with a 2048 crowd atlas (0.398%). That adds 3.2 MB of imported texture, so it is NOT used; it is Kaleb's call.

## Rollback
v7: candidate a836f213, binding 9ca9d50b (`manifest.json` → `rollback`). v7/ is untouched.
