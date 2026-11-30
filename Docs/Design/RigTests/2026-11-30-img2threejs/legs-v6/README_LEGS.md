# Coat A (1.90 m player): leg checkpoint, natural knees, walk, run, idle, foot planting

Loom, 2026-11-30, about 2:40 PM EST. Branch `alfred/c1-coatA-handfix-2026-11-30`. This is a text-only commit: no GLB, video or image files are in the repo.

**Why.** Kaleb (via Alfred, 2:15 PM): the short build's characters "look weird in the legs when running" (no knees). This checkpoint covers the legs only. Hands, crate, grip and cleanup are paused; their state is saved off-repo.

## Inputs (unchanged, box only)
| File | sha256 |
|---|---|
| hero rig `c1_coatA_mobile_rigged_v6.glb` | 40372abd30cef9b323fc73f35d26a7ff1b06fdffce2eeece0da5ccd466e398cd |
| walk `c1_coatA_mobile_walking_v6.glb` | 14245817a32657c7179cf3dfddb6a449cb85957ca18c00630f3c7322f6d5e19e |
| run `c1_coatA_mobile_running_v6.glb` | ab9967b7d028b186afc2595550ac120831da2922cb5f776842beae92f99fe19b |

The original Meshy source (a856ed67…) was verified unchanged.

## Outputs (box only: `/home/box/havenline-private/c1-legs-2026-11-30/glb/`)
| File | sha256 | What changed |
|---|---|---|
| `c1_coatA_mobile_walking_v6legs.glb` | ba2e5e1fa27e478724aee4e0e7cc6ee9809d7298e87674c5b05df985686187bc | Hips translation plus L/R UpLeg/Leg/Foot rotations rewritten at 120 keys/s. Every other channel, the mesh, the weights and the skeleton are byte-identical. |
| `c1_coatA_mobile_running_v6legs.glb` | fdc30f22ba1cc92f785beb946e3dd28dedfc0a095f0f90acbd5d08fb421d074b | Same as the walk. |
| `c1_coatA_mobile_idle_v6legs.glb` | 9c5917e3c346cdc535dd2a4575e8bcb4c388bab7220de0e709f26baeb6eac8af | New clip `idle` (4.0 s loop) on the same mesh and skeleton. |

## 1. Knee joint: placement, weights, deformation (`evidence/knee_deform_v6.json`)
- **Placement.**
  - Knee joint height / stature: L 0.299, R 0.295. The femoral-condyle rotation centre normally sits at about 0.28–0.30 of stature, so this is in range.
  - Front-to-back, the joint sits at 52 % of the leg depth.
  - It is 13–21 mm medial of the leg-section centre. That is acceptable for a hinge, but noted.
  - The rig's rest ankles differ by 10 mm in height (L 0.176, R 0.166 m). The idle and IK use per-side ground heights to handle this.
- **Weights.** The UpLeg→Leg blend runs from +105 mm to −111 mm about the joint (10 %→90 %), with the 50 % point at −8 / −21 mm. That is a wide, soft blend.
- **Deformation at flex.** Knee bent about its hinge, no animation:

  | Flex | Section area (L / R) | Max edge stretch | Back-of-knee self-intersections (L / R) |
  |---|---|---|---|
  | 90° | 0.88 / 0.80 | 1.56 / 1.62 | 35 / 16 pairs |
  | 110° | 1.07 / 1.00 | 1.56 / 1.63 | 33 / 40 |
  | 130° | 1.01 / 0.90 | 1.54 / 1.60 | 31 / 36 |

  - **No candy-wrap:** the joint section keeps at least 80 % of its area.
  - The back-of-knee pairs are calf–thigh contact folds in the trousers at deep flex. They do not show from outside at the game camera, but they are real, so they are listed here.
- **Tried, NOT adopted:** a tighter knee blend (`tools/knee_reweight.py`, H = 30/60/90 mm). It made deformation worse: max stretch 3.9 / 2.5 / 2.0 vs 1.56 now, and more intersections (`evidence/knee_deform_reweight_*`). The Meshy weights are kept.

## 2. Walk / run fix (`tools/gait_fix.py`, reports `evidence/gait_fix_*_report.json`)
- **Foot plant.** Each foot's ground-contact point is held fixed in world space for a root moving at the clip's native stride speed.
  - The contact point is the heel (ankle) until the toe is down, then the toe.
  - Only the horizontal position is corrected; the authored heel-toe roll is kept.
  - The edges are feathered over 4 keys.
- **Stance knee floor.** The hips are lowered smoothly (walk ≤ 7 mm, run ≤ 5 mm) so that a planted leg is never straight.
- **Run recovery.** Knee flex above 80° is compressed so the swing peak is 110°. The authored peak was 149–153°, a heel-to-butt kick; the target from Alfred is about 90–110°.
- **IK.** Two-bone IK keeps the knee in its authored plane, and the foot keeps its authored orientation.

