extends RefCounted



const CHARACTERS: = {
	2: "res://assets/characters/Character2Compact.glb", 
	3: "res://assets/characters/Character3Compact.glb", 
	4: "res://assets/characters/Character4Compact.glb", 
}
const T06_CHARACTERS: = {5: "res://assets/t06/midnight-man.glb", 6: "res://assets/t06/briar-vale.glb"}
const T06_NAMES: = {5: "Midnight Man", 6: "Briar Vale"}
const T06_SECONDARY: = ["CapePanel", "CapeTail", "Hair", "Vine", "FingerCurl", "Thumb"]
const T06_MOTION = preload("res://field_roster_motion.gd")
const CoatPaint = preload("res://store/cosmetic_apply.gd")
const T06_EFFECTS = preload("res://field_roster_effects.gd")
const TREAD = preload("res://field_tread_samples.gd")
var world
var source: Skeleton3D
var originals: Array[Node] = []
var visual: Node3D
var target: Skeleton3D
var number: = 1
var settings_path: = ""
var companion_selected: = false
var mapping: Array = []
var feet: Array = []
var arms: Array = []
var tread = TREAD.new()
var last_actor: = Vector3.INF
var previous_tread: = PackedVector3Array()
var bind_offset: = Vector3.ZERO
var hip_settle: = 0.0
var hip_shift: = Vector3.ZERO
var pack_rest: = Vector3.ZERO
var grounded_ids: Array[int] = [-1, -1]
var grounded_points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var last_ankles: = PackedVector3Array([Vector3.INF, Vector3.INF])
var swing_offset: = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
var swing_time: = Vector2.ZERO
const RELEASE_SECONDS: = 0.18
const PREVIEW_RECOVERY_SECONDS: = 0.16
var t06_preview: = false
var preview_target: = Vector3.INF
var roster_impact: = true
var roster_release: = Vector3.INF
var roster_flight: = Vector3.INF
var roster_vine: = PackedVector3Array()
var roster_vine_origin: = Vector3.INF
var secondary: = []
var cloth_lag: = 0.0
var cloth_heading: = 0.0
var roster_motion: T06_MOTION
var roster_effects: T06_EFFECTS
var preview_action: StringName
var preview_phase: = 0.0
var cancelled_action: StringName
var cancelled_phase: = 0.0
var preview_recovery: = 0.0

func setup(host: Node3D) -> void :
	world = host
	t06_preview = "--t06-roster" in OS.get_cmdline_user_args() and "--lifecycle-fixture" in OS.get_cmdline_user_args()
	pack_rest = world.carry.rack.position
	source = world.hero_model.find_children("*", "Skeleton3D", true, false)[0]
	originals = world.hero_model.find_children("*", "MeshInstance3D", true, false)
	settings_path = "user://field-player.cfg" if world.field_save.native_profile else world.field_save.directory.path_join("field-player.cfg")
	var prefs: = ConfigFile.new()
	if prefs.load(settings_path) == OK:
		companion_selected = prefs.get_value("player", "character_one_companion", false) == true
		choose(int(prefs.get_value("player", "character", 1)), false)

func choose_companion(enabled: bool) -> bool:
	var prefs: = ConfigFile.new()
	prefs.load(settings_path)
	prefs.set_value("player", "character_one_companion", enabled)
	if prefs.save(settings_path) != OK: return false
	companion_selected = enabled
	return true

func choices() -> Array:
	return [1] + CHARACTERS.keys() + T06_CHARACTERS.keys()

func display_name(id: int) -> String:
	return T06_NAMES.get(id, "Character %d" % id)

