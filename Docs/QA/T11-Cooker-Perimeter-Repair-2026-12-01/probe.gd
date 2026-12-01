extends "res://tests/qa_t11_basic_placement.gd"
const Crew=preload("res://field_crew.gd")
const SITE:="cooker"

func writer(profile:String)->void:
	if "--retry" in OS.get_cmdline_user_args():
		retry(profile)
		return
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	var book=field.inventory
	var worker=field.survivor
	var raid=field.encounters.raids
	var sites=raid.sites
	var hire:int=book.survivor_cost
	supply("wood",hire)
	book.carried.wood-=hire
	Crew.fund_survivor(book.settlement,hire,hire)
	verify("funded survivor can work",field.settlement_loop.recruit_paid_survivor() and worker.can_defend())
	field.actor.global_position=Vector3(-.6,0.,1.8)
	verify("initial cooker placement is valid",layout.relocate(COOKER,Vector2(3.75,0.)))
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-south")
	raid.clock.begin_attack()
	verify("native raid damages cooker",raid.damage_site(SITE,9))
	raid.clock.end_attack(false,2800.)
	var bill:Dictionary=raid.clock.repair_bill(SITE)
	for k in bill:
		supply(k,int(bill[k])+2)
		verify("native shelf receives "+k,book.deposit(k,int(bill[k])+2))
	field.carry.sync(true)
	var start:Dictionary=stock()
	var old:Vector3=sites.repair_position(SITE)
	worker.actor.global_position=old
	field._persist_world()
	field.flush_saves()
	var before_move:bool="--loaded" in OS.get_cmdline_user_args()
	if before_move:
		verify("native dispatcher reserves exact stock for an inside-camp repair",worker._prepare_repair() and worker.repair_job==SITE and bill.keys().all(func(k):return int(book.settlement.worker_load[k])==int(bill[k])))
	var choices:Array[Vector2]=[]
	var refused:Dictionary={}
	for z in [3.25,3.0,3.5,3.75]:
		for i in range(-39,40):
			var at:=Vector2(i*.25,z)
			if field.field_env.is_inside_camp(Vector3(at.x,0.,at.y+2.4)):continue
			var why:String=layout.reason(COOKER,at)
			if why.is_empty():choices.append(at)
			else:refused[why]=int(refused.get(why,0))+1
	var preferred:=Vector2(4.75,3.25)
	var chosen:=preferred if preferred in choices else (choices.front() as Vector2 if not choices.is_empty() else Vector2.INF)
	report={"legal_count":choices.size(),"outside_rejections":refused,"preferred_valid":preferred in choices}
	verify("native placement accepts a cooker whose repair point is beyond camp",chosen.is_finite() and layout.relocate(COOKER,chosen))
	if not chosen.is_finite():return
	field.flush_saves()
	var service:Vector3=sites.repair_position(SITE)
	verify("repair point really is beyond camp and is tracked from the moved machine",not field.field_env.is_inside_camp(service) and absf(service.z-(chosen.y+2.4))<.01)
	report["center"]=[chosen.x,chosen.y]
	report["service"]=[service.x,service.y,service.z]
	var original:Vector3=worker.actor.global_position
	var moved:=0.
	var untouched_stock:=stock()
	if before_move:
		for i in 600:
			if worker.repair_job.is_empty():break
			worker._deliver_repair(1./60.)
			moved=maxf(moved,worker.actor.global_position.distance_to(original))
	else:
		verify("new repair dispatch skips the outside point",not worker._prepare_repair() and stock()==untouched_stock)
	var closest_inside:=Vector3(service.x,0.,5.12)
	field.actor.global_position=closest_inside
	var near:bool=sites._nearby_repair_valid(SITE,bill)
	# Supply only after testing worker ownership to keep the two routes separate.
	for k in bill:supply(k,int(bill[k]))
	var eligible:bool=sites._nearby_repair_valid(SITE,bill)
	verify("funded player remains eligible from the inside of the fence",eligible and not near)
	verify("no worker material was spent and cooker remains damaged",stock()==untouched_stock and raid.clock.spend.is_empty() and raid.clock.hp(SITE)==19)
	report.merge({"started":before_move,"bill":bill,"initial":start,"after":stock(),"travel":moved,"repair_job":worker.repair_job,"worker_phase":worker.phase,"worker_inside":field.field_env.is_inside_camp(worker.actor.global_position),"worker_distance":worker.actor.global_position.distance_to(service)})
	var f:=FileAccess.open(profile.path_join("perimeter-repair.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func placement_cold(profile:String)->void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("perimeter-repair.json")))
	var raid=field.encounters.raids
	var at:Vector3=raid.sites.repair_position(SITE)
	if "--final" in OS.get_cmdline_user_args():
		verify("second cold boot restores one repaired cooker and its exact debit",not field.persist_blocked and raid.clock.hp(SITE)==28 and report.bill.keys().all(func(k):return int(raid.clock.spend.get(k,0))==int(report.paid[k])) and stable_stock(report.retry_stock) and field.field_env.is_inside_camp(at))
		return
	verify("cold restart preserves outside service point and original damage",not field.persist_blocked and absf(at.z-float(report.service[2]))<.01 and not field.field_env.is_inside_camp(at) and raid.clock.hp(SITE)==19 and raid.clock.spend.is_empty())
	var current:=stock()
	verify("cold restart preserves all exact shelf and worker balances",report.bill.keys().all(func(k):return int(current.shelf[k])==int(report.after.shelf[k]) and int(current.pack[k])==int(report.after.pack[k])))
	report["cold_stock"]=current
	report["cold_job"]=field.survivor.repair_job
	report["cold_phase"]=field.survivor.phase

func retry(profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("perimeter-repair.json")))
	var raid=field.encounters.raids
	var worker=field.survivor
	var before:=stock()
	field.actor.global_position=Vector3(-.6,0.,1.8)
	verify("an explicit move back to a reachable anchor succeeds",layout.relocate(COOKER,Vector2(3.75,0.)))
	var at:Vector3=raid.sites.repair_position(SITE)
	verify("survivor can reserve the same job without taking replacement stock",worker._prepare_repair() and field.field_env.is_inside_camp(at) and stock()==before)
	worker.actor.global_position=at
	verify("one native repair takes the preserved stock and rejects a duplicate",raid.sites.worker_repair(SITE) and not raid.sites.worker_repair(SITE))
	field.flush_saves()
	var after:=stock()
	verify("restored worker cargo is consumed once; shelf is untouched",not field.persist_blocked and before.shelf==after.shelf and report.bill.keys().all(func(k):return int(before.pack[k])==int(report.bill[k]) and int(after.pack[k])==0 and int(raid.clock.spend[k])==int(report.bill[k])))
	report["paid"]=raid.clock.spend.duplicate()
	report["retry_stock"]=after
	var f:=FileAccess.open(profile.path_join("perimeter-repair.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func stock()->Dictionary:
	return {"shelf":field.inventory.stored.duplicate(),"pack":field.inventory.settlement.worker_load.duplicate()}

func stable_stock(expected:Dictionary)->bool:
	var actual:=stock()
	return ["shelf","pack"].all(func(b):return expected[b].keys().all(func(k):return int(actual[b].get(k,-1))==int(expected[b][k])))
