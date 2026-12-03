extends "res://tests/field_route.gd"

const Opening = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const REGIONS := {"wood": 3, "stone": 6, "slate": 7, "metal": 8, "coal": 9}
var port := OS.get_environment("HLC_NATURAL_FILM_PORT").to_int()
var socket := StreamPeerTCP.new()
var phase_tick := 0
var frame := 0
var markers := []
var results := {}
var role := 1
var combat := {}
var wrong_tool_ticks := 0
var zoom_at_source := {}
var output_path := OS.get_environment("HLC_ADAPTIVE_OUT")
var stage := ""
var admissions := []


func advance_sample(record := true) -> void:
	await physics_frame
	await process_frame
	if field.character_kit.active and field.character_kit.equipped != "axe":
		wrong_tool_ticks += 1
	if not output_path.is_empty() and record and stage in ["wood","stone"] and phase_tick in [14,56,125]:
		RenderingServer.force_draw(false,1. / 60.)
		var img := root.get_texture().get_image()
		var name := "%s-%03d.jpg" % [stage,phase_tick]
		assert(img.save_jpg(output_path.path_join(name),.75)==OK)
		admissions.append({"file":name,"bounds":[img.get_width(),img.get_height()],
			"zoom":field.get_zoom_ratio(),"actor":str(field.actor.global_position)})
	if record and port > 0 and phase_tick % 4 == 0:
		RenderingServer.force_draw(false, 1. / 60.)
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		assert(socket.put_data(shot.get_data()) == OK)
		frame += 1
	phase_tick += 1

func note(kind: String, action: String, data: Dictionary = {}) -> void:
	markers.append({"kind": kind, "action": action, "frame": frame, "phase_tick": phase_tick, "record": data})

func pinch(to: float) -> void:
	var ratio: float = field.get_zoom_ratio()
	if absf(ratio - to) < .01: return
	var center := root.get_visible_rect().size * Vector2(.59,.43)
	var length := 40.
	for id in 2:
		var side := -1. if id==0 else 1.
		var press := InputEventScreenTouch.new()
		press.index = 10 + id
		press.position = center + Vector2.RIGHT * length * side
		press.pressed = true
		field._input(press)
	for id in 2:
		var side := -1. if id==0 else 1.
		var drag := InputEventScreenDrag.new()
		drag.index = 10 + id
		drag.position = center + Vector2.RIGHT * length * side * to / ratio
		field._input(drag)
	for id in 2:
		var lift := InputEventScreenTouch.new()
		lift.index = 10 + id
		lift.position = center
		lift.pressed = false
		field._input(lift)

func follow(at: Vector3, ticks: int) -> bool:
	for tick in ticks:
		var reached := move_to([at.x, at.z], .16)
		await advance_sample()
		if reached: return true
	steer(Vector2.ZERO)
	return false

func target_hits(target: String, index: int) -> Array:
	return field.contacts.slice(index).filter(func(impact):return String(impact.target)==target)

