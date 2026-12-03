extends "res://tests/qa_worker_jobs.gd"

var movie := OS.get_environment("T08_PORT") != ""
var socket := StreamPeerTCP.new()
var receipt_trace: Array[Dictionary] = []
var film_tick := 0
var source_tick := -1
var destination_tick := -1

func film_tick_at(focus: Vector3) -> void:
	var camera: Camera3D = game.camera
	camera.global_position = focus+game.camera_follow_offset
	camera.force_update_transform()
	await physics_frame
	await process_frame
	if film_tick%2==0:
		RenderingServer.force_draw(false,1./60.)
		var shot: Image = root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		if socket.put_data(shot.get_data())!=OK: check(false,"native worker frame reached the encoder")
	film_tick+=1

func run() -> void:
	assert(OS.get_environment("XDG_DATA_HOME").begins_with("/run/lock/havenline-beta-t08/"))
	if movie:
		root.size=Vector2i(960,540)
		root.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	game=load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	for i in 4: await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	worker=game.survivor
	setup_camp()
	game.actor.position=Vector3(-3.1,0,-3.9)
	var parked: Vector3 = game.actor.position
	var book = game.inventory
	var journal: Dictionary = book.settlement
	var prior_stock := int(book.stored.wood)
	var exchange = game.settlement_loop.exchange
	var pickup_frames := 0
	var deposit_frames := 0
	if movie:
		check(socket.connect_to_host("127.0.0.1",int(OS.get_environment("T08_PORT")))==OK,"connect worker capture")
		while socket.get_status()==StreamPeerTCP.STATUS_CONNECTING:
			await process_frame
			socket.poll()
		check(socket.get_status()==StreamPeerTCP.STATUS_CONNECTED,"worker recording ready")
	for frame in 2200:
		tick(1./60.)
		if worker.phase=="pickup" and source_tick<0:
			source_tick=frame
		if worker.phase=="unload" and destination_tick<0:
			destination_tick=frame
		if journal.worker_carry_token!="" and not receipt_trace.any(func(row):return row.stage=="source"):
			receipt_trace.append({"stage":"source","tick":frame,"pickup_token":journal.worker_carry_token,
				"stock":book.stored.wood,"location":str(worker.actor.position),"visuals":exchange.flights.size()})
		if source_tick>=0 and pickup_frames<72 and frame>=source_tick:
			if movie: await film_tick_at(worker.actor.global_position+Vector3.UP*.38)
			pickup_frames+=1
		if destination_tick>=0 and deposit_frames<94 and frame>=destination_tick:
			if movie: await film_tick_at(worker.actor.global_position.lerp(game.depot.house.global_position,.30))
			deposit_frames+=1
		if deposit_frames>=94 and journal.worker_deliveries>0: break
	var copy = game.Inventory.new()
	check(source_tick>=0 and destination_tick>source_tick and journal.worker_deliveries==1,"the real worker finds a tree, picks up timber, runs back and delivers")
	check(int(book.stored.wood)>prior_stock and book.carried.wood==0 and game.actor.position==parked,
		"autonomous transfer changed only the real worker and warehouse balances")
	check(copy.configure(book.configured_costs) and copy.restore(book.snapshot()),"first autonomous receipt balances in a cold load")
	if movie: socket.disconnect_from_host()
	print("TRANSFER_CLOSURE ",JSON.stringify({"check_count":checks.size(),"failures":errors,
		"source_tick":source_tick,"destination_tick":destination_tick,"receipts":receipt_trace,
		"film_ticks":film_tick,"recorded_pickup_ticks":pickup_frames,"recorded_deposit_ticks":deposit_frames}))
	await Session.drain_field_audio(self,game)
	game.queue_free()
	for i in 4: await process_frame
	quit(int(not errors.is_empty()))
