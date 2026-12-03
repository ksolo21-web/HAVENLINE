extends "customer-route.gd"

func run() -> void:
	assert(OS.get_environment("XDG_DATA_HOME").begins_with("/run/lock/havenline-beta-t08/"))
	if movie: root.size=Vector2i(960,540)
	field=Scene.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	origin=Vector2(root.size)*Vector2(.22,.78)
	await physics_frame
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker","saw_bench","quarry_drill"]:
		open_site(id)
	await physics_frame
	field.set_physics_process(false)
	field.encounters.remaining=180.
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	var book=field.inventory
	var journal: Dictionary=book.settlement
	var loop=field.settlement_loop
	for kind in ["wood","stone","meat"]:
		supply(kind,2)
		book.carried[kind]-=2
		journal.hoppers[kind]=2
	field._inventory_changed()
	for i in 220: loop._advance_production(1./60.)
	verify("existing workshop cycles produced all three materials",journal.processed_wood==2 and journal.processed_stone==2 and journal.cooked==2)
	if movie:
		verify("encoder connects",socket.connect_to_host("127.0.0.1",int(OS.get_environment("T08_PORT")))==OK)
		while socket.get_status()==StreamPeerTCP.STATUS_CONNECTING:
			await process_frame
			socket.poll()
		verify("encoder ready",socket.get_status()==StreamPeerTCP.STATUS_CONNECTED)
	for raw: String in ["wood","stone","meat"]:
		var kind: String = loop.Rules.Logistics.PRODUCT[raw]
		var at: Vector3 = field.lakeshore.apron_position() if raw=="meat" else field.processors.apron_position(raw)
		var offset := Vector3(1.90,0,.15) if raw=="wood" else Vector3(0,0,1.95)
		field.actor.position=at+offset
		field.actor.reset_physics_interpolation()
		camera.position=field.actor.position+field.camera_follow_offset
		camera.reset_physics_interpolation()
		field.set_physics_process(true)
		var reached := false
		var collected := -1
		for i in 185:
			if field.actor.position.distance_to(at)<.33:
				reached=true
			if reached or int(book.hand_goods()[kind])>0:
				steer(Vector2.ZERO)
			else:
				move_to([at.x,at.z],.30)
			await sample()
			if int(book.hand_goods()[kind])>0 and collected<0: collected=picture_tick
			if collected>0 and picture_tick>=collected+56: break
		steer(Vector2.ZERO)
		verify("normal touch input automatically collects the "+kind+" lot",collected>0 and int(book.hand_goods()[kind])==2)
		verify("the "+kind+" lot finished its own rack animation",not field.carry.transfer_incoming.has(kind))
		field.set_physics_process(false)
	if movie: socket.disconnect_from_host()
	print("TRANSFER_CLOSURE ",JSON.stringify({"checks":checks,"film_ticks":picture_tick}))
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	quit(int(checks.values().has(false)))
