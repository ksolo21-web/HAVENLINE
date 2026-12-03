extends RefCounted


const Tread = preload("res://field_tread_samples.gd")
const RIGHT: = 1
const LEFT: = 0
const ARM: = ["UpperArm", "Forearm", "Hand"]
const LEG: = ["Thigh", "Shin", "Foot"]
const ARM_POLE: = Vector3(0.63, - 0.82, 0.26)
const DIGITS: = ["DigitIndex", "DigitMiddle", "DigitRing", "DigitLittle"]
const SPLAY: = [ - 0.31, - 0.12, 0.12, 0.34]


const CLIPS: = {
	&"jab": [0.42, Vector3(0.33, - 0.16, 0.57), Vector3(0.03, - 0.1, 0.96), Vector3(0.13, - 0.18, 0.73), Vector2(0.1, - 0.18), LEFT, -1], 
	&"cross": [0.48, Vector3(0.53, - 0.21, 0.37), Vector3( - 0.11, - 0.08, 0.96), Vector3( - 0.23, - 0.2, 0.73), Vector2(0.16, 0.3), RIGHT, -1], 
	&"sweeping_kick": [0.69, Vector3(0.47, - 0.25, 0.52), Vector3(0.62, - 0.31, 0.44), Vector3(0.24, - 0.44, 0.53), Vector2( - 0.08, - 0.43), LEFT, RIGHT], 
	&"advancing_punch": [0.58, Vector3(0.43, - 0.26, 0.3), Vector3(0.04, - 0.14, 0.96), Vector3( - 0.06, - 0.26, 0.85), Vector2(0.26, 0.21), RIGHT, -1], 
	&"rising_knee": [0.6, Vector3(0.33, - 0.23, 0.48), Vector3(0.09, - 0.11, 0.75), Vector3(0.31, - 0.35, 0.62), Vector2(0.12, - 0.19), LEFT, LEFT], 
	&"heavy_stomp": [0.73, Vector3(0.57, - 0.23, 0.26), Vector3(0.48, - 0.55, 0.51), Vector3(0.41, - 0.68, 0.59), Vector2(0.26, 0.04), RIGHT, RIGHT], 
	&"side_step_kick": [0.66, Vector3(0.38, - 0.36, 0.4), Vector3(0.61, - 0.18, 0.37), Vector3(0.54, - 0.39, 0.35), Vector2( - 0.1, 0.27), RIGHT, LEFT], 
	&"spinning_backfist": [1.14, Vector3(0.57, - 0.2, 0.11), Vector3(0.3, - 0.03, 0.92), Vector3( - 0.2, - 0.28, 0.61), Vector2(0.04, 0.39), RIGHT, -1], 
	&"shadow_throw": [0.74, Vector3(0.67, 0.34, - 0.14), Vector3(0.12, 0.04, 0.95), Vector3( - 0.22, - 0.39, 0.7), Vector2(0.08, 0.36), RIGHT, -1], 
	&"poison_kiss": [0.89, Vector3(0.12, 0.21, 0.48), Vector3(0.15, 0.04, 0.94), Vector3(0.29, - 0.15, 0.72), Vector2(0.08, 0.15), RIGHT, -1], 
	&"poison_kiss_retreat": [0.92, Vector3(0.12, 0.21, 0.48), Vector3(0.19, 0.01, 0.92), Vector3(0.31, - 0.16, 0.68), Vector2( - 0.08, 0.13), RIGHT, -1], 
	&"vine_lash": [0.8, Vector3(0.66, 0.13, - 0.21), Vector3(0.4, - 0.16, 0.86), Vector3( - 0.29, - 0.24, 0.65), Vector2(0.14, - 0.27), LEFT, -1], 
	&"root_rupture": [0.98, Vector3(0.35, 0.59, 0.55), Vector3(0.29, - 0.51, 0.7), Vector3(0.37, - 0.63, 0.53), Vector2(0.28, 0.04), RIGHT, -1], 
}
const COMBOS: = {
	5: {"Sweep": [&"jab", &"cross", &"sweeping_kick"], 
		"Breakthrough": [&"advancing_punch", &"rising_knee", &"heavy_stomp"], 
		"Rebound": [&"side_step_kick", &"spinning_backfist", &"shadow_throw"]}, 
	6: {"Deadly Bloom": [&"poison_kiss", &"vine_lash", &"root_rupture"], 
		"Briar Trap": [&"root_rupture", &"vine_lash", &"poison_kiss"], 
		"Thorn Retreat": [&"vine_lash", &"poison_kiss_retreat", &"root_rupture"]}, 
}
const WINDUP: = 0.28
const CONTACT: = 0.55
const FOLLOW: = 0.74