func choose(id: int, persist: = true) -> bool:
	if id == number: return true
	if id not in choices(): return false
	var next: Node3D
	var rig: Skeleton3D
	var next_mapping: Array = []
	var next_feet: Array = []
	var next_secondary: = []
	var next_tread = TREAD.new()
	if id != 1:
		var body: = load(CHARACTERS.get(id, T06_CHARACTERS.get(id, ""))) as PackedScene
		if not body: return false
		next = world.model(body, world.hero_model, float(world.layout.actor_height) / world.hero_model.global_basis.get_scale().y)
		var skeletons: = next.find_children("*", "Skeleton3D", true, false)
		if skeletons.size() != 1:
			next.queue_free()
			return false
		rig = skeletons[0]


		for joint in rig.get_bone_count():
			var joint_name: = rig.get_bone_name(joint)
			var original: = source.find_bone(joint_name)
			if original < 0:
				if T06_CHARACTERS.has(id) and joint_name.get_slice(".", 0) in T06_SECONDARY + T06_MOTION.DIGITS:
					next_secondary.append([joint, joint_name, rig.get_bone_rest(joint).basis.get_rotation_quaternion()])
					continue
				next.queue_free()
				return false
			next_mapping.append([original, joint, source.get_bone_rest(original), rig.get_bone_rest(joint)])
		for side: String in [".L", ".R"]:
			var leg: = [rig.find_bone("Thigh" + side), rig.find_bone("Shin" + side), rig.find_bone("Foot" + side)]
			if -1 in leg:
				next.queue_free()
				return false
			next_feet.append(leg)
		var pieces: = next.find_children("*", "MeshInstance3D", true, false)
		var floor_y: = INF
		for mesh: MeshInstance3D in pieces:
			if mesh.skin and mesh.mesh:
				floor_y = minf(floor_y, mesh.get_aabb().position.y)
		for mesh: MeshInstance3D in pieces:
			if mesh.skin and mesh.mesh and mesh.get_aabb().position.y <= floor_y + 0.01:
				next_tread.bind(mesh, rig)
		if next_tread.soles.is_empty():
			next.queue_free()
			return false
	if persist:
		var prefs: = ConfigFile.new()
		prefs.load(settings_path)
		prefs.set_value("player", "character", id)
		if prefs.save(settings_path) != OK:
			if next: next.queue_free()
			return false
	if visual:
		visual.hide()
		visual.queue_free()
	if roster_effects:
		roster_effects.hide()
		roster_effects.queue_free()
		roster_effects = null
	for piece in originals: piece.visible = id == 1
	number = id
	visual = next
	target = rig
	mapping = next_mapping
	feet = next_feet
	secondary = next_secondary
	cloth_heading = world.actor.rotation.y
	cloth_lag = 0.0
	roster_motion = null
	preview_action = &""
	preview_recovery = 0.0
	arms.clear()
	if rig:
		for side: String in [".L", ".R"]:
			arms.append([rig.find_bone("UpperArm" + side), rig.find_bone("Forearm" + side), rig.find_bone("Hand" + side)])
	tread = next_tread
	grounded_ids.assign([-1, -1])
	last_ankles.fill(Vector3.INF)
	swing_time = Vector2.ZERO
	last_actor = Vector3.INF
	previous_tread.clear()
	world.carry.rack.position = pack_rest
	if not visual: return true
	bind_offset = visual.position
	hip_settle = 0.0
	hip_shift = Vector3.ZERO
	visual.name = "PlayerCharacter" + str(id)
	world._disable_worn_shadow(visual)
	if T06_CHARACTERS.has(id):
		roster_motion = T06_MOTION.new()
		roster_motion.bind(target, tread)
	update_pose(0.0)
	return true

