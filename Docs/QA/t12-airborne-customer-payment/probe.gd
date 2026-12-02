extends "res://tests/qa_t11_basic_placement.gd"

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	supply("meat",2)
	field.inventory.carried.meat-=2
	var j:Dictionary=field.inventory.settlement
	j.cooked=2
	j.counter_stock=2
	var counter=field.counter
	counter.set_active(true,0)
	field._persist_world()
	field.flush_saves()
	for i in 1900:
		counter.advance(1./60.)
		if j.served==2 and counter.cash_in_exchange()==1:break
		if i%60==0:await process_frame
	verify("two actual sales posted and second payment is still in flight",j.served==2 and j.counter_stock==0 and field.inventory.till_balance()==2 and counter.cash_in_exchange()==1)
	var at:Vector3=counter.service_point.global_position
	field.actor.global_position=Vector3(at.x,0,at.z)
	var ex=field.settlement_loop.exchange
	verify("player collects only the landed cash",ex.visit_counter(false,field.actor.global_position) and j.pocket_cash==1 and field.inventory.till_balance()==1 and counter.cash_in_exchange()==1)
	verify("second attempt before landing cannot touch the in-flight payment",not ex.visit_counter(false,field.actor.global_position) and j.pocket_cash==1)
	if not "--midflight" in OS.get_cmdline_user_args():
		for i in 140:
			counter.advance(1./60.)
			if counter.sale_order==0:break
		verify("landing makes exactly one remaining cash unit available",counter.cash_in_exchange()==0 and ex.visit_counter(false,field.actor.global_position) and j.pocket_cash==2 and field.inventory.till_balance()==0)
		verify("no third payout",not ex.visit_counter(false,field.actor.global_position))
	field.flush_saves()
	verify("written journal conserves two proceeds",not field.persist_blocked and j.market.earned==2 and j.pocket_cash+field.inventory.till_balance()==2)

func placement_cold(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var j:Dictionary=field.inventory.settlement
	var mid:bool="--midflight" in OS.get_cmdline_user_args()
	var counter=field.counter
	verify("cold restart restores exact earned, picked-up and remaining balances",not field.persist_blocked and j.market.earned==2 and j.served==2 and j.pocket_cash==(1 if mid else 2) and field.inventory.till_balance()==(1 if mid else 0))
	var at:Vector3=counter.service_point.global_position
	field.actor.global_position=Vector3(at.x,0,at.z)
	var ex=field.settlement_loop.exchange
	verify("cold restart resolves unlanded animation without losing paid cash",counter.cash_in_exchange()==0 and ex.visit_counter(false,field.actor.global_position)==mid and j.pocket_cash==2 and field.inventory.till_balance()==0)
	verify("cold retry cannot issue a third payout",not ex.visit_counter(false,field.actor.global_position))
