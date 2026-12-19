extends RefCounted
## Survivor-only axe and pickaxe (Loom; Kaleb approved 2026-12-14). Real-size tools modelled in metres under a fit
## node, so in each scene's model space the strike point sits exactly where the old Meshy tool's did (AXE_EDGE /
## PICK_TIP are unchanged) and the right fist sits on the old right-hand grip, at the same 0.45 (axe) / 0.50 (pick)
## hand scale. The player keeps weapon_orbit.gd's tools. All points are in the tool scene's model space.
const AXE = preload("res://assets/tools/survivor/survivor_axe.glb")
const PICK = preload("res://assets/tools/survivor/survivor_pick.glb")
const AXE_EDGE := Vector3(-0.644096, 0.535665, 0.032644)
const PICK_TIP := Vector3(-0.870145, 0.373098, 0.000008)
## Axe: right fist, left fist at the knob (hands together, left hand on the knob as a right-handed chopper holds it).
const AXE_GRIP_R := Vector3(0.441231, -0.754395, -0.000092)
const AXE_GRIP_L := Vector3(0.545018, -0.938216, -0.002569)
## Pick: right fist near the end, left hand slide range (start near the right fist, end toward the head) and its rest point.
const PICK_GRIP_R := Vector3(0.164751, -0.606490, 0.045646)
const PICK_GRIP_L := Vector3(-0.050872, -0.166214, 0.014971)
const PICK_SLIDE_L := [Vector3(0.036923, -0.345479, 0.027461), Vector3(-0.138666, 0.013052, 0.002481)]
const AXE_HEAD_CENTER := Vector3(-0.380062, 0.700230, 0.019514)
const PICK_HEAD_CENTER := Vector3(-0.465249, 0.679895, -0.043979)
## Head-surface points used for bark/rock contact and clearance.
const AXE_HULL := [
	Vector3(-0.549303, 0.430993, 0.029698),
	Vector3(-0.645642, 0.534791, 0.032720),
	Vector3(-0.684772, 0.670928, 0.032932),
	Vector3(-0.281801, 0.755265, 0.052509),
	Vector3(-0.285046, 0.754450, -0.022972),
	Vector3(-0.247766, 0.693733, 0.037296),
	Vector3(-0.317073, 0.816486, 0.038951),
	Vector3(-0.247371, 0.691004, 0.013908),
	Vector3(-0.279558, 0.757043, 0.014579),
	Vector3(-0.319476, 0.818711, 0.015629),
	Vector3(-0.249774, 0.693228, -0.009413),
	Vector3(-0.319082, 0.815982, -0.007759),
]
const PICK_HULL := [
	Vector3(-0.868409, 0.369767, 0.001482),
	Vector3(-0.871940, 0.372229, 0.000159),
	Vector3(-0.871780, 0.376651, 0.001002),
	Vector3(-0.868389, 0.369513, 0.000258),
	Vector3(-0.871901, 0.376683, -0.000242),
	Vector3(-0.868510, 0.369546, -0.000986),
	Vector3(-0.871881, 0.376429, -0.001466),
	Vector3(0.029504, 0.808504, -0.044748),
	Vector3(-0.504915, 0.663205, 0.009374),
	Vector3(-0.498796, 0.755059, -0.010401),
	Vector3(-0.502123, 0.755187, -0.049225),
	Vector3(0.027010, 0.803017, -0.105972),
	Vector3(-0.508969, 0.654286, -0.090145),
	Vector3(-0.501938, 0.748145, -0.087548),
	Vector3(0.028738, 0.810281, -0.043630),
	Vector3(0.027871, 0.811838, -0.044980),
	Vector3(0.028758, 0.804738, -0.075289),
	Vector3(0.026144, 0.804573, -0.107322),
	Vector3(0.026124, 0.810116, -0.075663),
	Vector3(0.025377, 0.806351, -0.106204),
]