var rig: Skeleton3D
var boot_tread: Tread
var arms: Array = []
var legs: Array = []
var fingers: Array[int] = []
var thumbs: Array[int] = []
var digits: Array = []
var chest: int
var head: int
var pelvis: int
var left_toe: int

func bind(skeleton: Skeleton3D, tread: Tread = null) -> bool:
	rig = skeleton
	boot_tread = tread
	arms.clear()
	legs.clear()
	fingers.clear()
	thumbs.clear()
	digits.clear()
	for suffix in [".L", ".R"]:
		arms.append(ARM.map( func(label): return rig.find_bone(label + suffix)))
		legs.append(LEG.map( func(label): return rig.find_bone(label + suffix)))
		fingers.append(rig.find_bone("FingerCurl" + suffix))
		thumbs.append(rig.find_bone("Thumb" + suffix))
		digits.append(DIGITS.map( func(label): return rig.find_bone(label + suffix)))
	chest = rig.find_bone("Chest")
	head = rig.find_bone("Head")
	pelvis = rig.find_bone("Pelvis")
	left_toe = rig.find_bone("Toe.L")
	return chest >= 0 and head >= 0 and pelvis >= 0 and -1 not in arms[LEFT] + arms[RIGHT] + legs[LEFT] + legs[RIGHT]

func _rest_rotation(index: int) -> Quaternion:
	return rig.get_bone_rest(index).basis.get_rotation_quaternion()

func grip(side: int, curl: float) -> void :
	var flex: = clampf(curl, 0.0, 1.0)
	var open: = clampf( - curl, 0.0, 1.0)


	var fold: = flex if side == LEFT else - flex
	var close_fist: = smoothstep(0.55, 1.0, flex)
	if fingers[side] >= 0:
		var finger_curl: = 0.72 * fold + signf(fold) * 0.25 * close_fist
		rig.set_bone_pose_rotation(fingers[side], _rest_rotation(fingers[side]) * Quaternion(Vector3.RIGHT, finger_curl))
	if thumbs[side] >= 0:
		var tuck: = Quaternion(Vector3.BACK, curl * 0.28 + 0.42 * close_fist)
		var thumb_fold: = Quaternion(Vector3.RIGHT, fold * 0.35)
		rig.set_bone_pose_rotation(thumbs[side], _rest_rotation(thumbs[side]) * tuck * thumb_fold)
	for i in DIGITS.size():
		var digit: int = digits[side][i]
		if digit < 0: continue
		var spread: = Quaternion(Vector3.BACK, SPLAY[i] * (open - close_fist * 0.46))
		var curl_at_knuckle: = Quaternion(Vector3.RIGHT, fold * (0.3 + i * 0.06) + signf(fold) * 0.51 * close_fist)
		rig.set_bone_pose_rotation(digit, _rest_rotation(digit) * spread * curl_at_knuckle)

func wrist(side: int) -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(arms[side][2]).origin)

func palm(side: int) -> Vector3:
	var finger: = fingers[side]
	return rig.to_global(rig.get_bone_global_pose(finger).origin) if finger >= 0 else wrist(side)

func ankle(side: int) -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(legs[side][2]).origin)

func _bend(chain: Array, goal: Vector3, bend_hint: Vector3, weight: float) -> void :
	var first: = rig.get_bone_global_pose(chain[0])
	var second: = rig.get_bone_global_pose(chain[1])
	var end: = rig.get_bone_global_pose(chain[2])
	var upper: = first.origin.distance_to(second.origin)
	var lower: = second.origin.distance_to(end.origin)
	var incoming: = first.origin.direction_to(end.origin)
	var toward: = first.origin.direction_to(goal)
	if incoming.is_zero_approx() or toward.is_zero_approx() or minf(upper, lower) < 0.001:
		return
	var reach: = clampf(first.origin.distance_to(goal), absf(upper - lower) + 1e-05, upper + lower - 1e-05)
	var along: = (upper * upper - lower * lower + reach * reach) / (2.0 * reach)
	var normal: = Quaternion(incoming, toward) * ((second.origin - first.origin).slide(incoming).normalized())
	var preferred: = bend_hint.slide(toward).normalized()
	if normal.is_zero_approx():
		normal = preferred
	elif not preferred.is_zero_approx():


		var turn: = atan2(toward.dot(normal.cross(preferred)), maxf(0.35, normal.dot(preferred)))
		normal = normal.rotated(toward, turn * weight)
	var middle: = first.origin + toward * along + normal * sqrt(maxf(0.0, upper * upper - along * along))
	var destination: = first.origin + toward * reach
	var first_turn: = Quaternion(first.origin.direction_to(second.origin), first.origin.direction_to(middle))
	var second_turn: = Quaternion(second.origin.direction_to(end.origin), middle.direction_to(destination))
	first.basis = Basis(first_turn) * first.basis
	second.basis = Basis(second_turn) * second.basis
	second.origin = middle
	end.origin = destination
	rig.set_bone_global_pose(chain[0], first)
	rig.set_bone_global_pose(chain[1], second)
	rig.set_bone_global_pose(chain[2], end)

