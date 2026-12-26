extends RefCounted

const PREVIEW_TOP_SPEED := 2.80
const MAX_SPEED := 6.25
const BRAKE_SETTLE_S := 0.04
const BRAKE_RELEASE_S := 0.12
# Run stop: the second boot reaches the stopping point instead of trailing.
const BRAKE_SWING_REACH := 0.58
const BRAKE_SWING_EASE := 4.0
const DEAD_ZONE := 0.035
const MOVING_TURN := 5.9
const PIVOT_TURN := 10.8
const FIELD_PIVOT_RATE := 6.2
const RUN_REDIRECT_RATE := 5.25
const RUN_REDIRECT_MIN_SPEED := 3.2
const RUN_TURN_RAMP_SECONDS := 0.12
const RUN_LEAN_DEGREES := 9.0
var run_redirect_rate := 0.0
var run_redirect_lean := 0.0
const FIELD_LAUNCH_SECONDS := .16

var top_speed := PREVIEW_TOP_SPEED
var acceleration := 8.0
var braking := 11.0
var redirect_rate := 4.45

# Track a sparse grid on both soles from the bound game mesh. The samples move
# with their original skin weights, so a heel strike can roll through to the toe.
var skeleton: Skeleton3D
var bind_transforms: Dictionary = {}
var samples: Array = []
var stance_vertices := PackedInt32Array([-1, -1])
var stance_anchors := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var contact_world: Node3D
var floor_pending := false
var redirecting := false
var turn_beats := 4
var support_step_serial := 0
var procedural_steps_active: bool:
	get:
		return not special.is_empty() or bridge
var lifted: Array[bool] = [false, false]
var travel_speed := 0.0
var previous_command_speed := 0.0
var releasing := false
var leg_chains: Array = []
var boot_cuffs: Array[int] = []

# A grounded redirection starts on one boot. The second boot returns the actor
# to the normal walk or neutral stance without dragging both soles together.
var special := ""
var beat := 0
var beat_time := 0.0
var beat_duration := 0.17
var support := 0
var planted_tread := -1
var planted_at := Vector3.ZERO
var brake_hip_offset := Vector3.ZERO
var field_run_brake := false
var brake_stance := {}
var brake_stance_origin := Vector3.INF
var brake_stance_yaw := 0.0
# Seconds the braked stance has been held with the body stopped. After a
# short settle beat the held legs ease back into the sampled idle pose.
var brake_hold_time := 0.0
var lock_brake_after_settle := false
# The travel torso limit moves the Spine origin. No locomotion clip keys that
# position, so the mixer never restores it and the run offset would persist
# into idle. The brake release eases it back to the rest origin.
var brake_spine_position := Vector3.INF
var spine_position_keyed := -1
var neutral_ankles: Array[Transform3D] = []
var boot_from: Array[Transform3D] = []
var toe_from: Array[Transform3D] = []
var step_targets: Array[Transform3D] = []
var toe_targets: Array[Transform3D] = []
var final_heading := 0.0
var gait_tree: AnimationTree
var desired_touchdown := 0.05
var sampled_scales: Dictionary = {}
var pelvis_index := -1
var spine_index := -1
var chest_index := -1
var neck_index := -1
var field_turn_lean := 0.0
var field_pitch := 0.0
var upper_arms: Array[int] = []
var forearms: Array[int] = []
var glove_chains: Array = []
var field_arm_weight := 0.0
const IDLE_GLOVE_WIDTH := 0.55
const RUN_GLOVE_WIDTH := 0.635
const RUN_ARM_FLOOR_DEGREES := 14.0
const UPPER_SCALE_TOLERANCE := 0.02
# Chest attitude relative to the actor, in degrees: pitch (forward/back),
# yaw (counter-sway twist about the spine) and roll (side bend). Travel keeps
# a light natural yaw counter-sway; pitch and roll stay near upright. Work and
# handoff poses keep the authored lean into a strike, but never a stoop.
const TRAVEL_CHEST_LIMITS := Vector3(3.5, 8.0, 3.5)
# Forward pitch allowance while travelling (degrees). A runner leans slightly
# into the run; qa_field_run_input needs the Neck-Pelvis line ahead of the
# hips (base +1.37 deg). Backward pitch keeps the tight TRAVEL_CHEST_LIMITS.x.
const TRAVEL_FORWARD_PITCH := 8.6
const TRAVEL_LEAN_FULL_SPEED := 3.2
const RUN_TORSO_FORWARD := 1.0
const RUN_TORSO_FORWARD_DEG := 7.4
const WORK_CHEST_LIMITS := Vector3(6.0, 14.0, 4.0)
# Share of the remaining chest pitch and roll that the clavicles take back,
# so the shoulder line stays level and the collar does not hunch forward.
const CLAVICLE_COMPENSATION := 0.55
var clavicles: Array[int] = []
var last_chest_attitude := Vector3.ZERO
var scale_recoveries := 0
var guarded_upper_bones: Array[int] = []
var arm_pose_owners: Array[WeakRef] = []
func track_work_pose(owner: RefCounted) -> void:
	for i in range(arm_pose_owners.size() - 1, -1, -1):
		var tracked = arm_pose_owners[i].get_ref()
		if not is_instance_valid(tracked): arm_pose_owners.remove_at(i)
		elif tracked == owner: return
	arm_pose_owners.append(weakref(owner))

# True while a work clip (chop, mine, build...) owns the arms, even on the
# ticks where its pose has been cleared and not yet re-applied: the mixer runs
# between clear_pose and the next advance.
func work_action_active() -> bool:
	for reference in arm_pose_owners:
		var owner = reference.get_ref()
		if not is_instance_valid(owner): continue
		if not owner.original_rotations.is_empty(): return true
		if "visual_weight" in owner and owner.visual_weight > .001: return true
	return false

func work_pose_active() -> bool:
	for reference in arm_pose_owners:
		var owner = reference.get_ref()
		if is_instance_valid(owner) and not owner.original_rotations.is_empty(): return true
	return false
var last_travel_speed := 0.0
var recoil_height_offset := 0.0
var tilting_for_hit := false
var neutral_toes: Array[Transform3D] = []
var leg_tracking := 0.0
var action_elapsed := 0.0
var bridge := false
var bridge_time := 0.0
var bridge_wait := 0.0
var planned_landing := Transform3D.IDENTITY
var landing_time := -.1
var bridge_grounded := false
var bridge_side := 0
var bridge_origin := Transform3D.IDENTITY
var bridge_toe := Transform3D.IDENTITY
var initial_hold := 0.0
var previous_request := false
var field_launch_enabled := false
var launch_remaining := 0.0
var launch_boots: Array[Transform3D] = []
var launch_toes: Array[Transform3D] = []
var launch_support := 0
var ground_grade := Vector2.ZERO


func use_field_run() -> void:
	top_speed = MAX_SPEED
	acceleration = 23.0
	braking = 44.0
	redirect_rate = 8.1


func _boot_world(side: int) -> Transform3D:
	return skeleton.global_transform * skeleton.get_bone_global_pose(leg_chains[side][2])


func _toe_relative(side: int) -> Transform3D:
	return (
		skeleton.get_bone_global_pose(leg_chains[side][2]).affine_inverse()
		* skeleton.get_bone_global_pose(leg_chains[side][3])
	)


func _prepare_steps(mode: String, heading: float) -> void:
	lock_brake_after_settle = false
	if not brake_stance.is_empty():
		_clear_brake_stance()
	if mode == "brake" and special != "brake":
		brake_hip_offset = Vector3.ZERO
		field_run_brake = top_speed == MAX_SPEED and last_travel_speed >= RUN_REDIRECT_MIN_SPEED and ground_grade.is_zero_approx()
	launch_remaining = 0.0
	action_elapsed = 0.0 if not procedural_steps_active else .08
	bridge = false
	releasing = false
	special = mode
	beat = 0
	beat_time = 0.0
	initial_hold = .035 if mode == "pivot" else 0.0
	final_heading = heading
	boot_from = [_boot_world(0), _boot_world(1)]
	toe_from = [_toe_relative(0), _toe_relative(1)]
	var forward := Vector3(sin(heading), 0, cos(heading))
	if mode in ["brake", "turn", "change_pace"]:
		if mode in ["turn", "change_pace"] and contact_world.actor.velocity.length() > .2:
			forward = contact_world.actor.velocity.normalized()
		support = int(forward.dot(boot_from[1].origin - boot_from[0].origin) > 0)
		var boot_heights := _heights()
		if absf(boot_heights.x - boot_heights.y) > .012:
			support = int(boot_heights.y < boot_heights.x)
		beat_duration = .155 if mode in ["brake", "change_pace"] else .175
		if mode in ["turn", "change_pace"]:
			var support_lead: float = (
				(boot_from[support].origin - contact_world.actor.global_position).dot(forward)
			)
			beat_duration = clampf(.12 + support_lead * .32, .075, .175)
	else:
		var rotation: float = angle_difference(contact_world.actor.rotation.y, heading)
		support = int(rotation > 0)
		beat_duration = .16
	if mode == "brake" and field_run_brake:
		beat_duration = .17
	if mode == "turn":
		turn_beats = clampi(
			ceili(absf(angle_difference(contact_world.actor.rotation.y, heading)) / deg_to_rad(50)),
			2,
			4
		)
	var landing_side := support if mode != "turn" or turn_beats % 2 == 0 else 1 - support
	desired_touchdown = .555 if landing_side == 1 else .055
	var heights := _heights()
	for side in 2:
		lifted[side] = heights[side] > contact_world.actor.global_position.y + .025
	_brief_targets()


