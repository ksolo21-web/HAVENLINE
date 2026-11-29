extends Node3D
## A separate worked source. The T07 director selects it and the rig earns
## exactly one can at the validated pry contact. Donor stock and drops save
## together in the existing field journal.
const ID := "fuel-salvage"
const SITE := Vector3(13.15, 0., -12.10)
const MAX_STOCK := 10
const RETURN_SECONDS := 90.
const CYCLE := .70
const CONTACT_PHASE := .60
const WORK_REACH := 1.12
const CONTACT_TOLERANCE := .055
const QUERY_LAYER := 1 << 17
# The same pry is held by four different meshes. Each fit places the
# shaft through its glove and leaves room for the sleeve at the donor.
const PRY_FITS := {
	1: {
		"fork_roll": deg_to_rad(-157.5), "rest_grip": Vector3(-0.4993, 0.8282, 0.1977),
		"grip": Vector3(0.0, -0.266, 0.0), "palm": Vector3(-0.067, 0.138, 0.014),
		"hand_frame": Basis(Vector3.UP, deg_to_rad(218.432)) *
			Basis(Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT) * Basis(Vector3.UP, -0.354),
		"contact_side": Vector2(0.589, 0.878),
		"elbow": Vector3(-0.896, 0.627, -0.280), "tool_roll": -0.534, "sleeve_roll": 0.359,
	},
	2: {
		"fork_roll": deg_to_rad(120.0), "rest_grip": Vector3(-0.5158, 0.8235, 0.2152),
		"grip": Vector3(0.0, -0.384, 0.0), "palm": Vector3(-0.068, 0.146, -0.126),
		"hand_frame": Basis(Vector3.UP, deg_to_rad(115.323)) *
			Basis(Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT) * Basis(Vector3.UP, -1.134),
		"contact_side": Vector2(0.559, 0.824),
		"elbow": Vector3(-0.171, -1.056, 0.472), "tool_roll": 0.490, "sleeve_roll": -0.076,
	},
	3: {
		"fork_roll": deg_to_rad(-27.0), "rest_grip": Vector3(-0.5593, 0.8063, 0.2887),
		"grip": Vector3(0.0, -0.333, 0.0), "palm": Vector3(-0.039, 0.140, -0.100),
		"hand_frame": Basis(Vector3.UP, deg_to_rad(98.891)) *
			Basis(Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT) * Basis(Vector3.UP, -0.616),
		"contact_side": Vector2(0.571, 0.769),
		"elbow": Vector3(-0.254, -0.805, 0.544), "tool_roll": 0.682, "sleeve_roll": 0.099,
	},
	4: {
		"fork_roll": deg_to_rad(-38.0), "rest_grip": Vector3(-0.4715, 0.8413, 0.2661),
		"grip": Vector3(0.0, -0.349, 0.0), "palm": Vector3(-0.088, 0.163, -0.062),
		"hand_frame": Basis(Vector3.UP, deg_to_rad(110.645)) *
			Basis(Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT) * Basis(Vector3.UP, -0.977),
		"contact_side": Vector2(0.533, 0.811),
		"elbow": Vector3(-0.087, -0.294, 0.293), "tool_roll": 1.018, "sleeve_roll": 0.261,
	},
}
const TIP := Vector3(.315, .43, 0.)
const Art := preload("res://field_art.gd")
const Pry := preload("res://assets/fuel_salvage/pry.glb")
const PAINT := preload("res://assets/field_finishes/paint.gdshader")
const CONTACT_GLINT := preload("res://assets/field_ui/upgrade_glint.svg")

var world: Node3D
var tool: Node3D
var live_model: Node3D
var stock_display: Array[Node3D] = []
var surface_ids: Array[RID] = []
var supply := MAX_STOCK
var return_left := 0.
var elapsed := 0.
var handoff := 0.
var planted_time := 0.0
const RELEASE_SECONDS := .19
const ARM_JOINTS := [&"Spine", &"Chest", &"Neck", &"Clavicle.L", &"UpperArm.L", &"Forearm.L", &"Hand.L", &"Clavicle.R", &"UpperArm.R", &"Forearm.R", &"Hand.R"]
var release_left := 0.0
var held_rotations := {}
var held_hips := Vector3.ZERO
var held_rig: Skeleton3D
var working := false
var contact_spent := false
var last_contact_error := INF
var header := Label3D.new()
var feedback_left := 0.
var alternative_motion := preload("res://field_character_motion.gd").new()
var impact := Sprite3D.new()

