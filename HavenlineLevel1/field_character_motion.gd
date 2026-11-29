extends RefCounted
## Character 1 upper-body actions over the grounded field gait. Actor-local +Z
## is forward. The caller owns movement, actions, collision, and every receipt.
const MODEL_SHA256 := "5f035024f31d1a9f6beb60dc0dba8dd3ccfd2a0a4dfc262035d2a15656bacb69"
const GloveClearance = preload("res://field_glove_clearance.gd")
const LEAD := &"player_lead"
const COMPANION := &"core_human_companion"
# Span, anticipation, contact, follow-through, socket. Every span is in seconds;
# the following beats are fractions of that span. Paths below share these beats.
const CLIPS := {
	&"chop": [.88, .30, .55, .72, &"two_hand"],
	&"mine": [.94, .34, .58, .74, &"two_hand"],
	&"dismantle": [1.16, .29, .60, .78, &"right_hand"],
	&"deposit": [.68, .25, .56, .69, &"carry"],
	&"build": [.78, .30, .57, .71, &"right_hand"],
	&"repair": [.76, .28, .54, .72, &"left_hand"],
	&"rescue": [1.06, .32, .62, .82, &"rescue"],
	&"service": [.72, .26, .58, .76, &"right_hand"],
	&"attack_contact": [.78, .24, .48, .64, &"forward_impact"],
}
# Each pose is [left wrist, right wrist, chest pitch/yaw/roll in degrees].
# Wrist coordinates are measured from their shoulder in arm lengths. Positive
# X is outward for either arm, positive Y raises the hand, positive Z reaches.
const PATHS := {
	&"chop": [
		[Vector3(-.13,.03,.84), Vector3(.39,.25,.76), Vector3(-6,-14,-5)],
		[Vector3(.25,-.57,.75), Vector3(-.12,-.38,.88), Vector3(16,8,5)],
		[Vector3(.26,-.70,.60), Vector3(-.04,-.54,.79), Vector3(19,12,7)],
	],
	&"mine": [
		[Vector3(.26,.21,.78), Vector3(.30,.29,.78), Vector3(-10,-4,-2)],
		[Vector3(.17,-.69,.64), Vector3(.19,-.66,.69), Vector3(24,2,2)],
		[Vector3(.19,-.73,.60), Vector3(.21,-.68,.66), Vector3(22,4,3)],
	],
	&"dismantle": [
		[Vector3(-.10,-.51,.70), Vector3(.35,-.62,.58), Vector3(7,-8,0)],
		[Vector3(-.08,-.48,.79), Vector3(.12,-.42,.88), Vector3(16,8,3)],
		[Vector3(-.08,-.56,.67), Vector3(.55,-.35,.41), Vector3(2,-18,-8)],
	],
	&"deposit": [
		[Vector3(.23,-.58,.66), Vector3(.22,-.58,.67), Vector3(4,0,0)],
		[Vector3(.07,-.32,.87), Vector3(.10,-.34,.89), Vector3(12,2,0)],
		[Vector3(.16,-.40,.80), Vector3(.16,-.40,.80), Vector3(8,2,0)],
	],
	&"build": [
		[Vector3(.10,-.83,.38), Vector3(.21,.28,.64), Vector3(-2,-10,-4)],
		[Vector3(.21,-.75,.46), Vector3(.08,-.50,.80), Vector3(15,7,3)],
		[Vector3(.20,-.79,.47), Vector3(.10,-.52,.66), Vector3(8,8,3)],
	],
	&"repair": [
		[Vector3(.29,-.56,.57), Vector3(.34,-.78,.38), Vector3(4,13,2)],
		[Vector3(-.17,-.26,.85), Vector3(.33,-.75,.48), Vector3(9,-10,-4)],
		[Vector3(-.11,-.33,.76), Vector3(.38,-.78,.42), Vector3(7,-4,-2)],
	],
	&"rescue": [
		[Vector3(.17,-.75,.54), Vector3(.19,-.78,.51), Vector3(20,0,0)],
		[Vector3(.13,-.61,.75), Vector3(.20,-.64,.73), Vector3(24,4,1)],
		[Vector3(.04,-.27,.84), Vector3(.08,-.30,.85), Vector3(8,4,1)],
	],
	&"service": [
		[Vector3(.17,-.79,.34), Vector3(.17,-.52,.68), Vector3(2,-6,-3)],
		[Vector3(.14,-.68,.52), Vector3(.14,-.22,.91), Vector3(8,10,3)],
		[Vector3(.15,-.70,.49), Vector3(.14,-.33,.85), Vector3(6,8,2)],
	],
	&"attack_contact": [
		[Vector3(.08,-.42,.70), Vector3(.42,-.35,.68), Vector3(-5,-21,-7)],
		[Vector3(-.04,-.54,.69), Vector3(.31,-.25,.89), Vector3(11,20,9)],
		[Vector3(.00,-.55,.63), Vector3(.06,-.44,.83), Vector3(10,22,10)],
	],
}
const BODY_WEIGHT := {
	&"chop": [Vector3(-.036,-.017,-.026), Vector3(.033,-.034,.029), Vector3(.048,-.046,.035)],
	&"mine": [Vector3(-.011,-.014,-.026), Vector3(.008,-.086,.030), Vector3(.012,-.069,.031)],
	&"dismantle": [Vector3(.022,-.032,.014), Vector3(.016,-.051,.033), Vector3(-.040,-.032,-.015)],
	&"deposit": [Vector3(0.,-.023,-.009), Vector3(0.,-.019,.025), Vector3(0.,-.015,.016)],
	&"build": [Vector3(-.022,-.009,-.014), Vector3(-.013,-.039,.029), Vector3(-.010,-.031,.017)],
	&"repair": [Vector3(.015,-.024,.006), Vector3(.030,-.029,.026), Vector3(.024,-.020,.012)],
	&"rescue": [Vector3(0.,-.084,-.025), Vector3(0.,-.118,.021), Vector3(0.,-.046,.012)],
	&"service": [Vector3(-.014,-.011,.008), Vector3(-.016,-.012,.025), Vector3(-.009,-.008,.012)],
	&"attack_contact": [Vector3(-.045,-.023,-.015), Vector3(-.024,-.032,.040), Vector3(.034,-.026,.029)],
}
const LIVE_GAINS := {
	&"chop": .38, &"mine": .42, &"attack_contact": .34,
	&"dismantle": .80, &"deposit": .82, &"build": .83, &"repair": .85,
	&"rescue": .88, &"service": .85,
}

