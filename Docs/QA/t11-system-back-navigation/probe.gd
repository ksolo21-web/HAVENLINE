extends "res://tests/qa_t11_basic_placement.gd"

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	field.actor.global_position=Vector3(-.6,0,1.8)
	key(KEY_M)
	verify("World Map opens as control",field.world_map.expanded)
	field.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	for i in 3:await process_frame
	verify("engine Back notification closes World Map",not field.world_map.expanded)
	key(KEY_L)
	verify("legal preview starts in Camp Move",preview_cooker())
	var initial:Vector2=layout.center(COOKER)
	var before=ledger()
	var point:Vector2=layout.overlay.place.get_global_rect().get_center()
	touch(9,point,true)
	verify("Place held before Back",layout.pointer==9 and layout.pending_place)
	field.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	for i in 3:await process_frame
	verify("Camp Move ignores the same Back notification and leaves Place armed",layout.active and layout.pointer==9 and layout.pending_place)
	touch(9,point,false)
	field.flush_saves()
	verify("release still places cooker after Back notification without another payment",layout.center(COOKER)==DEST and layout.center(COOKER)!=initial and ledger()==before)
	key(KEY_ESCAPE)
	verify("Escape closes Camp Move as control",not layout.active)

func placement_cold(_profile:String)->void:
	verify("cold read observes the move and single original construction receipt",not field.persist_blocked and layout.center(COOKER)==DEST and field.inventory.build_order.count(COOKER)==1)