func _place_ankle(side: int, shift: Vector3) -> void :
	var ids: Array = feet[side]
	var hip: = target.get_bone_global_pose(ids[0])
	var knee: = target.get_bone_global_pose(ids[1])
	var boot: = target.get_bone_global_pose(ids[2])
	var to: = boot.origin + target.global_basis.inverse() * shift
	var direction: = hip.origin.direction_to(to)
	var upper: = hip.origin.distance_to(knee.origin)
	var lower: = knee.origin.distance_to(boot.origin)
	var shortest: = sqrt(upper * upper + lower * lower + 2.0 * upper * lower * cos(deg_to_rad(120.0)))
	var longest: = sqrt(upper * upper + lower * lower + 2.0 * upper * lower * cos(deg_to_rad(7.0)))
	var length: = clampf(hip.origin.distance_to(to), shortest, longest)
	var along: = (upper * upper - lower * lower + length * length) / (2.0 * length)
	var pole: = (knee.origin - hip.origin).slide(direction)

	var front: Vector3 = (target.global_basis.inverse() * world.actor.global_basis.z).slide(direction).normalized()
	pole = front if pole.dot(front) < 0.006 else pole.normalized().lerp(front, 0.9).normalized()
	var hinge: = hip.origin + direction * along + pole.normalized() * sqrt(maxf(0.0, upper * upper - along * along))
	var end: = hip.origin + direction * length
	hip.basis = Basis(Quaternion(hip.origin.direction_to(knee.origin), hip.origin.direction_to(hinge))) * hip.basis
	knee.basis = Basis(Quaternion(knee.origin.direction_to(boot.origin), hinge.direction_to(end))) * knee.basis
	knee.origin = hinge
	boot.origin = end
	target.set_bone_global_pose(ids[0], hip)
	target.set_bone_global_pose(ids[1], knee)
	target.set_bone_global_pose(ids[2], boot)

