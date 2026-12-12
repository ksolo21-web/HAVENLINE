extends RefCounted


signal contact_marker(action_name: StringName, at: Vector3)

const MODEL_SHA256: = "7ea6e4b45e71f2f8afe305140d33ebfca3bee7394de8f50ca1ed1c47be04f492"
const GloveClearance = preload("res://field_glove_clearance.gd")
# Matches gait_motor.IDLE_GLOVE_WIDTH: work-action glove envelope ramps from the relaxed idle width
# to the original 0.416 m as the action window grows, so recovery into/out of idle stays continuous.
const IDLE_GLOVE_WIDTH: = 0.55
const LEAD: = &"player_lead"
const COMPANION: = &"core_human_companion"


const CLIPS: = {
	&"chop": [0.88, 0.3, 0.55, 0.72, &"two_hand"], 
	&"mine": [0.94, 0.34, 0.58, 0.74, &"two_hand"], 
	&"dismantle": [1.16, 0.29, 0.6, 0.78, &"right_hand"], 
	&"deposit": [0.68, 0.25, 0.56, 0.69, &"carry"], 
	&"build": [0.78, 0.3, 0.57, 0.71, &"right_hand"], 
	&"repair": [0.76, 0.28, 0.54, 0.72, &"left_hand"], 
	&"rescue": [1.06, 0.32, 0.62, 0.82, &"rescue"], 
	&"service": [0.72, 0.26, 0.58, 0.76, &"right_hand"], 
	&"attack_contact": [0.78, 0.24, 0.48, 0.64, &"forward_impact"], 
}



