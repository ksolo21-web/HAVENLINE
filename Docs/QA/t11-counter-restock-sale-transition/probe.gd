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
	for i in 1800:
		counter.advance(1./60.)
		if not counter.queue.is_empty() and counter.front_ready(int(counter.queue[0].order)):break
		if i%60==0:await process_frame
	verify("customer ready but no food on counter",not counter.queue.is_empty() and counter.front_ready(int(counter.queue[0].order)) and counter.sale_order==0 and j.counter_stock==0)
	var before:Vector2=layout.center(COUNTER)
	var ex=field.settlement_loop.exchange
	var at:Vector3=counter.service_point.global_position
	field.actor.global_position=Vector3(at.x,0,at.z)
	verify("restock starts a real meal flight",ex.visit_counter(false,field.actor.global_position) and j.counter_stock==1 and ex.incoming_at("counter","meal")==1)
	field.actor.global_position=Vector3(1.72,0,1.8)
	key(KEY_L)
	for i in layout.NAMES.size():
		key(KEY_TAB)
		if layout.chosen==COUNTER:break
	tap(layout.map_camera.unproject_position(layout.on_ground(TARGET)))
	verify("initial preview blocked while meal is incoming",layout.preview_set and layout.overlay.place.disabled and layout.candidate_reason=="Let the counter restock finish")
	counter.advance(1./60.)
	verify("customer cannot start sale with meal in flight",counter.sale_order==0)
	for i in 100:ex.advance(1./60.)
	counter.advance(1./60.)
	for i in 3:await process_frame
	verify("real sale overtakes final landing without admitting a move",counter.sale_order>0 and ex.incoming_at("counter","meal")==0 and layout.overlay.place.disabled and layout.candidate_reason=="Finish the current sale first" and layout.center(COUNTER)==before)
	for i in 200:
		counter.advance(1./60.)
		if counter.sale_order==0:break
	for i in 3:await process_frame
	var fixed:bool="--sale-refresh" in OS.get_cmdline_user_args()
	verify("cleared sale preview state matches the variant",layout.overlay.place.disabled!=fixed and j.served==1 and int(j.market.earned)==1 and j.counter_stock==0 and layout.center(COUNTER)==before)
	key(KEY_ENTER)
	field.flush_saves()
	verify("deliberate confirmation only moves after the full sale",layout.center(COUNTER)==(TARGET if fixed else before) and not field.persist_blocked and j.served==1 and field.inventory.till_balance()==1)
	report={"auto_reenabled":fixed,"sold":j.served,"till":field.inventory.till_balance(),"placement":str(layout.center(COUNTER))}
func placement_cold(_profile:String)->void:
	var fixed:bool="--sale-refresh" in OS.get_cmdline_user_args()
	verify("cold load restores one sale, one cash and exact placement outcome",not field.persist_blocked and field.inventory.settlement.served==1 and field.inventory.till_balance()==1 and ((layout.center(COUNTER)==TARGET)==fixed))
