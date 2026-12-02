extends "res://tests/qa_t11_basic_placement.gd"
const SITE:="cooker"

func writer(profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	supply("meat",1)
	field.carry.sync(true)
	park(field.lakeshore.APRON)
	for i in 125:
		field.settlement_loop.works.advance(1./60.)
		field.carry.advance(1./60.)
		if field.inventory.settlement.hoppers.meat==1:break
	park(Vector3(1.72,0,1.8))
	for i in 35:field.settlement_loop.advance_unattended(1./60.)
	var j:Dictionary=field.inventory.settlement
	var progress:float=j.work_seconds.meat
	verify("native apron loaded and started exactly one paid cook",field.lakeshore.available and j.hoppers.meat==1 and progress>.5 and j.cooked==0 and field.inventory.carried.meat==0)
	var raid=field.encounters.raids
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-east")
	raid.clock.begin_attack()
	verify("native raid damage destroys cooker mid-cycle",raid.damage_site(SITE,raid.clock.hp(SITE)) and raid.clock.is_down(SITE) and not field.lakeshore.available)
	raid.clock.end_attack(false,2800.)
	for i in 300:field.settlement_loop.advance_unattended(1./60.)
	verify("destroyed cooker neither cooks nor consumes the admitted ingredient",j.work_seconds.meat==progress and j.cooked==0 and j.hoppers.meat==1)
	var bill:Dictionary=raid.clock.repair_bill(SITE)
	for k in bill:supply(k,int(bill[k]))
	field._persist_world()
	field.flush_saves()
	verify("destruction and unfinished cycle saved",not field.persist_blocked)
	report={"old_seconds":progress,"legacy_bill":bill}
	var f:=FileAccess.open(profile.path_join("cook-cycle.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func placement_cold(profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("cook-cycle.json")))
	var raid=field.encounters.raids
	var j:Dictionary=field.inventory.settlement
	if "--after-repair" in OS.get_cmdline_user_args():
		verify("second cold launch retains one finished portion and the one original purchase",not field.persist_blocked and j.cooked==1 and j.hoppers.meat==0 and field.inventory.build_order.count(COOKER)==1 and not raid.clock.is_down(SITE))
		for i in 300:field.settlement_loop.advance_unattended(1./60.)
		verify("no additional portion produced without input",j.cooked==1 and j.work_seconds.meat==0.)
		return
	verify("cold boot keeps the cooker broken and the original partial cycle frozen",not field.persist_blocked and raid.clock.is_down(SITE) and not field.lakeshore.available and j.cooked==0 and j.hoppers.meat==1 and is_equal_approx(j.work_seconds.meat,report.old_seconds))
	var prior:Dictionary=raid.clock.spend.duplicate()
	var before:Dictionary=field.inventory.carried.duplicate()
	park(raid.sites.repair_position(SITE))
	verify("legacy installation restores the old machine and not a new purchase",raid.sites.repair(SITE) and field.inventory.build_order.count(COOKER)==1 and field.lakeshore.available)
	verify("one legacy repair charge; no extra processing or lost raw input yet",report.legacy_bill.keys().all(func(k):return int(raid.clock.spend[k])-int(prior.get(k,0))==int(report.legacy_bill[k]) and int(before[k])-int(field.inventory.carried[k])==int(report.legacy_bill[k])) and j.hoppers.meat==1 and j.cooked==0 and is_equal_approx(j.work_seconds.meat,report.old_seconds))
	park(Vector3(1.72,0,1.8))
	var ticks:=0
	for i in 300:
		field.settlement_loop.advance_unattended(1./60.)
		ticks=i+1
		if j.cooked>0:break
	var cycle_seconds:float=field.settlement_loop.Rules.CYCLE_SECONDS.meat
	verify("legacy restoration finishes the old batch early by reusing prior work",float(ticks)/60.<cycle_seconds-.45 and j.cooked==1 and j.hoppers.meat==0)
	field._checkpoint_lifecycle()
	field.flush_saves()
	verify("completed portion was durably checkpointed",not field.persist_blocked)
	report["ticks_after_restore"]=ticks
	report["full_cycle_seconds"]=cycle_seconds

func park(at:Vector3)->void:
	field.actor.global_position=at
	field.previous_dry_position=at
	field.actor.velocity=Vector3.ZERO