func reach_wrist(side: int, at: Vector3, weight: float) -> void :
	if weight <= 0.0: return
	var sign_: = 1.0 if side == LEFT else -1.0
	var local: = rig.to_local(wrist(side).lerp(at, weight))
	_bend(arms[side], local, ARM_POLE * Vector3(sign_, 1.0, 1.0), weight)

func reach_ankle(side: int, at: Vector3, weight: float, bend_weight: = 1.0) -> void :
	if weight <= 0.0: return
	var local: = rig.to_local(ankle(side).lerp(at, weight))
	_bend(legs[side], local, Vector3(0.05 if side == LEFT else - 0.05, 0, 1), minf(weight, bend_weight))

func _reach_shape(side: int, shape: Vector3, weight: float) -> void :
	if weight <= 0.0: return
	var chain: Array = arms[side]
	var upper: = rig.get_bone_global_pose(chain[0]).origin
	var elbow: = rig.get_bone_global_pose(chain[1]).origin
	var hand: = rig.get_bone_global_pose(chain[2]).origin
	var span: = upper.distance_to(elbow) + elbow.distance_to(hand)
	var sign_: = 1.0 if side == LEFT else -1.0


	var offset: = (hand - upper).slerp(Vector3(sign_ * shape.x, shape.y, shape.z) * span, weight)
	_bend(chain, upper + offset, ARM_POLE * Vector3(sign_, 1.0, 1.0), weight)

func _kiss_contact(side: int, point: Vector3, weight: float) -> void :
	var joint: int = arms[side][2]
	var finger: = fingers[side]
	if finger < 0:
		reach_wrist(side, point, weight)
		return
	var span: = rig.get_bone_global_pose(joint).origin.distance_to(rig.get_bone_global_pose(finger).origin)
	var away: = rig.global_basis.z.normalized()
	reach_wrist(side, point + away * span * rig.global_basis.get_scale().z, weight)
	var pose: = rig.get_bone_global_pose(joint)
	var current: = pose.origin.direction_to(rig.get_bone_global_pose(finger).origin)
	if not current.is_zero_approx():

		pose.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(current, Vector3.FORWARD), weight)) * pose.basis
		rig.set_bone_global_pose(joint, pose)

func _aim_release(side: int, direction: Vector3, thumb_direction: Vector3, weight: float) -> void :
	if weight <= 0.0 or fingers[side] < 0 or thumbs[side] < 0:
		return
	var joint: int = arms[side][2]
	var pose: = rig.get_bone_global_pose(joint)
	var reach: = pose.origin.direction_to(rig.get_bone_global_pose(fingers[side]).origin)
	var thumb: = (rig.get_bone_global_pose(thumbs[side]).origin - pose.origin).slide(reach).normalized()
	var forward: = direction.normalized()
	var across: = thumb_direction.slide(forward).normalized()
	var before: = Basis(thumb, reach.cross(thumb), reach)
	var after: = Basis(across, forward.cross(across), forward)
	var turn: = (after * before.transposed()).get_rotation_quaternion()
	pose.basis = Basis(Quaternion.IDENTITY.slerp(turn, weight)) * pose.basis
	rig.set_bone_global_pose(joint, pose)

func _align_strike(side: int, weight: float) -> void :
	if weight <= 0.0 or fingers[side] < 0: return
	var joint: int = arms[side][2]
	var pose: = rig.get_bone_global_pose(joint)
	var knuckles: = pose.origin.direction_to(rig.get_bone_global_pose(fingers[side]).origin)
	var elbow: = rig.get_bone_global_pose(arms[side][1]).origin
	var strike: = elbow.direction_to(pose.origin)
	pose.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(knuckles, strike), weight)) * pose.basis
	rig.set_bone_global_pose(joint, pose)