func _remember_support_tread() -> void:
	planted_tread = -1
	if top_speed != MAX_SPEED:
		return
	var points := _contacts()
	for i in points.size():
		if int(Vector3(samples[i][0]).x < 0) != support:
			continue
		if planted_tread == -1 or points[i].y < points[planted_tread].y:
			planted_tread = i
	if planted_tread >= 0:
		planted_at = points[planted_tread]


func _hold_support_tread(side: int) -> void:
	if planted_tread < 0:
		return
	# A winter boot can pivot on the snow. An ankle hinge above the tread
	# would otherwise sweep the entire sole across the floor as the hip turns.
	var tread := _tread_point(planted_tread)
	var drift := (planted_at - tread).slide(Vector3.UP)
	if drift.length_squared() < .00000025:
		return
	var ankle := _boot_world(side)
	ankle.origin += drift.limit_length(.16)
	_place_boot(side, ankle, _toe_relative(side), special == "brake" and field_run_brake)


func _brief_targets() -> void:
	_remember_support_tread()
	var body: CharacterBody3D = contact_world.actor
	var endpoint := body.global_transform
	var speed := body.velocity.slide(Vector3.UP).length()
	var travel := (
		speed * speed / (2.0 * braking) if special == "brake" else minf(.11, speed * beat_duration)
	)
	var facing := Vector3(sin(final_heading), 0, cos(final_heading))
	endpoint.basis = Basis(Vector3.UP, final_heading)
	endpoint.origin += facing * travel
	if special == "change_pace":
		var forecast := speed
		endpoint.origin = body.global_position
		for tick in ceili(60 * (beat_duration + .155 * .45)):
			forecast = move_toward(
				forecast, travel_speed, (acceleration if travel_speed > forecast else braking) / 60.
			)
			endpoint.origin += facing * forecast / 60.
	if special == "pivot":
		var yaw := rotate_toward(body.rotation.y, final_heading, FIELD_PIVOT_RATE * beat_duration * 1.35)
		endpoint.basis = Basis(Vector3.UP, yaw)
	if special == "turn":
		var yaw := body.rotation.y
		var predicted_speed := speed
		endpoint.origin = body.global_position
		for tick in ceili(60 * (beat_duration + .175 * .45)):
			var turn_speed := redirect_rate
			yaw = rotate_toward(yaw, final_heading, turn_speed / 60.)
			var direction := Vector3(sin(yaw), 0, cos(yaw))
			var desired := (
				travel_speed * lerpf(.38, 1.0, smoothstep(-.45, .85, direction.dot(facing)))
			)
			predicted_speed = move_toward(
				predicted_speed,
				desired,
				(acceleration if desired > predicted_speed else braking) / 60.
			)
			endpoint.origin += direction * predicted_speed / 60.
		endpoint.basis = Basis(Vector3.UP, yaw)
	step_targets.clear()
	toe_targets = neutral_toes.duplicate()
	for side in 2:
		step_targets.append(endpoint * neutral_ankles[side])


func _heights(on_grade := true) -> Vector2:
	var h := Vector2(INF, INF)
	var points := _contacts()
	var origin: Vector3 = contact_world.actor.global_position
	var grade := ground_grade if on_grade else Vector2.ZERO
	for i in points.size():
		var side := int(Vector3(samples[i][0]).x < 0)
		var delta := points[i] - origin
		h[side] = minf(h[side], points[i].y - grade.dot(Vector2(delta.x, delta.z)))
	return h


func _orient_planted_leg(side: int, shin: Transform3D, boot: Transform3D) -> Transform3D:
	var weight := 0.0
	if special == "pivot" and side == support:
		var progress := clampf(beat_time / beat_duration, 0.0, 1.0)
		weight = smoothstep(0.0, .23, progress) * (1.0 - smoothstep(.69, 1.0, progress))
	elif bridge and side == bridge_side:
		weight = 1.0 - smoothstep(0.0, maxf(.06, landing_time * .75), bridge_time)
	if weight <= .001:
		return shin
	# The hip leads the turn as the pressure stays on one boot. Share the
	# rotation along the femur and tibia, then ease it off before toe-off.
	var axis := shin.origin.direction_to(boot.origin)
	var leg_right := shin.basis.x.slide(axis).normalized()
	var aimed_right := boot.basis.x.slide(axis).normalized()
	if leg_right.is_zero_approx() or aimed_right.is_zero_approx():
		return shin
	var angle := leg_right.signed_angle_to(aimed_right, axis) * weight
	var chain: Array = leg_chains[side]
	var thigh := skeleton.get_bone_global_pose(chain[0])
	var femur := thigh.origin.direction_to(shin.origin)
	thigh.basis = Basis(femur, clampf(angle, -.88, .88)) * thigh.basis
	shin.basis = Basis(axis, clampf(angle, -1.04, 1.04)) * shin.basis
	skeleton.set_bone_global_pose(chain[0], thigh)
	skeleton.set_bone_global_pose(chain[1], shin)
	return shin


func _place_boot(side: int, target: Transform3D, toe: Transform3D, limit_ankle := true) -> void:
	var current := _boot_world(side)
	_adjust_leg(leg_chains[side], target.origin - current.origin, 0.0, target.basis * toe.origin)
	var boot := skeleton.get_bone_global_pose(leg_chains[side][2])
	boot.basis = skeleton.global_basis.inverse() * target.basis
	if top_speed == MAX_SPEED and limit_ankle:
		# A planted winter boot can roll onto the heel or toe. Preserve the
		# FieldRun ankle envelope as the hips pass over it during a fast turn.
		var shin := skeleton.get_bone_global_pose(leg_chains[side][1])
		shin = _orient_planted_leg(side, shin, boot)
		var relative := shin.basis.inverse() * boot.basis
		var angles := relative.orthonormalized().get_euler(EULER_ORDER_ZYX)
		# Measure the hinge on the arc centered on the neutral winter boot.
		# A quaternion decomposed at ±180° must retain the same end stop.
		var neutral_pitch := deg_to_rad(-81.)
		var pitch := neutral_pitch + angle_difference(neutral_pitch, angles.x)
		# Leave room for the loaded brake boot's final scale restore.
		var heel_limit := -120.0 if special == "brake" and field_run_brake else -124.0
		angles.x = clampf(pitch, deg_to_rad(heel_limit), deg_to_rad(-38.0))
		angles.y = clampf(angles.y, deg_to_rad(-8.), deg_to_rad(8.))
		angles.z = clampf(angles.z, deg_to_rad(-10.), deg_to_rad(10.))
		boot.basis = shin.basis * Basis.from_euler(angles, EULER_ORDER_ZYX).scaled_local(relative.get_scale())
	skeleton.set_bone_global_pose(leg_chains[side][2], boot)
	skeleton.set_bone_global_pose(leg_chains[side][3], boot * toe)


func _begin_launch() -> void:
	launch_boots = [_boot_world(0), _boot_world(1)]
	launch_toes = [_toe_relative(0), _toe_relative(1)]
	var ground := _heights()
	launch_support = int(ground.y < ground.x - .001)
	launch_remaining = FIELD_LAUNCH_SECONDS
	contact_world.character_kit.locomotion.match_field_launch(launch_support)