const PATHS: = {
	&"chop": [
		[Vector3( - 0.13, 0.03, 0.84), Vector3(0.39, 0.25, 0.76), Vector3(-6, -14, -5)], 
		[Vector3(0.25, - 0.57, 0.75), Vector3( - 0.12, - 0.38, 0.88), Vector3(16, 8, 5)], 
		[Vector3(0.26, - 0.7, 0.6), Vector3( - 0.04, - 0.54, 0.79), Vector3(19, 12, 7)], 
	], 
	&"mine": [
		[Vector3(0.26, 0.21, 0.78), Vector3(0.3, 0.29, 0.78), Vector3(-10, -4, -2)], 
		[Vector3(0.17, - 0.69, 0.64), Vector3(0.19, - 0.66, 0.69), Vector3(24, 2, 2)], 
		[Vector3(0.19, - 0.73, 0.6), Vector3(0.21, - 0.68, 0.66), Vector3(22, 4, 3)], 
	], 
	&"dismantle": [
		[Vector3( - 0.1, - 0.51, 0.7), Vector3(0.35, - 0.62, 0.58), Vector3(7, -8, 0)], 
		[Vector3( - 0.08, - 0.48, 0.79), Vector3(0.12, - 0.42, 0.88), Vector3(16, 8, 3)], 
		[Vector3( - 0.08, - 0.56, 0.67), Vector3(0.55, - 0.35, 0.41), Vector3(2, -18, -8)], 
	], 
	&"deposit": [
		[Vector3(0.23, - 0.58, 0.66), Vector3(0.22, - 0.58, 0.67), Vector3(4, 0, 0)], 
		[Vector3(0.07, - 0.32, 0.87), Vector3(0.1, - 0.34, 0.89), Vector3(12, 2, 0)], 
		[Vector3(0.16, - 0.4, 0.8), Vector3(0.16, - 0.4, 0.8), Vector3(8, 2, 0)], 
	], 
	&"build": [
		[Vector3(0.1, - 0.83, 0.38), Vector3(0.21, 0.28, 0.64), Vector3(-2, -10, -4)], 
		[Vector3(0.21, - 0.75, 0.46), Vector3(0.08, - 0.5, 0.8), Vector3(15, 7, 3)], 
		[Vector3(0.2, - 0.79, 0.47), Vector3(0.1, - 0.52, 0.66), Vector3(8, 8, 3)], 
	], 
	&"repair": [
		[Vector3(0.29, - 0.56, 0.57), Vector3(0.34, - 0.78, 0.38), Vector3(4, 13, 2)], 
		[Vector3( - 0.17, - 0.26, 0.85), Vector3(0.33, - 0.75, 0.48), Vector3(9, -10, -4)], 
		[Vector3( - 0.11, - 0.33, 0.76), Vector3(0.38, - 0.78, 0.42), Vector3(7, -4, -2)], 
	], 
	&"rescue": [
		[Vector3(0.17, - 0.75, 0.54), Vector3(0.19, - 0.78, 0.51), Vector3(20, 0, 0)], 
		[Vector3(0.13, - 0.61, 0.75), Vector3(0.2, - 0.64, 0.73), Vector3(24, 4, 1)], 
		[Vector3(0.04, - 0.27, 0.84), Vector3(0.08, - 0.3, 0.85), Vector3(8, 4, 1)], 
	], 
	&"service": [
		[Vector3(0.17, - 0.79, 0.34), Vector3(0.17, - 0.52, 0.68), Vector3(2, -6, -3)], 
		[Vector3(0.14, - 0.68, 0.52), Vector3(0.14, - 0.22, 0.91), Vector3(8, 10, 3)], 
		[Vector3(0.15, - 0.7, 0.49), Vector3(0.14, - 0.33, 0.85), Vector3(6, 8, 2)], 
	], 
	&"attack_contact": [
		[Vector3(0.08, - 0.42, 0.7), Vector3(0.42, - 0.35, 0.68), Vector3(-5, -21, -7)], 
		[Vector3( - 0.04, - 0.54, 0.69), Vector3(0.31, - 0.25, 0.89), Vector3(11, 20, 9)], 
		[Vector3(0.0, - 0.55, 0.63), Vector3(0.06, - 0.44, 0.83), Vector3(10, 22, 10)], 
	], 
}
const BODY_WEIGHT: = {
	&"chop": [Vector3( - 0.036, - 0.017, - 0.026), Vector3(0.033, - 0.034, 0.029), Vector3(0.048, - 0.046, 0.035)], 
	&"mine": [Vector3( - 0.011, - 0.014, - 0.026), Vector3(0.008, - 0.086, 0.03), Vector3(0.012, - 0.069, 0.031)], 
	&"dismantle": [Vector3(0.022, - 0.032, 0.014), Vector3(0.016, - 0.051, 0.033), Vector3( - 0.04, - 0.032, - 0.015)], 
	&"deposit": [Vector3(0.0, - 0.023, - 0.009), Vector3(0.0, - 0.019, 0.025), Vector3(0.0, - 0.015, 0.016)], 
	&"build": [Vector3( - 0.022, - 0.009, - 0.014), Vector3( - 0.013, - 0.039, 0.029), Vector3( - 0.01, - 0.031, 0.017)], 
	&"repair": [Vector3(0.015, - 0.024, 0.006), Vector3(0.03, - 0.029, 0.026), Vector3(0.024, - 0.02, 0.012)], 
	&"rescue": [Vector3(0.0, - 0.084, - 0.025), Vector3(0.0, - 0.118, 0.021), Vector3(0.0, - 0.046, 0.012)], 
	&"service": [Vector3( - 0.014, - 0.011, 0.008), Vector3( - 0.016, - 0.012, 0.025), Vector3( - 0.009, - 0.008, 0.012)], 
	&"attack_contact": [Vector3( - 0.045, - 0.023, - 0.015), Vector3( - 0.024, - 0.032, 0.04), Vector3(0.034, - 0.026, 0.029)], 
}
const LIVE_GAINS: = {
	&"chop": 0.38, &"mine": 0.42, &"attack_contact": 0.34, 
	&"dismantle": 0.8, &"deposit": 0.82, &"build": 0.83, &"repair": 0.85, 
	&"rescue": 0.88, &"service": 0.85, 
}

var actor: Node3D
var rig: Skeleton3D
var support_motor: RefCounted
var support_base: Dictionary = {}
var spine: = -1
var neck: = -1
var chest_bone: = -1
var clavicle_bones: Array[int] = []
const GaitMotor = preload("res://gait_motor.gd")
var arms: Array = []
var original_rotations: Dictionary = {}
var original_positions: Dictionary = {}
var action: StringName = &""
var seconds: = 0.0
var visual_weight: = 0.0
var has_contact: = false
var transfer_destination: = ""
var transfer_window: = Vector2.ZERO
var target: = Vector3.INF
var transfer: = false
var previous_action: = {}
var gather_target: Node3D

