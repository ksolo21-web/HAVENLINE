extends "res://tests/qa_t11_basic_placement.gd"

func visible_notes() -> int:
	var n:=0
	for note:Node3D in field.counter.cash_pile:
		if note.is_visible_in_tree(): n+=1
	return n

func writer(profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	if "--collect" in OS.get_cmdline_user_args():
		var pickup:Vector3=field.counter.service_point.global_position
		field.actor.global_position=Vector3(pickup.x,0,pickup.z)
		var exchange=field.settlement_loop.exchange
		verify("native service pickup transfers all five cash units",exchange.visit_counter(false,field.actor.global_position) and field.inventory.till_balance()==0 and field.inventory.settlement.pocket_cash==5)
		field.counter.show_cash(0)
		verify("empty pile cannot be collected twice",visible_notes()==0 and not exchange.visit_counter(false,field.actor.global_position))
		field.flush_saves()
		verify("pickup durable save accepted",not field.persist_blocked)
		report={"pocket":field.inventory.settlement.pocket_cash,"till":field.inventory.till_balance()}
		return
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	supply("meat",5)
	field.inventory.carried.meat-=5
	var j:Dictionary=field.inventory.settlement
	j.cooked=5
	j.counter_stock=5
	var counter=field.counter
	counter.set_active(true,0)
	field._persist_world()
	field.flush_saves()
	verify("native starting checkpoint: five meals, no proceeds",not field.persist_blocked and j.counter_stock==5 and field.inventory.till_balance()==0)
	var seen:=[]
	counter.served.connect(func(_id):
		counter.show_cash(field.inventory.till_balance())
		seen.append([field.inventory.till_balance(),visible_notes()])
	)
	for i in 2400:
		counter.advance(1.0/60.0)
		counter.show_cash(field.inventory.till_balance())
		if seen.size()==5 or field.persist_blocked:break
		if i%60==0:await process_frame
	field.flush_saves()
	verify("five actual sales complete and conserve stock and proceeds",not field.persist_blocked and j.counter_stock==0 and j.served==5 and j.market.earned==5 and field.inventory.till_balance()==5)
	verify("visible counter pile stops growing after two units",seen==[[1,1],[2,2],[3,2],[4,2],[5,2]])
	report={"sales_balance_and_visible_notes":seen,"sha":FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))}

func placement_cold(profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var j:Dictionary=field.inventory.settlement
	field.counter.show_cash(field.inventory.till_balance())
	if "--collected" in OS.get_cmdline_user_args():
		verify("cold process preserves collected cash without replay",not field.persist_blocked and j.served==5 and j.market.earned==5 and j.pocket_cash==5 and field.inventory.till_balance()==0 and visible_notes()==0)
		report={"pocket":j.pocket_cash,"till":field.inventory.till_balance()}
		return
	verify("cold process preserves all five cash units and reconstructs two visible notes",not field.persist_blocked and j.served==5 and j.market.earned==5 and field.inventory.till_balance()==5 and visible_notes()==2)
	report={"balance":field.inventory.till_balance(),"visible_notes":visible_notes(),"sha":FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))}
