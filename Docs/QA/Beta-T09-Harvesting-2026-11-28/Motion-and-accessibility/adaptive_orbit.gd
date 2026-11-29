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
	var center := Vector2(root.size) * Vector2(.59,.43)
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

func inspect_source(kind: String, amount: int, number: int) -> void:
	stage=kind
	if port > 0 or not output_path.is_empty(): pinch(2. if kind=="stone" else 1.)
	zoom_at_source[kind] = field.get_zoom_ratio()
	var identifier := "t09-play-"+kind
	var center := Vector3(35. + number * 8., 0., 21.)
	var node: Node3D = field.add_resource_source(identifier, kind, Vector2(center.x, center.z))
	field.actor.global_position = center + Vector3.RIGHT * 2.65
	camera.global_position = field.actor.global_position + field.camera_follow_offset
	field.character_kit.rest()
	var start_count: int = field.inventory.carried[kind]
	var first_event: int = field.events.size()
	var first_contact: int = field.contacts.size()
	var target_name := String(node.name)
	phase_tick = 0
	var stop := center + Vector3.RIGHT * 1.23
	note(kind, "approach")
	for i in 70:
		var reached := move_to([stop.x, stop.z], .13)
		await advance_sample()
		if reached: break
	steer(Vector2.ZERO)
	var strikes := 0
	var observed := false
	for i in 256:
		await advance_sample()
		if node.strikes > strikes:
			strikes = node.strikes
			note(kind,"impact",{"remaining":node.strikes,"tool":field.character_kit.equipped})
		if not field.is_source_available(identifier):
			observed = true
			note(kind, "depleted")
			break
	for i in 80:
		if field.inventory.carried[kind] >= start_count + amount:
			steer(Vector2.ZERO)
			break
		var close: Vector3 = center
		for drop in field.drops.values():
			if drop.kind == kind:
				var at: Vector3 = drop.at
				if close == center or at.distance_to(field.actor.global_position) < close.distance_to(field.actor.global_position):
					close = at
		move_to([close.x, close.z], .22)
		await advance_sample()
	steer(Vector2.ZERO)
	var pickup: int = field.inventory.carried[kind]-start_count
	note(kind, "pickup", {"actual":pickup,"expected":amount})
	for i in 24: await advance_sample()
	# Move the lead outward during the cooldown so the returned source stays visible.
	var outward := center + Vector3.RIGHT * 3.1
	for i in 90:
		var reached := move_to([outward.x, outward.z], .2)
		await advance_sample(false)
		if reached: break
	steer(Vector2.ZERO)
	for i in 300:
		await advance_sample(false)
		if field.is_source_available(identifier):
			break
	for i in 24: await advance_sample()
	var impacts: int = field.events.slice(first_event).filter(func(row):return row.event=="impact_"+kind).size()
	var target_contacts: Array = field.contacts.slice(first_contact).filter(func(row):return String(row.target)==target_name)
	var contacts := target_contacts.size()
	results[kind] = {"strikes":strikes,"contacts":contacts,"accepted_target_contacts":target_contacts,"target":target_name,"any_same_kind_cues":impacts,"depleted":observed,"gathered":pickup,"expected":amount,
		"respawn":field.is_source_available(identifier),"pass":contacts==3 and observed and pickup==amount and field.is_source_available(identifier)}
	note(kind, "returned", results[kind])
	field.unload_resource_source(identifier)

func inspect_combat() -> void:
	stage="wolf"
	if port > 0: pinch(1.)
	var at := Vector3(34., 0., 34.)
	var stand := at + Vector3.RIGHT * 2.80
	field.actor.global_position = stand
	camera.global_position = stand + field.camera_follow_offset
	field.character_kit.rest()
	var wolf: Node3D = field.encounters._add(at,false,841,at)
	var hp0: int = wolf.hp
	var contacts_before: int = field.contacts.size()
	var events_before: int = field.events.size()
	phase_tick = 0
	note("enemy","approach")
	for i in 130:
		var target: Vector3 = wolf.global_position + Vector3.RIGHT * 1.25
		move_to([target.x,target.z], .20)
		await advance_sample()
		if wolf.hp < hp0:
			steer(Vector2.ZERO)
			break
	var attacks: Array = field.events.slice(events_before).filter(func(row): return row.event=="player_attack")
	var hits: Array = field.contacts.slice(contacts_before).filter(func(row):return String(row.target)==String(wolf.name))
	combat = {"actual_damage":hp0-int(wolf.hp),"player_attack_events":attacks.size(),
		"registered_orbit_hits":hits,"equipped":field.character_kit.equipped,
		"pass":wolf.hp < hp0 and attacks.size()>0 and not hits.is_empty() and field.character_kit.equipped=="axe"}
	for i in 18: await advance_sample()
	if is_instance_valid(wolf) and wolf in field.enemies: field.encounters._remove(wolf)
	steer(Vector2.ZERO)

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
	
	await inspect_combat()
	if port > 0: socket.disconnect_from_host()
	print("NATURAL_PLAYBACK ", JSON.stringify({"frames": frame,"markers":markers,"checks":results,"role":role,"visible_player_rig":visible_character,"combat":combat,"wrong_tool_ticks":wrong_tool_ticks,"zoom_at_source":zoom_at_source,"adaptive_frames":admissions}))
	for i in 2: await process_frame
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	quit(int(results.values().any(func(r): return not r.pass) or not combat.pass or wrong_tool_ticks != 0))