func bind(body: Node3D, model: Node3D, motor: RefCounted) -> bool:
	var found: = model.find_children("*", "Skeleton3D", true, false)
	if found.size() != 1:
		return false
	actor = body
	rig = found[0]
	support_motor = motor
	if motor and motor.has_method("track_work_pose"): motor.track_work_pose(self)
	spine = rig.find_bone("Spine")
	neck = rig.find_bone("Neck")
	chest_bone = rig.find_bone("Chest")
	clavicle_bones.clear()
	for side in [".L", ".R"]:
		var clavicle: = rig.find_bone("Clavicle" + side)
		if clavicle >= 0: clavicle_bones.append(clavicle)
	for side in [".L", ".R"]:
		arms.append([rig.find_bone("UpperArm" + side), rig.find_bone("Forearm" + side), rig.find_bone("Hand" + side)])
	return mini(spine, neck) >= 0 and -1 not in arms[0] and -1 not in arms[1]

static func select(speed: float, facing: float, requested_facing: float, context: StringName, progress: float, role: StringName) -> Dictionary:
	if role != LEAD and role != COMPANION:
		return {}
	if not is_finite(speed) or not is_finite(facing) or not is_finite(requested_facing) or not is_finite(progress):
		return {}
	if CLIPS.has(context):
		var clip: Array = CLIPS[context]
		return {"action": context, "phase": clampf(progress, 0.0, 1.0), "contact": clip[2], "socket": clip[4], "speed": speed}
	var rotation: = angle_difference(facing, requested_facing)
	var degrees: = absf(rad_to_deg(rotation))
	var gait: = &"idle" if speed < 0.08 else (&"walk" if speed < 1.85 else &"run")
	return {"action": gait, "turn": 0 if degrees < 12.0 else (30 if degrees < 60.0 else (90 if degrees < 135.0 else 180)), "side": signf(rotation)}

func clear_pose() -> void :
	for joint: int in original_positions:
		rig.set_bone_pose_position(joint, original_positions[joint])
	original_positions.clear()
	for joint: int in original_rotations:
		rig.set_bone_pose_rotation(joint, original_rotations[joint])
	original_rotations.clear()
	for joint: int in support_base:
		var base: Transform3D = support_base[joint]
		rig.set_bone_pose_position(joint, base.origin)
		rig.set_bone_pose_rotation(joint, base.basis.get_rotation_quaternion())
	support_base.clear()

func cancel() -> void :
	gather_target = null
	clear_pose()
	action = &""
	seconds = 0.0
	visual_weight = 0.0
	has_contact = false
	transfer = false
	transfer_destination = ""
	previous_action.clear()

func _begin_action(next: StringName) -> void :
	if next == action: return
	if not action.is_empty():
		previous_action = {"action": action, "phase": seconds / float(CLIPS[action][0]), 
			"weight": visual_weight, "elapsed": 0.0, "target": target}
	action = next
	visual_weight = 0.0

func aim(new_action: StringName, at: Vector3, destination: String, window: Vector2, now: float) -> void :
	if not LIVE_GAINS.has(new_action) or not at.is_finite(): return
	if new_action == action and has_contact: return
	if not transfer or new_action != action or destination != transfer_destination:
		_begin_action(new_action)
		seconds = 0.0
		has_contact = false
		transfer_window = window
		transfer_destination = destination
	target = at
	transfer = true


	var clip: Array = CLIPS[action]
	var preview_contact: = float(clip[0]) * (float(clip[2]) - 0.025)
	var progress: = clampf(inverse_lerp(transfer_window.x, transfer_window.y, now), 0.0, 1.0)
	seconds = maxf(seconds, preview_contact * progress)


static func contact_phase(clip_name: StringName) -> float:
	return float(CLIPS[clip_name][2])

func contact(new_action: StringName, at: Vector3, new_strike := false) -> void :
	if not LIVE_GAINS.has(new_action) or not at.is_finite(): return
	if not new_strike and action == new_action and has_contact and seconds < float(CLIPS[action][0]) * float(CLIPS[action][3]): return
	if action == &"rescue" and new_action == &"deposit" and has_contact: return
	var clip: Array = CLIPS[new_action]
	gather_target = null
	_begin_action(new_action)
	target = at
	seconds = float(clip[0]) * contact_phase(new_action)
	has_contact = true
	transfer = false
	contact_marker.emit(new_action, at)

func begin_gather(next: StringName, body: Node3D, at: Vector3) -> void:
	_begin_action(next)
	gather_target = body
	target = at
	seconds = 0.0
	has_contact = false
	transfer = false

