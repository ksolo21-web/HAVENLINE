# Character 1 Coat A v10 candidate: camera-fit crowd albedo on the unchanged v9 hero (Loom, 2026-12-02)

v10 = v9 (`../v9/`, candidate e4d154f3, binding a5f9b960) with the same hero and the same crowd mesh. **Only the crowd base-colour image changed.** The hero mesh, hands, grips, crate, leg animation and hero textures are byte-identical to v9 (= v8). `poses.json` / `props.json` are unchanged.

## What changed
1. **Crowd base colour (2048 PNG) now tracks the hero's colours at the game camera by tone and value.** Warden's v9 gate failed only on crowd vs hero (4.675% vs 3%); grey-128 shape is 2.259%, so ~2.4 points were texture. v10 fits the v9 re-paint to the hero render at Warden's game camera (ortho 6.5, offset (7,11,11), 3840x2160, default import):
   - `tools/v10camfit/raster_uv.py` rasterizes the rest-pose crowd into per-pixel crowd UV (mask IoU 0.9994 vs the Godot render).
   - `tools/v10camfit/fit_atlas.py` back-projects per-pixel hero/crowd colour ratios to the atlas, skips the silhouette band, and clamps every texel to ±40 per channel of the v9 atlas so texture transfer stays under 0.5%.
   - Chosen trial: run c step 2 (all trials in `evidence/camfit_runs_v10.json`).
2. **Crowd walk/run/idle** are the v9 clips with only the base-colour image swapped. Animation, nodes, IBMs, mesh, UVs, weights, normal and MR are byte-identical to v9 (`evidence/anim_identity_v10.json`).
3. No hero UV repack: blotch passes provisionally on ETC2/ASTC.

Binding: SCORE_BINDING.json (candidate 41b63e7e); renders + SHA256SUMS off-repo at `/workspace/havenline-audit/evidence/41b63e7ec74a5a915d3dd217cca85efc7ddbe203/`.

## Numbers (local runs of Warden's unchanged scripts; prestage reproduces them)
| Metric | v9 | v10 | Bar |
|---|---|---|---|
| Crowd vs hero, default import, Δ>40 | 4.675% | **2.946%** (2,646 / 89,805 px) | ≤ 3% |
| Crowd texture transfer | 0.391% | **0.482%** | ≤ 0.5% |
| Grey-128 crowd vs hero | 2.259% | **2.259%** (2,029 / 89,810 px) | shape only |
| Hero blotch, today's render | 0.025% | 0.025% (hero unchanged; of-record BC1 stays 1.204%) | |
| Crowd blotch (info) | 0.001% | 0.009% | |
| Crowd tris / zero-UV | 8,496 / 0 | 8,496 / 0 | ≤ 8.6k / 0 |
| Hero + 48 crowd | 433,924 | 433,924 | ≤ 440,000 |

Two separate render_check runs of the final crowd gave byte-identical `crowd_default.png`.

## Limits (honest)
- **The margins are thin: 0.054 points under 3% on crowd vs hero and 0.018 points under 0.5% on transfer.** Every albedo-only variant that went below ~2.92% pushed transfer to 0.49–0.51% (best: 2.840% at 0.506%, which fails transfer). The remaining texture misses are face features (glasses rim, eyes, teeth). There, the decimated crowd face shows a different hero colour at the camera than at the nearest hero surface point. Fixing them needs more than a ±40 albedo change, which trades directly against transfer. A clear margin would need crowd face geometry (a few hundred tris; budget headroom is 6,076 total, i.e. 126 per crowd) or a transfer-bar ruling.
- The fit is at the rest pose and the game camera. Corrections are smooth tone/value shifts bounded at ±40 per channel.
- Today's default import on this box nearly matches lossless (see the v9 SCORE_BINDING caveat). Under a working BC1 path the crowd-vs-hero number could differ.

## Rollback
v9: candidate e4d154f3, binding a5f9b960 (`manifest.json` → `rollback`). v9/ is untouched.
