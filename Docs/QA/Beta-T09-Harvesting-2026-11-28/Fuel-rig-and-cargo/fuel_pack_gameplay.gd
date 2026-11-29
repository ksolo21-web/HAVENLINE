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
var captured := false
var output := OS.get_environment("HLC_PRY_OUTPUT")

func capture_gameplay() -> void:
	var screen := root.get_texture().get_image()
	assert(screen.save_jpg(output.path_join("Fuel-pack-1x.jpg"),.83)==OK)
	field.set_zoom_ratio(2.0)
	RenderingServer.force_draw(false,1. / 60.)
	screen=root.get_texture().get_image()
	assert(screen.save_jpg(output.path_join("Fuel-pack-2x.jpg"),.83)==OK)
	field.set_zoom_ratio(1.0)
	print("CARGO_FRAME ",str(screen.get_size())," exactly ",field.inventory.carried.fuel," fuel; fixed camera")

var floor_mesh := MeshInstance3D.new()
var key_light := DirectionalLight3D.new()
var measure := {}

func isolate(parent: Node3D) -> void:
	for part in parent.find_children("*", "GeometryInstance3D", true, false):
		if part is MeshInstance3D or part is MultiMeshInstance3D:
			part.layers |= DIAGNOSTIC_LAYER

func initialize_diagnostic() -> void:
	var light := Environment.new()
	light.background_mode = Environment.BG_COLOR
	light.background_color = Color("#94a9b8")
	light.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	light.ambient_light_color = Color("#f2f5ff")
	light.ambient_light_energy = .80
	diagnostic.environment = light
	root.add_child(key_light)
	key_light.rotation_degrees = Vector3(-65., -30., 0.)
	key_light.light_cull_mask = DIAGNOSTIC_LAYER
	key_light.light_energy = .85
	key_light.shadow_enabled = true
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
	if not captured and field.inventory.carried.fuel==1 and field.carry.flights.is_empty() and not output.is_empty():
		captured = true
		RenderingServer.force_draw(false,1. / 60.)
		capture_gameplay()
	if not donor.working or not donor.tool.visible: return
	var motion = field.character_motion if role == 1 else donor.alternative_motion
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
	role = number
	measure = {"palm_samples":0,"max_palm_error_m":0.,"contact_samples":0,"max_contact_error_m":0.}
	var donor = field.fuel_salvage
	var at: Vector3 = donor.SITE
	var near := at + Vector3.RIGHT * 1.45
	var far := at + Vector3.RIGHT * 2.7
	field.actor.global_position = far
	camera.global_position = far + field.camera_follow_offset
	field.actor.rotation.y = -PI * .5
	assert(field.set_player_character(role) or field.player_character() == role)
	if role != 1 and port > 0: isolate(field.player_wardrobe.visual)
	for i in 9: await sample("settled", false)
	var initial_stock: int = donor.supply
	for i in 75:
		var reached := move_to([near.x, near.z], .18)
		await sample("approach", i > 7)
		if reached: break
	steer(Vector2.ZERO)
	var hit := false
	for i in 111:
		await sample("work")
		if donor.supply == initial_stock - 1: hit = true
		if hit and donor.working and donor.elapsed < .025:
			break
	var recovered: bool = hit and donor.elapsed < .025
	for i in 15: await sample("second_anticipation")
	var preempted: bool = donor.working and donor.elapsed > .08 and donor.elapsed < donor.CYCLE * donor.CONTACT_PHASE
	for i in 54:
		var reached := move_to([far.x, far.z], .19)
		await sample("leave_before_contact")
		if reached: break
	steer(Vector2.ZERO)
	for i in 46: await sample("ordinary_orbit")
	var safe: bool = field.character_kit.active and not donor.tool.visible and not donor.working
	results[str(role)] = {"one_contact":donor.supply==initial_stock-1, "complete_cycle":recovered,
		"interrupted_before_contact":preempted, "returned_to_orbit":safe}
	print("PRY_ROLE ", role, " ", JSON.stringify({"checks":results[str(role)],"measurement":measure}))

func run() -> void:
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
		diagnostic.size = 2.57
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
		key_light.queue_free()
	else:
		diagnostic.free()
		floor_mesh.free()
		key_light.free()
	print("PRY_PLAYBACK ", JSON.stringify({"frames":frame,"checks":results}))
	await Session.drain_field_audio(self, field)
	field.queue_free()
	await process_frame
	quit(int(results.values().any(func(r): return r.values().has(false))))