func inspect_source(kind: String, amount: int, number: int) -> void:
	var first_zoom := 2. if kind == "stone" else 1.
	var last_zoom := 3. - first_zoom
	pinch(first_zoom)
	stage = kind
	var identifier := "t09-reentry-" + kind
	var center := Vector3(35. + number * 8., 0., 21.)
	var node: Node3D = field.add_resource_source(identifier, kind, Vector2(center.x,center.z))
	var target := String(node.name)
	var start_count: int = field.inventory.carried[kind]
	field.actor.global_position = center + Vector3.RIGHT * 3.4
	camera.global_position = field.actor.global_position + field.camera_follow_offset
	field.character_kit.rest()
	phase_tick = 0
	var first_contact: int = field.contacts.size()
	note(kind,"initial approach",{"zoom":field.get_zoom_ratio(),"target":target})
	var approached := await follow(center + Vector3.RIGHT * 1.29, 100)
	steer(Vector2.ZERO)
	for tick in 160:
		if node.strikes > 0: break
		await advance_sample()
	var before: int = node.strikes
	note(kind,"first impact",{"hits":before,"at":str(field.actor.global_position)})
	var flank := Vector3(1.,0., -.72 if kind=="stone" else .72).normalized()
	await follow(center + Vector3.RIGHT * 3.3, 90)
	var withdrew := await follow(center + flank * 5.4, 125)
	steer(Vector2.ZERO)
	var paused: int = node.strikes
	var mesh: MeshInstance3D = field.surfaces[node][0]
	var bounds: AABB = mesh.global_transform * mesh.get_aabb()
	var feet: Vector3 = field.actor.global_position
	var edge_distance := Vector2(feet.x,feet.z).distance_to(Vector2(clampf(feet.x,bounds.position.x,bounds.end.x),clampf(feet.z,bounds.position.z,bounds.end.z)))
	var extent: float = field.character_kit.maximum_radius()
	var clear := edge_distance > extent
	note(kind,"out of reach",{"hits":paused,"at":str(field.actor.global_position),"source_edge_distance":edge_distance,"orbit_envelope":extent})
	for tick in 70: await advance_sample()
	var no_ghost_hit: bool = clear and node.strikes == paused and field.is_source_available(identifier) and field.inventory.carried[kind] == start_count
	note(kind,"pause complete",{"hits":node.strikes,"no_ghost_hit":no_ghost_hit})
	pinch(last_zoom)
	var resumed_zoom: float = field.get_zoom_ratio()
	note(kind,"different flank and pinch",{"zoom":resumed_zoom})
	var resumed := await follow(center + flank * 1.24, 120)
	steer(Vector2.ZERO)
	for tick in 235:
		if not field.is_source_available(identifier): break
		await advance_sample()
	var exhausted: bool = not field.is_source_available(identifier)
	note(kind,"depleted",{"hits":node.strikes,"actually_depleted":exhausted})
	for tick in 80:
		if field.inventory.carried[kind] >= start_count + amount: break
		var closest := center
		for drop in field.drops.values():
			if drop.kind == kind:
				var at: Vector3 = drop.at
				if closest == center or at.distance_to(field.actor.global_position) < closest.distance_to(field.actor.global_position):
					closest = at
		move_to([closest.x,closest.z],.22)
		await advance_sample()
	steer(Vector2.ZERO)
	var quantity: int = field.inventory.carried[kind] - start_count
	note(kind,"picked up",{"units":quantity})
	await follow(center + flank * 3.1, 100)
	steer(Vector2.ZERO)
	var strikes: Array = target_hits(target,first_contact)
	for tick in 320:
		if field.is_source_available(identifier): break
		await advance_sample()
	var returned: bool = field.is_source_available(identifier)
	note(kind,"returned",{"present":returned})
	for tick in 20: await advance_sample()
	results[kind] = {"approached":approached,"withdrew":withdrew,"resumed":resumed,"hits_before_exit":before,
		"hits_during_pause":paused,"no_ghost_hit":no_ghost_hit,"stable_zoom":is_equal_approx(last_zoom,resumed_zoom),
		"contacts":strikes,"depleted":exhausted,"quantity":quantity,"expected":amount,"returned":returned,
		"pass":approached and withdrew and resumed and before==1 and paused==1 and no_ghost_hit and
			is_equal_approx(last_zoom,resumed_zoom) and exhausted and returned and quantity==amount and strikes.size()==3}
	field.unload_resource_source(identifier)

func run() -> void:
	if port > 0:
		socket.connect_to_host("127.0.0.1", port)
		for i in 180:
			socket.poll()
			if socket.get_status()==StreamPeerTCP.STATUS_CONNECTED: break
			OS.delay_msec(10)
			await process_frame
		assert(socket.get_status()==StreamPeerTCP.STATUS_CONNECTED)
	field = Opening.instantiate()
	root.add_child(field)
	current_scene = field
	camera = field.camera
	for i in 9: await physics_frame
	var stick: Control = field.opening_hud.get_node("MovementThumbstick")
	origin = stick.position
	print("ADAPTIVE_INPUT ",JSON.stringify({"view":str(root.get_visible_rect()),"raster":str(root.size),
		"stick_home":str(origin)}))
	role = maxi(1, OS.get_environment("HLC_ROLE").to_int())
	assert(field.set_player_character(role) or field.player_character()==role)
	for i in 4: await physics_frame
	var visible_character: bool = field.hero_model.is_visible_in_tree() if role==1 else field.player_wardrobe.visual.is_visible_in_tree()
	assert(visible_character and field.player_character()==role)
	for enemy in field.enemies.duplicate(): field.encounters._remove(enemy)
	field.encounters.remaining = 360.
	var order := 0
	var selected := OS.get_environment("HLC_NATURAL_ONLY").split(",", false)
	for resource: String in REGIONS:
		if selected.is_empty() or resource in selected:
			await inspect_source(resource, REGIONS[resource], order)
		order += 1
	
	if port > 0: socket.disconnect_from_host()
	print("REENTRY_PLAYBACK ", JSON.stringify({"frames": frame,"markers":markers,"checks":results,"role":role,"visible_player_rig":visible_character,"combat":combat,"wrong_tool_ticks":wrong_tool_ticks,"zoom_at_source":zoom_at_source,"adaptive_frames":admissions}))
	for i in 2: await process_frame
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	quit(int(results.values().any(func(r): return not r.pass) or wrong_tool_ticks != 0))
