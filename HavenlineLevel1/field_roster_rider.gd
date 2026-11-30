extends RefCounted


const Motion = preload("res://field_roster_motion.gd")
const BIKE: = {"seat": "Saddle", "left": "GripLeft", "right": "GripRight", "foot_l": "PegLeft", "foot_r": "PegRight", "step": "PegRight"}
const TRUCK: = {"seat": "DriverSeat", "left": "DriverGripLeft", "right": "DriverGripRight", "foot_l": "PedalLeft", "foot_r": "PedalRight", "step": "DoorSill", "launch": "DriverLaunch"}

var actor: Node3D
var rig: Skeleton3D
var vehicle: Node3D
var anatomy: = Motion.new()
var marks: Dictionary = {}
var mount_origin: Transform3D
var base: Array[Transform3D] = []
var seated_bike: bool = false
var pelvis: = -1

func bind(model: Node3D, assembly: Node3D, bike: bool) -> bool:
	actor = model
	vehicle = assembly
	seated_bike = bike
	var rigs: = actor.find_children("*", "Skeleton3D", true, false)
	if rigs.size() != 1: return false
	rig = rigs[0]
	if not anatomy.bind(rig): return false
	pelvis = rig.find_bone("Pelvis")
	if pelvis < 0: return false
	var mapping: = BIKE if bike else TRUCK
	for key in mapping:
		var target: = vehicle.find_child(mapping[key], true, false) as Node3D
		if not target: return false
		marks[key] = target
	mount_origin = vehicle.global_transform.affine_inverse() * actor.global_transform
	base.clear()
	for joint in rig.get_bone_count():
		base.append(rig.get_bone_pose(joint))
	return true

func reset_pose() -> void :
	actor.global_transform = vehicle.global_transform * mount_origin
	for joint in base.size():
		rig.set_bone_pose_position(joint, base[joint].origin)
		rig.set_bone_pose_rotation(joint, base[joint].basis.get_rotation_quaternion())

func _guarded_axes(forward: Vector3, up: Vector3) -> Basis:
	var side: = up.cross(forward).normalized()
	return Basis(side, forward.cross(side).normalized(), forward)

func _palm(index: int) -> Vector3:
	var curl: int = anatomy.fingers[index]
	if curl < 0:
		return anatomy.wrist(index)
	return rig.to_global(rig.get_bone_global_pose(curl).origin)

func _fit_palm(index: int, mark: Vector3, forward: Vector3, weight: float) -> void :
	var wrist: = anatomy.wrist(index)
	var span: = wrist.distance_to(_palm(index))
	var target: = mark - forward * maxf(0.032, span)
	anatomy.reach_wrist(index, target, weight)
	var joint: int = anatomy.arms[index][2]
	var pose: = rig.get_bone_global_pose(joint)
	var palm_vector: = rig.to_local(_palm(index)) - pose.origin
	var desired: = (rig.global_basis.inverse() * forward).normalized()
	if not palm_vector.is_zero_approx():
		var pitch: = Quaternion(palm_vector.normalized(), desired)
		pose.basis = Basis(pitch.slerp(Quaternion.IDENTITY, 1.0 - weight)) * pose.basis
		rig.set_bone_global_pose(joint, pose)
	anatomy.grip(index, 0.54 * weight)

func _ankle_target(destination: Vector3, forward: Vector3, up: Vector3) -> Vector3:
	var rest_height: = 0.115 if seated_bike else 0.113
	return destination + up * rest_height - forward * 0.073

func _step(foot: Vector3, destination: Vector3, up: Vector3, height: float, p: float) -> Vector3:
	return foot.lerp(destination, p) + up * sin(PI * p) * height

