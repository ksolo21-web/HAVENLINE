extends "check-live-frames.gd"

func step_clocks() -> void:
	for i in 62: exchange.advance(1./60.)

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
	for i in 4: await process_frame
	worker=game.survivor
	setup_camp()
	book=game.inventory
	journal=book.settlement
	exchange=game.settlement_loop.exchange
	var loop = game.settlement_loop
	game.actor.position=Vector3(2.9,0,-5.5)
	game.counter.set_active(true,0)
	if movie:
		check(socket.connect_to_host("127.0.0.1",int(OS.get_environment("T08_PORT")))==OK,"connect encoder")
		while socket.get_status()==StreamPeerTCP.STATUS_CONNECTING:
			await process_frame
			socket.poll()
		check(socket.get_status()==StreamPeerTCP.STATUS_CONNECTED,"encoder ready")
	for kind in ["wood","stone","meat"]:
		credit(kind,2,"inputs")
		journal.hoppers[kind]=2
	game._inventory_changed()
	check(not game.persist_blocked,"real raw-material credits fund workshop inputs")
	for i in 226: loop._advance_production(1./60.)
	check(journal.processed_wood==2 and journal.processed_stone==2 and journal.cooked==2,"all three purchased machines produce real outputs")
	for pair in [["wood","planks"],["stone","blocks"]]:
		var raw: String = pair[0]
		var kind: String = pair[1]
		game.actor.position=game.processors.apron_position(raw)
		var heading: Vector3 = -game.camera.global_basis.z
		game.actor.rotation.y=atan2(heading.x,heading.z)
		suspend_camera(game.actor.position.lerp(game.processors.output_position(raw),.43))
		if movie: await render_frames("outlet-"+kind,6)
		check(exchange.collect_station(raw),kind+" ready at the physical station")
		check(int(book.hand_goods()[kind])==2 and int(game.carry.transfer_incoming.get(kind,0))==2,kind+" credits exact carry and defers duplicate rack copies")
		var origin: Vector3 = game.processors.output_position(raw)
		check(exchange.flights.any(func(f): return f.kind==kind and f.from==origin and f.actor==game.actor),kind+" leaves its own output")
		if movie: await render_frames("pack-"+kind,53)
		else: step_clocks()
		check(game.carry.finished_goods.shown.get(kind)==2,kind+" has its own seated pack slot")
	game.actor.position=game.lakeshore.apron_position()
	var heading: Vector3 = -game.camera.global_basis.z
	game.actor.rotation.y=atan2(heading.x,heading.z)
	suspend_camera(game.actor.position.lerp(game.lakeshore.cooker_output.global_position,.4))
	if movie: await render_frames("cooker-ready",6)
	check(exchange.collect_station("meat") and journal.held_meal==2,"player collects prepared portions at the cooker")
	if movie: await render_frames("pack-meal",53)
	else: step_clocks()
	game.actor.position=game.depot.apron.global_position
	exchange.visit(1./60.,"pad:"+game.carry.STOCK)
	check(journal.product_store.planks==2 and journal.product_store.blocks==2 and journal.product_store.meal==2,"warehouse separates the three product balances")
	check(exchange.incoming_at("shelf","planks")==2 and exchange.incoming_at("shelf","blocks")==2 and exchange.incoming_at("shelf","meal")==2,"each warehouse stream has a distinct receipt")
	step_clocks()
	check(exchange.destination_incoming.is_empty(),"all warehouse goods physically land")
	game.actor.position=exchange.pickup_position("meal")
	for i in 14: exchange.visit(1./60.,"shelf")
	check(journal.product_store.meal==0 and journal.held_meal==2,"ordinary shelf proximity and idle intent withdraw the whole typed lot")
	game.actor.position=game.depot.apron.global_position
	exchange.visit(1./60.,"pad:"+game.carry.STOCK)
	check(journal.held_meal==2 and journal.product_store.meal==0,"no auto redeposit during that visit")
	step_clocks()
	game.actor.position=game.counter.service_point.global_position
	check(exchange.visit_counter(false,game.actor.position) and journal.counter_stock==2 and journal.held_meal==0,"player stocks the real counter with meals")
	check(not game.counter._order_on_board({"goods":{"meal":1}}),"customer cannot grab a committed dish that has yet to touch the counter")
	step_clocks()
	check(game.counter._order_on_board({"goods":{"meal":1}}),"landed portions can be taken without another handoff")
	game.actor.position=Vector3(2.9,0,-5.5)
	game.counter.arrival_clock=0.
	for tick in 980:
		game.counter.advance(1./60.)
		if journal.served>0 and game.counter.cash_in_exchange()==0: break
	check(journal.served==1 and book.till_balance()==1,"real customer buys cooked food and pays exactly once")
	game.actor.position=game.counter.service_point.global_position
	check(exchange.visit_counter(false,game.actor.position) and journal.pocket_cash==1 and book.till_balance()==0,"player picks up only money now posted to the counter")
	step_clocks()
	game.actor.position=game.depot.apron.global_position
	exchange.visit(1./60.,"pad:"+game.carry.STOCK)
	check(journal.house_cash==1 and journal.pocket_cash==0 and exchange.incoming_at("shelf","money")==1,"player physically deposits cash at the dedicated shelf")
	var copy = game.Inventory.new()
	check(copy.configure(book.configured_costs) and game.field_save.load_into(copy)==OK and copy.settlement.house_cash==1,"cold load during the cash flight conserves the committed note")
	game.actor.position=exchange.pickup_position("money")
	check(not exchange.withdraw("money") and journal.house_cash==1,"warehouse cash cannot be withdrawn twice while approaching its shelf")
	step_clocks()
	exchange.sampled_bay=""
	for i in 14: exchange.visit(1./60.,"shelf")
	check(journal.house_cash==0 and journal.pocket_cash==1,"cash uses the same proximity withdrawal as other stock")
	check(not exchange.withdraw("money"),"no duplicate cash withdrawal")
	step_clocks()
	var total := 504
	credit("wood",total,"large-planks")
	credit("stone",total,"large-blocks")
	credit("meat",total,"large-meal")
	journal.processed_wood+=total
	journal.market.worker_products.planks+=total
	journal.processed_stone+=total
	journal.market.worker_products.blocks+=total
	journal.cooked+=total
	journal.worker_meal+=total
	game._inventory_changed()
	check(not game.persist_blocked and copy.restore(book.snapshot()) and copy.settlement.worker_meal==total
		and copy.settlement.market.worker_products=={"planks":total,"blocks":total},"mixed processed survivor balances exceed the old ceiling and restore with source credits")
	if movie: socket.disconnect_from_host()
	var passed := errors.is_empty()
	print("TRANSFER_CLOSURE ",JSON.stringify({"checks":26,"credit_receipts":checks.size()-26,"failures":errors,"customers":journal.served,"peak":exchange.peak_flights}))
	await Session.drain_field_audio(self,game)
	game.queue_free()
	for i in 4: await process_frame
	quit(int(not passed))