## 3. Measured results (`tools/leg_check.py`, sampled at 400 frames, which is not on the key times)
Slip is measured per contact phase as the travel of the point on the ground (heel while down, then toe), with the root moving at the declared native speed.

| Clip | Side | Knee min–max (°) | Knee at foot strike (°) | Knee in stance (°) | Foot slip per contact (mm) | Swing toe clearance (mm) |
|---|---|---|---|---|---|---|
| walk BEFORE | L / R | 1.6–74.7 / 9.2–80.2 | 13.2 / 13.7 | 1.6–43.7 / 13.7–42.5 | **35.7 / 40.8** | 21.8 / 20.9 |
| walk AFTER | L / R | 10.0–74.7 / 8.0–80.2 | 11.4 / 13.2 | 11.4–45.0 / 13.2–44.4 | **2.5 / 3.1** | 21.8 / 20.9 |
| run BEFORE | L / R | 24.4–148.6 / 5.6–152.8 | 33.2 / **5.6 (straight)** | 33.2–46.7 / 5.6–54.7 | **21.6 / 24.5** | 21.2 / 21.3 |
| run AFTER | L / R | 21.0–110.0 / 14.2–110.0 | 30.7 / 26.7 | 30.7–46.5 / 26.7–54.5 | **4.4 / 3.2** | 20.7 / 20.2 |
| idle AFTER | L / R | 12.6–16.5 / 11.0–16.0 | — | always planted | **0.0 / 0.0** (`evidence/idle_foot_slip.json`) | — |

- **Residual slip.** The 2–4 mm left in walk/run comes from linear key interpolation between the 120/s keys, sampled off-key. At the game camera, 4 mm is under 1 px.
- **Native stride speeds (Forge).** Walk 1.3822 m/s and run 4.8478 m/s. These clips plant correctly only when the root moves at these speeds × playback rate.
  - orbit_locomotion.gd currently uses WALK_SPEED 1.12, RUN_SPEED 2.84 and FIELD_STRIDE_SPEED 3.5651, all for other clips.
  - Wiring is Forge's call.
- **Cycle lengths.** Walk 1.033 s (one stride per foot). Run 0.633 s. Idle 4.0 s, with 2 breaths and 1 weight shift, ±12 mm hip sway, and the feet locked.
- **Knee curves.** `evidence/knee_curves.csv` has about 100 samples per cycle per side, before and after.
- **Animation regression** (`evidence/anim_check_legs_after.json`).
  - 0 mm seam tear in all three clips.
  - Body max stretch: walk 2.61, run 3.10. Both are unchanged from v6, and the worst edge is the RightHandThumb2 finger crease, not the legs.
  - Idle max stretch 2.29 (Spine).

## 4. Video evidence (box only: `/home/box/havenline-private/c1-legs-2026-11-30/media/`)
- **Side view.** Orthographic, camera following the root, with a 0.1 m checker ground so a sliding foot shows against the squares.
  - Files: `walk_side_before_after.mp4`, `run_side_before_after.mp4`, `walk_side_after.mp4`, `run_side_after.mp4`, `idle_side.mp4`.
- **Game camera.** Ortho 6.5, offset (7, 11, 11).
  - Files: `walk_game_before_after.mp4`, `run_game_before_after.mp4`, `*_game_after.mp4`, `idle_game.mp4`.
- **Contact sheets.** 12 frames per cycle: `*_sheet.jpg` for walk, run and idle, side and game, before and after.
- **Render setup.** All renders are Godot 4.7.2 (gl_compatibility) with the DEFAULT import (`compress/mode=2`, VRAM). The capture script is `tools/gait.gd`.

## 5. References
- The GitHub motion references (`Docs/Design/ReferenceVideoLock/2026-11-26-field-loop/Locked-sequences/*.mp4`, frames under /workspace/havenline-refs/frames) show the player about 30 px tall at the field camera. Knee angles can't be measured from them.
- This checkpoint therefore uses the biomechanical targets Alfred relayed: run recovery about 90–110°, bent knee at strike, no foot slide, no straight legs.
- A frame-level style match is still open.

## 6. Reproduce
```
T=Docs/Design/RigTests/2026-11-30-img2threejs/legs-v6/tools
FPS=120 KMIN=19 KPEAK=110 python3 $T/gait_fix.py running_v6.glb running_v6legs.glb run_report.json
FPS=120 KMIN=11           python3 $T/gait_fix.py walking_v6.glb walking_v6legs.glb walk_report.json
KNEE=13                   python3 $T/idle_make.py walking_v6.glb idle_v6legs.glb idle_report.json
V=<native speed> N=400    python3 $T/leg_check.py out.json <clip.glb>
python3 $T/knee_deform.py rigged_v6.glb knee.json
```

`gait_fix.py`, `idle_make.py` and `leg_check.py` import `skin.py` (the CPU skinning loader used for the whole Coat A series, copied into tools/).