func pose(amount: float, steer: float = 0.0, launch_reach: float = 0.0) -> Dictionary:
	var p: = clampf(amount, 0.0, 1.0)
	reset_pose()
	var axes: = vehicle.global_basis.orthonormalized()
	var forward: = axes.z
	var up: = axes.y
	actor.global_basis = _guarded_axes(forward, up) * Basis.from_scale(actor.global_basis.get_scale())
	var seat: Node3D = marks.seat
	var original_feet: = [anatomy.ankle(0), anatomy.ankle(1)]


	var center: = seat.global_position + up * (0.085 if seated_bike else 0.108)
	center += forward * (0.182 if seated_bike else 0.032)
	if seated_bike:
		center += axes.x * steer * 0.073
	var hip: = rig.to_global(rig.get_bone_global_pose(pelvis).origin)
	var sill: Node3D = marks.step
	var waiting: = sill.global_position - axes.x * (0.28 if seated_bike else 0.3) - forward * 0.076
	var walk: = (waiting - hip).slide(up)
	var approach: = smoothstep(0.0, 0.18, p) * 0.46 + smoothstep(0.19, 0.35, p) * 0.54
	var transfer: = smoothstep(0.5, 0.94, p)
	var advance: = (walk * approach).lerp(center - hip, transfer)
	actor.global_position += advance
	var brace: = smoothstep(0.02, 0.15, p) * (1.0 - smoothstep(0.5, 0.69, p))
	var lift: = smoothstep(0.56, 0.7, p) * (1.0 - smoothstep(0.76, 0.99, p))
	actor.global_position += up * (lift * (0.11 if seated_bike else 0.045) - brace * (0.092 if seated_bike else 0.15))
	var tilt: = rig.get_bone_global_pose(anatomy.chest)
	var lean: = 0.54 if seated_bike else 0.14
	tilt.basis = Basis(Vector3.UP, steer * 0.74 * p) * Basis(Vector3.FORWARD, - steer * 0.065 * p) * Basis(Vector3.RIGHT, lean * p) * tilt.basis

	var parent: = rig.get_bone_global_pose(pelvis).origin
	tilt.origin = parent + Basis(Vector3.RIGHT, lean * p) * (tilt.origin - parent)
	rig.set_bone_global_pose(anatomy.chest, tilt)
	var right_contact: Vector3 = marks.right.global_position
	if not seated_bike:
		right_contact = right_contact.lerp(marks.launch.global_position, clampf(launch_reach, 0.0, 1.0))
	for side in 2:
		var hand: Vector3 = marks.left.global_position if side == 0 else right_contact
		var foot: Node3D = marks.foot_l if side == 0 else marks.foot_r
		var grip_forward: = (forward + axes.x * steer * 0.45).normalized()
		_fit_palm(side, hand, grip_forward, smoothstep(0.32, 0.82, p))
		var base_boot: Vector3 = original_feet[side]
		var stood: = base_boot + walk
		var on_snow: = smoothstep(0.02, 0.18, p) if side == 0 else smoothstep(0.19, 0.36, p)
		var early: = _step(base_boot, stood, up, 0.075, on_snow)
		var seated: = _ankle_target(foot.global_position, forward, up)
		var feet_goal: = early
		if side == 0:
			var anchor: = _ankle_target(sill.global_position, forward, up)
			if not seated_bike:
				anchor += up * 0.035
			var contact: = smoothstep(0.37, 0.54, p)
			feet_goal = _step(early, anchor, up, 0.13, contact)
			feet_goal = _step(feet_goal, seated, up, 0.1, smoothstep(0.83, 0.98, p))
		else:
			feet_goal = _step(early, seated, up, 0.21 if seated_bike else 0.145, smoothstep(0.57, 0.83, p))
		if p > 0.001:
			anatomy.reach_ankle(side, feet_goal, 1.0)
	return {"left_hand_m": _palm(0).distance_to(marks.left.global_position), 
		"right_hand_m": _palm(1).distance_to(right_contact), 
		"left_ankle_m": anatomy.ankle(0).distance_to(_ankle_target(marks.foot_l.global_position, forward, up)), 
		"right_ankle_m": anatomy.ankle(1).distance_to(_ankle_target(marks.foot_r.global_position, forward, up))}