func follow_pivot(boots: Array[Transform3D], toes: Array[Transform3D], heading: float, first: int, step: float) -> void:
	# A route may already own the heading and two stepping beats. Seat this
	# rig against that same plan using its own ankle and toe rest poses.
	var body: Node3D = contact_world.actor
	var finish := Transform3D(Basis(Vector3.UP, heading), body.global_position)
	var support_side := 1 - first if step < 1. else first
	var support_boot := boots[support_side] if step < 1. else finish * neutral_ankles[support_side]
	for side in 2:
		var t := smoothstep(0., 1., clampf(step - (0. if side == first else 1.), 0., 1.))
		var goal := boots[side].interpolate_with(finish * neutral_ankles[side], t)
		goal.origin.y += .077 * sin(PI * t)
		var toe := toes[side].interpolate_with(neutral_toes[side], t)
		_place_boot(side, goal, toe, false)
		var correction := body.global_position.y - _heights()[side]
		if correction > .0008 or (side == support_side and absf(correction) > .0008):
			goal = _boot_world(side)
			goal.origin.y += correction + .0003
			_place_boot(side, goal, toe, false)
	var gap := _heights()[support_side] - body.global_position.y
	var planted := _boot_world(support_side)
	var slip := (planted.origin - support_boot.origin).slide(Vector3.UP)
	if gap > .0015 or slip.length_squared() > .000004:
		var chain: Array = leg_chains[support_side]
		var floor_boot := planted
		var toes_on_floor := _toe_relative(support_side)
		floor_boot.origin -= slip + Vector3.UP * (gap - .00025)
		var hip := skeleton.to_global(skeleton.get_bone_global_pose(chain[0]).origin)
		var knee := skeleton.to_global(skeleton.get_bone_global_pose(chain[1]).origin)
		var reach := hip.distance_to(knee) + knee.distance_to(planted.origin) - .0015
		var beyond := maxf(0., hip.distance_to(floor_boot.origin) - reach)
		if beyond > .001:
			support_action(hip.direction_to(floor_boot.origin) * minf(.12, beyond + .002))
		_place_boot(support_side, floor_boot, toes_on_floor, false)


func _planted_work_shift(offset: Vector3) -> Vector3:
	var local := skeleton.global_basis.inverse() * offset
	var travel := local.length_squared()
	if travel < .0000001: return Vector3.ZERO
	var fraction := 1.0
	for chain: Array in leg_chains:
		var hip := skeleton.get_bone_global_pose(chain[0]).origin
		var knee := skeleton.get_bone_global_pose(chain[1]).origin
		var boot := skeleton.get_bone_global_pose(chain[2]).origin
		var limit := hip.distance_to(knee) + knee.distance_to(boot) - .0012
		var leg := hip - boot
		var along := local.dot(leg)
		var slack := limit * limit - leg.length_squared()
		var discriminant := along * along + travel * slack
		if discriminant < 0.0: return Vector3.ZERO
		# Largest fraction of the requested pelvis shift reachable by this boot.
		fraction = minf(fraction, maxf(0.0, (sqrt(discriminant) - along) / travel))
	return offset * fraction


func support_action(world_offset: Vector3) -> Dictionary:
	# The hips can load or shift between the boots without moving the capsule
	# or dragging either outsole through a standing reach.
	if not brake_stance.is_empty():
		world_offset = _planted_work_shift(world_offset)
		if world_offset.length_squared() < .0000001: return {}
	var boots := [_boot_world(0), _boot_world(1)]
	var toes := [_toe_relative(0), _toe_relative(1)]
	var bones: Array = [pelvis_index] + leg_chains[0] + leg_chains[1]
	var base := {}
	var scales := {}
	var anchored_cuffs := {}
	for joint in boot_cuffs:
		bones.append(joint)
		anchored_cuffs[joint] = skeleton.get_bone_global_pose(joint)
	for joint: int in bones:
		base[joint] = Transform3D(Basis(skeleton.get_bone_pose_rotation(joint)), skeleton.get_bone_pose_position(joint))
		scales[joint] = skeleton.get_bone_pose_scale(joint)
	var pelvis := skeleton.get_bone_global_pose(pelvis_index)
	pelvis.origin += skeleton.global_basis.inverse() * world_offset
	skeleton.set_bone_global_pose(pelvis_index, pelvis)
	for side in 2: _place_boot(side, boots[side], toes[side], false)
	# The trouser hem and fleece are shin children. During a planted crouch
	# they stay with the boot's fit surfaces as the knee moves above them.
	for joint in boot_cuffs: skeleton.set_bone_global_pose(joint, anchored_cuffs[joint])
	for joint: int in bones: skeleton.set_bone_pose_scale(joint, scales[joint])
	return base


func _follow_grade() -> void:
	var normal := Vector3(-ground_grade.x, 1., -ground_grade.y).normalized()
	var pitch := Basis(Quaternion(Vector3.UP, normal))
	var authored := _heights(false)
	var origin: Vector3 = contact_world.actor.global_position
	for side in 2:
		var boot := _boot_world(side)
		var toe := _toe_relative(side)
		boot.basis = pitch * boot.basis
		_place_boot(side, boot, toe, false)
		# Preserve heel/toe roll and flight clearance measured along the route's
		# surface. The terrain owner supplies the elevation of the capsule.
		var wanted := maxf(origin.y + .0002, authored[side])
		boot = _boot_world(side)
		boot.origin.y += wanted - _heights()[side]
		_place_boot(side, boot, toe, false)


func _settle_launch(dt: float) -> void:
	var elapsed := FIELD_LAUNCH_SECONDS - launch_remaining
	for side in 2:
		var authored := _boot_world(side)
		var toe := _toe_relative(side)
		var support_boot := side == launch_support
		# Keep the first loaded outsole fixed while the free leg lifts.
		# Then release the load progressively into the authored stride.
		var release := smoothstep(.045 if support_boot else 0., FIELD_LAUNCH_SECONDS, elapsed)
		var boot := launch_boots[side].interpolate_with(authored, release)
		if not support_boot:
			var swing := smoothstep(0., .067, elapsed) * (1. - smoothstep(.086, FIELD_LAUNCH_SECONDS, elapsed))
			boot.origin.y += .066 * swing
		# Both endpoint rotations come from the original clips. Preserve their
		# world roll during the launch, including the neutral standing cuff.
		var toe_target := launch_toes[side].interpolate_with(toe, release)
		_place_boot(side, boot, toe_target, false)
		var lift: float = contact_world.actor.global_position.y - _heights()[side]
		if lift > .0008:
			boot = _boot_world(side)
			boot.origin.y += lift + .0002
			_place_boot(side, boot, toe_target, false)
	launch_remaining = maxf(0., launch_remaining - dt)


