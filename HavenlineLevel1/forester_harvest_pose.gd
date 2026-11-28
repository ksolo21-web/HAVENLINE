extends RefCounted

const AXE_HEADING := -.70
const PICK_HEADING := -.48
## Two rigged palms follow the same physical shaft from wind-up through recoil.
const AXE_GRIPS := [Vector3(.24, -.06, 0.), Vector3(.44, -.67, 0.)]
const PICK_GRIPS := [Vector3(.209, .17, 0.), Vector3(.220, -.46, 0.)]
const AXE_GLOVES := [Vector3(-.018, -.012, -.033), Vector3(.036, .035, .024)]
const PICK_GLOVES := [Vector3(-.020, -.012, -.030), Vector3(.032, .033, .025)]
# Normalized guard, wind-up, delivery and withdrawal beats.
const TIMES := [0., .16, .32, .47, .61, .74, .87, 1.]
const AXE_POSES := [
	[Vector3(0.014755, 0.859024, 0.416215),
		Quaternion(0.559488, 0.784847, -0.201213, 0.174646)],
	[Vector3(-0.003980, 0.863891, 0.409303),
		Quaternion(0.582497, 0.783918, -0.145208, 0.158380)],
	[Vector3(-0.027703, 0.875235, 0.401261),
		Quaternion(0.592762, 0.771188, -0.131406, 0.191400)],
	[Vector3(-0.029520, 0.830860, 0.413587),
		Quaternion(0.347630, 0.910504, -0.126525, 0.184735)],
	[Vector3(-0.004495, 0.729415, 0.484431),
		Quaternion(0.313983, 0.915484, -0.133633, 0.213181)],
	[Vector3(0.003196, 0.762223, 0.484664),
		Quaternion(0.389957, 0.856708, -0.213668, 0.261401)],
	[Vector3(0.026494, 0.842492, 0.432797),
		Quaternion(0.562810, 0.803249, -0.154139, 0.119484)],
	[Vector3(0.014755, 0.859024, 0.416215),
		Quaternion(0.559488, 0.784847, -0.201213, 0.174646)],
]
const PICK_POSES := [
	[Vector3(0.016618, 0.840650, 0.415403),
		Quaternion(0.618397, 0.785398, 0.010774, 0.024862)],
	[Vector3(-0.002416, 0.856503, 0.409364),
		Quaternion(0.619253, 0.783481, 0.021971, 0.046922)],
	[Vector3(-0.025960, 0.871697, 0.401616),
		Quaternion(0.626095, 0.773851, 0.027969, 0.091524)],
	[Vector3(0.036659, 0.925035, 0.421084),
		Quaternion(0.532463, 0.838278, -0.058597, 0.101685)],
	[Vector3(0.077128, 0.886497, 0.487574),
		Quaternion(0.557563, 0.812159, -0.132543, 0.109338)],
	[Vector3(0.070453, 0.866223, 0.495879),
		Quaternion(0.552249, 0.815170, -0.115941, 0.130676)],
	[Vector3(0.029387, 0.836623, 0.432820),
		Quaternion(0.604779, 0.796346, 0.002917, 0.008237)],
	[Vector3(0.016618, 0.840650, 0.415403),
		Quaternion(0.618397, 0.785398, 0.010774, 0.024862)],
]

## Left elbow, left glove roll, right elbow and right glove roll per key.
const AXE_HAND_TIMES := [0.0000000, 0.0967742, 0.1827957, 0.2795699, 0.3763441, 0.4731183, 0.5698925, 0.6559140, 0.7526882, 0.8279570, 0.8602151, 0.8924731, 0.9462366, 1.0000000]
const AXE_HANDS := [
	Vector4(-0.9375, -0.3250, -0.3750, -0.1625),
	Vector4(-0.9375, -0.3250, -0.3750, -0.1625),
	Vector4(-0.9375, -0.3250, -0.3750, -0.1625),
	Vector4(-0.9375, -0.3250, -0.3750, -0.3250),
	Vector4(-0.9375, -0.1625, -0.2824, -0.4929),
	Vector4(-0.6601, -0.0274, -0.1313, 0.1066),
	Vector4(-0.3677, -0.1351, -0.2741, 0.5124),
	Vector4(-0.3750, -0.4875, 0.0253, -0.0757),
	Vector4(-0.6579, -0.4881, -0.1051, -0.5656),
	Vector4(-0.8536, -0.3739, -0.1875, -0.3250),
	Vector4(-0.9375, -0.3250, -0.1875, -0.3250),
	Vector4(-0.9375, -0.3250, -0.1875, -0.3250),
	Vector4(-0.9375, -0.3250, -0.3750, -0.1625),
	Vector4(-0.9375, -0.3250, -0.3750, -0.1625),
]

