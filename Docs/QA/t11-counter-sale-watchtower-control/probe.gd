extends "res://tests/qa_t11_basic_placement.gd"
const BUILDING := "watchtower"
const COUNTER := "north_counter"
const TARGET := Vector2(8,-3)

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER,"meal_conveyor",BUILDING]:open_site(id)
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
	var before:Vector2=layout.center(BUILDING)
	var counter_before:Vector2=layout.center(COUNTER)
	var bill_before := ledger()
	field.actor.global_position=Vector3(1.72,0,1.8)
	key(KEY_L)
	for i in layout.NAMES.size():
		key(KEY_TAB)
		if layout.chosen==BUILDING:break
	tap(layout.map_camera.unproject_position(layout.on_ground(TARGET)))
	verify("preview starts ready before the competing operation",layout.preview_set and not layout.overlay.place.disabled)
	var button:Vector2=layout.overlay.place.get_global_rect().get_center()
	touch(9,button,true)
	verify("place touch captured without moving",layout.pending_place and layout.pointer==9 and layout.center(BUILDING)==before)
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
		if started:break
	field.set_physics_process(false)
	verify("paid belt moved one meal without a player deposit",dispatched and delivered and j.product_store.meal==0 and j.held_meal==0)
	verify("real sale starts while original placement finger is held",started and layout.pointer==9 and layout.center(BUILDING)==before)
	verify("autonomous delivery has a native receipt",field.events.slice(departure).any(func(e):return e.event=="conveyor_delivery"))
	verify("watchtower confirmation stays armed while counter sells",layout.chosen==BUILDING and layout.pending_place and received_sale(counter))
	touch(9,button,false)
	verify("original release moves only watchtower while sale is active",layout.center(BUILDING)==TARGET and layout.center(COUNTER)==counter_before and layout.pointer==-2 and received_sale(counter))
	field.set_physics_process(true)
	for i in 1800:
		await physics_frame
		if j.served==1 and counter.sale_order==0:break
	field.set_physics_process(false)
	field._checkpoint_lifecycle()
	field.flush_saves()
	verify("one sale, one coin and unchanged cooker construction bill",counter.sale_order==0 and layout.center(BUILDING)==TARGET and j.served==1 and field.inventory.till_balance()==1 and ledger()==bill_before and not field.persist_blocked)
	report={"sale_count":j.served,"till":field.inventory.till_balance(),"tower":str(layout.center(BUILDING))}

func received_sale(counter)->bool:
	return counter.sale_order>0

func placement_cold(_profile:String)->void:
	verify("cold reopen kept the moved tower and single coin",not field.persist_blocked and field.inventory.settlement.served==1 and field.inventory.till_balance()==1 and layout.center(BUILDING)==TARGET)