var actor: Node3D
var rig: Skeleton3D
var support_motor: RefCounted
var support_base: Dictionary = {}
var spine := -1
var neck := -1
var arms: Array = []
var original_rotations: Dictionary = {}
var original_positions: Dictionary = {}
var action: StringName = &""
var seconds := 0.0
var visual_weight := 0.0
var has_contact := false
var target := Vector3.INF
var transfer := false
var previous_action := {}

func bind(body: Node3D, model: Node3D, motor: RefCounted) -> bool:
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.size() != 1:
		return false
	actor = body
	rig = found[0]
	support_motor = motor
	spine = rig.find_bone("Spine")
	neck = rig.find_bone("Neck")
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
		return {"action": context, "phase": clampf(progress, 0., 1.), "contact": clip[2], "socket": clip[4], "speed": speed}
	var rotation := angle_difference(facing, requested_facing)
	var degrees := absf(rad_to_deg(rotation))
	var gait := &"idle" if speed < .08 else (&"walk" if speed < 1.85 else &"run")
	return {"action": gait, "turn": 0 if degrees < 12. else (30 if degrees < 60. else (90 if degrees < 135. else 180)), "side": signf(rotation)}

func clear_pose() -> void:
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

func cancel() -> void:
	clear_pose()
	action = &""
	seconds = 0.
	visual_weight = 0.
	has_contact = false
	transfer = false
	previous_action.clear()

func _begin_action(next: StringName) -> void:
	if next == action: return
	if not action.is_empty():
		previous_action = {"action": action, "phase": seconds / float(CLIPS[action][0]),
			"weight": visual_weight, "elapsed": 0., "target": target}
	action = next
	visual_weight = 0.