func _play_steps(dt: float) -> void:
	action_elapsed += dt
	leg_tracking = smoothstep(0.0, .075, action_elapsed)
	var swing := 1 - support
	var latest := _boot_world(swing)
	var latest_toe := _toe_relative(swing)
	var finish_run_brake := special == "brake" and field_run_brake and not releasing
	var last_beat := releasing or beat >= (turn_beats - 1 if special == "turn" else 1)
	var t := clampf(beat_time / beat_duration, 0.0, 1.0)
	var u := smoothstep(0.0, 1.0, t)
	if finish_run_brake:
		# Plant the stopping boot early. A slow, centered swing leaves both
		# boots trailing the decelerating body and reads as a forward pitch.
		# Count this tick so the boot already leaves on the first braking frame.
		t = clampf((beat_time + dt) / beat_duration, 0.0, 1.0)
		u = 1.0 - pow(1.0 - t, BRAKE_SWING_EASE)
	if special == "turn":
		# Accelerate into lift-off and brake into touchdown while maintaining
		# an even speed through the airborne middle of the step.
		var ramp := .14
		if t < ramp:
			u = t * t / (2.0 * ramp * (1.0 - ramp))
		elif t > 1.0 - ramp:
			u = 1.0 - (1.0 - t) * (1.0 - t) / (2.0 * ramp * (1.0 - ramp))
		else:
			u = (t - ramp * .5) / (1.0 - ramp)
	var from := boot_from[swing]
	var to := step_targets[swing]
	var pelvis := skeleton.get_bone_global_pose(pelvis_index)
	var pelvis_world := skeleton.to_global(pelvis.origin)
	var toward := (boot_from[support].origin - pelvis_world).slide(Vector3.UP).normalized()
	# Keep the planted ankle reachable as the hips turn over the support leg.
	var thigh_position := skeleton.to_global(
		skeleton.get_bone_global_pose(leg_chains[support][0]).origin
	)
	var knee_position := skeleton.to_global(
		skeleton.get_bone_global_pose(leg_chains[support][1]).origin
	)
	var ankle_position := _boot_world(support).origin
	var target := boot_from[support].origin
	var reach := (
		thigh_position.distance_to(knee_position) + knee_position.distance_to(ankle_position) - .006
	)
	var reach_gap := maxf(0, thigh_position.distance_to(target) - reach)
	var reach_axis := thigh_position.direction_to(target)
	var max_reach_drop := .075 if special == "brake" else .17
	var reach_shift := reach_axis * minf(max_reach_drop, reach_gap)
	if top_speed == MAX_SPEED and special == "brake":
		# On the second braking step the new ankle can already be within reach.
		# Let the loaded hips rise out of the previous crouch over the step.
		brake_hip_offset = brake_hip_offset.move_toward(reach_shift, dt * 1.10)
		var shortfall := reach_shift.dot(reach_axis) - brake_hip_offset.dot(reach_axis)
		if shortfall > 0.0:
			brake_hip_offset += reach_axis * shortfall
		reach_shift = brake_hip_offset
	pelvis.origin += skeleton.global_basis.inverse() * reach_shift
	var transfer := sin(PI * t)
	var drop_scale := .014 if special == "brake" else .045
	pelvis.origin += (
		skeleton.global_basis.inverse() * (toward * .027 - Vector3.UP * drop_scale) * transfer
	)
	skeleton.set_bone_global_pose(pelvis_index, pelvis)
	if last_beat and not (special == "brake" and field_run_brake):
		to = latest
	if finish_run_brake:
		var swing_delta := (to.origin - from.origin).slide(Vector3.UP)
		to.origin = from.origin + swing_delta.limit_length(BRAKE_SWING_REACH) + Vector3.UP * (to.origin.y - from.origin.y)
	var moving := from.interpolate_with(to, u)
	moving.origin.y += (.035 if finish_run_brake else .090) * sin(PI * t)
	var yaw: float = contact_world.actor.rotation.y
	var outward := Vector3(cos(yaw), 0, -sin(yaw)) * (1.0 if swing == 0 else -1.0)
	var spacing: float = (moving.origin - boot_from[support].origin).dot(outward)
	var step_weight := smoothstep(0.0, .30, t)
	if (special == "turn" and last_beat and travel_speed <= 1.7) or finish_run_brake:
		# Release the outward clearance offset as the authored foot lands.
		# Otherwise the first frame after the turn pulls the planted boot sideways.
		step_weight *= 1.0 - smoothstep(.63, 1.0, t)
	moving.origin += outward * maxf(0.0, .28 - spacing) * step_weight
	var support_knee := skeleton.to_global(
		skeleton.get_bone_global_pose(leg_chains[support][1]).origin
	)
	var body_center := skeleton.to_global(pelvis.origin)
	var around_hip: float = (moving.origin - body_center).dot(outward)
	moving.origin += outward * maxf(0.0, .115 - around_hip) * step_weight
	var knee_space: float = (moving.origin - support_knee).dot(outward)
	moving.origin += outward * maxf(0.0, .25 - knee_space) * step_weight
	_place_boot(support, boot_from[support], toe_from[support])
	_place_boot(
		swing,
		moving,
		toe_from[swing].interpolate_with(latest_toe if last_beat else toe_targets[swing], u)
	)
	var h := _heights()[support]
	var correction: float = clampf(contact_world.actor.global_position.y + .001 - h, -.05, .03)
	if absf(correction) > .0015:
		var held := _boot_world(support)
		held.origin.y += correction
		_place_boot(support, held, toe_from[support])
	_hold_support_tread(support)
	# A newly braked swing can arrive below the floor before the first beat.
	if special == "brake":
		var clearance: float = _heights()[swing] - contact_world.actor.global_position.y
		if clearance < 0.0:
			var raised := _boot_world(swing)
			raised.origin.y += .0005 - clearance
			_place_boot(swing, raised, _toe_relative(swing))
	if t < 1.0:
		beat_time = minf(beat_duration, beat_time + dt)
		return
	if finish_run_brake:
		lock_brake_after_settle = true
		special = ""
		return
	if last_beat:
		bridge = true
		bridge_time = 0.0
		bridge_wait = 0.0
		landing_time = -.1
		bridge_grounded = false
		bridge_side = support
		bridge_origin = _boot_world(support)
		bridge_toe = _toe_relative(support)
		special = ""
		return
	boot_from = [_boot_world(0), _boot_world(1)]
	toe_from = [_toe_relative(0), _toe_relative(1)]
	support = swing
	beat += 1
	if special == "turn":
		beat_duration = .175
	if special == "change_pace":
		beat_duration = .155
	beat_time = 0.0
	_brief_targets()


func _clear_brake_stance() -> void:
	brake_stance.clear()
	brake_hold_time = 0.0
	brake_spine_position = Vector3.INF
	brake_hip_offset = Vector3.ZERO
	field_run_brake = false

# True when some locomotion clip animates the Spine origin, so the mixer
# already writes it every frame.
func _spine_position_animated() -> bool:
	if spine_position_keyed < 0:
		spine_position_keyed = 0
		var spine_name := skeleton.get_bone_name(spine_index)
		for clip_name: StringName in gait_tree.get_animation_list():
			var clip := gait_tree.get_animation(clip_name)
			for track in clip.get_track_count():
				if clip.track_get_type(track) == Animation.TYPE_POSITION_3D and String(clip.track_get_path(track).get_concatenated_subnames()) == spine_name:
					spine_position_keyed = 1
	return spine_position_keyed == 1

# Blend the held brake legs into the pose the mixer is sampling for idle, then
# drop the hold so the normal contact solve takes over. Returns true once the
# release has finished.
func _release_brake_stance(dt: float) -> bool:
	brake_hold_time += dt
	var weight := smoothstep(BRAKE_SETTLE_S, BRAKE_SETTLE_S + BRAKE_RELEASE_S, brake_hold_time)
	for bone: int in brake_stance:
		var held: Array = brake_stance[bone]
		# The mixer has already written this frame's idle sample into the bone.
		var idle_position := skeleton.get_bone_pose_position(bone)
		var idle_rotation := skeleton.get_bone_pose_rotation(bone)
		var idle_scale := skeleton.get_bone_pose_scale(bone)
		skeleton.set_bone_pose_position(bone, (held[0] as Vector3).lerp(idle_position, weight))
		skeleton.set_bone_pose_rotation(bone, (held[1] as Quaternion).slerp(idle_rotation, weight))
		skeleton.set_bone_pose_scale(bone, (held[2] as Vector3).lerp(idle_scale, weight))
	if spine_index >= 0 and brake_spine_position.is_finite() and not _spine_position_animated():
		var rest := skeleton.get_bone_rest(spine_index).origin
		skeleton.set_bone_pose_position(spine_index, brake_spine_position.lerp(rest, weight))
	# Blending two grounded poses can still dip a sole under the snow.
	var heights := _heights()
	for side in 2:
		var lift: float = contact_world.actor.global_position.y - heights[side] + .0002
		if lift > .0005:
			_adjust_leg(leg_chains[side], Vector3.UP * lift, 0.0)
	if weight < 1.0: return false
	_clear_brake_stance()
	# Let the contact solve pick fresh tread vertices from the idle pose.
	stance_vertices.fill(-1)
	return true

func _lock_brake_stance() -> void:
	lock_brake_after_settle = false
	brake_hold_time = 0.0
	brake_stance_origin = contact_world.actor.global_position
	brake_stance_yaw = contact_world.actor.rotation.y
	var joints: Array = [pelvis_index]
	for chain: Array in leg_chains:
		joints.append_array(chain)
	for bone: int in joints:
		brake_stance[bone] = [skeleton.get_bone_pose_position(bone),
			skeleton.get_bone_pose_rotation(bone), skeleton.get_bone_pose_scale(bone)]
	if spine_index >= 0:
		brake_spine_position = skeleton.get_bone_pose_position(spine_index)

func _release_last_foot(dt: float) -> void:
	var live := _boot_world(bridge_side)
	var toe := _toe_relative(bridge_side)
	if not bridge_grounded:
		var h := _heights()[1 - bridge_side]
		if h <= contact_world.actor.global_position.y + .006 or bridge_wait >= .18:
			bridge_grounded = true
		else:
			bridge_wait += dt
			_place_boot(bridge_side, bridge_origin, bridge_toe)
			_hold_support_tread(bridge_side)
			return
	if landing_time < 0.0:
		var body: CharacterBody3D = contact_world.actor
		var hz: float = contact_world.character_kit.locomotion.stride_hz
		var phase: float = (
			float(gait_tree.get("parameters/walk/current_position"))
			/ contact_world.character_kit.locomotion.walk_length
		)
		var future_phase := .51 if bridge_side == 1 else .01
		var remaining := fposmod(future_phase - phase, 1.0)
		landing_time = clampf(remaining / maxf(.75, hz), .20, .35)
		var endpoint := body.global_transform
		var forward := body.velocity.slide(Vector3.UP)
		var shoe_lead := minf(.29, forward.length() * .135)
		endpoint.origin += forward * landing_time + forward.normalized() * shoe_lead
		planned_landing = endpoint * neutral_ankles[bridge_side]
	var t := clampf(bridge_time / landing_time, 0, 1)
	leg_tracking = 1.0 - smoothstep(.55, 1.0, t)
	var weight := smoothstep(0, 1, t)
	var dest := bridge_origin.interpolate_with(planned_landing, weight)
	dest = dest.interpolate_with(live, smoothstep(.55, 1.0, t))
	dest.origin.y += .08 * sin(PI * t)
	_place_boot(bridge_side, dest, bridge_toe.interpolate_with(toe, weight))
	if t >= 1.0:
		bridge = false
	bridge_time += dt