func _shadow_steps(at: float, envelope: float, weight: float) -> void :
	var feet: = [ankle(LEFT), ankle(RIGHT)]
	var hip: = rig.get_bone_global_pose(pelvis)
	hip.origin.y -= 0.043 * envelope
	rig.set_bone_global_pose(pelvis, hip)
	var sideways: = rig.global_basis.x.normalized()
	for side in 2:
		var out: = smoothstep(0.016, 0.145, at) if side == LEFT else smoothstep(0.15, 0.278, at)
		var back: = smoothstep(0.86, 0.99, at) if side == LEFT else smoothstep(0.728, 0.856, at)
		var width: = sideways * (0.057 if side == LEFT else - 0.057) * (out - back)
		var rise: = Vector3.UP * 0.056 * (sin(PI * out) + sin(PI * back))
		reach_ankle(side, feet[side] + (width + rise) * weight, 1.0, envelope)

func _step_through(at: float, weight: float, distance: float) -> void :
	var left: = ankle(LEFT)
	var support: = ankle(RIGHT)
	var step: = smoothstep(0.06, 0.38, at)
	var return_step: = smoothstep(0.7, 0.99, at)
	var transfer: = smoothstep(0.2, 0.49, at) * (1.0 - smoothstep(0.65, 0.98, at)) * weight
	var forward: = rig.global_basis.z.normalized()
	var hips: = rig.get_bone_global_pose(pelvis)
	var shift: = forward * distance * 0.48 - Vector3.UP * 0.032
	hips.origin += rig.global_basis.inverse() * shift * transfer
	rig.set_bone_global_pose(pelvis, hips)
	var lift: = 0.085 * (sin(PI * step) + sin(PI * return_step))
	var travel: = forward * distance * (step - return_step) + Vector3.UP * lift
	reach_ankle(LEFT, left + travel * weight, 1.0, transfer)
	reach_ankle(RIGHT, support, 1.0, transfer)

func pivot_marker(points: PackedVector3Array) -> int:
	if not boot_tread or points.is_empty() or left_toe < 0: return -1
	var lowest: = boot_tread.lowest(points)[LEFT]
	if lowest < 0: return -1
	var toe: = rig.get_bone_global_pose(left_toe).origin
	var marker: = lowest
	var best: = - INF
	for index in points.size():
		if boot_tread.soles[index][0] != LEFT or points[index].y > points[lowest].y + 0.006: continue
		var local: = rig.to_local(points[index])
		var score: = local.z - 0.45 * absf(local.x - toe.x)
		if score > best:
			marker = index
			best = score
	return marker

func _pivot_backfist(at: float, weight: float) -> void :
	var turn: = smoothstep(0.035, 0.64, at)
	var coil: = smoothstep(0.02, 0.14, at) * (1.0 - smoothstep(0.14, 0.26, at))
	var yaw: = wrapf(TAU * turn - 0.24 * coil, - PI, PI) * weight
	var lift: = smoothstep(0.02, 0.15, at) * (1.0 - smoothstep(0.63, 0.8, at)) * weight
	var roll: = smoothstep(0.015, 0.13, at) * (1.0 - smoothstep(0.67, 0.82, at)) * weight
	if is_zero_approx(yaw) and is_zero_approx(lift) and is_zero_approx(roll): return
	var left_foot: int = legs[LEFT][2]
	var boot: = rig.get_bone_global_pose(left_foot)
	var pivot: = rig.get_bone_global_pose(left_toe if left_toe >= 0 else left_foot).origin
	if boot_tread:
		var points: = boot_tread.points()
		var marker: = pivot_marker(points)
		if marker >= 0: pivot = rig.to_local(points[marker])
	if lift > 0.0:
		reach_ankle(RIGHT, ankle(RIGHT) + Vector3.UP * 0.11 * lift, 1.0, lift)
	var hips: = rig.get_bone_global_pose(pelvis)
	var rotation: = Basis(Vector3.UP, yaw)
	hips.origin = pivot + rotation * (hips.origin - pivot)
	hips.basis = rotation * hips.basis
	rig.set_bone_global_pose(pelvis, hips)


	var foot_turn: = rotation * Basis(Vector3.RIGHT, 0.41 * roll)
	var ankle_goal: = pivot + foot_turn * (boot.origin - pivot)
	reach_ankle(LEFT, rig.to_global(ankle_goal), 1.0, roll)
	var planted: = rig.get_bone_global_pose(left_foot)
	planted.basis = foot_turn * boot.basis
	rig.set_bone_global_pose(left_foot, planted)