func aim(new_action: StringName, at: Vector3, continuous_transfer := false) -> void:
	if not LIVE_GAINS.has(new_action) or not at.is_finite(): return
	if new_action == action and has_contact and seconds < float(CLIPS[action][0]) * float(CLIPS[action][3]): return
	if new_action != action:
		_begin_action(new_action)
		seconds = 0.
		has_contact = false
	target = at
	transfer = continuous_transfer

# Gameplay acknowledges the beat. This function never dispatches a gameplay event.
func contact(new_action: StringName, at: Vector3) -> void:
	if not LIVE_GAINS.has(new_action) or not at.is_finite(): return
	if action == new_action and has_contact and seconds < float(CLIPS[action][0]) * float(CLIPS[action][3]): return
	if action == &"rescue" and new_action == &"deposit" and has_contact: return
	var clip: Array = CLIPS[new_action]
	_begin_action(new_action)
	target = at
	seconds = float(clip[0]) * float(clip[2])
	has_contact = true
	transfer = false

func advance(dt: float, speed: float, transferring: bool, role := LEAD) -> void:
	if action.is_empty() or rig == null: return
	var clip: Array = CLIPS[action]
	var duration: float = clip[0]
	var gain: float = LIVE_GAINS[action] * lerpf(1., .44, smoothstep(.2, 5.5, speed))
	if transfer and not transferring and not has_contact:
		gain = 0.
		if visual_weight < .005:
			cancel()
			return
	var limit: float = duration if has_contact else duration * maxf(float(clip[1]), float(clip[2]) - .025)
	var phase := seconds / duration
	visual_weight = lerpf(visual_weight, gain, 1. - exp(-18. * dt))
	pose(select(speed, actor.rotation.y, actor.rotation.y, action, phase, role), visual_weight, target, previous_action)
	if not previous_action.is_empty():
		previous_action.elapsed += dt
		if previous_action.elapsed > .105: previous_action.clear()
	seconds = minf(seconds + dt, limit)
	if phase >= 1.:
		action = &""
		visual_weight = 0.

func _sample(key: StringName, phase: float, at: Vector3) -> Array:
	var path: Array = PATHS[key]
	var spec: Array = CLIPS[key]
	var lo := int(phase >= float(spec[2]))
	var hi := lo + 1
	var t := smoothstep(float(spec[lo + 1]), float(spec[hi + 1]), phase)
	var chest: Vector3 = path[lo][2].lerp(path[hi][2], t)
	if at.is_finite():
		var towards := actor.to_local(at)
		if Vector2(towards.x, towards.z).length_squared() > .04:
			chest.y += clampf(rad_to_deg(atan2(towards.x, towards.z)), -23., 23.) * .62
	var shift: Array = BODY_WEIGHT[key]
	var cuff_relax := 0.
	if key == &"build":
		cuff_relax = smoothstep(.16, .25, phase) * (1. - smoothstep(.35, .45, phase))
	return [path[lo][0].lerp(path[hi][0],t), path[lo][1].lerp(path[hi][1],t), chest,
		shift[lo].lerp(shift[hi],t), smoothstep(0., float(spec[1]), phase) * (1. - smoothstep(float(spec[3]), 1., phase)), cuff_relax]

