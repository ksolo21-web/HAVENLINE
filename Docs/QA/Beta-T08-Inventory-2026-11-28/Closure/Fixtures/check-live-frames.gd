extends "res://tests/qa_worker_jobs.gd"

var exchange
var journal: Dictionary
var book
var movie := OS.get_environment("T08_PORT") != ""
var socket := StreamPeerTCP.new()
var trace: Array[Dictionary] = []
var native_output := OS.get_environment("T08_RECORD")
var frame_number := 0

func credit(kind: String, amount: int, reason: String) -> void:
	for i in amount:
		check(book.collect("probe-%s-%s-%d" % [reason,kind,i],kind),"stock credit " + reason)
	book.carried[kind] -= amount

func suspend_camera(center: Vector3) -> void:
	game.camera.global_position = center + game.camera_follow_offset
	game.camera.force_update_transform()

func render_frames(label: String, frames: int) -> void:
	for i in frames:
		game.actor.reset_physics_interpolation()
		worker.actor.reset_physics_interpolation()
		game.camera.reset_physics_interpolation()
		game.depot.house._physics_process(1./60.)
		game.depot._update_interior()
		# This fixture drives the normal presentation step with a fixed 60 Hz
		# clock, including renderer-independent shelf and counter reads.
		exchange.set_process(false)
		exchange.advance(1./60.)
		game.settlement_loop.conveyors.present()
		exchange.present_cash()
		game.counter.show_goods(journal)
		game.counter.show_cash(book.till_balance())
		var paths := []
		for effect in exchange.flights:
			if effect.t < 0.: continue
			effect.mesh.reset_physics_interpolation()
			paths.append({"kind":effect.kind,"to_pack":effect.to_pack,"worker":effect.actor==worker.actor,
				"from":str(effect.from),"at":str(effect.mesh.global_position),"target":str(
					exchange._pack_point(effect.kind,effect.actor) if effect.to_pack else effect.dock)})
		trace.append({"frame":frame_number,"scene":label,"paths":paths})
		for transfer in worker.delivery_stream:
			transfer.mesh.reset_physics_interpolation()
		if movie:
			await physics_frame
			await process_frame
		if movie and frame_number%2 == 0:
			RenderingServer.force_draw(false,1./60.)
			var shot: Image = root.get_texture().get_image()
			if i == 12 and not native_output.is_empty():
				shot.save_jpg(native_output.path_join(label+".jpg"),.87)
			shot.convert(Image.FORMAT_RGB8)
			check(socket.put_data(shot.get_data())==OK,"video frame arrived")
		frame_number += 1

func speed_check() -> void:
	var unchanged: Dictionary = book.snapshot()
	for i in 10:
		var kind: String = exchange.GOODS[i%4]
		var carrier: Node3D = game.actor if i%2==0 else worker.actor
		var source := Vector3(i*.09,0.,1.)
		exchange._draw(kind,60,source,true,carrier)
	check(exchange.flights.size()==48 and exchange.pending.size()==2,"60 requested visual packets queue past the 48-active bound")
	for i in 110: exchange.advance(1./60.)
	check(exchange.peak_flights==48 and exchange.flights.is_empty() and exchange.pending.is_empty(),"all committed streams finish after saturation")
	check(game.carry.transfer_incoming.is_empty() and worker.pack.transfer_incoming.is_empty(),"staging unwinds once per packet")
	check(book.snapshot()==unchanged,"visual stream pressure cannot change ownership")
	var cached := 0
	for pieces: Array in exchange.spare_meshes.values():
		cached += pieces.size()
		check(pieces.size()<=6,"per-material recycled-packet bound")
	check(cached>0,"completed effects are pooled")

