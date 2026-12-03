extends "res://tests/qa_storage_stream.gd"

var port := OS.get_environment("HLC_FENCE_PORT").to_int()
var socket := StreamPeerTCP.new()
var route_tick := 0
var frame_id := 0
var marks := []

func observe(record := true) -> void:
	await physics_frame
	await process_frame
	if record and port > 0 and route_tick % 4 == 0:
		RenderingServer.force_draw(false, 1. / 60.)
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		assert(socket.put_data(shot.get_data()) == OK)
		frame_id += 1
	route_tick += 1

func mark(label: String, source: Node3D) -> void:
	marks.append({"case":label,"tick":route_tick,"frame":frame_id,"strikes":source.strikes,
		"actor":str(field.actor.global_position),"target":str(source.global_position),
		"orbit_active":field.character_kit.active,"tool":field.character_kit.equipped,
		"visible":source.is_visible_in_tree(),"select":field.context.selected()})

func approach(target: Vector3, limit: int) -> bool:
	for tick in limit:
		var reached := move_to([target.x,target.z], .17)
		await observe()
		if reached: return true
	steer(Vector2.ZERO)
	return false

func route() -> void:
	if port > 0:
		socket.connect_to_host("127.0.0.1",port)
		for i in 180:
			socket.poll()
			if socket.get_status()==StreamPeerTCP.STATUS_CONNECTED: break
			OS.delay_msec(10)
			await process_frame
		assert(socket.get_status()==StreamPeerTCP.STATUS_CONNECTED)
	open_site("center_hearth")
	field.encounters.remaining=600.
	for enemy in field.enemies.duplicate(): field.encounters._remove(enemy)
	var gate: Node3D = field.gates[1]
	var wall: Vector3 = gate.global_position + Vector3.BACK * 2.48
	var inside := wall + Vector3.LEFT * 1.25
	var outside := wall + Vector3.RIGHT * 3.45
	var acquired: Node3D = field.add_resource_source("t09-open-snow-stone","stone",Vector2(outside.x,outside.z+4.0))
	var protected_source: Node3D = field.add_resource_source("t09-inside-fence-stone","stone",Vector2(inside.x,inside.z))
	field.actor.global_position = wall + Vector3.RIGHT * 3.1
	camera.global_position = field.actor.global_position + field.camera_follow_offset
	origin = Vector2(54.,float(root.size.y)-48.)
	for i in 14: await observe()
	mark("out of range",protected_source)
	var stopped := await approach(wall+Vector3.RIGHT*.69,100)
	steer(Vector2.ZERO)
	for i in 112: await observe()
	mark("solid wall blocks the active orbit",protected_source)
	var still_blocked: bool = protected_source.strikes==0 and field.character_kit.active and not gate.target_open
	var started_hits: int = field.contacts.size()
	var target: Vector3 = acquired.global_position + Vector3.RIGHT * 1.22
	var reached := await approach(target,150)
	steer(Vector2.ZERO)
	for i in 240:
		await observe()
		if not field.is_source_available("t09-open-snow-stone"): break
	for i in 21: await observe()
	mark("reachable alternate source depleted",acquired)
	var own: Array = field.contacts.slice(started_hits).filter(func(row):return row.target==acquired.name)
	verify("Normal touch arrives near the closed wall",stopped)
	verify("The active orbit cannot debit a source through the wall",still_blocked and protected_source.strikes==0)
	verify("Moving onto open snow finds a reachable target", reached)
	verify("Three accepted turns deplete only the reachable material",own.size()==3 and not field.is_source_available("t09-open-snow-stone"))
	if port > 0: socket.disconnect_from_host()
	print("FENCED_MOVIE ",JSON.stringify({"frames":frame_id,"stages":marks,"checks":checks,"accepted_target_hits":own}))
