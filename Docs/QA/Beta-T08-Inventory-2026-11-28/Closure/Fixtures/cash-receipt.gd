extends "res://tests/qa_storage_stream.gd"

var movie := OS.get_environment("T08_PORT") != ""
var socket := StreamPeerTCP.new()
var picture_tick := 0
var bank_capture := false
var entered_service := -1
var paid_frame := -1
var collected_frame := -1

func sample() -> void:
	await physics_frame
	await process_frame
	if movie and bank_capture and picture_tick%2==0:
		RenderingServer.force_draw(false,1./60.)
		var shot: Image = root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		if socket.put_data(shot.get_data())!=OK:
			verify("encoder accepts the actual game frames",false)
	picture_tick+=1

func run() -> void:
	assert(OS.get_environment("XDG_DATA_HOME").begins_with("/run/lock/havenline-beta-t08/"))
	if movie: root.size=Vector2i(960,540)
	field=Scene.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	origin=Vector2(root.size)*Vector2(.22,.78)
	await physics_frame
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker"]:
		open_site(id)
	var book = field.inventory
	var journal: Dictionary = book.settlement
	supply("meat",1)
	book.carried.meat-=1
	journal.cooked=1
	journal.held_meal=1
	field.encounters.remaining=180.
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	var counter = field.counter
	counter.set_active(true,journal.served)
	await physics_frame
	var service: Vector3 = counter.service_point.global_position
	var start: Vector3 = service+Vector3(0,0,2.4)
	field.actor.global_position=start
	field.actor.reset_physics_interpolation()
	field._inventory_changed()
	counter.arrival_clock=0.
	for i in 20: await physics_frame
	if movie:
		verify("movie encoder accepts connection",socket.connect_to_host("127.0.0.1",int(OS.get_environment("T08_PORT")))==OK)
		while socket.get_status()==StreamPeerTCP.STATUS_CONNECTING:
			await process_frame
			socket.poll()
		verify("encoder connected",socket.get_status()==StreamPeerTCP.STATUS_CONNECTED)
	for tick_index in 80:
		if tick_index<65 and journal.held_meal>0:
			move_to([service.x,service.z],.17)
		else:
			steer(Vector2.ZERO)
		await sample()
		if journal.held_meal==0 and entered_service<0: entered_service=picture_tick
	verify("real touch approach auto-stocks the counter",entered_service>0 and journal.counter_stock==1)
	steer(Vector2.ZERO)
	var witness: Vector3 = service+Vector3(1.8,0,1.65)
	verify("player backs away from the service area",await walk_to(witness) and not counter.at_service(field.actor.position))
	for tick_index in 620:
		if counter.sale_order>0 or journal.served==1: break
		await physics_frame
	for tick_index in 106:
		await sample()
		if journal.served==1 and paid_frame<0: paid_frame=picture_tick
		if paid_frame>0 and counter.cash_in_exchange()==0 and picture_tick>=paid_frame+28: break
	verify("a real waiting customer takes the meal and leaves a separately collectible note",journal.served==1 and book.till_balance()==1 and counter.cash_in_exchange()==0)
	var reached_counter := false
	for tick_index in 112:
		if counter.at_service(field.actor.global_position): reached_counter=true
		if journal.pocket_cash==0 and not reached_counter:
			move_to([service.x,service.z],.16)
		else:
			steer(Vector2.ZERO)
		await sample()
		if journal.pocket_cash>0 and collected_frame<0: collected_frame=picture_tick
		if collected_frame>0 and picture_tick>=collected_frame+19: break
	steer(Vector2.ZERO)
	verify("the player's second touch approach collects only the posted cash",journal.pocket_cash==1 and book.till_balance()==0 and collected_frame>paid_frame and paid_frame>entered_service)
	verify("actual scene never blocks its persisted sale",not field.persist_blocked)
	# Preset the start of the warehouse approach. The payment remains the
	# customer's actual receipt, and the actor reaches the depot by the stick.
	var apron: Vector3 = field.depot.apron.global_position
	field.actor.global_position=apron+Vector3(0.,0.,2.40)
	field.actor.reset_physics_interpolation()
	camera.global_position=field.actor.global_position+field.camera_follow_offset
	camera.reset_physics_interpolation()
	for i in 9: await physics_frame
	bank_capture=true
	var bank_tick := -1
	var loading_point: Vector3 = field.depot.house.to_global(Vector3(.02,0,1.42))
	var near_apron := false
	for tick_index in 112:
		if field.actor.position.distance_to(loading_point)<.23: near_apron=true
		if near_apron:
			steer(Vector2.ZERO)
		else:
			move_to([loading_point.x,loading_point.z],.18)
		await sample()
		if journal.house_cash>0 and bank_tick<0: bank_tick=picture_tick
		if bank_tick>0 and picture_tick>=bank_tick+24:break
	steer(Vector2.ZERO)
	verify("the loading position opens an actual warehouse cutaway",field.depot.house.is_interior_visible())
	verify("the same earned cash banks from the normal warehouse approach",bank_tick>collected_frame and journal.house_cash==1 and journal.pocket_cash==0)
	verify("earned cash uses the same typed receipt after landing",field.opening_hud.prompt.text=="Stored · 1 cash"
		and field.opening_hud.ticket.costs==[{"amount":"1","kind":"cash"}])
	var readback = field.Inventory.new()
	verify("earned cash stays in the house in a separate cold save",readback.configure(book.configured_costs) and field.field_save.load_into(readback)==OK and readback.settlement.house_cash==1)
	if movie: socket.disconnect_from_host()
	print("TRANSFER_CLOSURE ",JSON.stringify({"checks":checks,"approach_tick":entered_service,"sale_tick":paid_frame,
		"cash_tick":collected_frame,"bank_tick":bank_tick,"film_ticks":picture_tick,"camera_unchanged":camera==root.get_camera_3d()}))
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	quit(int(checks.values().has(false)))
