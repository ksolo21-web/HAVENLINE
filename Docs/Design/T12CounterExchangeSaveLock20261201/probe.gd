extends "res://tests/qa_t11_basic_placement.gd"
const Crew=preload("res://field_crew.gd")
const Market=preload("res://field_market.gd")

func flag(s:String)->bool: return s in OS.get_cmdline_user_args()

func balances()->Array:
	var j:Dictionary=field.inventory.settlement
	return [j.market.counter_cash,j.market.worker_cash,j.pocket_cash,j.house_cash,j.market.earned,j.worker_meal,j.counter_stock,j.served]

func expected(saved:bool)->Array:
	return [0,2,0,0,2,0,1,2] if saved else [2,0,0,0,2,1,0,2]

func cue()->int:
	return field.events.filter(func(e):return e.event=="counter_pickup").size()

func writer(profile:String)->void:
	var disk:String=profile.path_join(field.FieldSave.PRIMARY)
	var loop=field.settlement_loop
	var inv=field.inventory
	var ex=loop.exchange
	var spot:Vector3=field.counter.to_global(Vector3(0,0,1.12))
	if flag("--seed"):
		field.set_physics_process(false)
		field.carry.set_physics_process(false)
		for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
		var hire:int=inv.survivor_cost
		supply("wood",hire)
		inv.carried.wood-=hire
		Crew.fund_survivor(inv.settlement,hire,hire)
		verify("recruit worker through native paid rescue",loop.recruit_paid_survivor())
		supply("meat",3)
		inv.carried.meat-=3
		var j:Dictionary=inv.settlement
		j.cooked=3
		j.counter_stock=2
		j.worker_meal=1
		for id in [1,2]:
			j.market.order=Market.new_order(id,1)
			verify("native paid sale at counter %d"%id,Market.sell(j,id))
		j.market.order=Market.new_order(3,1)
		field.counter.set_active(inv.complete("expansion_2"),int(j.served))
		field.actor.global_position=Vector3(1.72,0,1.8)
		field._persist_world()
		field.flush_saves()
		verify("original cash pile and held meal are durably separate",not field.persist_blocked and balances()==expected(false) and FileAccess.file_exists(disk))
		report={"balances":balances(),"sha":FileAccess.get_sha256(disk)}
		return
	verify("original held meal and cash pile open without side effects",not field.persist_blocked and balances()==expected(false) and cue()==0)
	field.flush_saves()
	var before:=FileAccess.get_sha256(disk)
	var lock:String=profile.path_join(field.FieldSave.LOCK)
	var owner:=lock.path_join("owner-%d"%OS.get_process_id())
	var locked:=flag("--fault")
	if locked:
		verify("journal lock held by fixture",DirAccess.make_dir_absolute(lock)==OK)
		var marker:=FileAccess.open(owner,FileAccess.WRITE)
		if marker==null:
			verify("native lock marker ready",false)
			return
		marker.close()
	field.survivor.actor.global_position=spot
	verify("native worker exchange accepts both directions before save completes",loop.worker_stock_counter() and balances()==expected(true) and FileAccess.get_sha256(disk)==before)
	verify("same-frame player cannot receive the same counter coins",not ex.visit_counter(false,spot) and balances()==expected(true))
	verify("meal presentation and pickup event are already queued",ex.incoming_at("counter","meal")==1 and cue()==1)
	field.flush_saves()
	if locked:
		verify("rejected write restores both ledgers without changing original bytes",field.persist_blocked and balances()==expected(false) and FileAccess.get_sha256(disk)==before)
		verify("false pickup event and pending meal animation remain after rollback",cue()==1 and ex.incoming_at("counter","meal")==1)
		DirAccess.remove_absolute(owner)
		DirAccess.remove_absolute(lock)
	else:
		verify("successful retry persists both sides without duplicating either",not field.persist_blocked and balances()==expected(true) and FileAccess.get_sha256(disk)!=before and cue()==1)
		verify("repeated worker pickup cannot spend another meal or take additional cash",not loop.worker_stock_counter() and balances()==expected(true))
	report={"balances":balances(),"locked":locked,"sha":FileAccess.get_sha256(disk),"cue_count":cue(),"incoming_meal":ex.incoming_at("counter","meal")}

func placement_cold(profile:String)->void:
	var paid:=flag("--paid")
	verify("cold process recovers both sides exactly and emits no replayed pickup",not field.persist_blocked and balances()==expected(paid) and cue()==0)
	report={"balances":balances(),"sha":FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))}