func advance_gather(dt: float, strike: Callable) -> void:
	if not is_instance_valid(gather_target):
		cancel()
		return
	var duration: float = CLIPS[action][0]
	var impact_time := duration * contact_phase(action)
	var next := seconds + dt
	if not has_contact and next >= impact_time:
		var impact: Vector3 = strike.call(gather_target)
		if not impact.is_finite():
			cancel()
			return
		# Sample the exact authored pose on the tick that commits the strike.
		target = impact
		seconds = impact_time
		has_contact = true
		contact_marker.emit(action, target)
		return
	seconds = next
	if seconds >= duration:
		cancel()

func advance(dt: float, speed: float, transferring: bool, role: = LEAD) -> void :
	if action.is_empty() or rig == null: return
	var clip: Array = CLIPS[action]
	var duration: float = clip[0]
	var gain: float = LIVE_GAINS[action] * lerpf(1.0, 0.44, smoothstep(0.2, 5.5, speed))
	if transfer and not transferring and not has_contact:
		gain = 0.0
		if visual_weight < 0.005:
			cancel()
			return
	var limit: float = duration if has_contact else duration * maxf(float(clip[1]), float(clip[2]) - 0.025)
	var phase: = seconds / duration
	visual_weight = lerpf(visual_weight, gain, 1.0 - exp(-18.0 * dt))
	pose(select(speed, actor.rotation.y, actor.rotation.y, action, phase, role), visual_weight, target, previous_action)
	if not previous_action.is_empty():
		previous_action.elapsed += dt
		if previous_action.elapsed > 0.105: previous_action.clear()
	if not is_instance_valid(gather_target) and (not transfer or has_contact):
		seconds = minf(seconds + dt, limit)
	if phase >= 1.0:
		action = &""
		visual_weight = 0.0

func _sample(key: StringName, phase: float, at: Vector3) -> Array:
	var path: Array = PATHS[key]
	var spec: Array = CLIPS[key]
	var lo: = int(phase >= float(spec[2]))
	var hi: = lo + 1
	var t: = smoothstep(float(spec[lo + 1]), float(spec[hi + 1]), phase)
	var chest: Vector3 = path[lo][2].lerp(path[hi][2], t)
	if at.is_finite():
		var towards: = actor.to_local(at)
		if Vector2(towards.x, towards.z).length_squared() > 0.04:
			chest.y += clampf(rad_to_deg(atan2(towards.x, towards.z)), -23.0, 23.0) * 0.62
	var shift: Array = BODY_WEIGHT[key]
	var cuff_relax: = 0.0
	if key == &"build":
		cuff_relax = smoothstep(0.16, 0.25, phase) * (1.0 - smoothstep(0.35, 0.45, phase))
	return [path[lo][0].lerp(path[hi][0], t), path[lo][1].lerp(path[hi][1], t), chest, 
		shift[lo].lerp(shift[hi], t), smoothstep(0.0, float(spec[1]), phase) * (1.0 - smoothstep(float(spec[3]), 1.0, phase)), cuff_relax]

