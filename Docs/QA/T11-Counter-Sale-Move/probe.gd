extends "res://tests/qa_t11_basic_placement.gd"
const COUNTER := "north_counter"
const DESTINATION := Vector2(4,-9)
const Market := preload("res://field_market.gd")

func writer(profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	supply("meat",1)
	field.inventory.carried.meat-=1
	var j:Dictionary=field.inventory.settlement
	j.cooked=1
	j.counter_stock=1
	j.market.order=Market.new_order(1,1)
	field.counter.set_active(true,0)
	field._persist_world()
	field.flush_saves()
	var before:Vector2=layout.center(COUNTER)
	verify("legal north counter destination before sale begins",before!=DESTINATION and layout.reason(COUNTER,DESTINATION).is_empty())
	key(KEY_L)
	for i in layout.NAMES.size():
		key(KEY_TAB)
		if layout.chosen==COUNTER:break
	tap(layout.map_camera.unproject_position(layout.on_ground(DESTINATION)))
	verify("touch selects a legal north counter preview",layout.active and layout.chosen==COUNTER and layout.preview_set and layout.candidate==DESTINATION and not layout.overlay.place.disabled)
	for i in 360:
		field.counter.advance(1./60.)
		if field.counter.sale_order!=0:break
	verify("native customer starts sale after preview",field.counter.sale_order==1 and not field.counter.sale_committed)
	key(KEY_ENTER)
	verify("confirmation rechecks active sale and refuses to move",layout.center(COUNTER)==before and layout.overlay.place.disabled and layout.candidate_reason=="Finish the current sale first")
	for i in 140:
		field.counter.advance(1./60.)
		if field.counter.sale_order==0:break
	verify("sale completes once before relocation",field.counter.sale_order==0 and j.served==1 and j.counter_stock==0 and field.inventory.till_balance()==1)
	for i in 3:await process_frame
	var fixed:bool="--candidate" in OS.get_cmdline_user_args()
	verify("waiting preview re-enables only on candidate",layout.overlay.place.disabled!=fixed)
	if not fixed:
		key(KEY_ENTER)
		verify("baseline requires reselecting the same location",layout.center(COUNTER)==before)
		tap(layout.map_camera.unproject_position(layout.on_ground(DESTINATION)))
		verify("baseline re-preview clears stale disabled state",not layout.overlay.place.disabled)
	key(KEY_ENTER)
	field.flush_saves()
	verify("same paid counter moves with no lost or duplicate sale",not field.persist_blocked and layout.center(COUNTER)==DESTINATION and j.served==1 and field.inventory.till_balance()==1)
	report={"from":[before.x,before.y],"to":[DESTINATION.x,DESTINATION.y],"candidate":fixed}

func placement_cold(profile:String) -> void:
	var j:Dictionary=field.inventory.settlement
	verify("cold process restores new counter location and the single cash unit",not field.persist_blocked and layout.center(COUNTER)==DESTINATION and j.served==1 and field.inventory.till_balance()==1)
	report={"cash":field.inventory.till_balance(),"served":j.served}
