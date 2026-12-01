extends "res://tests/qa_t11_basic_placement.gd"
const Crew=preload("res://field_crew.gd")
const FENCE:="fence-east-north"

func writer(profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	var inv=field.inventory
	var survivor=field.survivor
	var raid=field.encounters.raids
	var id:=FENCE if "--fence" in OS.get_cmdline_user_args() else "cooker"
	var hire:int=inv.survivor_cost
	supply("wood",hire)
	inv.carried.wood-=hire
	Crew.fund_survivor(inv.settlement,hire,hire)
	verify("paid survivor recruits through native receipt",field.settlement_loop.recruit_paid_survivor() and survivor.can_defend())
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-south")
	raid.clock.begin_attack()
	verify("paid target reaches zero HP through actual raid damage",raid.damage_site(id,30 if id==FENCE else 28) and raid.clock.is_down(id))
	raid.clock.end_attack(false,2800.)
	var quote:Dictionary=raid.clock.repair_bill(id)
	for kind in quote:
		supply(kind,int(quote[kind])+1)
		verify("depot reads deposited "+kind,inv.deposit(kind,int(quote[kind])+1))
	field.carry.sync(true)
	field._persist_world()
	field.flush_saves()
	var start:Dictionary=inv.stored.duplicate(true)
	verify("staged save is valid and target disabled",not field.persist_blocked and (id==FENCE or not field.lakeshore.available))
	verify("native survivor independently selects damaged target",survivor._prepare_repair() and survivor.repair_job==id and survivor.phase=="repair_site")
	for kind in quote:
		verify("native worker reserves exact "+kind,inv.stored[kind]==start[kind]-int(quote[kind]) and inv.settlement.worker_load[kind]==quote[kind])
	# Isolate dispatch and use of cargo from routefinding. Reposition at the
	# official service point, then invoke the same call as route arrival.
	survivor.actor.global_position=raid.sites.repair_position(id)
	verify("native worker completes repair admission",raid.sites.worker_repair(id) and not raid.clock.is_down(id) and not field.persist_blocked)
	for kind in quote:
		verify("repair debits worker once for "+kind,raid.clock.spend[kind]==quote[kind] and inv.settlement.worker_load[kind]==0)
	verify("repeat at target cannot spend again",not raid.sites.worker_repair(id) and raid.clock.spend==quote)
	verify("existing cooker ownership never gained a second build receipt",inv.build_order.count(COOKER)==1 and field.lakeshore.available)
	field.flush_saves()
	report={"id":id,"bill":quote,"stored":inv.stored.duplicate(),"journal":FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))}
	var f:=FileAccess.open(profile.path_join("worker-witness.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func placement_cold(profile: String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("worker-witness.json")))
	var inv=field.inventory
	var raid=field.encounters.raids
	verify("new process reads exact journal and repaired site",not field.persist_blocked and not raid.clock.is_down(report.id) and FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))==report.journal)
	verify("new process retains exact worker debit and repaired original cooker",report.bill.keys().all(func(k):return raid.clock.spend[k]==int(report.bill[k]) and inv.stored[k]==int(report.stored[k]) and inv.settlement.worker_load[k]==0) and inv.build_order.count(COOKER)==1 and field.lakeshore.available)