func pose(state: Dictionary, weight: = 1.0, at: = Vector3.INF, prior: = {}, fit_pry_hand: = false) -> void :
	if not state.has("phase") or rig == null or weight <= 0.001: return
	var keys: = _sample(state.action, state.phase, at)
	var window: = weight * float(keys[4])
	if not prior.is_empty():
		var fade: = smoothstep(0.0, 0.105, float(prior.elapsed))
		var after: float = float(prior.phase) + float(prior.elapsed) / float(CLIPS[prior.action][0])
		var old: = _sample(prior.action, minf(after, 1.0), prior.target)
		var old_weight: = float(old[4]) * float(prior.weight) * (1.0 - fade)
		window *= fade
		if old_weight + window > 0.001:
			var mix: = window / (old_weight + window)
			for i in 4: keys[i] = old[i].lerp(keys[i], mix)
			keys[5] = lerpf(float(old[5]), float(keys[5]), mix)
		window += old_weight
	if window < 0.001: return
	var crouch: = window * float(state.get("support_weight", 1.0)) * (1.0 - smoothstep(0.15, 1.65, float(state.speed)))
	if crouch > 0.001 and support_motor and support_motor.skeleton == rig and not support_motor.procedural_steps_active:
		support_base = support_motor.support_action(actor.global_basis * Vector3(keys[3]) * crouch)
	var chest: Vector3 = keys[2]
	var axes: = (rig.global_basis.inverse() * actor.global_basis).orthonormalized()
	var turn: = Basis(axes.z, deg_to_rad(chest.z) * window)
	turn *= Basis(axes.y, deg_to_rad(chest.y) * window)
	turn *= Basis(axes.x, deg_to_rad(chest.x) * window)
	_rotate(spine, turn * rig.get_bone_global_pose(spine).basis)
	var glance: = Basis(axes.x, - deg_to_rad(chest.x) * window * 0.52)
	_rotate(neck, glance * rig.get_bone_global_pose(neck).basis)
	# Work and handoff poses keep their authored lean into the strike, but the
	# chest never stoops or twists past the work limits. Clamp before arm IK
	# so the gloves still reach their targets from the corrected shoulders.
	if chest_bone >= 0:
		if not original_rotations.has(chest_bone): original_rotations[chest_bone] = rig.get_bone_pose_rotation(chest_bone)
		for clavicle in clavicle_bones:
			if not original_rotations.has(clavicle): original_rotations[clavicle] = rig.get_bone_pose_rotation(clavicle)
		GaitMotor.limit_chest_attitude(rig, actor, chest_bone, clavicle_bones, GaitMotor.WORK_CHEST_LIMITS)
	# The relaxed Coat A Idle (re-authored Idle arm keys plus the eased rest glove envelope) is the
	# incoming arm pose. Work-action arm IK keeps the incoming twist, so rebase the upper arm and
	# forearm toward the #147 incoming rest by the action window: full-weight work poses then match
	# #147, while partial windows blend from the relaxed Idle. original_rotations keeps the relaxed
	# pose, so clear_pose() restores the relaxed Idle.
	var rebase: = clampf(window, 0.0, 1.0)
	if support_motor and "last_travel_speed" in support_motor:
		rebase *= 1.0 - smoothstep(0.02, 0.30, absf(float(support_motor.last_travel_speed)))
		if ("special" in support_motor and not str(support_motor.special).is_empty()) or ("bridge" in support_motor and bool(support_motor.bridge)):
			rebase = 0.0
	if rebase > 0.0:
		_rebase_work_arms(rebase)
	for side in 2:
		if fit_pry_hand and side == 1: continue
		var wrist: Vector3 = keys[side]
		var cuff_relax: = float(keys[5]) if side == 0 else 0.0
		_pose_arm(arms[side], axes, wrist, 1.0 if side == 0 else -1.0, window, cuff_relax)

func _rotate(joint: int, basis: Basis) -> void :
	if not original_rotations.has(joint):
		original_rotations[joint] = rig.get_bone_pose_rotation(joint)
	var parent: = rig.get_bone_global_pose(rig.get_bone_parent(joint)).basis.orthonormalized()
	rig.set_bone_pose_rotation(joint, (parent.transposed() * basis.orthonormalized()).get_rotation_quaternion())

func _pose_arm(chain: Array, axes: Basis, wrist: Vector3, side: float, weight: float, cuff_relax: = 0.0) -> void :
	var upper: = rig.get_bone_global_pose(chain[0])
	var lower: = rig.get_bone_global_pose(chain[1])
	var hand: = rig.get_bone_global_pose(chain[2])
	var span: = upper.origin.distance_to(lower.origin) + lower.origin.distance_to(hand.origin)
	var desired: = upper.origin + axes * Vector3(wrist.x * side, wrist.y, wrist.z) * span

	var low: = smoothstep(0.24, 0.74, - wrist.y)
	var outside: = axes * Vector3(side, lerpf( - 0.63, - 0.32, low), lerpf( - 0.27, 0.46, low))
	_solve_arm(chain, hand.origin.lerp(desired, weight), outside, weight, axes.x * side)

	var local_grip: = rig.get_bone_pose_rotation(chain[2])
	GloveClearance.solve(rig, actor, chain, lerpf(IDLE_GLOVE_WIDTH, 1.0, clampf(weight, 0.0, 1.0)))
	if cuff_relax > 0.001:
		var fitted_grip: = rig.get_bone_pose_rotation(chain[2])
		rig.set_bone_pose_rotation(chain[2], fitted_grip.slerp(local_grip, cuff_relax))

