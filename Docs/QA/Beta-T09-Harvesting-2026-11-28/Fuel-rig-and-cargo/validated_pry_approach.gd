extends "res://tests/field_route.gd"

const Opening = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const VIEW := Vector2i(240, 208)
const ANGLES := [0., -90., -145., 180., 90., 45.]
const DIAGNOSTIC_LAYER := 1 << 19
var diagnostic := Camera3D.new()
var socket := StreamPeerTCP.new()
var port := OS.get_environment("HLC_PRY_FILM_PORT").to_int()
var sample_index := 0
var frame := 0
var role := 0
var trace: FileAccess
var results := {}
var floor_mesh := MeshInstance3D.new()
var measure := {}

var pose_output := OS.get_environment("HLC_PRY_POSES")
var poses: FileAccess
var tick_scale := 1

func save_pose(rig: Skeleton3D, tool: Node3D, donor: Node3D) -> void:
	if pose_output.is_empty(): return
	if poses == null:
		var names := []
		for joint in rig.get_bone_count(): names.append(rig.get_bone_name(joint))
		var names_file := FileAccess.open(pose_output.path_join("bones-%d.json" % role), FileAccess.WRITE)
		names_file.store_string(JSON.stringify(names))
		poses = FileAccess.open(pose_output.path_join("poses-%d.f32" % role),FileAccess.WRITE)
	var values := PackedFloat32Array([float(sample_index), donor.elapsed])
	for joint in rig.get_bone_count()+1:
		var part := tool.global_transform if joint == rig.get_bone_count() else rig.global_transform * rig.get_bone_global_pose(joint)
		for point in [part.basis.x,part.basis.y,part.basis.z,part.origin]:
			values.append_array([point.x,point.y,point.z])
	poses.store_buffer(values.to_byte_array())

func isolate(parent: Node3D) -> void:
	for part in parent.find_children("*", "GeometryInstance3D", true, false):
		if part is MeshInstance3D or part is MultiMeshInstance3D:
			part.layers |= DIAGNOSTIC_LAYER

func initialize_diagnostic() -> void:
	var snow := PlaneMesh.new()
	snow.size = Vector2(10., 10.)
	var base := StandardMaterial3D.new()
	base.albedo_color = Color("#b9cfda")
	base.roughness = 1.0
	snow.material = base
	floor_mesh.mesh = snow
	floor_mesh.layers = DIAGNOSTIC_LAYER
	root.add_child(floor_mesh)
	floor_mesh.global_position = Vector3(13.3, -.018, -12.3)
	isolate(field.hero_model)
	isolate(field.fuel_salvage)
	isolate(field.carry.rack)
	for slot in field.character_kit.slots:
		isolate(slot.axe)

func record_fit() -> void:
	var donor = field.fuel_salvage
	if not donor.working or not donor.tool.visible: return
	var motion = field.character_motion if role == 1 else donor.alternative_motion
	save_pose(motion.rig,donor.tool,donor)
	var fit: Dictionary = donor.PRY_FITS[role]
	var right: int = motion.arms[1][2]
	var frame: Transform3D = motion.rig.get_bone_global_pose(right)
	var palm: Vector3 = motion.rig.to_global(frame * (fit.palm as Vector3))
	var handle: Vector3 = donor.tool.to_global(fit.grip)
	measure["palm_samples"] += 1
	measure["max_palm_error_m"] = maxf(measure.max_palm_error_m,palm.distance_to(handle))
	var tip: Vector3 = donor.tool.to_global(donor.TIP)
	if donor.feedback_left > 0. and absf(donor.elapsed/donor.CYCLE-donor.CONTACT_PHASE)<.045:
		measure["contact_samples"] += 1
		measure["max_contact_error_m"] = maxf(measure.max_contact_error_m,tip.distance_to(donor.impact.global_position))


func sample(detail: String, capture := true) -> void:
	await physics_frame
	await process_frame
	record_fit()
	if capture and port > 0 and sample_index % 4 == 0:
		var actor: Node3D = field.actor
		var aim := actor.global_position + Vector3.UP * .81 + actor.global_basis.z * .18
		var strip := Image.create_empty(VIEW.x * 3, VIEW.y * 2, false, Image.FORMAT_RGB8)
		var index := 0
		for angle in ANGLES:
			var theta := deg_to_rad(angle)
			var offset := (actor.global_basis.z * cos(theta) + actor.global_basis.x * sin(theta)) * 3.3
			diagnostic.global_position = aim + offset + Vector3.UP * .67
			diagnostic.look_at(aim)
			diagnostic.force_update_transform()
			RenderingServer.force_draw(false, 1. / 60.)
			var shot := root.get_texture().get_image()
			assert(shot.get_size() == VIEW)
			shot.convert(Image.FORMAT_RGB8)
			strip.blit_rect(shot, Rect2i(Vector2i.ZERO, VIEW), Vector2i(index % 3 * VIEW.x, floori(index / 3.) * VIEW.y))
			index += 1
		assert(socket.put_data(strip.get_data()) == OK)
		var donor = field.fuel_salvage
		trace.store_line(JSON.stringify({"frame":frame,"role":role,"phase":detail,"sample":sample_index,
			"working":donor.working,"cycle":donor.elapsed,"stock":donor.supply,"visible_pry":donor.tool.visible,
			"orbit":field.character_kit.active,"actor_position":str(actor.global_position)}))
		frame += 1
	sample_index += 1

