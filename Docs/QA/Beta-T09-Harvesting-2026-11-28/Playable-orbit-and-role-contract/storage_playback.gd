extends "res://tests/qa_storage_stream.gd"

var capture_port := OS.get_environment("HLC_APRON_PORT").to_int()
var socket := StreamPeerTCP.new()
var tick_count := 0
var frames_count := 0
var stages := []

func sample() -> void:
	await physics_frame
	await process_frame
	if capture_port > 0 and tick_count % 4 == 0:
		RenderingServer.force_draw(false, 1. / 60.)
		var shot := root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		assert(socket.put_data(shot.get_data()) == OK)
		frames_count += 1
	tick_count += 1

func stage(label: String) -> void:
	stages.append({"frame":frames_count,"tick":tick_count,"stage":label,"player":str(field.actor.global_position),
		"carried":field.inventory.carried.duplicate(),"stored":field.inventory.stored.duplicate(), "paid":field.inventory.paid.duplicate(true)})

func route() -> void:
	if capture_port > 0:
		socket.connect_to_host("127.0.0.1", capture_port)
		for i in 180:
			socket.poll()
			if socket.get_status()==StreamPeerTCP.STATUS_CONNECTED: break
			OS.delay_msec(10)
			await process_frame
		assert(socket.get_status()==StreamPeerTCP.STATUS_CONNECTED)
	for id in ["center_hearth","expansion_1","storage_wood"]: open_site(id)
	field.encounters.remaining=600.
	for enemy in field.enemies.duplicate(): field.encounters._remove(enemy)
	field.actor.position = field.depot.APRON + Vector3(0,0,2.05)
	field.camera.global_position = field.actor.global_position + field.camera_follow_offset
	origin = Vector2(54., float(root.size.y)-48.)
	for row in [["wood",10],["meat",20],["stone",4]]: supply(row[0],row[1])
	field.carry.sync()
	field._persist_world()
	var before: Dictionary = field.inventory.paid.duplicate(true)
	stage("mixed load approaches")
	var apron: Vector3 = field.depot.APRON + Vector3(0,0,.12)
	var reached := false
	for i in 200:
		reached = move_to([apron.x,apron.z], .15)
		await sample()
		if reached: break
	steer(Vector2.ZERO)
	stage("loading apron reached")
	for i in 96: await sample()
	stage("visible deposit complete")
	verify("Touch reaches the loading apron", reached and field.depot.at_apron(field.actor.position))
	verify("Owned wood and meat unload once with stone still carried",field.inventory.stored.meat==20 and field.inventory.stored.wood==10 and field.inventory.carried.stone==4 and field.inventory.paid==before)
	verify("The food shelf reaches its correct balance",field.depot.labels.meat.text=="200" and field.depot.bins.meat.visible)
	if capture_port > 0: socket.disconnect_from_host()
	print("APRON_MOVIE ",JSON.stringify({"frames":frames_count,"marks":stages,"checks":checks}))
	field._persist_world()