func grip_tool(tool: Node3D, grips: Array, brace_limit: float, mining: bool, phase: float) -> void :
	var axes: = (rig.global_basis.inverse() * actor.global_basis).orthonormalized()

	var lean: = Basis(axes.x, - 0.35)
	_rotate(spine, lean * rig.get_bone_global_pose(spine).basis)
	_rotate(neck, Basis(axes.x, 0.11) * rig.get_bone_global_pose(neck).basis)
	var hold: = (rig.global_basis.inverse() * tool.global_basis).orthonormalized()
	var wrists: Array[Vector3] = []
	var hand_frames: Array[Basis] = []
	for side in 2:
		var sign_x: = 1.0 if side == 0 else -1.0
		var palm: = rig.to_local(tool.to_global(grips[side]))
		var shoulder: = rig.get_bone_global_pose(arms[side][0]).origin
		var across: = - sign_x * hold.y
		var fingers: = (palm - shoulder).slide(across).normalized()

		var roll_during_cut: = smoothstep(0.32, 0.4, phase) * (1.0 - smoothstep(0.66, 0.75, phase))
		var wrist_roll: = 0.58
		if side == 1:
			wrist_roll = 0.89 if mining else - 0.9 + 0.7 * roll_during_cut
		fingers = fingers.rotated(across, wrist_roll)
		var frame: = Basis(across, fingers, across.cross(fingers))
		wrists.append(palm - frame.y * 0.05)
		hand_frames.append(frame)



	var brace: = Vector3.ZERO
	for pass_ in 3:
		for side in 2:
			var chain: Array = arms[side]
			var upper: = rig.get_bone_global_pose(chain[0]).origin
			var forearm: = rig.get_bone_global_pose(chain[1]).origin
			var hand: = rig.get_bone_global_pose(chain[2]).origin
			var reach: = upper.distance_to(forearm) + forearm.distance_to(hand) - 0.009
			var needed: = wrists[side] - upper - brace
			brace += needed - needed.limit_length(reach)
	var shift: = (rig.global_basis * brace).limit_length(brace_limit)
	if support_motor and shift.length_squared() > 1e-06:
		shift.y = minf(0.0, shift.y)
		var forward: = actor.global_basis.z.normalized()


		var lean_depth: = clampf(shift.dot(forward) * 0.72, 0.0, 0.125)
		var upper_offset: = forward * lean_depth
		support_base.merge(support_motor.support_action(shift - upper_offset))
		if lean_depth > 0.001:
			original_positions[spine] = rig.get_bone_pose_position(spine)
			var parent: = rig.get_bone_global_pose(rig.get_bone_parent(spine)).basis
			var local: = (rig.global_basis * parent).inverse() * upper_offset
			rig.set_bone_pose_position(spine, original_positions[spine] + local)
	var handle_center: = rig.to_local(tool.to_global((grips[0] + grips[1]) * 0.5))
	var shaft: = (hold * Vector3(grips[1] - grips[0])).normalized()
	for side in 2:
		var chain: Array = arms[side]
		var sign_x: = 1.0 if side == 0 else -1.0
		var upper: = rig.get_bone_global_pose(chain[0]).origin
		var away: = (upper - handle_center).slide(shaft).normalized()
		var bend: = axes * Vector3(sign_x, - 0.74, 0.08) + away * 2.1
		var cuff_turn: = smoothstep(0.48, 0.525, phase) * (1.0 - smoothstep(0.575, 0.62, phase))
		var sleeve_roll: = 0.0
		if mining and side == 1:
			sleeve_roll = - 0.24 * cuff_turn
		elif not mining and side == 0:
			sleeve_roll = - 0.62
		_solve_arm(chain, wrists[side], bend, 1.0, axes.x * sign_x, sleeve_roll)
		_rotate(chain[2], hand_frames[side])