func _bind_soles(world: Node3D, visual: Node3D = null) -> void:
	var body: Node3D = world.actor
	var source := visual if visual else body
	for part: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		if not part.skin:
			continue
		skeleton = part.get_node(part.skeleton)
		var arrays := part.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var width := weights.size() / vertices.size()
		var lowest := {}
		for i in vertices.size():
			var v := vertices[i]
			if v.y > .027:
				continue
			var cell := Vector2i(floori(v.x / .065), floori(v.z / .065))
			if not lowest.has(cell) or vertices[lowest[cell]].y > v.y:
				lowest[cell] = i
		for index: int in lowest.values():
			var influences := {}
			for k in width:
				var at := index * width + k
				if weights[at] <= 0:
					continue
				var binding := indices[at]
				bind_transforms[binding] = [
					skeleton.find_bone(part.skin.get_bind_name(binding)),
					part.skin.get_bind_pose(binding)
				]
				influences[binding] = weights[at]
			samples.append([vertices[index], influences])
		break
	if skeleton:
		contact_world = world
		for side in [".L", ".R"]:
			for cuff in ["BootFleece", "BootTrouserHem"]:
				var index := skeleton.find_bone(cuff + side)
				if index >= 0: boot_cuffs.append(index)
			upper_arms.append(skeleton.find_bone("UpperArm"+side))
			forearms.append(skeleton.find_bone("Forearm"+side))
			glove_chains.append([upper_arms.back(),forearms.back(),skeleton.find_bone("Hand"+side)])
			leg_chains.append(
				[
					skeleton.find_bone("Thigh" + side),
					skeleton.find_bone("Shin" + side),
					skeleton.find_bone("Foot" + side),
					skeleton.find_bone("Toe" + side)
				]
			)
		neutral_ankles = [
			body.global_transform.affine_inverse() * _boot_world(0),
			body.global_transform.affine_inverse() * _boot_world(1)
		]
		neutral_toes = [_toe_relative(0), _toe_relative(1)]
		pelvis_index = skeleton.find_bone("Pelvis")
		spine_index = skeleton.find_bone("Spine")
		chest_index = skeleton.find_bone("Chest")
		neck_index = skeleton.find_bone("Neck")
		clavicles.clear()
		for side: String in [".L", ".R"]:
			var clavicle := skeleton.find_bone("Clavicle" + side)
			if clavicle >= 0: clavicles.append(clavicle)
		for bone_name: String in ["Spine", "Chest", "Neck", "Head"]:
			var bone := skeleton.find_bone(bone_name)
			if bone >= 0: guarded_upper_bones.append(bone)
		gait_tree = world.character_kit.locomotion.tree
		var graph: AnimationNodeBlendTree = gait_tree.tree_root
		graph.disconnect_node("output", 0)
		graph.add_node("transfer_speed", AnimationNodeTimeScale.new())
		graph.connect_node("transfer_speed", 0, "movement")
		graph.connect_node("output", 0, "transfer_speed")
		gait_tree.mixer_applied.connect(_settle_support)


func _tread_point(index: int) -> Vector3:
	var sample: Array = samples[index]
	var point := Vector3.ZERO
	for binding: int in sample[1]:
		var bind: Array = bind_transforms[binding]
		var local: Vector3 = skeleton.get_bone_global_pose(bind[0]) * (bind[1] * Vector3(sample[0]))
		point += local * float(sample[1][binding])
	return skeleton.to_global(point)


func _contacts() -> PackedVector3Array:
	var transforms := {}
	for binding: int in bind_transforms:
		var bind: Array = bind_transforms[binding]
		transforms[binding] = (
			skeleton.global_transform * skeleton.get_bone_global_pose(bind[0]) * bind[1]
		)
	var result := PackedVector3Array()
	for sample: Array in samples:
		var point := Vector3.ZERO
		for binding: int in sample[1]:
			point += (transforms[binding] * Vector3(sample[0])) * float(sample[1][binding])
		result.append(point)
	return result


# Gameplay recoil rotates the full figure after locomotion has solved both legs.
# Restore the original model frame before solving the next step, then tilt about
# the contacting outsole or its current airborne height.
func clear_hit_pose(visual: Node3D) -> void:
	if not tilting_for_hit:
		return
	visual.position.y -= recoil_height_offset
	visual.rotation.x = 0.0
	visual.rotation.z = 0.0
	recoil_height_offset = 0.0
	tilting_for_hit = false


func apply_hit_pose(visual: Node3D, pitch: float, roll: float) -> void:
	if is_zero_approx(pitch) and is_zero_approx(roll):
		return
	tilting_for_hit = true
	var before := _heights() if skeleton else Vector2.ZERO
	visual.rotation.x = pitch
	visual.rotation.z = roll
	if skeleton:
		var after := _heights()
		var gap := minf(before.x, before.y) - minf(after.x, after.y)
		var up := (visual.get_parent_node_3d().global_basis.inverse() * Vector3.UP).y
		recoil_height_offset = gap * up
		visual.position.y += recoil_height_offset


# Return the centre of each boot's supporting patch. The tread first lands
# on a heel and rolls forward. Snow impressions stay under that actual patch.
func snow_contact_points() -> PackedVector3Array:
	var points := _contacts()
	if points.is_empty():
		return PackedVector3Array()
	var lows := Vector2(INF, INF)
	for i in points.size():
		var side := int(Vector3(samples[i][0]).x < 0)
		lows[side] = minf(lows[side], points[i].y)
	var centers := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var counts := Vector2i.ZERO
	for i in points.size():
		var side := int(Vector3(samples[i][0]).x < 0)
		if points[i].y <= lows[side] + .004:
			centers[side] += points[i]
			counts[side] += 1
	for side in 2:
		centers[side] /= maxi(1, counts[side])
		centers[side].y = lows[side]
	return centers


# Solve the original hip–knee–ankle chain in its authored bend plane.
# Steering stays on the collision body; the foot targets affect only the rig.
func _adjust_leg(chain: Array, delta: Vector3, turn: float, target_toe := Vector3.ZERO) -> void:
	var thigh := skeleton.get_bone_global_pose(chain[0])
	var shin := skeleton.get_bone_global_pose(chain[1])
	var boot := skeleton.get_bone_global_pose(chain[2])
	var target := boot.origin + skeleton.global_basis.inverse() * delta
	var axis := (target - thigh.origin).normalized()
	var upper := thigh.origin.distance_to(shin.origin)
	var lower := shin.origin.distance_to(boot.origin)
	var distance := clampf(
		target.distance_to(thigh.origin), absf(upper - lower) + .001, upper + lower - .001
	)
	var along := (distance * distance + upper * upper - lower * lower) / (2.0 * distance)
	var bend := (shin.origin - thigh.origin).slide(axis).normalized()
	var radius := sqrt(maxf(0.0, upper * upper - along * along))
	# When the ankle crosses its native rest line, follow the toe with the
	# kneecap. The admissible arc preserves both skeletal link lengths.
	if procedural_steps_active and radius > .0001:
		var world_axis := skeleton.global_basis * (target - thigh.origin)
		var side: float = 1.0 if chain[0] == leg_chains[0][0] else -1.0
		var body_front: Vector3 = contact_world.actor.global_basis.z.slide(Vector3.UP).normalized()
		var toe_front := (
			target_toe.slide(Vector3.UP).normalized()
			if target_toe.length_squared() > .000001
			else body_front
		)
		var sagittal: Vector3 = body_front.slerp(toe_front, .58).normalized()
		var lateral: Vector3 = Vector3.UP.cross(sagittal).normalized() * side
		var frontal := lateral - Vector3.UP * world_axis.dot(lateral) / minf(-.001, world_axis.y)
		var plane: Vector3 = (skeleton.global_basis.transposed() * frontal).slide(axis)
		var sensitivity := radius * plane.length()
		if sensitivity > .01:
			plane = plane.normalized()
			var toe := skeleton.get_bone_global_pose(chain[3]).origin
			var toe_forward: Vector3 = (
				(skeleton.global_basis * (toe - boot.origin)).slide(Vector3.UP).normalized()
			)
			var wanted := .004
			var component := bend.dot(plane)
			var corrected := clampf(
				component, (wanted - .010) / sensitivity, (wanted + .023) / sensitivity
			)
			var value := lerpf(component, clampf(corrected, -.97, .97), leg_tracking)
			var other := bend.slide(plane).normalized()
			bend = (plane * value + other * sqrt(maxf(0, 1.0 - value * value))).normalized()
	# A moving brake target can cross the projected knee, reversing the old
	# estimate while the hips still face forward. Select the anatomical side
	# of the sagittal plane during the stop, its handoff, and floor correction.
	if top_speed == MAX_SPEED:
		var facing: Vector3 = contact_world.actor.global_basis.z.slide(Vector3.UP).normalized()
		var world_axis := skeleton.global_basis * axis
		var sagittal_normal := facing + Vector3.UP * world_axis.dot(facing) / maxf(.001, -world_axis.y)
		var anterior := (skeleton.global_basis.transposed() * sagittal_normal).normalized()
		var projection := bend.dot(anterior)
		if projection < .25:
			var lateral_deflection := bend.slide(anterior).normalized()
			var front_component := clampf(absf(projection), .25, 1.0)
			bend = (anterior * front_component + lateral_deflection * sqrt(maxf(0., 1. - front_component * front_component))).normalized()
	var knee := thigh.origin + axis * along + bend * radius
	target = thigh.origin + axis * distance
	var first := Quaternion(
		(shin.origin - thigh.origin).normalized(), (knee - thigh.origin).normalized()
	)
	thigh.basis = Basis(first) * thigh.basis
	skeleton.set_bone_global_pose(chain[0], thigh)
	var second := Quaternion((boot.origin - shin.origin).normalized(), (target - knee).normalized())
	shin.basis = Basis(second) * shin.basis
	shin.origin = knee
	skeleton.set_bone_global_pose(chain[1], shin)
	boot.basis = (
		Basis((skeleton.global_basis.inverse() * Vector3.UP).normalized(), -turn) * boot.basis
	)
	boot.origin = target
	skeleton.set_bone_global_pose(chain[2], boot)


