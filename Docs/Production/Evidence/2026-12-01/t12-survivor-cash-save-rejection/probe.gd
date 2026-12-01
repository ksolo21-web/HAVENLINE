extends "res://tests/qa_t11_basic_placement.gd"
const Crew=preload("res://field_crew.gd")
const Market=preload("res://field_market.gd")

func has_flag(flag:String)->bool:
	return flag in OS.get_cmdline_user_args()

func cash()->Dictionary:
	var j:Dictionary=field.inventory.settlement
	return {"house":int(j.house_cash),"worker":int(j.market.worker_cash),"player":int(j.pocket_cash),"counter":int(j.market.counter_cash),"earned":int(j.market.earned)}

func expected(banked:bool)->Dictionary:
	return {"house":3 if banked else 0,"worker":0 if banked else 3,"player":1,"counter":0,"earned":4}

func event_count()->int:
	return field.events.filter(func(e):return e.event=="goods_stored").size()

func writer(profile:String)->void:
	var disk:String=profile.path_join(field.FieldSave.PRIMARY)
	var loop=field.settlement_loop
	var inv=field.inventory
	var exchange=loop.exchange
	if has_flag("--seed"):
		field.set_physics_process(false)
		field.carry.set_physics_process(false)
		for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
		var hire:int=inv.survivor_cost
		supply("wood",hire)
		inv.carried.wood-=hire
		Crew.fund_survivor(inv.settlement,hire,hire)
		verify("native paid rescue creates a living worker",loop.recruit_paid_survivor() and field.survivor.can_defend())
		var j:Dictionary=inv.settlement
		supply("meat",4)
		inv.carried.meat-=4
		j.cooked+=4
		j.counter_stock+=4
		field.counter.set_active(inv.complete("expansion_2"),int(j.served))
		var spot:Vector3=field.counter.to_global(Vector3(0,0,1.12))
		for order in range(1,5):
			j.market.order=Market.new_order(order,1)
			verify("native market debits meal and credits sale %d"%order,Market.sell(j,order))
			if order==1:
				verify("native player pickup takes only first coin",exchange.visit_counter(false,spot))
		field.survivor.actor.global_position=spot
		verify("native worker pickup takes the remaining three coins",loop.worker_stock_counter() and cash()==expected(false))
		field.actor.global_position=Vector3(1.72,0,1.8)
		field._persist_world()
		field.flush_saves()
		verify("three-coin checkpoint is durable and conserved",not field.persist_blocked and FileAccess.file_exists(disk) and cash()==expected(false))
		report={"cash":cash(),"sha":FileAccess.get_sha256(disk)}
		return
	var fault:bool=has_flag("--fault")
	verify("cold start recovered all accounts before banking",not field.persist_blocked and cash()==expected(false))
	if has_flag("--retry"):
		# No forced tender, route scheduling, or relocation for the cold retry.
		field.actor.global_position=Vector3(1.72,0,1.8)
		var events:=event_count()
		for i in 1250:
			await physics_frame
			if cash()==expected(true):break
		field.flush_saves()
		verify("autonomous cold retry banks all three once",not field.persist_blocked and cash()==expected(true) and event_count()==events+1)
		for i in 70:await physics_frame
		verify("subsequent ticks do not repeat the deposit",cash()==expected(true) and event_count()==events+1)
		report={"cash":cash(),"sha":FileAccess.get_sha256(disk)}
		return
	field.flush_saves()
	var prior:=FileAccess.get_sha256(disk)
	var lock:String=profile.path_join(field.FieldSave.LOCK)
	var owner:String=lock.path_join("owner-%d"%OS.get_process_id())
	field.survivor.actor.global_position=field.depot.apron.global_position
	if fault:
		verify("fixture holds native journal lock",DirAccess.make_dir_absolute(lock)==OK)
		var marker:=FileAccess.open(owner,FileAccess.WRITE)
		if marker==null:
			verify("lock owner marker opened",false)
			return
		marker.close()
	var events:=event_count()
	var accepted:bool=loop.worker_bank_cash()
	verify("native deposit reports success and emits a money transfer before disk ack",accepted and event_count()==events+1 and exchange.incoming_at("shelf","money")==3 and cash()==expected(true) and FileAccess.get_sha256(disk)==prior)
	field.flush_saves()
	if fault:
		verify("failure rolls money back and preserves journal despite emitted success",field.persist_blocked and cash()==expected(false) and FileAccess.get_sha256(disk)==prior and event_count()==events+1)
		DirAccess.remove_absolute(owner)
		DirAccess.remove_absolute(lock)
	else:
		verify("successful write banks all three and exactly one cue",not field.persist_blocked and cash()==expected(true) and FileAccess.get_sha256(disk)!=prior and event_count()==events+1)
	report={"fault":fault,"cash":cash(),"sha":FileAccess.get_sha256(disk),"cue_delta":event_count()-events,"money_incoming_after":exchange.incoming_at("shelf","money")}

func placement_cold(profile:String)->void:
	var disk:String=profile.path_join(field.FieldSave.PRIMARY)
	var banked:bool=has_flag("--banked")
	verify("fresh process sees exact expected balances and no phantom new cue",not field.persist_blocked and cash()==expected(banked) and event_count()==0)
	report={"cash":cash(),"sha":FileAccess.get_sha256(disk)}
