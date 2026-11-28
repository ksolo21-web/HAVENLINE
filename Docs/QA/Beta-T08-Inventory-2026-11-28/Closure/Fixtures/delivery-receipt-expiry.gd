extends "customer-route.gd"

func run() -> void:
	assert(OS.get_environment("XDG_DATA_HOME").begins_with("/run/lock/havenline-beta-t08/"))
	if movie:
		var raster := OS.get_environment("T08_SIZE")
		root.size=Vector2i(480,820) if raster=="480x820" else Vector2i(960,540)
	field=Scene.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	origin=Vector2(root.size)*Vector2(.22,.78)
	await physics_frame
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker","saw_bench","quarry_drill"]:
		open_site(id)
	await physics_frame
	var book = field.inventory
	var journal: Dictionary = book.settlement
	var loop=field.settlement_loop
	field.set_physics_process(false)
	field.encounters.remaining=180.
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	for kind in ["wood","stone","meat"]:
		supply(kind,2)
		book.carried[kind]-=2
		journal.hoppers[kind]=2
	field._inventory_changed()
	for i in 220: loop._advance_production(1./60.)
	verify("normal work cycle produced all three materials",journal.processed_wood==2 and journal.processed_stone==2 and journal.cooked==2)
	for kind in ["wood","stone","meat"]:
		field.actor.position=field.lakeshore.apron_position() if kind=="meat" else field.processors.apron_position(kind)
		verify("real output moved into the carried rack from the "+kind+" station",loop.exchange.collect_station(kind))
		for step in 59: loop.exchange.advance(1./60.)
	var apron: Vector3=field.depot.apron.global_position
	field.actor.position=apron+Vector3(0,0,2.40)
	field.actor.reset_physics_interpolation()
	camera.global_position=field.actor.position+field.camera_follow_offset
	camera.reset_physics_interpolation()
	field.set_physics_process(true)
	for i in 10: await physics_frame
	if movie:
		verify("encoder connects",socket.connect_to_host("127.0.0.1",int(OS.get_environment("T08_PORT")))==OK)
		while socket.get_status()==StreamPeerTCP.STATUS_CONNECTING:
			await process_frame
			socket.poll()
		verify("encoder ready",socket.get_status()==StreamPeerTCP.STATUS_CONNECTED)
	var reached := false
	var loading_point: Vector3 = field.depot.house.to_global(Vector3(.02,0,1.42))
	var commit_tick := -1
	var visible_paths := {}
	var early_notice := false
	var settled_ticks := 0
	for i in 175:
		if field.actor.position.distance_to(loading_point)<.23: reached=true
		if reached: steer(Vector2.ZERO)
		else: move_to([loading_point.x,loading_point.z],.18)
		await sample()
		if journal.product_store.planks>0 and commit_tick<0: commit_tick=picture_tick
		for effect in loop.exchange.flights:
			if effect.destination!="shelf" or effect.t<0.: continue
			var kind: String = effect.kind
			visible_paths[kind]=effect.dock.is_equal_approx(loop.exchange._shelf(kind))
		if not loop.exchange.destination_incoming.is_empty() and not loop.exchange.storage_receipt().is_empty():
			early_notice=true
		if commit_tick>0 and loop.exchange.destination_incoming.is_empty():
			settled_ticks += 1
		else:
			settled_ticks = 0
		if settled_ticks >= 12: break
	steer(Vector2.ZERO)
	verify("the loading position opens an actual warehouse cutaway",field.depot.house.is_interior_visible())
	verify("touch route committed three distinct warehouse destinations",reached and commit_tick>0 and visible_paths.size()==3 and not visible_paths.values().has(false))
	verify("wood, stone and meat products land in their own warehouse slots",journal.product_store=={"planks":2,"blocks":2,"meal":2} and book.hand_goods()=={"planks":0,"blocks":0,"meal":0,"money":0})
	verify("nothing remains in transit",loop.exchange.destination_incoming.is_empty())
	verify("receipt enters the existing card only after all three lots land",not early_notice and field.opening_hud.prompt.text=="Stored · 2 planks · 2 blocks · 2 meals")
	var typed: Array = field.opening_hud.ticket.costs
	verify("existing icons show three exact typed counts",typed==[{"amount":"2","kind":"planks"},{"amount":"2","kind":"blocks"},{"amount":"2","kind":"meals"}])
	verify("assistive description includes the same labels and quantities",field.opening_hud.objective.accessibility_name==field.opening_hud.prompt.text)
	field._refresh_hud_field(true)
	verify("danger status takes precedence over a delivery receipt",field.opening_hud.prompt.text!="Stored · 2 planks · 2 blocks · 2 meals")
	loop.exchange.advance(2.4)
	field._refresh_hud_field(false)
	verify("the receipt expires and the normal status card returns",loop.exchange.storage_receipt().is_empty() and field.opening_hud.prompt.text!="Stored · 2 planks · 2 blocks · 2 meals")
	if movie: socket.disconnect_from_host()
	print("TRANSFER_CLOSURE ",JSON.stringify({"checks":checks,"commit_tick":commit_tick,"film_ticks":picture_tick,"warehouse_paths":visible_paths}))
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	quit(int(checks.values().has(false)))