func pose_action(action: StringName, phase: float, weight: = 1.0) -> bool:
	if not rig or not CLIPS.has(action): return false
	var clip: Array = CLIPS[action]
	var at: = clampf(phase, 0.0, 1.0)
	var envelope: = smoothstep(0.0, WINDUP, at) * (1.0 - smoothstep(FOLLOW, 1.0, at)) * weight
	if envelope < 0.001: return true
	if action == &"shadow_throw":
		_shadow_steps(at, envelope, weight)
	elif action == &"advancing_punch":
		_step_through(at, weight, 0.31)
	elif action == &"poison_kiss_retreat":
		_step_through(at, weight, - 0.34)
	var chest_pose: = rig.get_bone_global_pose(chest)
	var lean: Vector2 = clip[4]
	chest_pose.basis = Basis(Vector3.UP, lean.y * envelope) * Basis(Vector3.RIGHT, lean.x * envelope) * chest_pose.basis
	rig.set_bone_global_pose(chest, chest_pose)
	var side: int = clip[5]
	var from: Vector3 = clip[1] if at < CONTACT else clip[2]
	var to: Vector3 = clip[2] if at < CONTACT else clip[3]
	var shape: = from.lerp(to, smoothstep(WINDUP, CONTACT, at) if at < CONTACT else smoothstep(CONTACT, FOLLOW, at))
	if action in [&"poison_kiss", &"poison_kiss_retreat"]:
		var head_point: = rig.get_bone_global_pose(head).origin
		var mouth: = rig.to_global(head_point + Vector3( - 0.006, 0.012, 0.061))
		_kiss_contact(side, mouth, envelope * (1.0 - smoothstep(0.33, 0.52, at)))
		_reach_shape(side, shape, envelope * smoothstep(0.33, 0.53, at))
	else:
		_reach_shape(side, shape, envelope)
	var other: = 1 - side
	var guard: = Vector3(0.23, - 0.23, 0.68)
	if action == &"root_rupture":
		guard = shape
	elif action == &"shadow_throw":
		guard = Vector3(0.24, - 0.67, 0.36)
	_reach_shape(other, guard, envelope * 0.84)
	var opening: = smoothstep(0.39, 0.56, at) * (1.0 - smoothstep(0.74, 0.91, at))
	var fist_strike: = action in [&"jab", &"cross", &"advancing_punch", &"spinning_backfist"]
	if action == &"shadow_throw":
		_aim_release(side, Vector3( - 0.09, 0.23, 1.0), Vector3.UP, opening * envelope)
	elif action in [&"poison_kiss", &"poison_kiss_retreat"]:
		_aim_release(side, Vector3(0.15, 0.36, 1.0), Vector3.RIGHT, opening * envelope)
	elif fist_strike:
		var strike: = smoothstep(0.19, 0.49, at) * (1.0 - smoothstep(0.57, 0.78, at))
		_align_strike(side, strike * envelope)
	if fist_strike:
		grip(side, 0.96 * envelope)
		grip(other, 0.7 * envelope)
	else:
		grip(side, lerpf(0.45, - 0.36, opening) * envelope if action in [&"shadow_throw", &"poison_kiss", &"poison_kiss_retreat", &"vine_lash"] else 0.38 * envelope)
		grip(other, 0.34 * envelope if action != &"root_rupture" else - 0.23 * envelope)
	if action == &"spinning_backfist":
		_pivot_backfist(at, weight)
	var swing: int = clip[6]
	if swing >= 0:
		var thigh: = rig.get_bone_global_pose(legs[swing][0]).origin
		var boot: = rig.get_bone_global_pose(legs[swing][2]).origin
		var span: = thigh.distance_to(boot)
		var height: = 0.66 if action == &"rising_knee" else 0.38
		var forward: = 0.65
		if action == &"heavy_stomp":
			var landing: = 1.0 - smoothstep(0.38, CONTACT, at)
			var lift: = smoothstep(0.69, 0.81, at) * (1.0 - smoothstep(0.86, 0.99, at))
			height = 0.62 * landing + 0.16 * lift
			forward = lerpf(0.23, 0.48, 1.0 - landing)
		var sweep: = 0.65 if action in [&"side_step_kick", &"sweeping_kick"] else 0.25
		if action == &"heavy_stomp":
			sweep *= 1.0 - smoothstep(0.38, CONTACT, at)
		elif action == &"rising_knee":
			sweep = 0.08
			forward = 0.84
		elif action in [&"side_step_kick", &"sweeping_kick"]:
			var extension: = smoothstep(WINDUP, CONTACT, at) * (1.0 - smoothstep(CONTACT, FOLLOW, at))
			sweep = lerpf(0.6, 0.31, extension)
			forward = lerpf(0.58, 0.81, extension)
		var sign_: = 1.0 if swing == LEFT else -1.0
		var step: = Vector3(sign_ * sweep, height, forward) * span
		if step.length_squared() > 1e-06:
			reach_ankle(swing, rig.to_global(boot + step), envelope)
	return true
