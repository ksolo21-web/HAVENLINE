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
var capture := AudioEffectCapture.new()
var mix_socket := StreamPeerTCP.new()
var heard := []
var audio_start := 0
var audio_samples := 0
var record_audio := OS.has_environment("HLC_MIX_PORT")

func write_mix() -> void:
	if not record_audio: return
	var ready := capture.get_frames_available()
	if ready <= 0: return
	var wave := PackedFloat32Array()
	for sample in capture.get_buffer(ready): wave.append_array([sample.x,sample.y])
	assert(mix_socket.put_data(wave.to_byte_array()) == OK)
	audio_samples += ready

var zoom_at_source := {}

func advance_sample(record := true) -> void:
	if record_audio: OS.delay_msec(16)
	await physics_frame
	await process_frame
	write_mix()
	if field.character_kit.active and field.character_kit.equipped != "axe":
		wrong_tool_ticks += 1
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
	if port > 0: pinch(2. if kind=="stone" else 1.)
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
	if port > 0: pinch(1.)
	var at := Vector3(34., 0., 34.)
	var stand := at + Vector3.RIGHT * 2.80
	field.actor.global_position = stand
	camera.global_position = stand + field.camera_follow_offset
	field.character_kit.rest()
	var wolf: Node3D = field.encounters._add(at,false,841,at)
	var wolf_name := String(wolf.name)
	var taken: int = field.inventory.carried.meat
	var contacts_before: int = field.contacts.size()
	var events_before: int = field.events.size()
	phase_tick = 0
	note("enemy","approach")
	for i in 360:
		if is_instance_valid(wolf) and wolf.hp > 0:
			var target: Vector3 = wolf.global_position + Vector3.RIGHT * 1.11
			move_to([target.x,target.z], .14)
		elif field.inventory.carried.meat < taken + field.HarvestYields.WOLF:
			for drop in field.drops.values():
				if drop.kind == "meat":
					move_to([drop.at.x,drop.at.z],.09)
					break
		else:
			steer(Vector2.ZERO)
			break
		await advance_sample()
	var events: Array = field.events.slice(events_before)
	var hits: Array = field.contacts.slice(contacts_before).filter(func(row):return String(row.target)==wolf_name)
	var defeated := events.filter(func(row):return row.event=="defeat").size()
	var collected: int = field.inventory.carried.meat-taken
	combat={"defeats":defeated,"registered_hits":hits,"meat_picked_up":collected,"expected":field.HarvestYields.WOLF,
		"pass":defeated==1 and hits.size()==3 and collected==field.HarvestYields.WOLF}
	note("enemy","meat carried",combat)
	steer(Vector2.ZERO)
	for i in 45: await advance_sample()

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
	if record_audio:
		capture.buffer_length = 1.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index("Field Output"),capture)
		mix_socket.connect_to_host("127.0.0.1",OS.get_environment("HLC_MIX_PORT").to_int())
		for i in 180:
			mix_socket.poll()
			if mix_socket.get_status() == StreamPeerTCP.STATUS_CONNECTED: break
			OS.delay_msec(10)
		assert(mix_socket.get_status() == StreamPeerTCP.STATUS_CONNECTED)
		audio_start = Time.get_ticks_msec()
		field.sound.cue_started.connect(func(event: String,cue_clock: float,slot: int):
			heard.append({"event":event,"clock":cue_clock,"at_ms":Time.get_ticks_msec()-audio_start,"voice":slot}))
		field.sound._focused = true
		field.sound._sync_silence()
	origin = Vector2(54., float(root.size.y) - 48.)
	for i in 9: await physics_frame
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
	if record_audio:
		mix_socket.disconnect_from_host()
		print("FIELD_MIX ",JSON.stringify({"frames":audio_samples,"hz":AudioServer.get_mix_rate(),"lost":capture.get_discarded_frames(),"cues":heard}))

	print("NATURAL_PLAYBACK ", JSON.stringify({"frames": frame,"markers":markers,"checks":results,"role":role,"visible_player_rig":visible_character,"combat":combat,"wrong_tool_ticks":wrong_tool_ticks,"zoom_at_source":zoom_at_source}))
	for i in 2: await process_frame
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	quit(int(results.values().any(func(r): return not r.pass) or not combat.pass or wrong_tool_ticks != 0))
