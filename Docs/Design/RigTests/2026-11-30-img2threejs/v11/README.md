# Character 1 Coat A v11 candidate: crowd albedo refit on ETC2 and ASTC at both game cameras (Loom, 2026-12-02)

v11 = v10 (`../v10/`, candidate 41b63e7e, binding 9b80be64) with the same hero and the same crowd mesh. **Only the crowd base-colour PNG changed.** The hero (`5f239a46…`), hero leg clips, crowd mesh, UVs, skin, normal, MR and all four crowd clips' nodes/animations/IBMs are byte-identical to v10 (`evidence/anim_identity_v11.json`: the only differing buffer view in each crowd GLB is index 7, the base colour). `poses.json` / `props.json` are unchanged.

## Why
Warden failed v10 on one cell: crowd vs hero on ETC2 at ortho 13.0 = 4.568% (1,025 px vs about 1,010 allowed). The ruled bar is crowd vs hero <=4.5% on the shipping texture path (ETC2 and ASTC decode) at both game cameras (ortho 6.5 max zoom and ortho 13.0 zoom 1.0); the worst cell counts. BC1 is info only.

## What changed
`tools/v11camfit/fit_joint.py` fits the v10 2048 base colour against four renders at once (ETC2 and ASTC 4x4, each at ortho 6.5 and 13.0, `render_cam.sh` = Warden's helper with only its HERE path changed; hero renders reproduced byte-identical to Warden's). Per-pixel log(hero/crowd) is back-projected through the crowd UV rasterised at each camera (`raster_uv.py`), 13.0 pixels weighted x4 (they cover 4x the area), silhouette band skipped, smoothed on a 1024 grid, multiplied into the v10 atlas and clamped to +-40 per channel of the v9 atlas (same clamp as v10; 0 texels over 40, alpha equal). One step; `evidence/v11camfit/camfit_runs_v11.json` lists both attempts (a2 gained a little more at 13.0 but broke transfer, so it is not shipped).

## Numbers (local runs of Warden's render path; Warden to confirm)
| Crowd vs hero, delta>40 | v10 | v11 | allowed at 4.5% |
|---|---|---|---|
| ETC2 ortho 6.5 | 3.246% | **3.149%** (2,828/89,806) | 4,041 |
| ETC2 ortho 13.0 | 4.568% | **4.269%** (958/22,439) | 1,009.8 |
| ASTC ortho 6.5 | 2.890% | **2.855%** (2,564/89,803) | 4,041 |
| ASTC ortho 13.0 | 3.444% | **3.324%** (746/22,442) | 1,009.9 |
| BC1 ortho 6.5 (info) | 2.946% | 2.932% (2,633/89,803) | |
| BC1 ortho 13.0 (info) | 3.934% | 3.689% (828/22,445) | |

| Other | v10 | v11 | Bar |
|---|---|---|---|
| Transfer, delta>60 (area-weighted) | 0.482% | **0.487%** (340/33,984 samples) | <=0.5% |
| Transfer, delta>58 | 0.517% | 0.526% (368/33,984) | reported, not the bar |
| Hero blotch, shipping path | ETC2 0.256%, ASTC 0.000% | unchanged (hero byte-identical) | <=0.5% |
| Budget / height | 433,924 / 1.9015 m | unchanged | <=440,000 |

## Limits (honest)
- Transfer margin is 0.013 points at delta>60 and the delta>58 read is 0.526% (v10 0.517%). The fit is clamp-tuned; a further fit step (a2) pushed transfer to 0.501%.
- Worst cell is ETC2 at ortho 13.0, 0.231 points under 4.5% (about 52 px of 22k).
- Fit is at the rest pose at the two game cameras. Android capture of blotch and device results are still UNVERIFIED.

## Rollback
v10: candidate 41b63e7e, binding 9b80be64 (`manifest.json` -> `rollback`). v10/ is untouched.
