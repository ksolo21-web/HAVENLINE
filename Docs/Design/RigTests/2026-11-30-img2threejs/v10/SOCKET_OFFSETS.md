# Coat A grip socket offsets (Loom, 2026-11-30)

For Forge: per tool and per hand, the tool's transform relative to the hand bone. Use these instead of the `side*0.08` offset.

**Scope.** These offsets apply to BOTH the carry/gather hold (`character_kit.gd`) AND the orbit attack (`weapon_orbit.gd`). Kaleb ruled on 2026-11-30 that attack tools are the same size as carried tools.
- Axe: uniform scale **0.446644** everywhere (0.85 m).
- Pickaxe: uniform scale **0.515017** everywhere (0.98 m).
- Source: Compass `Docs/Design/tool-lengths-2026-11-30.md` on `compass/tool-lengths-2026-11-30` @be2221bf.

Tools are Kaleb's unmodified Meshy files:
- `res://assets/tools/axe-meshy.glb`, sha256 a7f2d7f1…7064.
- `res://assets/tools/pickaxe-meshy.glb`, sha256 bd7ee079…c623.

**How to apply (Godot 4).**
- Parent the tool scene to a `BoneAttachment3D` on the named bone of the Coat A skeleton (`mixamorig:LeftHand` / `mixamorig:RightHand`). Then set the tool node's local transform to `rel` below.
- `rel` is in hand-bone local axes. The Coat A hand-bone world scale is 1.0, so units are metres. glTF and Godot share the same axes (+Y up, right-handed), so no conversion is needed.
- The 3×3 part of `rel` = rotation × the uniform tool scale. Equivalently: position, quaternion and scale as listed below.
- The hand pose for each grip is `poses.json` → `grip_<tool>_<L|R>`. Finger rotations are bone local = rest × R(axis, deg), applied in list order.

**Socket rule (Compass).** grip socket = palm point + palm normal × local handle radius (closest distance, bisected to first contact at 0.3 mm standoff). Each finger then closes until FIRST contact and stops. A digit whose distal pad is still more than 0.8 mm off curls its distal joint, then its middle joint, to first contact. No full wrap.

| Tool / hand | Bone | Position (m, bone axes) | Rotation quat (x, y, z, w) | Euler YXZ (deg) | Scale (uniform) | Palm centre from butt | Warden score_hands (holding hand) |
|---|---|---|---|---|---|---|---|
| axemeshy_L | LeftHand | [0.06373, -0.06817, -0.27121] | [0.822943, -0.005701, 0.369508, -0.431505] | [120.04, -44.91, -152.385] | 0.446644 | 12.5 cm (window 8–34) | pen 0.0 mm, palm 0.2 mm, pads {'Thumb': 0.0, 'Index': 0.2, 'Middle': 0.0, 'Ring': 0.1, 'Pinky': 0.0} (rigged_v7) |
| axemeshy_R | RightHand | [-0.09684, 0.00166, -0.11529] | [0.499854, -0.282973, 0.800276, 0.172135] | [64.168, 38.682, -179.458] | 0.446644 | 29.4 cm (window 8–34) | pen 0.0 mm, palm 0.1 mm, pads {'Thumb': 0.5, 'Index': 0.1, 'Middle': 0.3, 'Ring': 0.8, 'Pinky': 0.2} (rigged_v7) |
| pickaxemeshy_L | LeftHand | [0.26348, -0.00561, -0.14553] | [0.302335, -0.261011, 0.854303, -0.332616] | [45.387, 14.173, -131.502] | 0.515017 | 23.9 cm (window 16–30) | pen 0.0 mm, palm 0.2 mm, pads {'Thumb': 0.1, 'Index': 0.0, 'Middle': 0.1, 'Ring': 0.1, 'Pinky': 0.0} (rigged_v7) |
| pickaxemeshy_R | RightHand | [-0.00049, 0.02567, 0.08984] | [-0.287073, -0.252082, 0.879485, 0.283813] | [-42.465, 16.287, 137.865] | 0.515017 | 52.4 cm (window 44–59) | pen 0.0 mm, palm 0.0 mm, pads {'Thumb': 0.1, 'Index': 0.1, 'Middle': 0.6, 'Ring': 0.4, 'Pinky': 0.2} (rigged_v7) |

Full 4×4 `rel` matrices (row-major, translation in the last column) are in `socket_offsets.json` (`rel_matrix_bone_local_4x4_row_major`), the same values as `props.json` → `rel`.

**Checks** (posed hand vertices in tool model space):
- H2: every hand is below the head/blade start (axe model y 0.0; pickaxe model y +0.33).
- Pickaxe whole-hand-on-one-section:
  - Lower hand model y −0.750…−0.368, inside the wrap (−0.76…−0.26).
  - Upper hand −0.181…+0.170, inside the bare shaft (−0.22…+0.30).
- Axe lower hand: its pinky edge reaches 2.7 mm past the butt end (model y −0.958 vs butt −0.952). That is a pinky over the knob.
- The axe hand centres are 12.5 cm and 29.4 cm from the butt; Compass's targets are 10 cm and 30 cm. The lower hand sits 2.5 cm higher because seating at 10 cm put the hand 1.3 cm past the butt.

**Two-hand note.** Each entry seats ONE hand; the arm pose is not part of this file. In-game, the second hand reaches its own socket on the same tool, by IK or authored animation. Both sockets are listed above.