func pose(state: Dictionary, weight := 1., at := Vector3.INF, prior := {}, fit_pry_hand := false) -> void:
	if not state.has("phase") or rig == null or weight <= .001: return
	var keys := _sample(state.action, state.phase, at)
	var window := weight * float(keys[4])
	if not prior.is_empty():
		var fade := smoothstep(0., .105, float(prior.elapsed))
		var after: float = float(prior.phase) + float(prior.elapsed) / float(CLIPS[prior.action][0])
		var old := _sample(prior.action, minf(after, 1.), prior.target)
		var old_weight := float(old[4]) * float(prior.weight) * (1. - fade)
		window *= fade
		if old_weight + window > .001:
			var mix := window / (old_weight + window)
			for i in 4: keys[i] = old[i].lerp(keys[i], mix)
			keys[5] = lerpf(float(old[5]), float(keys[5]), mix)
		window += old_weight
	if window < .001: return
	var crouch := window * float(state.get("support_weight", 1.0)) * (1. - smoothstep(.15, 1.65, float(state.speed)))
	if crouch > .001 and support_motor and support_motor.skeleton == rig and not support_motor.procedural_steps_active:
		support_base = support_motor.support_action(actor.global_basis * Vector3(keys[3]) * crouch)
	var chest: Vector3 = keys[2]
	var axes := (rig.global_basis.inverse() * actor.global_basis).orthonormalized()
	var turn := Basis(axes.z, deg_to_rad(chest.z) * window)
	turn *= Basis(axes.y, deg_to_rad(chest.y) * window)
	turn *= Basis(axes.x, deg_to_rad(chest.x) * window)
	_rotate(spine, turn * rig.get_bone_global_pose(spine).basis)
	var glance := Basis(axes.x, -deg_to_rad(chest.x) * window * .52)
	_rotate(neck, glance * rig.get_bone_global_pose(neck).basis)
	for side in 2:
		if fit_pry_hand and side == 1: continue
		var wrist: Vector3 = keys[side]
		var cuff_relax := float(keys[5]) if side == 0 else 0.
		_pose_arm(arms[side], axes, wrist, 1. if side == 0 else -1., window, cuff_relax)

func _rotate(joint: int, basis: Basis) -> void:
	if not original_rotations.has(joint):
		original_rotations[joint] = rig.get_bone_pose_rotation(joint)
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(joint)).basis.orthonormalized()
	rig.set_bone_pose_rotation(joint, (parent.transposed() * basis.orthonormalized()).get_rotation_quaternion())

func _pose_arm(chain: Array, axes: Basis, wrist: Vector3, side: float, weight: float, cuff_relax := 0.) -> void:
	var upper := rig.get_bone_global_pose(chain[0])
	var lower := rig.get_bone_global_pose(chain[1])
	var hand := rig.get_bone_global_pose(chain[2])
	var span := upper.origin.distance_to(lower.origin) + lower.origin.distance_to(hand.origin)
	var desired := upper.origin + axes * Vector3(wrist.x * side, wrist.y, wrist.z) * span
	# Low work passes the belt with the elbow in front of the coat's flank.
	var low := smoothstep(.24, .74, -wrist.y)
	var outside := axes * Vector3(side, lerpf(-.63, -.32, low), lerpf(-.27, .46, low))
	_solve_arm(chain, hand.origin.lerp(desired, weight), outside, weight, axes.x * side)
	# Keep the relaxed wrist aligned when clearance opens the build sleeve.
	var local_grip := rig.get_bone_pose_rotation(chain[2])
	GloveClearance.solve(rig, actor, chain)
	if cuff_relax > .001:
		var fitted_grip := rig.get_bone_pose_rotation(chain[2])
		rig.set_bone_pose_rotation(chain[2], fitted_grip.slerp(local_grip, cuff_relax))