const PICK_HAND_TIMES := [0.0000000, 0.0967742, 0.1827957, 0.2795699, 0.3763441, 0.4731183, 0.5698925, 0.6559140, 0.7526882, 0.8602151, 0.9462366, 1.0000000]
const PICK_HANDS := [
	Vector4(-0.9375, -0.1625, 0.1875, -1.1375),
	Vector4(-0.9375, 0.0000, 0.1875, -1.1375),
	Vector4(-1.1250, 0.0000, 0.3750, -0.6500),
	Vector4(-1.1250, 0.0000, 0.3750, -0.8125),
	Vector4(-0.9375, 0.0000, 0.5625, -0.9750),
	Vector4(-0.7500, 0.0000, 0.7500, -1.3000),
	Vector4(-0.7500, 0.0000, 0.7500, -1.3000),
	Vector4(-0.7500, 0.0000, 0.7500, -1.3000),
	Vector4(-0.7500, 0.0000, 0.7500, -1.3000),
	Vector4(-0.9375, -0.1625, 0.5625, -0.9750),
	Vector4(-0.9375, -0.3250, 0.1875, -1.1375),
	Vector4(-0.9375, -0.1625, 0.1875, -1.1375),
]

static func drive(actor: Node3D, tool: Node3D, phase: float, mining: bool) -> void:
	var p := clampf(phase,0.0,1.0)
	var pressure := smoothstep(.35,.63,p)*(1.0-smoothstep(.67,.94,p))
	var coil := smoothstep(.01,.31,p)*(1.0-smoothstep(.36,.56,p))
	var released_weight := smoothstep(.45,.59,p)*(1.0-smoothstep(.75,.91,p))
	var rig: Skeleton3D=actor.skeleton
	var pelvis: int=actor.bones.Pelvis
	# Give the working shaft space by shifting weight onto the rear heel.
	# The leg solver seats both soles after this small hip translation.
	rig.set_bone_pose_position(pelvis,rig.get_bone_rest(pelvis).origin+Vector3(0.,-.025*released_weight,.022+.046*released_weight))
	actor._bend("Pelvis",.02+.065*pressure,-.045*coil+.038*pressure)
	actor._bend("Chest",.060+.14*pressure-.09*coil,-.095*coil+.065*pressure,-.045*coil)
	actor._bend("Head",.06-.15*pressure+.04*coil,.17*coil-.14*pressure)
	actor.forester_gait.update(phase,false)
	var poses := PICK_POSES if mining else AXE_POSES
	var grips := PICK_GRIPS if mining else AXE_GRIPS
	var gloves := PICK_GLOVES if mining else AXE_GLOVES
	var grip_mid: Vector3 = (grips[0] + grips[1]) * .5
	var size := .50 if mining else .45
	var i := 0
	while i + 2 < TIMES.size() and p > TIMES[i + 1]: i += 1
	var t := inverse_lerp(TIMES[i], TIMES[i + 1], p)
	var left: int = maxi(i - 1, 0)
	var right: int = mini(i + 2, poses.size() - 1)
	var middle: Vector3 = poses[i][0].cubic_interpolate(poses[i + 1][0], poses[left][0], poses[right][0], t)
	var spin := Basis(poses[i][1].spherical_cubic_interpolate(poses[i + 1][1], poses[left][1], poses[right][1], t))
	var release_offset := Vector3(0., -.06, .035) if mining else Vector3(.045, -.018, .065)
	middle += release_offset * smoothstep(.28, .49, p) * (1. - smoothstep(.75, .94, p))
	var tool_basis := spin.scaled(Vector3.ONE*size)
	# Keep both hands within bone reach by moving the whole held tool, so one
	# glove cannot silently slip away from the shaft when the other is extended.
	for _correction in 4:
		for side_index in 2:
			var side := "L" if side_index == 0 else "R"
			var wrist: Vector3 = middle+tool_basis*(grips[side_index]-grip_mid)
			var shoulder := rig.get_bone_global_pose(actor.bones["UpperArm."+side]).origin+rig.position
			var separation := wrist - shoulder
			var side_clearance := Vector2(separation.x,separation.y).length()
			var front_limit := lerpf(.13,-.23,smoothstep(.045,.21,side_clearance))
			var front_offset := maxf(0.,front_limit-separation.z)
			middle.z+=front_offset
			separation.z+=front_offset
			var upper_length := rig.get_bone_rest(actor.bones["Forearm." + side]).origin.length()
			var lower_length := rig.get_bone_rest(actor.bones["Palm." + side]).origin.length()
			var maximum := upper_length + lower_length - .018
			middle -= separation - separation.limit_length(maximum)
	tool.transform = Transform3D(tool_basis, middle - tool_basis * grip_mid)
	var arm_times := PICK_HAND_TIMES if mining else AXE_HAND_TIMES
	var arm_keys := PICK_HANDS if mining else AXE_HANDS
	var arm_index := 0
	while arm_index + 2 < arm_times.size() and p > arm_times[arm_index + 1]:
		arm_index += 1
	var arm_progress := inverse_lerp(arm_times[arm_index], arm_times[arm_index + 1], p)
	var arms: Vector4 = arm_keys[arm_index].lerp(arm_keys[arm_index + 1], arm_progress)
	for side_index in 2:
		var side := "L" if side_index == 0 else "R"
		var side_sign := 1.0 if side_index == 0 else -1.0
		var glove := Basis(-side_sign * spin.y, side_sign * spin.z, -spin.x)
		glove *= Basis(Vector3.RIGHT, arms[side_index * 2 + 1])
		var wrist: Vector3 = tool.transform * grips[side_index] - rig.position - glove * gloves[side_index]
		_fit_arm(actor, side, wrist, glove, arms[side_index * 2])

