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
	var j:Dictionary=inv.settlement
	var worker=field.survivor
	if has_flag("--defeat"):
		verify("living worker begins with three coins",cash()==expected(false) and worker.can_defend())
		var at:=Vector3(20,0,20)
		worker.actor.global_position=at
		var wolf=field.enemies.front()
		wolf.global_position=at+Vector3(.35,0,0)
		verify("native hostile contact defeats worker",worker.apply_enemy_contact(wolf,Crew.SURVIVOR_HP) and j.survivor_hp==0 and worker.phase=="fallen")
		worker.actor.global_position=field.depot.apron.global_position
		verify("fallen worker cannot bank cash even within reach",not loop.worker_bank_cash() and cash()==expected(false))
		field.flush_saves()
		verify("defeat and unchanged money commit to disk",not field.persist_blocked and cash()==expected(false))
	elif has_flag("--replace"):
		verify("fresh process retains defeat and all three worker coins",not field.persist_blocked and j.survivor_hp==0 and not worker.can_defend() and cash()==expected(false))
		verify("player cannot pick up worker's coins from the counter",not exchange.visit_counter(false,field.counter.to_global(Vector3(0,0,1.12))) and cash()==expected(false))
		var bill:int=Crew.survivor_due(j,inv.survivor_cost)
		verify("replacement tender is eight wood",bill==8)
		field.actor.global_position=loop.works.PLOT_AT
		var before:int=inv.carried.wood
		receipt_id=100000
		supply("wood",bill)
		field.carry.sync(true)
		for i in 240:
			loop.works.advance(1./60.)
			field.carry.advance(1./60.)
		field.flush_saves()
		verify("native plot debits exactly eight wood and revives one survivor",not field.persist_blocked and j.survivor_hp==Crew.SURVIVOR_HP and j.survivor_replacements==1 and inv.carried.wood==before and cash()==expected(false))
	elif has_flag("--bank"):
		verify("fresh process restores paid replacement holding the original three coins",j.survivor_replacements==1 and worker.can_defend() and cash()==expected(false))
		field.actor.global_position=Vector3(1.72,0,1.8)
		var events:=event_count()
		for i in 1400:
			await physics_frame
			if cash()==expected(true):break
		field.flush_saves()
		verify("replacement independently banks all three exactly once",not field.persist_blocked and cash()==expected(true) and event_count()==events+1)
	report={"cash":cash(),"hp":j.survivor_hp,"replacement_count":j.survivor_replacements,"sha":FileAccess.get_sha256(disk)}

func placement_cold(profile:String)->void:
	var j:Dictionary=field.inventory.settlement
	verify("fresh process preserves one paid replacement and exact balances",not field.persist_blocked and j.survivor_replacements==1 and field.survivor.can_defend() and cash()==expected(true) and event_count()==0)
	report={"cash":cash(),"hp":j.survivor_hp,"replacement_count":j.survivor_replacements}
