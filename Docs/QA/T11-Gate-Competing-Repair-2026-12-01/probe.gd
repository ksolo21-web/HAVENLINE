extends "res://tests/qa_t11_basic_placement.gd"
const Crew=preload("res://field_crew.gd")
const SITE:="gate-south"

func writer(profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	var inv=field.inventory
	var worker=field.survivor
	var raid=field.encounters.raids
	var hire:int=inv.survivor_cost
	supply("wood",hire)
	inv.carried.wood-=hire
	Crew.fund_survivor(inv.settlement,hire,hire)
	verify("paid native survivor is active",field.settlement_loop.recruit_paid_survivor() and worker.can_defend())
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return SITE)
	raid.clock.begin_attack()
	verify("live south gate breached",raid.damage_site(SITE,raid.clock.hp(SITE)) and raid.clock.is_down(SITE))
	raid.clock.end_attack(false,2800.)
	var bill:Dictionary=raid.clock.repair_bill(SITE)
	for k in bill:
		supply(k,int(bill[k])*2+3)
		verify("depot funded "+k,inv.deposit(k,int(bill[k])))
	verify("worker reserves its own native repair cargo",worker._prepare_repair() and worker.repair_job==SITE and bill.keys().all(func(k):return int(inv.settlement.worker_load[k])==int(bill[k])))
	var at:Vector3=raid.sites.repair_position(SITE)
	worker.actor.global_position=at
	field.actor.global_position=at
	field.carry.sync(true)
	field._persist_world()
	field.flush_saves()
	var disk:String=profile.path_join(field.FieldSave.PRIMARY)
	var original:=FileAccess.get_sha256(disk)
	var stocks:Dictionary={"player":inv.carried.duplicate(),"worker":inv.settlement.worker_load.duplicate()}
	verify("baseline has independent, unequal, sufficient stocks",not field.persist_blocked and not original.is_empty() and bill.keys().all(func(k):return int(stocks.player[k])>int(stocks.worker[k]) and int(stocks.worker[k])>=int(bill[k])))
	var fault:bool="--fault" in OS.get_cmdline_user_args()
	var worker_first:bool="--worker-first" in OS.get_cmdline_user_args()
	var lock:String=profile.path_join(field.FieldSave.LOCK)
	var owner:=lock.path_join("owner-%d"%OS.get_process_id())
	if fault:
		verify("native save lock acquired",DirAccess.make_dir_absolute(lock)==OK)
		var f:=FileAccess.open(owner,FileAccess.WRITE)
		if f==null:
			verify("native save lock owner",false)
			return
		f.close()
	field.set_physics_process(true)
	field.carry.set_physics_process(true)
	var events_before:=cue_count()
	var first:bool=raid.sites.worker_repair(SITE) if worker_first else raid.sites.repair(SITE)
	var second:bool=raid.sites.repair(SITE) if worker_first else raid.sites.worker_repair(SITE)
	var immediate={"spend":raid.clock.spend.duplicate(),"cue_delta":cue_count()-events_before,"same_journal":FileAccess.get_sha256(disk)==original}
	verify("same-frame second actor cannot spend against the same breach",first and not second and immediate.spend==bill and immediate.cue_delta==1 and immediate.same_journal)
	field.flush_saves()
	verify("flush outcomes distinguish refusal from durable commit",field.persist_blocked==fault and (FileAccess.get_sha256(disk)==original)==fault)
	var after={"player":inv.carried.duplicate(),"worker":inv.settlement.worker_load.duplicate(),"spend":raid.clock.spend.duplicate(),"down":raid.clock.is_down(SITE)}
	verify("only the winner pays, or neither pays if writing fails",exact_stock(after.player,stocks.player,bill,not fault and not worker_first) and exact_stock(after.worker,stocks.worker,bill,not fault and worker_first))
	if fault:
		DirAccess.remove_absolute(owner)
		DirAccess.remove_absolute(lock)
	report={"fault":fault,"worker_first":worker_first,"bill":bill,"before":stocks,"after":after,"immediate":immediate,"journal":FileAccess.get_sha256(disk)}
	var file:=FileAccess.open(profile.path_join("race.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()

func placement_cold(profile:String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("race.json")))
	var inv=field.inventory
	var raid=field.encounters.raids
	var fault:bool=report.fault
	var worker_first:bool=report.worker_first
	var after={"player":inv.carried.duplicate(),"worker":inv.settlement.worker_load.duplicate(),"spend":raid.clock.spend.duplicate(),"down":raid.clock.is_down(SITE)}
	verify("cold boot preserves exact stock against one or zero durable repairs",not field.persist_blocked and exact_stock(after.player,report.before.player,report.bill,not fault and not worker_first) and exact_stock(after.worker,report.before.worker,report.bill,not fault and worker_first))
	verify("cold boot verifies condition, bill and bytes",after.down==fault and (after.spend.is_empty() if fault else report.bill.keys().all(func(k):return int(after.spend.get(k,0))==int(report.bill[k]))) and FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))==report.journal)
	report["cold"]=after

func exact_stock(actual:Dictionary,before:Dictionary,bill:Dictionary,pays:bool) -> bool:
	return bill.keys().all(func(k):return int(actual.get(k,0))==int(before.get(k,0))-(int(bill[k]) if pays else 0))

func cue_count()->int:
	return field.events.filter(func(e):return e.event=="raid_site_repaired").size()