func grip_tool(tool: Node3D, grips: Array, brace_limit: float, mining: bool, phase: float) -> void:
	var axes := (rig.global_basis.inverse() * actor.global_basis).orthonormalized()
	# Keep the head and hood back while the shoulders feed the shaft forward.
	var lean := Basis(axes.x, -.35)
	_rotate(spine, lean * rig.get_bone_global_pose(spine).basis)
	_rotate(neck, Basis(axes.x, .11) * rig.get_bone_global_pose(neck).basis)
	var hold := (rig.global_basis.inverse() * tool.global_basis).orthonormalized()
	var wrists: Array[Vector3] = []
	var hand_frames: Array[Basis] = []
	for side in 2:
		var sign_x := 1. if side == 0 else -1.
		var palm := rig.to_local(tool.to_global(grips[side]))
		var shoulder := rig.get_bone_global_pose(arms[side][0]).origin
		var across := -sign_x * hold.y
		var fingers := (palm - shoulder).slide(across).normalized()
		# Cross the wrist around the shaft rather than send the cuff along it.
		var roll_during_cut := smoothstep(.32, .40, phase) * (1. - smoothstep(.66, .75, phase))
		var wrist_roll := .58
		if side == 1:
			wrist_roll = .89 if mining else -.90 + .70 * roll_during_cut
		fingers = fingers.rotated(across, wrist_roll)
		var frame := Basis(across, fingers, across.cross(fingers))
		wrists.append(palm - frame.y * .05)
		hand_frames.append(frame)
	# The same world-space contact path serves both human rigs. Fit Character
	# 1's stance toward the shaft wherever its arm would otherwise overreach.
	# The grounded hip solver preserves both boots and their cuffs.
	var brace := Vector3.ZERO
	for pass_ in 3:
		for side in 2:
			var chain: Array = arms[side]
			var upper := rig.get_bone_global_pose(chain[0]).origin
			var forearm := rig.get_bone_global_pose(chain[1]).origin
			var hand := rig.get_bone_global_pose(chain[2]).origin
			var reach := upper.distance_to(forearm) + forearm.distance_to(hand) - .009
			var needed := wrists[side] - upper - brace
			brace += needed - needed.limit_length(reach)
	var shift := (rig.global_basis * brace).limit_length(brace_limit)
	if support_motor and shift.length_squared() > .000001:
		shift.y = minf(0., shift.y)
		var forward := actor.global_basis.z.normalized()
		# Reach with the shoulders over a braced waist. Pulling the whole
		# body forward traps the back end of the shaft against the belt.
		var lean_depth := clampf(shift.dot(forward) * .72, 0., .125)
		var upper_offset := forward * lean_depth
		support_base.merge(support_motor.support_action(shift - upper_offset))
		if lean_depth > .001:
			original_positions[spine] = rig.get_bone_pose_position(spine)
			var parent := rig.get_bone_global_pose(rig.get_bone_parent(spine)).basis
			var local := (rig.global_basis * parent).inverse() * upper_offset
			rig.set_bone_pose_position(spine, original_positions[spine] + local)
	var handle_center := rig.to_local(tool.to_global((grips[0] + grips[1]) * .5))
	var shaft := (hold * Vector3(grips[1] - grips[0])).normalized()
	for side in 2:
		var chain: Array = arms[side]
		var sign_x := 1. if side == 0 else -1.
		var upper := rig.get_bone_global_pose(chain[0]).origin
		var away := (upper - handle_center).slide(shaft).normalized()
		var bend := axes * Vector3(sign_x, -.74, .08) + away * 2.1
		var cuff_turn := smoothstep(.48, .525, phase) * (1. - smoothstep(.575, .62, phase))
		var sleeve_roll := 0.
		if mining and side == 1:
			sleeve_roll = -.24 * cuff_turn
		elif not mining and side == 0:
			sleeve_roll = -.62
		_solve_arm(chain, wrists[side], bend, 1., axes.x * sign_x, sleeve_roll)
		_rotate(chain[2], hand_frames[side])

