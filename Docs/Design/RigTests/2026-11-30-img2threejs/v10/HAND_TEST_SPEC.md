# Havenline hand test spec: contact-limited fist (fist_cf), real-handle grip, two-hand crate

**Binding.** This spec is bound to policy `havenline-reference-acceptance-2026-11-30`. That policy is currently on main at **172d3b56** (PR #115). Hashes were re-read from main:

| Policy file | sha256 at main 172d3b56 (OF RECORD) | sha256 at f07bfef3 (SUPERSEDED, info only) |
|---|---|---|
| REFERENCE_ACCEPTANCE_POLICY.json | 92b77c7782c6ee7f9ac779fcb6a28cceff094506d8abe34bf490aeaca2f265e4 | 642ec9606d8f2d8da86d89bd09095c93d550fdd5a71eeeb8a5230144b1f4352d |
| REFERENCE_ACCEPTANCE_STANDARD.md | 6e0a65490d2516f754e096e63b5c4aad90c000f026c450282bf1ad7ee23ae41d | 21a64346afe12b76b3db76f82329854c2e9d1d7036dde2705fdee11401cf8e05 |
| FINAL_VISUAL_SIGNOFF_TEMPLATE.json | e2327c5a121e63dad620ba35167feaff3c3f02ffa40a1b9aa4c15579563f03d0 | e2327c5a121e63dad620ba35167feaff3c3f02ffa40a1b9aa4c15579563f03d0 |

I diffed the two policy versions field by field. The fist_cf and grip floors are unchanged. Main adds:
- the contact mapping (thumb pad to the nearest of palm, index or middle; other pads to the nearest of palm or thumb);
- the UV-stretch wording;
- score_hands.py named as the measuring tool;
- the uniform-scale rule (max/min axis ≤ 1.001).

The candidate commit SHA that this spec scores is recorded in `SCORE_BINDING.json` in this folder. It is written in the commit after the candidate, because a commit cannot contain its own SHA.

**Decisions (Kaleb, 2026-11-30).**
- The reference fist is the realistic **contact-limited fist**: fingers close until FIRST contact and stop (option 1, relayed by Alfred at 1:19 PM EST).
- Tools are Kaleb's Meshy models **exactly as authored**. There is no thinning, no per-axis squash, and no full wrap requirement (1:21 PM EST; 2:05 PM EST correction on scale).

> **SUPERSEDED: the "strict fist"** (fixed MCP 80/82/84/86°, PIP 95°, DIP 60°, thumb 25/35/35°, no contact stop) is no longer a pass/fail pose. Kaleb superseded it on 2026-11-30. It appears below only as the direction of the flexion path.

## 1. Pass floors

These are the policy floors. They are scored by Warden's independent scorer (`v6-prestage/score_hands.py`). Nothing in this spec loosens them, and every limit is 1.0 mm or tighter.

### 1a. fist_cf (pose `fist_cf` in `poses.json`), per hand

| Check | Floor |
|---|---|
| New intersecting pairs vs rest | **0**, with **no exemption** (not for pairs touching at rest, not for shallow pairs). Pairs are non-adjacent hand triangle pairs; rest pairs are listed by triangle id. |
| Pre-existing pairs | Must **not get any deeper** than their rest depth. There is no allowance: posed depth rounded to 0.1 mm must be ≤ rest depth rounded to 0.1 mm. |
| New penetration, per finger, per hand | **0 mm** (see the resolution note below). |
| Stretch metric | **UV-to-3D σmax**: the larger singular value of each hand triangle's 3D-per-UV Jacobian. |
| Stretch floor | Posed p99 ≤ rest p99 on the same mesh, re-measured on that mesh (v7: rest p99 Left 6.2, Right 7.6). There is no multiplier. |
| Contact gap | Finger pad to the surface it closes on ≤ **1.0 mm**. |

- **Pad vertices** are the vertices whose dominant bone is the digit's distal bone (`<Side>Hand<Digit>3` or `…4`).
- **Contact surface:**
  - For Index, Middle, Ring and Pinky: the palm (`<Side>Hand`-dominant vertices) plus the thumb.
  - For the thumb: the palm plus Index and Middle.

Resolution note: penetration depths are rounded to one decimal place in millimetres. "0 mm" therefore means that no depth rounds to 0.1 or more.

Edge-length ratio (posed ÷ rest edge) is also reported, as information only. At rest it is 1.0 by definition.

### 1b. Grip (prop `axemeshy_<L|R>` / `pickaxemeshy_<L|R>`, pose `grip_<prop>`), per holding hand

| Check | Floor |
|---|---|
| Hand into handle | **0 mm** (same resolution note as 1a). |
| Palm gap to the handle surface | ≤ **1.0 mm**. Palm means `<Side>Hand`-dominant vertices. |
| Each pad (Thumb, Index, Middle, Ring, Pinky) gap to the handle surface | ≤ **1.0 mm**. |
| Full wrap | Not required. |

The tool is placed exactly as the game would place a child of the hand bone: `joint_world(pose, bone) @ rel`, using the tool's own node transforms. `props.json` holds `bone`, `rel` and `scale`; `rel` includes the uniform tool scale.

Each grip entry seats ONE hand (the holding hand). The score_hands.py verdict also scores the other hand. Because that hand is not on the tool in that entry, it reports `palm gap None`. That is not a contact result for the holding hand. Socket offsets for both hands are in `SOCKET_OFFSETS.md`.

### 1c. Crate (pose `crate2h_v5b`, prop `crate`)

| Check | Floor |
|---|---|
| Crate top | Within **1.465–1.535 m**. That is the measured chin 1.565 m − 0.06 m = 1.505 m target (Compass spec 41e34948). |
| Palm contact | Measured against the **real crate mesh triangles**: palm gap ≤ 1.0 mm. |
| Hand into crate | 0 mm. |
| Mouth and nose | Not covered. |
| Coat or hand into crate | None. |
| Crate face | At least 5 cm in front of the chest. |

## 2. How the fist_cf pose is produced (search procedure, not a floor)
- **Model and skinning:** CPU linear-blend skinning with the GLB's own JOINTS_0/WEIGHTS_0 and inverse bind matrices. Warden's `measure.py` loader is used unchanged.
- **Pose convention:** bone local rotation = rest rotation × R(local X, angle).
- **Flexion path:** the direction is the old strict-fist ratios. At parameter t (each digit has its own t, 0 ≤ t ≤ 1):

  | Joint | Angle |
  |---|---|
  | MCP | 80·t |
  | PIP | 95·t |
  | DIP | 60·t |
  | Thumb1 / Thumb2 / Thumb3 | 25·t / 35·t / 35·t |

- **Order:** the four fingers advance round-robin in steps of Δt = 0.05, then the thumb.
- **Stop rule:** a step is kept only if the whole hand has zero new intersecting pairs AND no pre-existing pair is deeper than at rest (the same test as the 1a floor). Otherwise t is bisected 5 times (Δt/32 ≈ 0.13° at the MCP), and the digit stops at the largest clean t. There is no exemption of any kind: a pair that is new versus rest always stops the step, including pairs whose rest gap is ≤ 1.0 mm.
- The resulting per-joint angles are written to the result JSON (`stop_log.<side>.angles_deg`) and stored as `fist_cf` in `poses.json`.
- (The earlier "touching at rest does not stop the search" exemption is removed. Warden's floors in 1a decide pass/fail and the search uses the same rule.)

### 2a. fist_cf result

**v8 note:** rigged_v8 has the identical mesh, skin and UVs to rigged_v7 (only base-colour texels outside every UV triangle changed), so every hand, grip and crate number below applies unchanged; the prestage re-scores it.

**v9 note:** rigged_v9 is a byte-identical copy of rigged_v8 (sha256 5f239a46…), so every hand, grip, crate and blotch number for the hero applies unchanged; the prestage re-scores it. The crowd LOD keeps the v8 mesh and uses a 2048 PNG atlas; Forge may downscale that atlas to 1024 on the Low quality preset only, which is not a regression.

**v7 (this candidate, rigged_v7): PASS both hands** under score_hands.py with the 1a floors above (no deepening allowance, no exemption):

| Hand | New pairs | Rest pairs → posed | Deeper | New pen | UV p99 pose / rest | Thumb | Index | Middle | Ring | Pinky |
|---|---|---|---|---|---|---|---|---|---|---|
| Left | 0 | 0 → 0 | none | 0.0 | 5.8 / 6.2 | 0.4 | 0.2 | 0.4 | 0.1 | 0.6 |
| Right | 0 | 1 → 0 | none | 0.0 | 7.4 / 7.6 | 0.4 | 0.8 | 0.6 | 0.5 | 0.4 |

Gaps in mm. Info only (not a floor): hand edge-length ratio p99 Left 2.19, Right 2.41 (knuckle skin stretches in a closed fist). Source: `evidence/score_hands_v7_final_local.json`.

**History: v6 (rigged_v6): FAIL.** Under score_hands.py:
- **Left:** 1 new pair (depth 0.09 mm); UV p99 9.0 vs rest 6.7; pad gaps Thumb 9.3, Index 0.0, Middle 15.5, Ring 39.0, Pinky 29.1 mm.
- **Right:** 1 new pair (depth 0.07 mm); UV p99 8.9 vs rest 7.4; pad gaps Thumb 5.2, Index 0.0, Middle 0.6, Ring 41.3, Pinky 39.6 mm.

v6 feasibility grid (`evidence/fist_cf_feasibility_grid.json`), Warden's metrics:
- **660 poses per finger**: MCP 0–100 in 10° steps (11) × PIP 0–110 in 10° steps (12) × DIP 0–80 in 20° steps (5). One finger flexed, the rest at rest.
- **UV floor.** No v6 pose that brought a pad within 1.0 mm kept UV σmax p99 ≤ rest.
- **Self-intersection.** Only Left Middle 80/110/40 (gap 0.54 mm) reached ≤ 1.0 mm with 0 new pairs; the other seven fingers hit a PIP/MCP crease self-intersection first.

That is why v7 changes the hand mesh (2b) instead of the pose.

### 2b. v7: how the passing fist_cf was produced (hand mesh fix)
The v6 mesh could not pass (2a). v7 changes only the hands (`manifest.json` → `build_v7`; scripts in `tools/handmesh/`):
1. **Palm-side crease edge loops** at MCP/PIP/DIP of Index–Pinky (3 planes per joint at −4/0/+4 mm), slivers collapsed. +1,118 hero triangles.
2. **Weights** for new vertices interpolated from their parent edge; targeted smoothing of crease vertices; one local R pinky fix (vertices 8357–8359, RightHandPinky1 0.5). All 40 finger bones still drive the hand.
3. **UV relax** of the hand islands (free boundary, area-normalised), islands re-placed inside their own atlas area (uniform scale 0.80–0.98 on 8 islands, 0 overlaps), atlas texels re-baked onto the new UVs.
4. **Pose search** on the new mesh with every candidate scored by score_hands.py: per finger MCP/PIP/DIP plus a Finger1 spread (`['z', s]` before `['x', a]`) and a 3-axis Thumb1 + Thumb2/Thumb3 (thumb opposition), then a combined both-hands check. The pose is `fist_cf` in `poses.json` (fingers stop at first contact; no full wrap).

## 3. Grip tool, scale, socket and handle size
- **Tools (unmodified):**
  - `HavenlineLevel1/assets/tools/axe-meshy.glb`: sha256 a7f2d7f194c06fdabbdae917ae1d6d1cd620958ddcbc63a4d32967f253527064, Meshy task 01a21601-1898-7299-b6d5-634e13ed2728.
  - `HavenlineLevel1/assets/tools/pickaxe-meshy.glb`: sha256 bd7ee0799346d61c22d6ff54ba7c5a03305616c0c32ac19c7d3c1534b6f1c623, Meshy task 01a21601-1254-714f-9a2b-ed492f320b80.
- **Scale: UNIFORM.** Axe **0.446644** (0.85 m) and pickaxe **0.515017** (0.98 m), on all three axes. These are Compass's final lengths: `Docs/Design/tool-lengths-2026-11-30.md` on `compass/tool-lengths-2026-11-30` @be2221bf.
  - The same scale applies in the hand (carry/gather), on the back and in the orbit attack. Kaleb ruled on 2026-11-30 that attack tools are the same size as carried tools.
  - The earlier provisional 0.74658 is superseded.
- **Hand stations** (Compass §1; centre = palm-socket point, distance from the butt):

  | Tool | Lower hand (Left) | Upper hand (Right) | H1 window |
  |---|---|---|---|
  | Axe | 10 cm, model y −0.728 | 30 cm, model y −0.280 | 8–34 cm |
  | Pickaxe | 23 cm, on the leather wrap (model y −0.76…−0.26) | 50 cm, on the bare shaft (model y −0.22…+0.30) | lower 16–30 cm; upper 44–59 cm |

  Each whole hand stays on one pickaxe section, off the radius steps at y −0.78 and −0.24. The steps caused the 0.747-era ring/pinky float.
- **Handle size at scale** (Compass §1, Warden `tool_handles.py`):

  | Tool | Lower hand | Upper hand |
  |---|---|---|
  | Axe | 137 × 183 mm, oval | 123 × 152 mm |
  | Pickaxe | 136 mm (wrap) | 118 × 110 mm (shaft) |

  The fingers cannot wrap these handles. The contact-limited grip stops at first contact.

### Grip procedure (`handtest/grip_test2.py`; search procedure, not a floor)
1. **Local handle frame.** The handle centre is the mid-extent of a thin section at the hand station. The handle axis is the local centreline direction over ±3 cm; the axe handle curves 14° off model +Y. The tool keeps its file geometry at the uniform scale above.
2. **Orientation.** The handle axis runs across the palm (Index1→Pinky1), rotated by a tilt about the palm normal (diagonal grip), with a roll about the handle axis.
3. **Socket (Compass).** grip socket = palm point + palm normal × local handle radius, using closest distance. The tool approaches along the palm normal and stops at first contact of palm + thenar skin, with a 0.3 mm standoff (bisected). The palm point is the palm-vertex centroid shifted along the palm's finger axis by `--shift`.
4. **Close.**
   - If the seated thumb is inside the handle, it is extended until clear.
   - The fingers close round-robin along the grip path (MCP/PIP/DIP at t = 1) and stop at FIRST contact with the handle, or at a new hand self-intersection.
   - A digit whose distal pad is still more than 0.8 mm off then curls its distal joint, then its middle joint, to first contact.
   - The thumb may add small Thumb1–3 rotations that reduce its pad gap without any contact or intersection.
5. **Search and choice.**
   - Swept: path (90/30/10, 80/50/25), tilt (−30…+40°), roll (0/90°), shift (−6.5…+3.5 cm), and station (±2 cm).
   - Every candidate was scored with Warden's score_hands.py. The chosen entry passes 1b for its holding hand and keeps the palm centre inside the H1 window.
   - Parameters per entry are in `props.json` → `grip_params`; results are in `evidence/grip_v6_compass_scales.json` and `evidence/grip_v6_search_runs.json`.

**Results on rigged_v7** (score_hands.py, holding hand; `evidence/score_hands_v7_final_local.json`). axemeshy_R failed on the new mesh with its v6 pose (pen 0.2 mm, Ring 1.5, Pinky 1.2), so `grip_test2.py` was re-run on rigged_v7 with the same parameters; the other three entries are unchanged from v6 and still pass:

| Grip | Pen | Palm | Thumb | Index | Middle | Ring | Pinky | Palm centre from butt |
|---|---|---|---|---|---|---|---|---|
| axemeshy_L | 0.0 | 0.2 | 0.0 | 0.2 | 0.0 | 0.1 | 0.0 | 12.5 cm |
| axemeshy_R (re-run) | 0.0 | 0.1 | 0.5 | 0.1 | 0.3 | 0.8 | 0.2 | 29.4 cm |
| pickaxemeshy_L | 0.0 | 0.2 | 0.1 | 0.0 | 0.1 | 0.1 | 0.0 | 23.9 cm, whole hand on the wrap |
| pickaxemeshy_R | 0.0 | 0.0 | 0.1 | 0.1 | 0.6 | 0.4 | 0.2 | 52.4 cm, whole hand on the shaft |

All values except the last column are in mm.

- The axe lower hand sits at 12.5 cm instead of 10 cm. At 10 cm, the seated hand overhung the butt by 1.3 cm. At 12.5 cm, the pinky edge reaches 2.7 mm past the butt end.
- No hand reaches the head or blade (H2).
- **Socket offsets for Forge** (position, rotation and scale relative to the hand bone): `SOCKET_OFFSETS.md` and `socket_offsets.json`.

## 4. Renders
- **Game camera** (every scored render): orthographic **size 13** (`HavenlineLevel1/orbit_camera.gd` NORMAL_SPAN 13.0 at zoom 1), camera at target + **(7, 11, 11)** (`opening.gd`), 1920×1080, DEFAULT VRAM-compressed import (`compress/mode=2`). File names end in `_game13`.
- `_game6p5_maxzoom` = the same camera at MAX_ZOOM 2 (size 6.5). It is labelled as max zoom, not as the default game camera.
- **Close-ups** (`_closeup_` in the name, orthographic 0.3–0.9 m) are extra evidence only and are labelled close-ups. `_closeup_gamedir` uses the game direction (7, 11, 11); `_palmside`, `_front` and `_side` use other directions.
- Lossless imports are used only as a reference image for the blotch comparison.
- Renders are NOT in the repo. They are in `/home/box/havenline-private/c1-handmesh-2026-11-30/media/` with sha256 in `manifest.json` → `renders_off_repo`; the shot lists are `tools/handmesh/render_spec_v7.json` and `render_spec_v6_before.json` (rendered with `tools/handmesh/render.gd`).

### 4a. Crate clearance (pose `crate2h_v5b`, rigged_v7; `evidence/crate_clearance_v7.json`; +z is forward)
| Measure | Value |
|---|---|
| Crate top / bottom | 1.505 m / 1.3006 m |
| Lowest head/neck vertex | 1.494 m (below the crate top, but behind it: see the next rows) |
| Min head/neck-to-crate distance | 117.9 mm |
| Face region (nose/mouth) lowest point | 1.5945 m, 89.5 mm above the crate top; min distance to the crate 148.3 mm |
| Crate near face ahead of the chest front | 63.8 mm (floor ≥ 50 mm) |
| Min chest-to-crate distance | 73.7 mm |

Renders: `v7_crate_game13.png` (game camera), `v7_crate_game6p5_maxzoom.png`, `v7_crate_front_closeup.png` (close-up, face/mouth/nose clear), `v7_crate_side_closeup.png` (close-up, crate ahead of the chest).

### 4b. v8 cleanup renders
Warden's `render_check.sh` output for rigged_v8 + rigged_crowd_v8 (3840×2160, orthographic size 6.5 = max zoom, offset (7, 11, 11), default VRAM import plus lossless reference). Off-repo in `/home/box/havenline-private/c1-cleanup-2026-11-30/media/` and `/workspace/havenline-audit/evidence/<candidate-sha>/`, sha256 in `manifest.json` → `renders_off_repo`.

### 4c. v9 cleanup renders
Warden's `render_check.sh` output for rigged_v9 + rigged_crowd_v9, same camera and import as §4b. Off-repo in `/home/box/havenline-private/c1-cleanup-2026-12-01/media/` and `/workspace/havenline-audit/evidence/<candidate-sha>/`, sha256 in `manifest.json` → `renders_off_repo`. The hero is byte-identical to v8. The crowd atlas is 2048; Forge may downscale it to 1024 on the Low quality preset only (not a regression).

## 5. Reproduce

```
H=Docs/Design/RigTests/2026-11-30-img2threejs/v7
python3 $H/handtest/hand_test.py <rigged.glb> --measure /workspace/warden-c1v4m/measure.py --out fist.json
# grips (one line per entry; parameters from props.json -> grip_params)
python3 $H/handtest/grip_test2.py <rigged.glb> HavenlineLevel1/assets/tools/axe-meshy.glb --side Left --grip-y -0.728 --scale 0.446644 --seat palm+thenar --path 90,30,10 --tilt -30 --roll 90 --shift 0.02 --out axe_L.json
python3 $H/handtest/grip_test2.py <rigged.glb> HavenlineLevel1/assets/tools/axe-meshy.glb --side Right --grip-y -0.280 --scale 0.446644 --seat palm+thenar --path 80,50,25 --tilt 30 --roll 90 --shift -0.065 --out axe_R.json
python3 $H/handtest/grip_test2.py <rigged.glb> HavenlineLevel1/assets/tools/pickaxe-meshy.glb --side Left --grip-y -0.505 --scale 0.515017 --seat palm+thenar --path 80,50,25 --tilt -30 --roll 0 --shift 0.02 --out pick_L.json
python3 $H/handtest/grip_test2.py <rigged.glb> HavenlineLevel1/assets/tools/pickaxe-meshy.glb --side Right --grip-y 0.019 --scale 0.515017 --seat palm+thenar --path 80,50,25 --tilt 30 --roll 0 --shift -0.05 --out pick_R.json
REPO=<repo> OUT=/tmp/out /workspace/warden-c1v4m/v6-prestage/run_prestage.sh <candidate SHA>   # the pass/fail scorer
```

Requirements: numpy, scipy and pygltflib. `grip_test.py` (the earlier, fixed-axis version) and `grip_test2.py` import `hand_test.py` from the same folder.