func _solve_arm(chain: Array, wrist: Vector3, elbow_hint: Vector3, weight: float, lateral: Vector3, cuff_roll: = 0.0, fixed_elbow: = false) -> void :
	var upper: = rig.get_bone_global_pose(chain[0])
	var lower: = rig.get_bone_global_pose(chain[1])
	var hand: = rig.get_bone_global_pose(chain[2])
	var a: = upper.origin.distance_to(lower.origin)
	var b: = lower.origin.distance_to(hand.origin)
	if minf(a, b) < 0.001: return
	var span: = a + b
	var travel: = wrist - upper.origin
	var direction: = travel.normalized()
	if direction.is_zero_approx(): return
	var reach: = clampf(travel.length(), absf(a - b) + 0.0001, span - 0.0001)
	var along: = (a * a - b * b + reach * reach) / (2.0 * reach)
	var original_pole: = (lower.origin - upper.origin).slide(direction).normalized()
	var outside: = elbow_hint.slide(direction).normalized()


	var blend: = weight * smoothstep( - 0.95, - 0.3, original_pole.dot(outside))
	var pole: = outside if fixed_elbow else original_pole.lerp(outside, blend).normalized()
	if pole.length_squared() < 0.001: pole = outside
	var center: = upper.origin + direction * along
	var radius: = sqrt(maxf(0.0, a * a - along * along))
	var outward: = lateral.slide(direction)
	if not fixed_elbow and radius * outward.length() > 0.001:
		var opening: = outward.normalized()
		var local: = actor.to_local(rig.to_global(center + pole * radius))



		var flank: = smoothstep(0.43, 0.56, local.y) * (1.0 - smoothstep(0.78, 0.94, local.y))
		var width: = 0.385 - 0.03 * smoothstep(0.24, 0.48, absf(local.z))
		var existing: = pole.dot(opening)
		var gain: = smoothstep(0.02, 0.73, weight) * flank
		var extra: = maxf(0.0, width - absf(local.x)) * gain
		var adjusted: = clampf(existing + extra / (radius * outward.length()), - 0.985, 0.985)
		if adjusted > existing and existing < 0.985:
			var tangent: = pole.slide(opening).normalized()
			if tangent.is_zero_approx(): tangent = direction.cross(opening)
			pole = opening * adjusted + tangent * sqrt(1.0 - adjusted * adjusted)
	var elbow: = center + pole * radius
	var endpoint: = upper.origin + direction * reach
	var shoulder_turn: = Quaternion(upper.origin.direction_to(lower.origin), upper.origin.direction_to(elbow))
	var elbow_turn: = Quaternion(lower.origin.direction_to(hand.origin), elbow.direction_to(endpoint))
	_rotate(chain[0], Basis(shoulder_turn) * upper.basis)
	var cuff: = Basis(elbow_turn) * lower.basis
	if not is_zero_approx(cuff_roll):
		cuff = Basis(elbow.direction_to(endpoint), cuff_roll) * cuff
	_rotate(chain[1], cuff)
	_rotate(chain[2], Basis(elbow_turn) * hand.basis)

func sockets() -> Dictionary:
	var left: = _palm(0)
	var right: = _palm(1)
	var center: = (left + right) * 0.5
	return {"left_hand": left, "right_hand": right, "two_hand": center, "carry": center, 
		"rescue": center, "forward_impact": right}

func _palm(side: int) -> Vector3:
	var wrist: = rig.get_bone_global_pose(arms[side][2])
	return rig.to_global(wrist * Vector3(0.0, 0.05, 0.0))

func fit_pry(tool: Node3D, tip: Vector3, at: Vector3, phase: float, grip_weight: float, fit: Dictionary) -> float:
	var chain: Array = arms[1]
	var grip: Vector3 = fit.grip
	var palm_offset: Vector3 = fit.palm
	var contact_side: Vector2 = fit.contact_side
	var hand: = rig.get_bone_global_pose(chain[2])
	var palm: = rig.to_global(hand * palm_offset)
	var axes: = (rig.global_basis.inverse() * actor.global_basis).orthonormalized()
	var tool_vector: = tip - grip
	var target: = actor.to_local(at)



	var side_rise: = Vector2(target.x + contact_side.x, target.y - contact_side.y).limit_length(tool_vector.length() * 0.9)
	var depth: = sqrt(maxf(0.001, tool_vector.length_squared() - side_rise.length_squared()))
	var strike_palm: = actor.to_global(target - Vector3(side_rise.x, side_rise.y, depth))
	var strike_axis: = (at - strike_palm).normalized()
	strike_axis = _fit_pry_strike(chain, at, strike_axis, tool_vector, fit)
	strike_palm = at - strike_axis * tool_vector.length()
	var ready_palm: = actor.to_global(Vector3( - 0.53, 0.77, 0.26))
	var draw: = smoothstep(0.0, 0.24, phase) * (1.0 - smoothstep(0.78, 1.0, phase))
	var contact: = smoothstep(0.21, 0.59, phase) * (1.0 - smoothstep(0.63, 0.91, phase))


	var rest_grip: = actor.to_global(fit.rest_grip as Vector3)
	var rest_palm: = palm.lerp(rest_grip, grip_weight)
	var guard_lift: = actor.global_basis * Vector3( - 0.07, 0.0, 0.056)
	var target_palm: = rest_palm.lerp(ready_palm + guard_lift, draw).lerp(strike_palm, contact)
	var ready: = (actor.global_basis.z * 0.88 + Vector3.UP * 0.32).normalized()
	var axis: = ready.slerp(strike_axis, contact).normalized()
	var orientation: = _pry_orientation(tool_vector, axis, fit.tool_roll)
	var grasp: = (rig.global_basis.inverse() * orientation * (fit.hand_frame as Basis)).orthonormalized()
	var frame: = hand.basis.orthonormalized().slerp(grasp, grip_weight)
	var elbow_hint: = axes * (fit.elbow as Vector3)
	var wrist_goal: = rig.to_local(target_palm) - frame * palm_offset
	var shoulder_in: = rig.get_bone_pose_rotation(chain[0])
	var elbow_in: = rig.get_bone_pose_rotation(chain[1])
	_solve_arm(chain, wrist_goal, elbow_hint, 1.0, - axes.x, fit.sleeve_roll, true)
	if grip_weight < 1.0:


		rig.set_bone_pose_rotation(chain[0], shoulder_in.slerp(rig.get_bone_pose_rotation(chain[0]), grip_weight))
		rig.set_bone_pose_rotation(chain[1], elbow_in.slerp(rig.get_bone_pose_rotation(chain[1]), grip_weight))
	_rotate(chain[2], frame)
	hand = rig.get_bone_global_pose(chain[2])
	palm = rig.to_global(hand * palm_offset)


	var tool_basis: = orientation * Basis(tool_vector.normalized(), float(fit.get("fork_roll", 0.0)))
	tool.global_transform = Transform3D(tool_basis, palm - tool_basis * grip)
	return tool.to_global(tip).distance_to(at)