func _solve_arm(chain: Array, wrist: Vector3, elbow_hint: Vector3, weight: float, lateral: Vector3, cuff_roll := 0., fixed_elbow := false) -> void:
	var upper := rig.get_bone_global_pose(chain[0])
	var lower := rig.get_bone_global_pose(chain[1])
	var hand := rig.get_bone_global_pose(chain[2])
	var a := upper.origin.distance_to(lower.origin)
	var b := lower.origin.distance_to(hand.origin)
	if minf(a, b) < .001: return
	var span := a + b
	var travel := wrist - upper.origin
	var direction := travel.normalized()
	if direction.is_zero_approx(): return
	var reach := clampf(travel.length(), absf(a - b) + .0001, span - .0001)
	var along := (a * a - b * b + reach * reach) / (2. * reach)
	var original_pole := (lower.origin - upper.origin).slide(direction).normalized()
	var outside := elbow_hint.slide(direction).normalized()
	# A linear pole blend can cross zero and flip the mitten through the coat.
	# Keep the authored elbow on the same side of its bend plane through entry.
	var blend := weight * smoothstep(-.95, -.30, original_pole.dot(outside))
	var pole := outside if fixed_elbow else original_pole.lerp(outside, blend).normalized()
	if pole.length_squared() < .001: pole = outside
	var center := upper.origin + direction * along
	var radius := sqrt(maxf(0., a * a - along * along))
	var outward := lateral.slide(direction)
	if not fixed_elbow and radius * outward.length() > .001:
		var opening := outward.normalized()
		var local := actor.to_local(rig.to_global(center + pole * radius))
		# An elbow can follow a forward hand yet pinch into the belt with its
		# inner sleeve. Keep the bony center outside the flanks, fading toward
		# the shoulder where the coat pieces are sewn together.
		var flank := smoothstep(.43, .56, local.y) * (1. - smoothstep(.78, .94, local.y))
		var width := .385 - .030 * smoothstep(.24, .48, absf(local.z))
		var existing := pole.dot(opening)
		var gain := smoothstep(.02, .73, weight) * flank
		var extra := maxf(0., width - absf(local.x)) * gain
		var adjusted := clampf(existing + extra / (radius * outward.length()), -.985, .985)
		if adjusted > existing and existing < .985:
			var tangent := pole.slide(opening).normalized()
			if tangent.is_zero_approx(): tangent = direction.cross(opening)
			pole = opening * adjusted + tangent * sqrt(1. - adjusted * adjusted)
	var elbow := center + pole * radius
	var endpoint := upper.origin + direction * reach
	var shoulder_turn := Quaternion(upper.origin.direction_to(lower.origin), upper.origin.direction_to(elbow))
	var elbow_turn := Quaternion(lower.origin.direction_to(hand.origin), elbow.direction_to(endpoint))
	_rotate(chain[0], Basis(shoulder_turn) * upper.basis)
	var cuff := Basis(elbow_turn) * lower.basis
	if not is_zero_approx(cuff_roll):
		cuff = Basis(elbow.direction_to(endpoint), cuff_roll) * cuff
	_rotate(chain[1], cuff)
	_rotate(chain[2], Basis(elbow_turn) * hand.basis)

func sockets() -> Dictionary:
	var left := _palm(0)
	var right := _palm(1)
	var center := (left + right) * .5
	return {"left_hand": left, "right_hand": right, "two_hand": center, "carry": center,
		"rescue": center, "forward_impact": right}

func _palm(side: int) -> Vector3:
	var wrist := rig.get_bone_global_pose(arms[side][2])
	return rig.to_global(wrist * Vector3(0., .050, 0.))