func update_pose(dt: float) -> void :
	if not target: return
	for pair: Array in mapping:
		var original: int = pair[0]
		var joint: int = pair[1]
		var from: Transform3D = pair[2]
		var to: Transform3D = pair[3]


		var motion: = from.basis.get_rotation_quaternion().inverse() * source.get_bone_pose_rotation(original)
		target.set_bone_pose_rotation(joint, (to.basis.get_rotation_quaternion() * motion).normalized())
		target.set_bone_pose_position(joint, to.origin + source.get_bone_pose_position(original) - from.origin)
		target.set_bone_pose_scale(joint, source.get_bone_pose_scale(original))
	if not world.gait_motor.skeleton or tread.soles.is_empty(): return
	for chain: Array in arms:
		if -1 not in chain:
			var forward_wrist: = 0.414 if number == 3 else (0.405 if number == 2 and chain == arms[1] else 0.0)
			preload("res://field_glove_clearance.gd").solve(target, world.actor, chain, 0.79, forward_wrist, false)
	visual.position = bind_offset
	var boots: Vector2 = world.gait_motor._heights()
	var actor_at: Vector3 = world.actor.global_position
	var grade: Vector2 = world.gait_motor.ground_grade if roster_motion else Vector2.ZERO
	var points: PackedVector3Array = tread.points()
	var low: Array[int] = tread.lowest(points, grade, actor_at)
	if low[0] < 0 or low[1] < 0: return
	if actor_at.distance_squared_to(last_actor) > 1.0:
		grounded_ids.assign([-1, -1])
		last_ankles.fill(Vector3.INF)
		swing_time = Vector2.ZERO
		previous_tread.clear()
		hip_settle = 0.0
		hip_shift = Vector3.ZERO
	last_actor = actor_at



	var tread_height: = Vector2(TREAD.plane_height(points[low[0]], grade, actor_at), 
		TREAD.plane_height(points[low[1]], grade, actor_at))
	var offset: = minf(boots.x, boots.y) - minf(tread_height.x, tread_height.y)
	visual.global_position.y += offset
	var goals: = PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
	var settle: = 0.0


	var roll_margin: = 0.0026 if number == 4 else 0.009
	var released: = 0
	for side in 2:
		var threshold: = 0.012 if grounded_ids[side] >= 0 else 0.006
		if boots[side] - actor_at.y > threshold:
			if grounded_ids[side] >= 0 and roster_motion:
				released |= 1 << side
			grounded_ids[side] = -1
			continue
		var marker: = grounded_ids[side]
		if marker < 0 or TREAD.plane_height(points[marker], grade, actor_at) - tread_height[side] > roll_margin:
			var continuing: = marker >= 0 and previous_tread.size() == points.size()
			marker = low[side]
			grounded_ids[side] = marker


			var last_contact: = points[marker] + Vector3.UP * offset
			if continuing or (roster_motion and swing_time[side] > 0.0 and previous_tread.size() == points.size()):
				last_contact = previous_tread[marker]
			grounded_points[side] = last_contact
		swing_time[side] = 0.0
		var shift: = (grounded_points[side] - points[marker]).slide(Vector3.UP)
		shift.y = boots[side] - tread_height[side] - offset + grade.dot(Vector2(shift.x, shift.z))
		var leg: Array = feet[side]
		var hip: = target.to_global(target.get_bone_global_pose(leg[0]).origin)
		var knee: = target.to_global(target.get_bone_global_pose(leg[1]).origin)
		var ankle: = target.to_global(target.get_bone_global_pose(leg[2]).origin)
		goals[side] = ankle + shift
		var reach: = (hip.distance_to(knee) + knee.distance_to(ankle)) * 0.995
		var lane: = (goals[side] - hip).slide(Vector3.UP).length_squared()


		settle = minf(settle, goals[side].y + sqrt(maxf(0.001, reach * reach - lane)) - hip.y)




	var slope: = grade.length()
	var reach_allowance: = minf(0.055, slope * 0.52)
	hip_settle = move_toward(hip_settle, maxf(settle, - 0.05 - reach_allowance), dt * (1.35 + minf(0.65, slope * 5.5)))
	visual.global_position.y += hip_settle
	hip_shift = hip_shift.move_toward(Vector3.ZERO, dt * 1.55)
	for side in 2:
		if grounded_ids[side] < 0: continue
		var leg: Array = feet[side]
		var hip: = target.to_global(target.get_bone_global_pose(leg[0]).origin)
		var knee: = target.to_global(target.get_bone_global_pose(leg[1]).origin)
		var ankle: = target.to_global(target.get_bone_global_pose(leg[2]).origin)
		var reach: = (hip.distance_to(knee) + knee.distance_to(ankle)) * 0.995
		var span: = goals[side] - hip - hip_shift
		var horizontal: = span.slide(Vector3.UP)
		var excess: = horizontal.length() - sqrt(maxf(0.001, reach * reach - span.y * span.y))
		if excess > 0.0:
			hip_shift += horizontal.normalized() * excess
	hip_shift = hip_shift.limit_length(0.23)
	visual.global_position += hip_shift
	world.carry.rack.position = pack_rest + world.actor.global_basis.inverse() * (hip_shift + Vector3.UP * hip_settle)
	for side in 2:
		var ankle: = target.to_global(target.get_bone_global_pose(feet[side][2]).origin)
		if grounded_ids[side] < 0:
			if (released & (1 << side)) and last_ankles[side].is_finite():


				swing_offset[side] = (last_ankles[side] - ankle).slide(Vector3.UP)
				swing_time[side] = RELEASE_SECONDS
			if swing_time[side] > 0.0:
				_place_ankle(side, swing_offset[side] * smoothstep(0.0, RELEASE_SECONDS, swing_time[side]))
				swing_time[side] = maxf(0.0, swing_time[side] - dt)
			continue
		_place_ankle(side, goals[side] - ankle)


	points = tread.points()
	low = tread.lowest(points, grade, actor_at)
	for side in 2:
		var marker: = grounded_ids[side]
		var support_height: = TREAD.plane_height(points[low[side]], grade, actor_at)
		if marker < 0:
			var under: = actor_at.y + 0.0009 - support_height
			if under > 0.0002: _place_ankle(side, Vector3.UP * under)
			continue
		var correction: = (grounded_points[side] - points[marker]).slide(Vector3.UP)
		correction.y = boots[side] - support_height + grade.dot(Vector2(correction.x, correction.z))
		if correction.length_squared() > 1e-07:
			_place_ankle(side, correction)
	if roster_motion:
		for side in 2:
			last_ankles[side] = roster_motion.ankle(side)
	previous_tread = tread.points()
	_update_secondary(dt)
	if roster_motion and not preview_action.is_empty():
		roster_motion.pose_action(preview_action, preview_phase)
		if roster_effects:
			var active_hand: int = T06_MOTION.CLIPS[preview_action][5]
			var hand: = roster_vine_origin if roster_vine_origin.is_finite() else roster_motion.palm(active_hand)
			roster_effects.present(world.actor, hand, preview_action, preview_phase, preview_target, 
				roster_impact, roster_release, world.access.values.reduced_motion, roster_flight, roster_vine)
	elif roster_motion and preview_recovery > 0.0:
		preview_recovery = maxf(0.0, preview_recovery - dt)
		roster_motion.pose_action(cancelled_action, cancelled_phase, smoothstep(0.0, PREVIEW_RECOVERY_SECONDS, preview_recovery))

