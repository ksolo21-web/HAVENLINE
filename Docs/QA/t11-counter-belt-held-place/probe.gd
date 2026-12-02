extends "res://tests/qa_t11_basic_placement.gd"
const COUNTER := "north_counter"
const TARGET := Vector2(4,-9)

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER,"meal_conveyor"]:open_site(id)
	var j:Dictionary=field.inventory.settlement
	supply("meat",1)
	field.inventory.carried.meat-=1
	j.cooked=1
	j.product_store.meal=1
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
	field.actor.global_position=Vector3(1.72,0,1.8)
	key(KEY_L)
	for i in layout.NAMES.size():
		key(KEY_TAB)
		if layout.chosen==COUNTER:break
	tap(layout.map_camera.unproject_position(layout.on_ground(TARGET)))
	verify("preview starts ready before the competing operation",layout.preview_set and not layout.overlay.place.disabled)
	var button:Vector2=layout.overlay.place.get_global_rect().get_center()
	touch(9,button,true)
	verify("place touch captured without moving",layout.pending_place and layout.pointer==9 and layout.center(COUNTER)==before)
	var belt=field.settlement_loop.conveyors
	var dispatched:bool=false
	var delivered:bool=false
	var started:bool=false
	var departure:int=field.events.size()
	field.set_physics_process(true)
	for i in 2100:
		await physics_frame
		dispatched=dispatched or j.line_load.stored_meal==1
		delivered=delivered or j.counter_stock==1
		started=started or counter.sale_order>0
		if j.served==1 and counter.sale_order==0:break
	field.set_physics_process(false)
	verify("paid belt moved one meal without a player deposit",dispatched and delivered and j.product_store.meal==0 and j.held_meal==0)
	verify("real sale starts while original placement finger is held",started and layout.pointer==9 and layout.center(COUNTER)==before)
	verify("autonomous delivery has a native receipt",field.events.slice(departure).any(func(e):return e.event=="conveyor_delivery"))
	var fixed:bool="--disarm" in OS.get_cmdline_user_args()
	verify("sale closes during the held gesture and cash is conserved",counter.sale_order==0 and layout.pointer==9 and j.served==1 and field.inventory.till_balance()==1 and layout.center(COUNTER)==before)
	touch(9,button,false)
	verify("stale release state matches the variant",layout.center(COUNTER)==(before if fixed else TARGET) and layout.pointer==-2)
	if fixed:
		tap(button)
	field.flush_saves()
	verify("final relocation succeeds with exactly one sale and one coin",layout.center(COUNTER)==TARGET and j.served==1 and field.inventory.till_balance()==1 and not field.persist_blocked)
	report={"auto_reenabled":fixed,"sold":j.served,"till":field.inventory.till_balance(),"placement":str(layout.center(COUNTER))}
func placement_cold(_profile:String)->void:
	verify("cold load restores exactly one sale and intended placement",not field.persist_blocked and field.inventory.settlement.served==1 and field.inventory.till_balance()==1 and layout.center(COUNTER)==TARGET)