func fit_pry(tool: Node3D, tip: Vector3, at: Vector3, phase: float, grip_weight: float, fit: Dictionary) -> float:
	var chain: Array = arms[1]
	var grip: Vector3 = fit.grip
	var palm_offset: Vector3 = fit.palm
	var contact_side: Vector2 = fit.contact_side
	var hand := rig.get_bone_global_pose(chain[2])
	var palm := rig.to_global(hand * palm_offset)
	var axes := (rig.global_basis.inverse() * actor.global_basis).orthonormalized()
	var tool_vector := tip - grip
	var target := actor.to_local(at)
	# Keep the hand forward and lateral of the coat throughout the wind-up
	# and withdrawal. At impact, solve the shaft geometry from the tip back
	# to a comfortable right-hand point on its reach sphere.
	var side_rise := Vector2(target.x + contact_side.x, target.y - contact_side.y).limit_length(tool_vector.length() * .90)
	var depth := sqrt(maxf(.001, tool_vector.length_squared() - side_rise.length_squared()))
	var strike_palm := actor.to_global(target - Vector3(side_rise.x, side_rise.y, depth))
	var strike_axis := (at - strike_palm).normalized()
	strike_axis = _fit_pry_strike(chain, at, strike_axis, tool_vector, fit)
	strike_palm = at - strike_axis * tool_vector.length()
	var ready_palm := actor.to_global(Vector3(-.53, .77, .26))
	var draw := smoothstep(0., .24, phase) * (1. - smoothstep(.78, 1., phase))
	var contact := smoothstep(.21, .59, phase) * (1. - smoothstep(.63, .91, phase))
	# The held guard has its own fit for each coat, independent of the palm's
	# free locomotion roll. Ease from the animated hand while equipping.
	var rest_grip := actor.to_global(fit.rest_grip as Vector3)
	var rest_palm := palm.lerp(rest_grip, grip_weight)
	var guard_lift := actor.global_basis * Vector3(-.07, 0., .056)
	var target_palm := rest_palm.lerp(ready_palm + guard_lift, draw).lerp(strike_palm, contact)
	var ready := (actor.global_basis.z * .88 + Vector3.UP * .32).normalized()
	var axis := ready.slerp(strike_axis, contact).normalized()
	var orientation := _pry_orientation(tool_vector, axis, fit.tool_roll)
	var grasp := (rig.global_basis.inverse() * orientation * (fit.hand_frame as Basis)).orthonormalized()
	var frame := hand.basis.orthonormalized().slerp(grasp, grip_weight)
	var elbow_hint := axes * (fit.elbow as Vector3)
	var wrist_goal := rig.to_local(target_palm) - frame * palm_offset
	var shoulder_in := rig.get_bone_pose_rotation(chain[0])
	var elbow_in := rig.get_bone_pose_rotation(chain[1])
	_solve_arm(chain, wrist_goal, elbow_hint, 1., -axes.x, fit.sleeve_roll, true)
	if grip_weight < 1.0:
		# Reach the handle from the current sleeve pose during the draw.
		# At full grip the fitted shoulder, elbow and wrist own the tool.
		rig.set_bone_pose_rotation(chain[0], shoulder_in.slerp(rig.get_bone_pose_rotation(chain[0]), grip_weight))
		rig.set_bone_pose_rotation(chain[1], elbow_in.slerp(rig.get_bone_pose_rotation(chain[1]), grip_weight))
	_rotate(chain[2], frame)
	hand = rig.get_bone_global_pose(chain[2])
	palm = rig.to_global(hand * palm_offset)
	# Roll the hooked head and fork about the line joining the grip and tip.
	# Each coat needs its own clearance while the glove keeps its fitted pose.
	var tool_basis := orientation * Basis(tool_vector.normalized(), float(fit.get("fork_roll", 0.0)))
	tool.global_transform = Transform3D(tool_basis, palm - tool_basis * grip)
	return tool.to_global(tip).distance_to(at)

func _pry_orientation(tool_vector: Vector3, axis: Vector3, roll: float) -> Basis:
	var heading := actor.global_basis.orthonormalized()
	var local_axis := heading.transposed() * axis
	var chord := tool_vector.normalized()
	return heading * Basis(Quaternion(chord, local_axis)) * Basis(chord, roll)

func _fit_pry_strike(chain: Array, at: Vector3, wanted: Vector3, tool_vector: Vector3, fit: Dictionary) -> Vector3:
	var length := tool_vector.length()
	var shoulder := rig.to_global(rig.get_bone_global_pose(chain[0]).origin)
	var elbow := rig.to_global(rig.get_bone_global_pose(chain[1]).origin)
	var wrist := rig.to_global(rig.get_bone_global_pose(chain[2]).origin)
	var arm_length := shoulder.distance_to(elbow) + elbow.distance_to(wrist)
	var palm_offset: Vector3 = fit.palm
	var hand_offset := rig.global_basis.y.length() * palm_offset.length()
	var grip_up := (_pry_orientation(tool_vector, wanted, fit.tool_roll) * (fit.hand_frame as Basis)) * palm_offset.normalized()
	var target := at - wanted * length - grip_up * hand_offset
	if shoulder.distance_to(target) < arm_length - .003:
		return wanted
	# The same shaft must remain usable by the shorter alternate player rigs.
	# Limit the strike angle to the intersection of the shaft and arm spheres.
	var center := at - shoulder
	var distance := center.length()
	if distance < .001: return wanted
	var ideal := center / distance
	var available := maxf(.01, arm_length - hand_offset - .008)
	var cosine := (distance * distance + length * length - available * available) / (2. * distance * length)
	var allowed := acos(clampf(cosine, -1., 1.))
	var angle := wanted.angle_to(ideal)
	return ideal.slerp(wanted, clampf(allowed / maxf(.001, angle), 0., 1.)).normalized()