func show_t06_pose(action: StringName, phase: float, visual_target: = Vector3.INF) -> bool:
	return t06_preview and present_roster_pose(action, phase, visual_target)

func present_roster_pose(action: StringName, phase: float, visual_target: = Vector3.INF, impact: = true, 
		release: = Vector3.INF, flight: = Vector3.INF, vine_path: = PackedVector3Array(), vine_origin: = Vector3.INF) -> bool:
	if not roster_motion or ( not action.is_empty() and not T06_MOTION.CLIPS.has(action)):
		return false
	if action.is_empty() and not preview_action.is_empty() and preview_phase < 0.999:
		cancelled_action = preview_action
		cancelled_phase = preview_phase
		preview_recovery = PREVIEW_RECOVERY_SECONDS
	elif not action.is_empty():
		preview_recovery = 0.0
	preview_action = action
	preview_phase = clampf(phase, 0.0, 1.0)
	preview_target = visual_target
	roster_impact = impact
	roster_release = release
	roster_flight = flight
	roster_vine = vine_path
	roster_vine_origin = vine_origin
	if not action.is_empty() and not roster_effects:
		roster_effects = T06_EFFECTS.new()
		world.add_child(roster_effects)
	if roster_effects:
		roster_effects.visible = not action.is_empty()
		if action.is_empty():
			roster_effects.present(world.actor, Vector3.ZERO, action, 0.0)
	return true

func _update_secondary(dt: float) -> void :
	if secondary.is_empty(): return
	var heading: float = world.actor.rotation.y
	var turning: = angle_difference(cloth_heading, heading)
	cloth_heading = heading
	cloth_lag = lerpf(cloth_lag, clampf(turning * 5.0, - 0.22, 0.22), 1.0 - exp(-9.0 * dt))
	var speed: float = world.gait_motor.last_travel_speed
	var phase: float = world.simulation_time * 8.5
	for row in secondary:
		var name_: String = row[1]
		var rest: Quaternion = row[2]
		if name_.get_slice(".", 0) in ["FingerCurl", "Thumb"] or name_.begins_with("Digit"):
			target.set_bone_pose_rotation(row[0], rest)
			continue
		var side: = 1.0 if name_.ends_with(".L") else -1.0
		var flow: = minf(speed * 0.038, 0.22) if name_.begins_with("Cape") else minf(speed * 0.011, 0.067)
		var flap: = sin(phase + side * 0.8) * flow * 0.22
		target.set_bone_pose_rotation(row[0], rest * Quaternion.from_euler(Vector3(flow + flap, cloth_lag * 0.48, side * flap)))

func boot_contacts() -> PackedVector3Array:
	return tread.contacts() if target else world.gait_motor.snow_contact_points()

# ANVIL STORE. Coat tint on Character1Fresh. Does not rescale the 1.90 m path.
func apply_coat(variant: String, shell: Color = Color.WHITE, accent: Color = Color.WHITE, mask: Texture2D = null, value_scale: float = 1.0, value_min: float = 0.0, value_max: float = 1.0) -> bool:
	var hero: Node = world.hero_model if world != null and "hero_model" in world else null
	if variant.is_empty() or variant == "look_18617":
		CoatPaint.clear_coat(hero)
		return true
	return CoatPaint.apply_coat(hero, shell, accent, mask, value_scale, value_min, value_max)