func run() -> void:
	assert(OS.get_environment("XDG_DATA_HOME").begins_with("/run/lock/havenline-beta-t08/"))
	if movie:
		root.size=Vector2i(960,540)
		root.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	game=load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	game.set_physics_process(false)
	game.set_process(false)
	worker=game.survivor
	for i in 4: await process_frame
	setup_camp()
	book=game.inventory
	journal=book.settlement
	exchange=game.settlement_loop.exchange
	exchange.set_process(false)
	check(not game.persist_blocked,"isolated camp fixture and receipt history valid")
	if movie:
		check(socket.connect_to_host("127.0.0.1",int(OS.get_environment("T08_PORT")))==OK,"connect encoder")
		while socket.get_status()==StreamPeerTCP.STATUS_CONNECTING:
			await process_frame
			socket.poll()
		check(socket.get_status()==StreamPeerTCP.STATUS_CONNECTED,"encoder ready")
	worker.actor.position=Vector3(-4.18,0,9.3)
	var facing: Vector3 = -game.camera.global_basis.z
	worker.actor.rotation.y=atan2(facing.x,facing.z)
	game.actor.position=worker.actor.position+Vector3(2.2,0,-1.6)
	suspend_camera(worker.actor.position)
	var at: Vector3 = worker.actor.position
	for i in 3:
		var kind: String = ["wood","stone","meat"][i]
		var p := at + Vector3((i-1)*.68,0.,.48)
		game._place_drop(kind+"-100",kind,p,p,.20*i,.5)
	game._step_drops(0.)
	await render_frames("01-helper-ground-before",8)
	worker._sweep_drops()
	check(game.drops.is_empty() and exchange.flights.size()==3,"helper takes three real drops from distinct points")
	check(worker.pack.transfer_incoming.size()==3 and journal.worker_load.wood==1 and book.carried.wood==0,
		"committed helper load remains staged until visible landing")
	await render_frames("02-helper-ground-to-rack",30)
	check(worker.pack.transfer_incoming.is_empty() and worker.pack.presented.wood>0,"staged mixed load settles in the helper's rack")
	var shelf: Vector3 = worker._shelf_apron()
	worker.actor.position=shelf
	game.actor.position=game.depot.house.to_global(Vector3(.3,0,.74))
	suspend_camera(shelf+Vector3(0,0,-.6))
	worker._begin_bin_delivery()
	for i in 54:
		worker._unload_stream(1./60.)
		await render_frames("03-helper-rack-to-shelf",1)
		if worker.phase != "bin_delivery": break
	check(journal.worker_load.values().all(func(n):return n==0),"worker lands its exact raw batch")
	credit("wood",2,"prep-planks")
	credit("stone",2,"prep-blocks")
	credit("meat",6,"prep-meals")
	journal.processed_wood=2
	journal.processed_stone=2
	journal.cooked=6
	journal.product_store.meal=2
	journal.served=1
	journal.market.earned=1
	journal.market.sold.meal=1
	journal.market.counter_cash=1
	journal.market.order={"id":2,"price":1,"goods":{"meal":1}}
	game._inventory_changed()
	check(not game.persist_blocked,"legitimate prepared products and earlier earned cash match raw credits")
	game.counter.set_active(true,1)
	shelf=game.depot.apron.global_position
	worker.actor.position=shelf
	suspend_camera(shelf+Vector3(0,0,-.6))
	await render_frames("04a-warehouse-stocked",12)
	check(game.settlement_loop.collect_worker_meal(),"worker collects real stored meals")
	check(exchange.flights.any(func(f): return f.kind=="meal" and (f.from as Vector3).is_equal_approx(exchange._shelf("meal"))),"stored meals leave the assigned shelf")
	await render_frames("04-meal-shelf-to-helper",54)
	var service: Vector3 = game.counter.service_point.global_position
	worker.actor.position=service
	game.actor.position=service+Vector3(2.2,0,1.6)
	suspend_camera(service+Vector3(0,0,-.6))
	await render_frames("05a-counter-stocked",12)
	check(game.settlement_loop.worker_stock_counter(),"worker services the counter through the normal transaction")
	check(journal.worker_meal==0 and journal.counter_stock==2 and journal.market.worker_cash==1 and book.till_balance()==0,
		"meal and cash move in opposite directions with separate custody")
	check(exchange.incoming_at("counter","meal")==2,"counter stock hides the in-transit dishes")
	check(not game.settlement_loop.worker_stock_counter(),"the same cash cannot transfer a second time")
	await render_frames("05-meals-out-cash-in",54)
	check(exchange.incoming_at("counter","meal")==0,"both counter portions reach the physical board")
	worker.actor.position=shelf
	game.actor.position=game.depot.house.to_global(Vector3(.3,0,.74))
	suspend_camera(shelf+Vector3(0,0,-.6))
	await render_frames("06a-warehouse-before-bank",12)
	check(game.settlement_loop.worker_bank_cash(),"worker puts its earned note in the house")
	check(journal.house_cash==1 and exchange.incoming_at("shelf","money")==1,"cash stays visually in transit to the dedicated shelf")
	await render_frames("06-helper-cash-to-shelf",28)
	check(exchange.incoming_at("shelf","money")==0 and journal.market.worker_cash==0,"money arrives separately")
	var readback = game.Inventory.new()
	check(readback.configure(book.configured_costs) and game.field_save.load_into(readback)==OK,
		"exact committed transactions cold-load from disk")
	check(readback.settlement.house_cash==1 and readback.settlement.counter_stock==2 and readback.stored.stone==3,
		"cold save preserves each destination separately")
	if movie:
		socket.disconnect_from_host()
	else:
		speed_check()
	var failures := errors.duplicate()
	print("TRANSFER_CLOSURE ",JSON.stringify({"checks":checks.size(),"failures":failures,"frames":frame_number,
		"peak":exchange.peak_flights,"stored":book.stored,"counter":journal.counter_stock,"money":journal.house_cash}))
	if not native_output.is_empty():
		var file := FileAccess.open(native_output.path_join("trace.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify({"frames":trace,"failures":failures}))
		file.close()
	await Session.drain_field_audio(self,game)
	game.queue_free()
	for i in 4: await process_frame
	quit(int(not failures.is_empty()))
