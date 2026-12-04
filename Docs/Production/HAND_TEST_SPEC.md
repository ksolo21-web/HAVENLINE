# Havenline hand test spec: contact-limited fist (fist_cf), real-handle grip, two-hand crate

**Binding.** This spec is bound to policy `havenline-reference-acceptance-2026-11-30`. That policy is currently on main at **172d3b56** (PR #115). Hashes were re-read from main:

| Policy file | sha256 at main 172d3b56 | sha256 at f07bfef3 (still bound by Warden's v6-prestage) |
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


**§1a rest-pose depth (2026-11-30 freeze).** Warden asked whether this spec's former 0.1 mm deeper allowance for rest-pose pairs could stand. It cannot. `REFERENCE_ACCEPTANCE_POLICY.json` `hand_reference.numeric_pass_criteria.new_intersections.rest_pose_exemption` says a rest-pose pair that gets deeper fails. That policy rule wins. This copy removes the allowance.

**Decisions (Kaleb, 2026-11-30).**
- The reference fist is the realistic **contact-limited fist**: fingers close until FIRST contact and stop (option 1, relayed by Alfred at 1:19 PM EST).
- Tools are Kaleb's Meshy models **exactly as authored**. There is no thinning, no per-axis squash, and no full wrap requirement (1:21 PM EST; 2:05 PM EST correction on scale).

> **SUPERSEDED: the "strict fist"** (fixed MCP 80/82/84/86°, PIP 95°, DIP 60°, thumb 25/35/35°, no contact stop) is no longer a pass/fail pose. Kaleb superseded it on 2026-11-30. It appears below only as the direction of the flexion path.

## 1. Pass floors

These are the policy floors. They are scored by Warden's independent scorer (`v6-prestage/score_hands.py`). Nothing in this spec loosens them, and every limit is 1.0 mm or tighter.

### 1a. fist_cf (pose `fist_cf` in `poses.json`), per hand

| Check | Floor |
|---|---|
| New intersecting pairs vs rest | **0**. Pairs are non-adjacent hand triangle pairs; rest pairs are listed by triangle id. |
| Pre-existing pairs | Must not get deeper than their rest depth. The policy's "no deeper" rule wins; there is no 0.1 mm allowance. |
| New penetration, per finger, per hand | **0 mm** (see the resolution note below). |
| Stretch metric | **UV-to-3D σmax**: the larger singular value of each hand triangle's 3D-per-UV Jacobian. |
| Stretch floor | Posed p99 ≤ rest p99 on the same mesh. There is no multiplier. |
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
- **Stop rule:** a step is kept only if the whole hand has zero new intersecting pairs. Otherwise t is bisected 5 times (Δt/32 ≈ 0.13° at the MCP), and the digit stops at the largest clean t.
- The resulting per-joint angles are written to the result JSON (`stop_log.<side>.angles_deg`) and stored as `fist_cf` in `poses.json`.
- **Contact search:** a pair whose rest-pose gap is already 1.0 mm or less is treated as touching at rest and does not stop the search. This is only the search's stop rule, not a pass floor. Warden's floors in 1a decide pass/fail.

### 2a. Current fist_cf result: FAIL, with the exact blocker

The fist_cf in `poses.json` (produced by the procedure above) fails the 1a floors. Under score_hands.py:
- **Left:** 1 new pair (depth 0.09 mm); UV p99 9.0 vs rest 6.7; pad gaps Thumb 9.3, Index 0.0, Middle 15.5, Ring 39.0, Pinky 29.1 mm.
- **Right:** 1 new pair (depth 0.07 mm); UV p99 8.9 vs rest 7.4; pad gaps Thumb 5.2, Index 0.0, Middle 0.6, Ring 41.3, Pinky 39.6 mm.

**Feasibility.** `evidence/fist_cf_feasibility_grid.json` holds a per-finger grid with Warden's metrics:
- 96 poses per finger: MCP 0–100 in 10° steps, PIP 0–110 in 10° steps, DIP 0–80 in 20° steps.
- One finger flexed, the rest at rest.

Results:
1. **UV floor.** No pose of any finger that brings its pad within 1.0 mm of palm or thumb keeps the hand's UV σmax p99 ≤ rest. That is 0 poses out of 31–95 contact poses per finger. Knuckle and crease texels stretch as soon as a finger closes. On this mesh's UVs, the floor "UV p99 ≤ rest" and "pad within 1 mm of the palm" exclude each other.
2. **Self-intersection.** Only one pose of one finger (Left Middle 80/110/40, gap 0.54 mm) reaches ≤ 1.0 mm with 0 new pairs. The other seven fingers hit a PIP/MCP crease self-intersection first. Best 0-new-pair gaps:
   - Left: Index 1.15, Ring 22.5, Pinky 4.9 mm.
   - Right: Index 6.3, Middle 5.3, Ring 4.1, Pinky 42.6 mm.

Passing needs a mesh/UV change to the hand: palm-side crease topology, plus a UV relax or seams at the knuckles. A new pose cannot do it. This is reported as a FAIL and not waived.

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

**Results** (score_hands.py, holding hand; also in `evidence/score_hands_v6_final_local.json`):

| Grip | Pen | Palm | Thumb | Index | Middle | Ring | Pinky | Palm centre from butt |
|---|---|---|---|---|---|---|---|---|
| axemeshy_L | 0.0 | 0.2 | 0.0 | 0.2 | 0.0 | 0.1 | 0.0 | 12.5 cm |
| axemeshy_R | 0.0 | 0.0 | 0.7 | 0.1 | 0.7 | 0.8 | 0.4 | 29.4 cm |
| pickaxemeshy_L | 0.0 | 0.2 | 0.1 | 0.0 | 0.1 | 0.1 | 0.0 | 23.9 cm, whole hand on the wrap |
| pickaxemeshy_R | 0.0 | 0.0 | 0.1 | 0.1 | 0.1 | 0.1 | 0.3 | 52.4 cm, whole hand on the shaft |

All values except the last column are in mm.

- The axe lower hand sits at 12.5 cm instead of 10 cm. At 10 cm, the seated hand overhung the butt by 1.3 cm. At 12.5 cm, the pinky edge reaches 2.7 mm past the butt end.
- No hand reaches the head or blade (H2).
- **Socket offsets for Forge** (position, rotation and scale relative to the hand bone): `SOCKET_OFFSETS.md` and `socket_offsets.json`.

## 4. Renders
- All scored renders use the DEFAULT VRAM-compressed import (`compress/mode=2`) at the in-game camera: orthographic, size 6.5 at 2× zoom, offset (7, 11, 11).
- Lossless imports are used only as a reference image for the blotch comparison.

## 5. Reproduce

```
H=Docs/Design/RigTests/2026-11-30-img2threejs/v6
python3 $H/handtest/hand_test.py <rigged.glb> --measure /workspace/warden-c1v4m/measure.py --out fist.json
# grips (one line per entry; parameters from props.json -> grip_params)
python3 $H/handtest/grip_test2.py <rigged.glb> HavenlineLevel1/assets/tools/axe-meshy.glb --side Left --grip-y -0.728 --scale 0.446644 --seat palm+thenar --path 90,30,10 --tilt -30 --roll 90 --shift 0.02 --out axe_L.json
python3 $H/handtest/grip_test2.py <rigged.glb> HavenlineLevel1/assets/tools/axe-meshy.glb --side Right --grip-y -0.280 --scale 0.446644 --seat palm+thenar --path 80,50,25 --tilt 30 --roll 90 --shift -0.065 --out axe_R.json
python3 $H/handtest/grip_test2.py <rigged.glb> HavenlineLevel1/assets/tools/pickaxe-meshy.glb --side Left --grip-y -0.505 --scale 0.515017 --seat palm+thenar --path 80,50,25 --tilt -30 --roll 0 --shift 0.02 --out pick_L.json
python3 $H/handtest/grip_test2.py <rigged.glb> HavenlineLevel1/assets/tools/pickaxe-meshy.glb --side Right --grip-y 0.019 --scale 0.515017 --seat palm+thenar --path 80,50,25 --tilt 30 --roll 0 --shift -0.05 --out pick_R.json
REPO=<repo> OUT=/tmp/out /workspace/warden-c1v4m/v6-prestage/run_prestage.sh <candidate SHA>   # the pass/fail scorer
```

Requirements: numpy, scipy and pygltflib. `grip_test.py` (the earlier, fixed-axis version) and `grip_test2.py` import `hand_test.py` from the same folder.
