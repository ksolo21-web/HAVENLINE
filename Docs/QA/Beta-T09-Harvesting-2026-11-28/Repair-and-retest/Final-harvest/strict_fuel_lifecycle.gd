extends "res://tests/field_route.gd"

const Session = preload("res://tests/lifecycle_test_profile.gd")
var media_socket := StreamPeerTCP.new()
var marks := []
var frames := 0
var ticks := 0

func capture_tick() -> void:
	await physics_frame
	await process_frame
	if ticks % 3 == 0:
		RenderingServer.force_draw(false, 1. / 60.)
		var image := root.get_texture().get_image()
		assert(image.get_size() == Vector2i(640,360))
		image.convert(Image.FORMAT_RGB8)
		assert(media_socket.put_data(image.get_data()) == OK)
		frames += 1
	ticks += 1

func hold(count: int) -> void:
	for i in count:
		await capture_tick()

func mark(label: String) -> void:
	var donor = field.fuel_salvage
	marks.append({"phase":label,"frame":frames,"tick":ticks,"stock":donor.supply,
		"fuel":field.inventory.carried.fuel,"display":donor.header.text,
		"display_visible":donor.header.visible,"stock_props":donor.stock_display.map(func(can): return can.visible)})

func walk(destination: Vector3) -> bool:
	for i in 105:
		var reached := move_to([destination.x,destination.z], .18)
		await capture_tick()
		if reached:
			return true
	return false

func run() -> void:
	var port := OS.get_environment("HLC_FUEL_STATE_PORT").to_int()
	assert(port > 0 and media_socket.connect_to_host("127.0.0.1",port)==OK)
	for i in 180:
		media_socket.poll()
		if media_socket.get_status()==StreamPeerTCP.STATUS_CONNECTED: break
		OS.delay_msec(10)
		await process_frame
	assert(media_socket.get_status()==StreamPeerTCP.STATUS_CONNECTED)
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene = field
	camera = field.camera
	for i in 10: await physics_frame
	origin = field.opening_hud.get_node("MovementThumbstick").position
	for enemy in field.enemies.duplicate(): field.encounters._remove(enemy)
	field.encounters.remaining = 600.
	var donor = field.fuel_salvage
	var at: Vector3 = donor.SITE
	var near := at + Vector3.RIGHT * 1.45
	var far := at + Vector3.RIGHT * 3.1
	field.actor.global_position = far
	camera.global_position = far + field.camera_follow_offset
	field.actor.rotation.y = -PI * .5
	assert(field.set_player_character(4))
	donor.restore({"stock":1,"return_left":0.})
	await hold(9)
	mark("last can before approach")
	var approached := await walk(near)
	steer(Vector2.ZERO)
	for i in 140:
		if donor.supply == 0 and field.inventory.carried.fuel == 1 and not donor.working: break
		await capture_tick()
	mark("last can picked up; donor depleted")
	var empty: bool = (
		donor.supply==0 and donor.return_left>88. and field.inventory.carried.fuel==1
		and donor.header.visible and donor.header.text.begins_with("Refills") and not donor.stock_display[0].visible
	)
	var withdrew := await walk(far)
	steer(Vector2.ZERO)
	mark("at safe distance before restored countdown")
	await hold(12)
	donor.restore({"stock":0,"return_left":.45})
	await hold(5)
	mark("valid countdown snapshot restored near refill")
	await hold(58)
	mark("donor visibly ready again")
	var returned: bool = (
		donor.supply==donor.MAX_STOCK and donor.header.text=="10 fuel left" and donor.header.visible
		and donor.stock_display[0].visible and donor.stock_display[1].visible and field.inventory.carried.fuel==1
	)
	var checks := {"approached":approached,"empty":empty,"withdrew":withdrew,"returned":returned}
	media_socket.disconnect_from_host()
	print("FUEL_LIFECYCLE ",JSON.stringify({"frames":frames,"checks":checks,"marks":marks}))
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	quit(int(checks.values().has(false)))