static func _fit_arm(actor: Node3D, side: String, palm: Vector3, hand_basis: Basis, swivel: float) -> void:
	var rig: Skeleton3D = actor.skeleton
	var arm: int = actor.bones["UpperArm."+side]
	var forearm: int = actor.bones["Forearm."+side]
	var hand: int = actor.bones["Palm."+side]
	var shoulder := rig.get_bone_global_pose(arm).origin
	var upper := rig.get_bone_rest(forearm).origin
	var lower := rig.get_bone_rest(hand).origin
	var reach := palm-shoulder
	var distance := clampf(reach.length(),.03,upper.length()+lower.length()-.001)
	var axis := reach.normalized()
	var along := (upper.length_squared()-lower.length_squared()+distance*distance)/(2.0*distance)
	var sign_ := 1.0 if side=="L" else -1.0
	var pole := Vector3(.94 * sign_, -.57, .20).slide(axis).normalized().rotated(axis, swivel)
	var elbow := shoulder+axis*along+pole*sqrt(maxf(0.0,upper.length_squared()-along*along))
	var plane := axis.cross(pole).normalized()*sign_
	var arm_basis := _frame((elbow-shoulder).normalized(),plane)*_frame(upper.normalized(),Vector3.FORWARD).transposed()
	var fore_basis := _frame((palm-elbow).normalized(),plane)*_frame(lower.normalized(),Vector3.FORWARD).transposed()
	rig.set_bone_global_pose(arm,Transform3D(arm_basis,shoulder))
	rig.set_bone_global_pose(forearm,Transform3D(fore_basis,elbow))
	rig.set_bone_global_pose(hand,Transform3D(hand_basis,palm))

static func _frame(axis: Vector3, hint: Vector3) -> Basis:
	var across := hint.slide(axis).normalized()
	return Basis(across,axis,across.cross(axis))
