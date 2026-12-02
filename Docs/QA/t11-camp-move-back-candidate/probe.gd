extends "res://tests/qa_t11_basic_placement.gd"

func writer(_profile:String)->void:
	var original_quit_policy:bool=quit_on_go_back
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	field.actor.global_position=Vector3(-.6,0,1.8)
	key(KEY_M)
	verify("World Map opens without Camp Move",field.world_map.expanded and not layout.active)
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	root.go_back_requested.emit()
	for i in 3:await process_frame
	verify("tree Back still closes World Map",not field.world_map.expanded)
	verify("World Map restores prior Back policy",quit_on_go_back==original_quit_policy)
	key(KEY_L)
	verify("Camp Move suspends system quit while active",not quit_on_go_back)
	verify("legal preview starts in Camp Move",preview_cooker())
	var initial:Vector2=layout.center(COOKER)
	var before=ledger()
	var point:Vector2=layout.overlay.place.get_global_rect().get_center()
	touch(9,point,true)
	verify("Place held before Back",layout.pointer==9 and layout.pending_place)
	root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	root.go_back_requested.emit()
	verify("tree Back disarms immediately but preserves quit override through window signal",layout.active and layout.pointer==-2 and not layout.pending_place and not quit_on_go_back)
	touch(9,point,false)
	for i in 3: await process_frame
	verify("Camp Move closes and restores prior Back policy after dispatch",not layout.active and quit_on_go_back==original_quit_policy)
	field.flush_saves()
	verify("stale release cannot move cooker or charge",layout.center(COOKER)==initial and ledger()==before)
	key(KEY_L)
	verify("fresh preview works after Back",preview_cooker())
	point=layout.overlay.place.get_global_rect().get_center()
	touch(10,point,true)
	touch(10,point,false)
	field.flush_saves()
	verify("fresh tap moves cooker without duplicate charge",layout.center(COOKER)==DEST and layout.center(COOKER)!=initial and ledger()==before)

func placement_cold(_profile:String)->void:
	verify("cold read observes deliberate move and single original construction receipt",not field.persist_blocked and layout.center(COOKER)==DEST and field.inventory.build_order.count(COOKER)==1)