func install(host: Node3D) -> void:
	world = host
	name = "FuelSalvage"
	position = SITE
	live_model = Art.make("fuel_donor")
	add_child(live_model)
	_use_vertex_paint(live_model, .04, .66)
	for visual: MeshInstance3D in live_model.find_children("*", "MeshInstance3D", true, false):
		visual.create_trimesh_collision()
		for body: Node in visual.get_children():
			if body is StaticBody3D:
				body.collision_layer = 1 | QUERY_LAYER
				body.collision_mask = 0
				surface_ids.append(body.get_rid())
	var crate_height := Art.unit_extents("fuel_donor").y
	for side in [-1., 1.]:
		var can := Art.make("fuel")
		add_child(can)
		can.position = Vector3(side * .30, crate_height, -.11)
		can.rotation.y = side * .32
		stock_display.append(can)
	tool = Pry.instantiate()
	add_child(tool)
	tool.top_level = true
	tool.hide()
	impact.texture = CONTACT_GLINT
	impact.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# The tip lands on the donor surface. Keep its brief contact cue visible from the gameplay camera.
	impact.no_depth_test = true
	impact.pixel_size = .0022
	impact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(impact)
	impact.top_level = true
	impact.hide()
	header.pixel_size = .009
	header.no_depth_test = true
	header.modulate = Color("#fff1c9")
	header.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	header.position = Vector3(0., 1.48, 0.)
	header.outline_size = 7
	add_child(header)
	header.hide()

func _use_vertex_paint(model: Node3D, metallic: float, roughness: float) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = PAINT
	paint.set_shader_parameter("vertex_paint", true)
	paint.set_shader_parameter("metalness", metallic)
	paint.set_shader_parameter("roughness", roughness)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.material_override = paint

func snapshot() -> Dictionary:
	return {"stock":supply, "return_left":return_left}

func valid_state(state: Variant) -> bool:
	if not state is Dictionary: return false
	if state.is_empty(): return true
	if state.size() != 2: return false
	var stock: Variant = state.get("stock")
	var wait: Variant = state.get("return_left")
	if not (stock is int or stock is float) or not (wait is int or wait is float): return false
	return is_finite(float(stock)) and is_finite(float(wait)) and stock == int(stock) and stock >= 0 and stock <= MAX_STOCK and wait >= 0. and wait <= RETURN_SECONDS and (float(wait) > 0.) == (int(stock) == 0)

func restore(state: Dictionary) -> void:
	supply = int(state.get("stock", MAX_STOCK))
	return_left = float(state.get("return_left", 0.))
	cancel()

