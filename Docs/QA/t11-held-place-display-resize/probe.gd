extends "res://tests/qa_t11_basic_placement.gd"

func writer(_profile:String)->void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	field.actor.global_position=Vector3(-.60,0,1.8)
	root.size=Vector2i(1080,2520)
	for i in 3:await process_frame
	key(KEY_L)
	verify("funded cooker can preview at the legal position",preview_cooker())
	var start:Vector2=layout.center(COOKER)
	var cover_canvas:Vector2=root.get_visible_rect().size
	var cover_pos:Vector2=layout.overlay.place.get_global_rect().get_center()
	touch(9,cover_pos,true)
	verify("cover Place touch is held without moving cooker",layout.pointer==9 and layout.pending_place and layout.center(COOKER)==start)
	root.size=Vector2i(1968,2184)
	for i in 3:await process_frame
	var inner_canvas:Vector2=root.get_visible_rect().size
	var inner_pos:Vector2=layout.overlay.place.get_global_rect().get_center()
	verify("resize changes both the window and Place hitbox",root.size==Vector2i(1968,2184) and inner_canvas!=cover_canvas and not cover_pos.is_equal_approx(inner_pos))
	verify("resize disarms the held pointer",layout.pointer==-2 and not layout.pending_place and layout.center(COOKER)==start)
	touch(9,inner_pos,false)
	field.flush_saves()
	verify("old release at reflowed button does not move the cooker",layout.pointer==-2 and layout.center(COOKER)==start and not field.persist_blocked and field.inventory.build_order.count(COOKER)==1)
	if not layout.preview_set: verify("fresh preview is available after resize",preview_cooker())
	tap(layout.overlay.place.get_global_rect().get_center())
	field.flush_saves()
	verify("fresh Place gesture relocates once",layout.center(COOKER)==DEST and field.inventory.build_order.count(COOKER)==1 and not field.persist_blocked)
	report={"cover_pos":str(cover_pos),"inner_pos":str(inner_pos),"cover_canvas":str(cover_canvas),"inner_canvas":str(inner_canvas)}

func placement_cold(_profile:String)->void:
	verify("new process restores relocation and single construction receipt",not field.persist_blocked and layout.center(COOKER)==DEST and field.inventory.build_order.count(COOKER)==1)