func _settle_authored_contacts() -> void:
	var stopped := travel_speed <= .001 and last_travel_speed < .05
	var settling_to_idle: bool = stopped and float(contact_world.character_kit.locomotion.moving_weight) > .01
	if settling_to_idle:
		stance_vertices.fill(-1)
	var points := _contacts()
	var lowest := PackedInt32Array([-1, -1])
	for i in points.size():
		var side := int(Vector3(samples[i][0]).x < 0)
		if lowest[side] < 0 or points[i].y < points[lowest[side]].y:
			lowest[side] = i
	var floor_y: float = contact_world.actor.global_position.y
	for side in 2:
		var index := lowest[side]
		if index < 0: continue
		var lift := floor_y + .0002 - points[index].y
		var correction := Vector3.UP * maxf(0.0, lift)
		if not settling_to_idle:
			var planted := stance_vertices[side]
			if stopped and planted >= 0 and (stance_anchors[side] - points[planted]).slide(Vector3.UP).length_squared() > .0004:
				stance_vertices[side] = -1
				planted = -1
			# Let the sole roll through heel strike and toe-off. Hold the same
			# tread vertex only while it remains part of the loaded contact patch.
			# Loom's grounded FieldRun sits a little higher, so the running
			# contact patch uses a slightly taller capture window. Standing
			# and work poses keep the original window so planted soles stay put.
			var moving_stance := not stopped
			var hold_y := .008 if moving_stance else .005
			var hold_above := .006 if moving_stance else .004
			var capture_y := .0055 if moving_stance else .003
			var pin_limit := .20 if moving_stance else .12
			if planted >= 0 and points[planted].y <= floor_y + hold_y and points[planted].y <= points[index].y + hold_above:
				correction += (stance_anchors[side] - points[planted]).slide(Vector3.UP).limit_length(pin_limit)
			elif points[index].y <= floor_y + capture_y:
				stance_vertices[side] = index
				stance_anchors[side] = points[index]
			else:
				stance_vertices[side] = -1
		if correction.length_squared() > .00000025:
			_adjust_leg(leg_chains[side], correction, 0.0)



var field_run_left_clearance := INF

# Loom's grounded FieldRun reaches peak knee yield one sample earlier than the
# previous clip, and the third left-foot contact crosses the landing threshold
# one frame sooner. Nudge those two samples in the motor so the loaded knee
# keeps yielding after touchdown and the trailing recovery still unfolds,
# without changing the authored clip or the stride cadence.
func _shape_field_run_stride() -> void:
	if skeleton == null or gait_tree == null or top_speed != MAX_SPEED:
		return
	if not special.is_empty() or bridge or work_pose_active():
		field_run_left_clearance = INF
		return
	if last_travel_speed < 4.5:
		field_run_left_clearance = INF
		return
	var loco = contact_world.character_kit.locomotion
	var run_length: float = loco.run_length
	if run_length <= 0.01:
		return
	var phase := fposmod(float(gait_tree.get("parameters/walk/current_position")) / run_length, 1.0)
	if phase >= 0.545 and phase <= 0.590:
		var boots := [_boot_world(0), _boot_world(1)]
		var toes := [_toe_relative(0), _toe_relative(1)]
		var pelvis := skeleton.get_bone_global_pose(pelvis_index)
		pelvis.origin += skeleton.global_basis.inverse() * Vector3.DOWN * 0.006
		skeleton.set_bone_global_pose(pelvis_index, pelvis)
		for side in 2:
			_place_boot(side, boots[side], toes[side], false)
	var left_clear: float = _heights().x - contact_world.actor.global_position.y
	if field_run_left_clearance > 0.008 and left_clear >= 0.006 and left_clear < 0.008:
		var boot := _boot_world(0)
		boot.origin.y += 0.0082 - left_clear
		_place_boot(0, boot, _toe_relative(0), false)
		left_clear = _heights().x - contact_world.actor.global_position.y
	field_run_left_clearance = left_clear

func _settle_support() -> void:
	# The Coat A import has no animated scale on these bones. Recover a
	# corrupt local scale before passing its basis into the rotation solves.
	for bone in guarded_upper_bones:
		var scale := skeleton.get_bone_pose_scale(bone)
		var rest := skeleton.get_bone_rest(bone).basis.get_scale()
		var delta := (scale / rest - Vector3.ONE).abs()
		if not scale.is_finite() or maxf(delta.x, maxf(delta.y, delta.z)) > UPPER_SCALE_TOLERANCE:
			scale_recoveries += 1
			print_debug("BONE_SCALE_RECOVERY count=", scale_recoveries, " bone=", skeleton.get_bone_name(bone),
				" physics_tick=", Engine.get_physics_frames(), " observed=", scale, " rest=", rest)
			skeleton.set_bone_pose_scale(bone, rest)
	# Bank the torso into a field turn while the boots follow their grounded
	# track. The neck absorbs part of the roll so the gaze remains level.
	if absf(field_turn_lean) + absf(field_pitch) > .0001:
		var local_axes: Basis = skeleton.global_basis.inverse() * contact_world.actor.global_basis
		var forward: Vector3 = local_axes.z.normalized()
		var right: Vector3 = local_axes.x.normalized()
		var spine := skeleton.get_bone_global_pose(spine_index)
		spine.basis = Basis(forward, -field_turn_lean) * Basis(right, field_pitch) * spine.basis
		preload("res://field_glove_clearance.gd").set_joint_rotation(skeleton, spine_index, spine.basis)
		var neck := skeleton.get_bone_global_pose(neck_index)
		neck.basis = Basis(right, -field_pitch * .60) * Basis(forward, field_turn_lean * .50) * neck.basis
		preload("res://field_glove_clearance.gd").set_joint_rotation(skeleton, neck_index, neck.basis)
	if not work_pose_active():
		for cuff in boot_cuffs:
			skeleton.reset_bone_pose(cuff)
	if brake_stance.is_empty() and special.is_empty() and not bridge and travel_speed <= .001 and last_travel_speed < .05 and spine_index >= 0 and not _spine_position_animated():
		var rest := skeleton.get_bone_rest(spine_index).origin
		var current_spine := skeleton.get_bone_pose_position(spine_index)
		var step_dt := 1.0 / Engine.physics_ticks_per_second
		if current_spine.distance_squared_to(rest) > 1e-10:
			skeleton.set_bone_pose_position(spine_index, current_spine.lerp(rest, minf(1.0, step_dt * 16.0)))
		else:
			skeleton.set_bone_pose_position(spine_index, rest)
	if not work_pose_active():
		_limit_travel_torso()
		last_chest_attitude = limit_chest_attitude(skeleton, contact_world.actor, chest_index, clavicles, TRAVEL_CHEST_LIMITS, travel_forward_pitch())
	if field_arm_weight > .001:
		var axes: Basis = skeleton.global_basis.inverse() * contact_world.actor.global_basis
		var up := axes.y.normalized()
		var forward := axes.z.normalized()
		var right := axes.x.normalized()
		for side in 2:
			var arm := skeleton.get_bone_global_pose(upper_arms[side])
			var elbow := skeleton.get_bone_global_pose(forearms[side]).origin
			var sign_x := 1. if side==0 else -1.
			var line := arm.origin.direction_to(elbow)
			var angle := atan2(sign_x*line.dot(right),-line.dot(up))
			# A thick parka needs some clearance, but the elbows should swing
			# past the body rather than stay held out to either side.
			var hip_level:=1.-smoothstep(.10,.52,absf(line.dot(forward)))
			var close := clampf(angle-deg_to_rad(RUN_ARM_FLOOR_DEGREES + 4.0 * hip_level),0.,deg_to_rad(22.))*field_arm_weight
			arm.basis=Basis(forward,-sign_x*close)*arm.basis
			preload("res://field_glove_clearance.gd").set_joint_rotation(skeleton,upper_arms[side],arm.basis)
	# Keep the original envelope for tools and work poses. Coat A's
	# running pump and relaxed idle use the narrower fitted widths.
	var glove_width := 1.0
	if not work_pose_active():
		glove_width = lerpf(IDLE_GLOVE_WIDTH, RUN_GLOVE_WIDTH, field_arm_weight)
	for chain: Array in glove_chains:
		preload("res://field_glove_clearance.gd").solve(skeleton,contact_world.actor,chain,glove_width,0.0,false)
	var authored_flat := special.is_empty() and not bridge and not floor_pending and launch_remaining <= 0. and ground_grade.is_zero_approx()
	if not authored_flat: stance_vertices.fill(-1)
	# IK repositions and rotates the legs. Preserve the sampled local scales:
	# repeatedly decomposing a world-space boot or toe transform can introduce
	# shear that the animation mixer treats as the next frame's static scale.
	sampled_scales[pelvis_index] = skeleton.get_bone_pose_scale(pelvis_index)
	for chain: Array in leg_chains:
		for bone: int in chain:
			sampled_scales[bone] = skeleton.get_bone_pose_scale(bone)
	var dt := 1.0 / Engine.physics_ticks_per_second
	var protected_step := procedural_steps_active
	if not brake_stance.is_empty() and work_action_active():
		# Chopping or working after a stop must not keep the stride legs.
		_clear_brake_stance()
		stance_vertices.fill(-1)
	var released_brake := not brake_stance.is_empty()
	if released_brake:
		# The mixer keeps sampling idle after touchdown. Preserve the loaded
		# leg poses through a short settle beat, then ease them back into the
		# idle stance, unless the capsule moves first (see step).
		_release_brake_stance(dt)
	elif authored_flat:
		_settle_authored_contacts()
	elif not special.is_empty():
		_play_steps(dt)
	elif bridge:
		_release_last_foot(dt)
	elif launch_remaining > 0.:
		_settle_launch(dt)
	elif not ground_grade.is_zero_approx():
		_follow_grade()
	else:
		var heights := _heights()
		for side in 2:
			var lift: float = contact_world.actor.global_position.y - heights[side] + .0002
			if lift > .0005:
				_adjust_leg(leg_chains[side], Vector3.UP * lift, 0.0)

	if brake_stance.is_empty():
		for bone: int in sampled_scales:
			skeleton.set_bone_pose_scale(bone, sampled_scales[bone])

	if protected_step:
		var heights := _heights()
		var ground: float = contact_world.actor.global_position.y
		var floor_gap := ground - minf(heights.x, heights.y)
		if top_speed == MAX_SPEED and floor_gap > .0005:
			# At the exchange of support the ankle can reach its cuff limit
			# before the whole outsole clears the snow. Raise the hips with
			# both legs together, preserving the constrained boot rotations.
			var pelvis := skeleton.get_bone_global_pose(pelvis_index)
			pelvis.origin += skeleton.global_basis.inverse() * Vector3.UP * floor_gap
			skeleton.set_bone_global_pose(pelvis_index, pelvis)
			heights += Vector2.ONE * floor_gap
		for side in 2:
			if heights[side] > ground + .025:
				lifted[side] = true
			elif lifted[side] and heights[side] <= ground + .008:
				lifted[side] = false
				support_step_serial += 1
	# Stance, brake and grade solves can re-seat the pelvis after the arms.
	# Re-check the chest so the final travel pose keeps the same limits.
	if not work_pose_active():
		if released_brake:
			_limit_travel_torso()
		limit_chest_attitude(skeleton, contact_world.actor, chest_index, [], TRAVEL_CHEST_LIMITS, travel_forward_pitch())
	_shape_field_run_stride()
	if lock_brake_after_settle:
		if travel_speed <= .001:
			_lock_brake_stance()
		else:
			lock_brake_after_settle = false