func inspect_role(number: int) -> void:
	poses = null
	role = number
	measure = {"palm_samples":0,"max_palm_error_m":0.,"contact_samples":0,"max_contact_error_m":0.}
	var donor = field.fuel_salvage
	var at: Vector3 = donor.SITE
	var side := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(OS.get_environment("HLC_PRY_BEARING").to_float()))
	var near := at + side * 1.45
	var far := at + side * 2.7
	field.actor.global_position = far
	field.actor.rotation.y = atan2(-side.x,-side.z)
	assert(field.set_player_character(role) or field.player_character() == role)
	if role != 1 and port > 0: isolate(field.player_wardrobe.visual)
	for i in 9 * tick_scale: await sample("settled", false)
	var initial_stock: int = donor.supply
	for i in 75 * tick_scale:
		var reached := move_to([near.x, near.z], .18)
		await sample("approach", i > 7)
		if reached: break
	steer(Vector2.ZERO)
	var hit := false
	for i in 111 * tick_scale:
		await sample("work")
		if donor.supply == initial_stock - 1: hit = true
		if hit and donor.working and donor.elapsed < .025:
			break
	var recovered: bool = hit and donor.elapsed < .025
	for i in 15 * tick_scale: await sample("second_anticipation")
	var preempted: bool = donor.working and donor.elapsed > .08 and donor.elapsed < donor.CYCLE * donor.CONTACT_PHASE
	for i in 54 * tick_scale:
		var reached := move_to([far.x, far.z], .19)
		await sample("leave_before_contact")
		if reached: break
	steer(Vector2.ZERO)
	for i in 18 * tick_scale: await sample("ordinary_orbit")
	var safe: bool = field.character_kit.active and not donor.tool.visible and not donor.working
	results[str(role)] = {"one_contact":donor.supply==initial_stock-1, "complete_cycle":recovered,
		"interrupted_before_contact":preempted, "returned_to_orbit":safe}
	print("PRY_ROLE ", role, " ", JSON.stringify({"checks":results[str(role)],"measurement":measure}))

func run() -> void:
	if not pose_output.is_empty():
		Engine.physics_ticks_per_second = 120
		tick_scale = 2
	if port > 0:
		root.size = VIEW
		socket.connect_to_host("127.0.0.1", port)
		for i in 180:
			socket.poll()
			if socket.get_status()==StreamPeerTCP.STATUS_CONNECTED: break
			OS.delay_msec(10)
			await process_frame
		assert(socket.get_status()==StreamPeerTCP.STATUS_CONNECTED)
		trace = FileAccess.open(OS.get_environment("HLC_PRY_OUTPUT").path_join("Frames.jsonl"), FileAccess.WRITE)
	field = Opening.instantiate()
	root.add_child(field)
	current_scene = field
	camera = field.camera
	origin = Vector2(52., float(root.size.y)-42.)
	for i in 9: await physics_frame
	for enemy in field.enemies.duplicate(): field.encounters._remove(enemy)
	field.encounters.remaining = 600.
	if port > 0:
		diagnostic.projection = Camera3D.PROJECTION_ORTHOGONAL
		diagnostic.size = 2.39
		diagnostic.near = .1
		diagnostic.far = 27.
		diagnostic.cull_mask = DIAGNOSTIC_LAYER
		initialize_diagnostic()
		root.add_child(diagnostic)
		diagnostic.current = true
		for canvas in field.find_children("*", "CanvasLayer", true, false): canvas.hide()
		for text in field.find_children("*", "Label3D", true, false): text.layers = 2
	var selected := OS.get_environment("HLC_PRY_ONLY").to_int()
	for number in range(1,5):
		if selected == 0 or selected == number:
			await inspect_role(number)
	if port > 0:
		trace.close()
		socket.disconnect_from_host()
		diagnostic.queue_free()
		floor_mesh.queue_free()
	else:
		diagnostic.free()
		floor_mesh.free()
	poses = null
	print("PRY_PLAYBACK ", JSON.stringify({"frames":frame,"checks":results}))
	await Session.drain_field_audio(self, field)
	field.queue_free()
	await process_frame
	quit(int(results.values().any(func(r): return r.values().has(false))))