func _pry_orientation(tool_vector: Vector3, axis: Vector3, roll: float) -> Basis:
	var heading: = actor.global_basis.orthonormalized()
	var local_axis: = heading.transposed() * axis
	var chord: = tool_vector.normalized()
	return heading * Basis(Quaternion(chord, local_axis)) * Basis(chord, roll)

func _fit_pry_strike(chain: Array, at: Vector3, wanted: Vector3, tool_vector: Vector3, fit: Dictionary) -> Vector3:
	var length: = tool_vector.length()
	var shoulder: = rig.to_global(rig.get_bone_global_pose(chain[0]).origin)
	var elbow: = rig.to_global(rig.get_bone_global_pose(chain[1]).origin)
	var wrist: = rig.to_global(rig.get_bone_global_pose(chain[2]).origin)
	var arm_length: = shoulder.distance_to(elbow) + elbow.distance_to(wrist)
	var palm_offset: Vector3 = fit.palm
	var hand_offset: = rig.global_basis.y.length() * palm_offset.length()
	var grip_up: = (_pry_orientation(tool_vector, wanted, fit.tool_roll) * (fit.hand_frame as Basis)) * palm_offset.normalized()
	var target: = at - wanted * length - grip_up * hand_offset
	if shoulder.distance_to(target) < arm_length - 0.003:
		return wanted


	var center: = at - shoulder
	var distance: = center.length()
	if distance < 0.001: return wanted
	var ideal: = center / distance
	var available: = maxf(0.01, arm_length - hand_offset - 0.008)
	var cosine: = (distance * distance + length * length - available * available) / (2.0 * distance * length)
	var allowed: = acos(clampf(cosine, -1.0, 1.0))
	var angle: = wanted.angle_to(ideal)
	return ideal.slerp(wanted, clampf(allowed / maxf(0.001, angle), 0.0, 1.0)).normalized()

# Local rotation taking the #147 (base) incoming arm rest to the relaxed Idle incoming rest, measured
# in field_opening after rest(): relaxed = old * delta. Right-multiplied, so it is the bone's own twist.
const OLD_REST_ARM_DELTA: = [
	[Quaternion(-0.064487191, -0.016102659, -0.084588860, 0.994196576), Quaternion(-0.136333975, 0.002922164, -0.116639757, 0.983768100)],
	[Quaternion(-0.106268781, 0.016239901, 0.081262055, 0.990878242), Quaternion(-0.095394507, 0.004968371, 0.096680030, 0.990721038)],
]
func _rebase_work_arms(amount: float) -> void :
	for side in 2:
		for j in 2:
			var joint: int = arms[side][j]
			if not original_rotations.has(joint):
				original_rotations[joint] = rig.get_bone_pose_rotation(joint)
			var undo: Quaternion = Quaternion.IDENTITY.slerp((OLD_REST_ARM_DELTA[side][j] as Quaternion).inverse(), amount)
			rig.set_bone_pose_rotation(joint, (rig.get_bone_pose_rotation(joint) * undo).normalized())