var slide_body: Callable

func step(world: Node3D, input: Vector2, dt: float, pack_load := 0.0, surface_grade := Vector2.ZERO) -> float:
	ground_grade = surface_grade.limit_length(.25) if surface_grade.is_finite() else Vector2.ZERO
	var body: CharacterBody3D = world.actor
	var start := body.global_position
	var previous_speed := body.velocity.slide(Vector3.UP).length()
	if not skeleton:
		_bind_soles(world)
	var next_heading := body.rotation.y
	var requested := remap(clampf(input.length(), DEAD_ZONE, 1.0), DEAD_ZONE, 1.0, 0.0, top_speed)
	var forward := Vector3(sin(body.rotation.y), 0.0, cos(body.rotation.y))
	var speed := previous_speed
	travel_speed = requested
	if not brake_stance.is_empty() and (
		requested > 0.0 or start.distance_squared_to(brake_stance_origin) > .000625
		or absf(angle_difference(brake_stance_yaw, body.rotation.y)) > .001
		or not ground_grade.is_zero_approx()
	):
		_clear_brake_stance()
	if requested > 0.0:
		var view_right: Vector3 = world.camera.global_basis.x
		var view_near: Vector3 = view_right.cross(Vector3.UP)
		var wish: Vector3 = (view_right * input.x + view_near * input.y).normalized()
		var heading := atan2(wish.x, wish.z)
		if (
			skeleton
			and special.is_empty()
			and not redirecting
			and speed < .14
			and forward.dot(wish) < .72
		):
			_prepare_steps("pivot", heading)
		elif field_launch_enabled and skeleton and not previous_request and speed < .14 and not procedural_steps_active:
			_begin_launch()
		var crossing_to_run := previous_command_speed < 1.7 and requested >= 1.7 and speed < 1.45
		var crossing_to_walk := previous_command_speed > 1.7 and requested <= 1.7 and speed > 1.85
		if (
			skeleton
			and special.is_empty()
			and previous_request
			and forward.dot(wish) > .60
			and (crossing_to_run or crossing_to_walk)
		):
			_prepare_steps("change_pace", heading)
		if special == "brake":
			releasing = true
		if special == "turn" and absf(angle_difference(final_heading, heading)) > .8:
			final_heading = heading
		if speed >= .08 and forward.dot(wish) < .91:
			# The fast field run steers through its stride. The short, planted
			# redirection belongs to the slower walk/run locomotion set.
			if not redirecting and special == "" and skeleton and top_speed != MAX_SPEED:
				_prepare_steps("turn", heading)
			redirecting = true
		var turn_speed := lerpf(PIVOT_TURN, MOVING_TURN, clampf(speed / top_speed, 0.0, 1.0))
		var running_turn := redirecting and top_speed == MAX_SPEED
		if special == "turn" or running_turn:
			turn_speed = redirect_rate
		if special == "pivot":
			turn_speed = FIELD_PIVOT_RATE
		var room_to_turn := true
		if running_turn and "field_env" in world:
			room_to_turn = not world.field_env.is_inside_camp(start)
			for gate in world.gates:
				if gate.active and gate.global_position.distance_squared_to(start) < 36.0:
					room_to_turn = false
					break
		if running_turn and room_to_turn and (run_redirect_rate > 0.0 or speed >= RUN_REDIRECT_MIN_SPEED):
			if is_zero_approx(run_redirect_rate):
				var reversal := smoothstep(0.0, 1.0, -forward.dot(wish))
				run_redirect_lean = lerpf(6.0, RUN_LEAN_DEGREES, reversal)
			run_redirect_rate = move_toward(run_redirect_rate, RUN_REDIRECT_RATE, RUN_REDIRECT_RATE * dt / RUN_TURN_RAMP_SECONDS)
			turn_speed = run_redirect_rate
		else:
			run_redirect_rate = 0.0
		if initial_hold > 0.0:
			initial_hold -= dt
		else:
			next_heading = rotate_toward(body.rotation.y, heading, turn_speed * dt)
		forward = Vector3(sin(next_heading), 0.0, cos(next_heading))
		# Preserve running cadence through the turn. At a standing start the
		# body still pivots before carrying momentum into its first stride.
		if redirecting and forward.dot(wish) > (.99999 if run_redirect_rate > 0.0 else .995):
			redirecting = false
		var turn_floor := 0.88 * smoothstep(1.15, 2.0, speed)
		if running_turn:
			turn_floor = .60
		elif special == "turn":
			turn_floor = .38
		requested *= lerpf(turn_floor, 1.0, smoothstep(-0.45, 0.85, forward.dot(wish)))
	if input.length() <= DEAD_ZONE or not redirecting: run_redirect_rate = 0.0
	if input.length() <= DEAD_ZONE and previous_request and previous_speed > .30 and last_travel_speed > .30 and skeleton:
		_prepare_steps("brake", body.rotation.y)
	previous_request = input.length() > DEAD_ZONE
	previous_command_speed = travel_speed
	speed = move_toward(speed, requested, (acceleration if requested > speed else braking) * dt)
	if requested <= .001:
		redirecting = false
	floor_pending = absf(previous_speed - speed) > .005
	if gait_tree:
		var scale_rate := 1.0
		if special in ["turn", "change_pace"]:
			var gait = world.character_kit.locomotion
			var hz: float = gait.stride_hz
			if hz > .12:
				var phase: float = (
					float(gait_tree.get("parameters/walk/current_position")) / gait.walk_length
				)
				var beats_left: int = (turn_beats if special == "turn" else 2) - 1 - beat
				var future_duration := .175 if special == "turn" else beat_duration
				var remaining := maxf(
					dt,
					(
						(ceilf(future_duration / dt) + 1.0) * dt * beats_left
						+ beat_duration
						- beat_time
					)
				)
				var err := wrapf(desired_touchdown - (phase + hz * remaining), -.5, .5)
				scale_rate = clampf(1.0 + err / maxf(.045, hz * remaining), .05, 2.55)
		gait_tree.set("parameters/transfer_speed/scale", scale_rate)
	if top_speed == MAX_SPEED:
		var steer_rate := angle_difference(body.rotation.y, next_heading) / maxf(dt, .00001)
		var leaning_into_run := run_redirect_rate > 0.0
		var lean_limit := minf(run_redirect_lean, 0.7) if leaning_into_run else 0.45
		var lean_reference := RUN_REDIRECT_RATE if leaning_into_run else redirect_rate
		var lean_target := deg_to_rad(lean_limit) * clampf(steer_rate / lean_reference, -1.0, 1.0) * smoothstep(1.4, 5.0, speed)
		field_turn_lean = lerpf(field_turn_lean, lean_target, 1. - exp(-15. * dt))
		if absf(lean_target) < .0001 and absf(field_turn_lean) < .0002:
			field_turn_lean = 0.0
	body.rotation.y = next_heading
	body.velocity = forward * speed
	if slide_body.is_valid(): slide_body.call()
	else: body.move_and_slide()
	world.constrain_private_snow_travel()
	var traveled := (body.global_position - start).slide(Vector3.UP)
	# A wall or the edge of the map can shorten a stride. Drive the gait from that result.
	var actual_speed := traveled.length() / maxf(dt, .00001)
	if top_speed == MAX_SPEED:
		# Balance the rack over the boots. The chest accepts acceleration and
		# releases it at a stop while the head continues looking down the trail.
		var acceleration_ratio := clampf((actual_speed-last_travel_speed) / (dt*acceleration), -1., 1.)
		var load_pitch := deg_to_rad(0.24) * pack_load * smoothstep(.10, 3.1, actual_speed)
		var run_pitch := deg_to_rad(0.85) * smoothstep(2.4, 5.5, actual_speed)
		var push_pitch := deg_to_rad(0.16) * acceleration_ratio
		var pitch_target := run_pitch + load_pitch + push_pitch
		field_pitch = lerpf(field_pitch, pitch_target, 1.-exp(-11.*dt))
		var arm_target := smoothstep(.3, 3.2, actual_speed)
		field_arm_weight = lerpf(field_arm_weight, arm_target, 1.-exp(-13.*dt))
		if actual_speed <= .001:
			if absf(pitch_target) < .0001 and absf(field_pitch) < .0002:
				field_pitch = 0.0
			if arm_target <= .0001 and field_arm_weight < .0002:
				field_arm_weight = 0.0
	last_travel_speed = actual_speed
	return actual_speed