func working_face(feet: Vector3) -> Vector3:
	if supply == 0 or not _actor_available():
		return Vector3.INF
	var direction := (global_position - feet).slide(Vector3.UP)
	if direction.length_squared() > 3.61 or direction.length_squared() < .08:
		return Vector3.INF
	if world.actor.global_basis.z.normalized().dot(direction.normalized()) < .72:
		return Vector3.INF
	var start := feet + Vector3.UP * .48
	var end := global_position + Vector3.UP * .48
	var ray := PhysicsRayQueryParameters3D.create(start, end, QUERY_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.rid not in surface_ids:
		return Vector3.INF
	var at: Vector3 = hit.position
	if (at - feet).slide(Vector3.UP).length() > WORK_REACH or not world.field_env.travel_clear(feet, Vector3(at.x, feet.y, at.z)):
		return Vector3.INF
	return at

func _actor_available() -> bool:
	var display: Node3D = world.hero_model if world.player_character() == 1 else world.player_wardrobe.visual
	return world.reset_time <= 0. and world.hurt_time <= 0. and is_instance_valid(display) and display.is_visible_in_tree() and world.actor.is_visible_in_tree()

func blocks_orbit(feet: Vector3) -> bool:
	return working and not world.runner_requested_motion and _actor_available() and not world.field_env.is_inside_camp(feet)

func clear_pose() -> void:
	if is_instance_valid(alternative_motion.rig): alternative_motion.clear_pose()

func _remember_pose(motion) -> void:
	held_rig = motion.rig
	for name_: StringName in ARM_JOINTS:
		var joint := held_rig.find_bone(name_)
		held_rotations[joint] = held_rig.get_bone_pose_rotation(joint)
	var source = world.character_motion
	var pelvis: int = world.gait_motor.pelvis_index
	held_hips = Vector3.ZERO
	if source.support_base.has(pelvis):
		var bind: Transform3D = source.support_base[pelvis]
		var offset: Vector3 = source.rig.get_bone_pose_position(pelvis) - bind.origin
		var parent: int = source.rig.get_bone_parent(pelvis)
		held_hips = source.rig.global_basis * source.rig.get_bone_global_pose(parent).basis * offset

func _release_pose(dt: float) -> bool:
	var visible_rig: Skeleton3D = world.character_motion.rig if world.player_character() == 1 else world.player_wardrobe.target
	if release_left <= 0.0 or not _actor_available() or not is_instance_valid(held_rig) or held_rig != visible_rig:
		release_left = 0.0
		return false
	var gain := smoothstep(0.0, 1.0, release_left / RELEASE_SECONDS)
	var motion = world.character_motion
	# Keep both boot contacts while the weight from the donor returns to the hips.
	if not held_hips.is_zero_approx():
		motion.support_base = world.gait_motor.support_action(held_hips * gain)
	if world.player_character() != 1:
		world.player_wardrobe.update_pose(0.0)
		motion = alternative_motion
	for joint: int in held_rotations:
		var animated := held_rig.get_bone_pose_rotation(joint)
		motion.original_rotations[joint] = animated
		held_rig.set_bone_pose_rotation(joint, animated.slerp(held_rotations[joint], gain))
	release_left = maxf(0.0, release_left - dt)
	return true

func cancel() -> void:
	release_left = 0.0
	working = false
	handoff = 0.
	planted_time = 0.0
	contact_spent = false
	elapsed = 0.
	if is_instance_valid(tool): tool.hide()

func advance(dt: float) -> bool:
	feedback_left = maxf(0., feedback_left - dt)
	impact.visible = feedback_left > 0.
	if return_left > 0.:
		return_left = maxf(0., return_left - dt)
		if return_left == 0.: supply = MAX_STOCK
	var feet: Vector3 = world.actor.global_position
	header.visible = feet.distance_squared_to(global_position) < 14.
	var title := "%d fuel left" % supply
	if supply == 0: title = "Refills in %ds" % ceili(return_left)
	if header.text != title: header.text = title
	stock_display[0].visible = supply > 0
	stock_display[1].visible = supply > 4
	var selected: bool = world.context.selected() == ID and not world.snow_truck.mounted and not world.persist_blocked
	var at := working_face(feet) if selected else Vector3.INF
	# The last can can empty the donor before the current recovery pose ends.
	if selected == false and working and contact_spent and supply == 0 and not world.runner_requested_motion and _actor_available():
		at = impact.global_position
	if not at.is_finite():
		if working:
			cancel()
			release_left = RELEASE_SECONDS
		return _release_pose(dt)
	if not working:
		world.character_motion.cancel()
		world.character_kit.rest()
		working = true
	handoff = minf(.10, handoff + dt)
	var previous := elapsed
	elapsed = minf(CYCLE, elapsed + dt)
	var phase := elapsed / CYCLE
	var motion = world.character_motion
	# The braking leg owns the hips until its last support beat ends.
	# Settle into the donor reach from the actual handoff frame.
	planted_time = 0.0 if world.gait_motor.procedural_steps_active else minf(.12, planted_time + dt)
	var pose: Dictionary = motion.select(0., world.actor.rotation.y, world.actor.rotation.y, &"dismantle", phase, motion.LEAD)
	pose["support_weight"] = smoothstep(0.0, .12, planted_time)
	motion.pose(pose, .94, at, {}, true)
	if world.player_character() != 1:
		var wardrobe = world.player_wardrobe
		wardrobe.update_pose(0.)
		if alternative_motion.rig != wardrobe.target:
			alternative_motion = preload("res://field_character_motion.gd").new()
			if not alternative_motion.bind(world.actor, wardrobe.visual, null):
				cancel()
				return false
		motion = alternative_motion
	var fit: Dictionary = PRY_FITS[world.player_character()]
	last_contact_error = motion.fit_pry(tool, TIP, at, phase, smoothstep(0., .10, handoff), fit)
	_remember_pose(motion)
	tool.visible = handoff >= .10
	if not contact_spent and previous < CYCLE * CONTACT_PHASE and phase >= CONTACT_PHASE:
		contact_spent = true
		if last_contact_error <= CONTACT_TOLERANCE and supply > 0:
			_commit(at, feet)
	if elapsed >= CYCLE:
		elapsed = 0.
		contact_spent = false
		if supply == 0: cancel()
	return true

func _commit(at: Vector3, feet: Vector3) -> void:
	var before: int = world.drop_id
	supply -= 1
	if supply == 0: return_left = RETURN_SECONDS
	# Set the ejection point outside the solid donor on the worker's side.
	var outward := (feet - at).slide(Vector3.UP).normalized()
	var ejection := Vector3(at.x, 0., at.z) + outward * .61
	world._make_drops("fuel", ejection, 1, false)
	world._checkpoint_lifecycle()
	if world.persist_blocked:
		world._remove_drop("fuel-%d" % world.drop_id)
		world.drop_id = before
		supply += 1
		return_left = 0.
		cancel()
		return
	impact.global_position = at
	feedback_left = 0. if world.access.values.reduced_motion else .10
	world._event("pry_fuel", at)
