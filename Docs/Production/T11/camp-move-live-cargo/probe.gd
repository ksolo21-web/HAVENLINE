extends "res://tests/qa_t11_basic_placement.gd"

func writer(profile: String) -> void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]: open_site(id)
	field.actor.position=field.depot.APRON + Vector3(0,0,2.05)
	supply("wood",1)
	field.carry.sync()
	field._persist_world()
	field.flush_saves()
	var original:Vector2=layout.center(COOKER)
	var original_stock:int=field.inventory.stored.wood
	var first:int=field.carry.flight_sequence
	var original_routes:int=layout.route_revision
	var site:Vector3=field.depot.SITE+Vector3(.03,0,.43)
	for frame in 250:
		if field.carry.flights.size()>0: break
		move_to([site.x,site.z],.18)
		await physics_frame
	steer(Vector2.ZERO)
	var real:bool=field.carry.flights.size()==1 and field.carry.flight_sequence==first+1
	if real:
		var flight:Dictionary=field.carry.flights[0]
		real=flight.kind=="wood" and flight.from=="carry" and flight.to=="storage" and flight.units==1 and flight.mesh.is_visible_in_tree()
	print("LIVE TRANSFER ",field.carry.flights," stored ",field.inventory.stored.wood)
	verify("native movement starts a visible single wood shelf transfer",real and field.inventory.stored.wood==original_stock)
	if not real: return
	key(KEY_L)
	verify("valid cooker preview is blocked and explains why during the transfer",layout.active and preview_cooker() and layout.overlay.place.disabled and layout.overlay.hint.text=="Wait for the current transfer")
	var button:Vector2=layout.overlay.place.get_global_rect().get_center()
	tap(button)
	key(KEY_ENTER)
	verify("touch and keyboard cannot start a save or move the cooker while cargo is mid-air",not layout.placement_pending() and layout.center(COOKER)==original and layout.route_revision==original_routes)
	touch(6,button,true)
	for frame in 90:
		await physics_frame
		if field.carry.flights.is_empty() and field.inventory.stored.wood==original_stock+1: break
	for frame in 4: await process_frame
	verify("the same flight landed exactly once",field.carry.flights.is_empty() and field.inventory.stored.wood==original_stock+1 and field.inventory.carried.wood==0 and field.carry.flight_sequence==first+1)
	verify("Place here becomes enabled without selecting the cooker again",layout.active and layout.preview_set and not layout.overlay.place.disabled and layout.overlay.hint.text!="Wait for the current transfer")
	touch(6,button,false)
	verify("a touch begun during transfer cannot place even if released after landing",not layout.placement_pending() and layout.center(COOKER)==original)
	if checks.values().has(false): return
	tap(button)
	verify("the first tap after landing is accepted",layout.placement_pending())
	for frame in 2000:
		if not layout.placement_pending(): break
		OS.delay_msec(1)
		await physics_frame
	verify("the cooker moves once without changing the stock or construction receipt",layout.center(COOKER)==DEST and layout.route_revision>original_routes and field.inventory.stored.wood==original_stock+1 and field.inventory.build_order.count(COOKER)==1)
	field.flush_saves()
	var f:=FileAccess.open(profile.path_join("stock.txt"),FileAccess.WRITE)
	f.store_string(str(original_stock+1))
	f.close()

func placement_cold(profile: String) -> void:
	var stored:=int(FileAccess.get_file_as_string(profile.path_join("stock.txt")))
	verify("cold game restores both the stored wood and moved cooker with one paid receipt",not field.persist_blocked and layout.center(COOKER).is_equal_approx(DEST) and field.inventory.stored.wood==stored and field.inventory.carried.wood==0 and field.inventory.build_order.count(COOKER)==1)