func _limit_travel_torso() -> void:
	if chest_index < 0: return
	var basis := skeleton.global_basis.orthonormalized()
	var forward: Vector3 = contact_world.actor.global_basis.z.slide(Vector3.UP).normalized()
	if forward.is_zero_approx(): return
	var right := Vector3.UP.cross(forward)
	var pelvis := skeleton.get_bone_global_pose(pelvis_index).origin
	var chest := skeleton.get_bone_global_pose(chest_index).origin
	var torso := basis * (chest - pelvis)
	if torso.length_squared() < 0.000001: return
	var height := maxf(torso.y, 0.001)
	var run_factor := smoothstep(.3, TRAVEL_LEAN_FULL_SPEED, absf(last_travel_speed))
	var max_offset := height * tan(deg_to_rad(1.95))
	var forward_max := height * tan(deg_to_rad(lerpf(1.95, RUN_TORSO_FORWARD_DEG, run_factor)))
	var upright := Vector3.UP * height
	# Preserve natural athletic forward lean during FieldRun instead of
	# flattening the clip's forward pitch to a rigid upright jog.
	var run_lean := height * tan(deg_to_rad(7.0)) * RUN_TORSO_FORWARD * run_factor
	upright += forward * clampf(torso.dot(forward), -max_offset, forward_max)
	# Only lift the chest forward to the run lean; never pull it back.
	if run_lean > 0.0 and upright.dot(forward) < run_lean:
		upright += forward * (run_lean - upright.dot(forward))
	upright += right * clampf(torso.dot(right), -max_offset, max_offset)
	if torso.is_equal_approx(upright): return
	# Correct the imported upper-chain motion around the pelvis. The support
	# motor still owns the hips and boot locks, including starts and turns.
	var local := basis.inverse()
	var rotation := Basis(Quaternion((local * torso).normalized(), (local * upright).normalized()))
	var spine := skeleton.get_bone_global_pose(spine_index)
	spine.origin = pelvis + rotation * (spine.origin - pelvis)
	spine.basis = rotation * spine.basis
	skeleton.set_bone_global_pose(spine_index, spine)


## Measure the Chest bone's attitude against its rest, in the actor's frame.
## Returns Vector3(pitch, yaw, roll) in degrees (YXZ order, Y up, Z forward).
static func chest_attitude(rig: Skeleton3D, actor: Node3D, chest: int) -> Vector3:
	if rig == null or actor == null or chest < 0: return Vector3.ZERO
	var axes := (rig.global_basis.orthonormalized().inverse() * actor.global_basis.orthonormalized()).orthonormalized()
	var pose := rig.get_bone_global_pose(chest).basis.orthonormalized()
	var rest := rig.get_bone_global_rest(chest).basis.orthonormalized()
	var delta := axes.inverse() * (pose * rest.inverse()) * axes
	var euler := delta.orthonormalized().get_euler(EULER_ORDER_YXZ)
	return Vector3(rad_to_deg(euler.x), rad_to_deg(euler.y), rad_to_deg(euler.z))

## Travel limits with a forward-pitch ceiling that grows from the upright
## limit at a stand to TRAVEL_FORWARD_PITCH at a run.
func travel_forward_pitch() -> float:
	return lerpf(TRAVEL_CHEST_LIMITS.x, TRAVEL_FORWARD_PITCH, smoothstep(.3, TRAVEL_LEAN_FULL_SPEED, absf(last_travel_speed)))

## Clamp the Chest swing (pitch, roll) and twist (yaw) after clips, bends and
## the travel lean, then let the clavicles take back part of what remains so
## the shoulders stay level. Rotation-only writes: no scale or shear can leak
## into Chest, Neck or Head. Returns the attitude before the clamp (degrees).
static func limit_chest_attitude(rig: Skeleton3D, actor: Node3D, chest: int, clavicle_bones: Array[int], limits: Vector3, forward_pitch := -1.0) -> Vector3:
	if rig == null or actor == null or chest < 0: return Vector3.ZERO
	var measured := chest_attitude(rig, actor, chest)
	# limits.x bounds backward pitch; forward_pitch, when >= 0, is a separate
	# forward-pitch ceiling (travel passes its speed-based run lean allowance).
	var forward_limit := forward_pitch if forward_pitch >= 0.0 else limits.x
	var clamped := Vector3(clampf(measured.x, -limits.x, forward_limit), clampf(measured.y, -limits.y, limits.y), clampf(measured.z, -limits.z, limits.z))
	var axes := (rig.global_basis.orthonormalized().inverse() * actor.global_basis.orthonormalized()).orthonormalized()
	if not measured.is_equal_approx(clamped):
		var wanted := Basis.from_euler(clamped * (PI / 180.0), EULER_ORDER_YXZ)
		var current := Basis.from_euler(measured * (PI / 180.0), EULER_ORDER_YXZ)
		var correction := axes * (wanted * current.inverse()) * axes.inverse()
		var pose := rig.get_bone_global_pose(chest)
		preload("res://field_glove_clearance.gd").set_joint_rotation(rig, chest, correction * pose.basis.orthonormalized())
	if clavicle_bones.is_empty(): return measured
	# Counter the residual side bend and forward hunch at the collar.
	var level := Basis(axes.z.normalized(), -deg_to_rad(clamped.z) * CLAVICLE_COMPENSATION)
	level = Basis(axes.x.normalized(), -deg_to_rad(clamped.x) * CLAVICLE_COMPENSATION * .5) * level
	for clavicle in clavicle_bones:
		var collar := rig.get_bone_global_pose(clavicle)
		preload("res://field_glove_clearance.gd").set_joint_rotation(rig, clavicle, level * collar.basis.orthonormalized())
	return measured
