extends "res://tests/qa_t11_basic_placement.gd"
const COUNTER := "north_counter"
const DESTINATION := Vector2(4,-9)
const Market := preload("res://field_market.gd")

func faulted() -> bool:
	return "--fault" in OS.get_cmdline_user_args()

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
	for i in 360:
		field.counter.advance(1./60.)
		if field.counter.sale_order!=0:break
	tap(layout.map_camera.unproject_position(layout.on_ground(DESTINATION)))
	verify("touch preserves counter preview but blocks an active native sale",layout.active and layout.chosen==COUNTER and layout.preview_set and layout.candidate==DESTINATION and layout.overlay.place.disabled and field.counter.sale_order==1)
	key(KEY_ENTER)
	verify("active sale cannot enqueue a move",layout.center(COUNTER)==before and not layout.placement_pending() and layout.candidate_reason=="Finish the current sale first")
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
	var lock:=profile.path_join(field.FieldSave.LOCK)
	var marker:=lock.path_join("owner-%d"%OS.get_process_id())
	if faulted():
		verify("fault run acquires actual writer lock after sale is saved",DirAccess.make_dir_absolute(lock)==OK)
		var f:=FileAccess.open(marker,FileAccess.WRITE)
		if f==null:
			verify("lock marker exists",false)
			return
		f.close()
	field.set_physics_process(true)
	key(KEY_ENTER)
	verify("confirm enqueues background placement without moving before acknowledgement",layout.placement_pending() and layout.center(COUNTER)==before)
	field.flush_saves()
	verify("acknowledgement clears pending placement",not layout.placement_pending())
	if faulted():
		verify("failed move stays at original site while prior customer payment remains",field.persist_blocked and layout.center(COUNTER)==before and j.served==1 and field.inventory.till_balance()==1)
		DirAccess.remove_absolute(marker)
		DirAccess.remove_absolute(lock)
	else: verify("same paid counter moves with no lost or duplicate sale",not field.persist_blocked and layout.center(COUNTER)==DESTINATION and j.served==1 and field.inventory.till_balance()==1)
	report={"from":[before.x,before.y],"to":[DESTINATION.x,DESTINATION.y],"candidate":fixed}

func placement_cold(profile:String) -> void:
	var j:Dictionary=field.inventory.settlement
	var expected:=Vector2(2.8,-9.) if faulted() else DESTINATION
	verify("cold process restores expected counter location and the single cash unit",not field.persist_blocked and layout.center(COUNTER).is_equal_approx(expected) and j.served==1 and field.inventory.till_balance()==1)
	report={"cash":field.inventory.till_balance(),"served":j.served}
