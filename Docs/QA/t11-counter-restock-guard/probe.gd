extends "res://tests/qa_t11_basic_placement.gd"
const COUNTER := "north_counter"
const TARGET := Vector2(4,-9)

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	var j:Dictionary=field.inventory.settlement
	supply("meat",1)
	field.inventory.carried.meat-=1
	j.cooked=1
	j.held_meal=1
	var counter=field.counter
	counter.set_active(true,0)
	field._persist_world()
	field.flush_saves()
	var before:Vector2=layout.center(COUNTER)
	var old_end:Vector3=counter.stock_position("meal")
	var ex=field.settlement_loop.exchange
	var at:Vector3=counter.service_point.global_position
	field.actor.global_position=Vector3(at.x,0,at.z)
	verify("native restock commits one meal and starts the flight",ex.visit_counter(false,field.actor.global_position) and j.held_meal==0 and j.counter_stock==1 and ex.incoming_at("counter","meal")==1)
	verify("restock has no active sale to block placement",counter.sale_order==0)
	field.actor.global_position=Vector3(1.72,0,1.8)
	key(KEY_L)
	for i in layout.NAMES.size():
		key(KEY_TAB)
		if layout.chosen==COUNTER:break
	tap(layout.map_camera.unproject_position(layout.on_ground(TARGET)))
	var fixed:bool="--fixed" in OS.get_cmdline_user_args()
	verify("preview targets the same legal coordinate in either build",layout.chosen==COUNTER and layout.preview_set and layout.candidate==TARGET)
	if fixed:
		verify("preview is visibly blocked only while the meal is in flight",layout.overlay.place.disabled and layout.candidate_reason=="Let the counter restock finish")
		key(KEY_ENTER)
		verify("blocked confirmation cannot move or debit",layout.center(COUNTER)==before and j.counter_stock==1 and j.market.earned==0)
		var button:Vector2=layout.overlay.place.get_global_rect().get_center()
		touch(9,button,true)
		for i in 100:ex.advance(1./60.)
		await process_frame
		verify("held touch does not rearm as the transfer drains",layout.overlay.place.disabled and layout.center(COUNTER)==before)
		touch(9,button,false)
		for i in 3:await process_frame
		verify("same preview automatically re-enables without committing",layout.center(COUNTER)==before and layout.preview_set and not layout.overlay.place.disabled and layout.candidate==TARGET and ex.incoming_at("counter","meal")==0)
	else:
		verify("baseline admits the in-flight move",not layout.overlay.place.disabled)
	key(KEY_ENTER)
	field.flush_saves()
	verify("paid counter moved and no additional food or proceeds were minted",not field.persist_blocked and layout.center(COUNTER)==TARGET and before!=TARGET and j.counter_stock==1 and j.market.earned==0)
	var new_end:Vector3=counter.stock_position("meal")
	var wrong:bool=false
	for f in ex.flights:
		if f.destination=="counter" and f.kind=="meal":
			wrong=f.dock.is_equal_approx(old_end) and f.dock.distance_to(new_end)>1.
	verify("only the baseline still targets the old site",not wrong and ex.incoming_at("counter","meal")==0 if fixed else wrong and ex.incoming_at("counter","meal")==1)
	for i in 100:ex.advance(1./60.)
	counter.show_goods(j)
	verify("restock drains and the meal is visible and counted once at new counter",ex.incoming_at("counter","meal")==0 and j.counter_stock==1 and counter.public_piles.meal[0].visible and counter.public_piles.meal[0].global_position.distance_to(new_end)<.04)
	report={"old_target":str(old_end),"new_target":str(new_end),"distance":old_end.distance_to(new_end)}

func placement_cold(_profile:String)->void:
	var j:Dictionary=field.inventory.settlement
	verify("cold load keeps the moved counter and single meal",not field.persist_blocked and layout.center(COUNTER)==TARGET and j.counter_stock==1 and j.held_meal==0 and j.market.earned==0 and field.settlement_loop.exchange.incoming_at("counter","meal")==0)
