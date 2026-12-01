extends "res://tests/qa_t11_basic_placement.gd"
const SITE:="cooker"

func writer(profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	var raid=field.encounters.raids
	var sites=raid.sites
	field.actor.global_position=Vector3(-.60,0.,1.80)
	verify("place the paid cooker in an approved camp position",layout.relocate(COOKER,DEST))
	var origin:Vector3=sites.site_position(SITE)
	var old:Vector3=sites.repair_position(SITE)
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-south")
	raid.clock.begin_attack()
	verify("real raid damage leaves paid cooker operational but damaged",raid.damage_site(SITE,9) and not raid.clock.is_down(SITE) and field.lakeshore.available)
	raid.clock.end_attack(false,2800.)
	var bill:Dictionary=raid.clock.repair_bill(SITE)
	for kind in bill:supply(kind,int(bill[kind])+2)
	var point:=Vector2.INF
	# Deliberately choose an overlapping notice radius but non-overlapping
	# repair authority radius. Old player position remains in camp.
	field.actor.global_position=old
	for x in range(-40,41):
		for z in range(-32,33):
			var trial:=Vector2(x*.25,z*.25)
			var dist:=trial.distance_to(Vector2(origin.x,origin.z))
			if dist<=1.95 or dist>=3.15:continue
			var future:=Vector3(trial.x,old.y,trial.y+2.4)
			if layout.reason(COOKER,trial).is_empty() and field.field_env.is_inside_camp(future):
				point=trial
				break
		if point.is_finite():break
	verify("fixture has a legal move beyond the old repair radius",point.is_finite())
	if not point.is_finite():return
	sites.update_notice(0.)
	verify("the initial repair plot and damage marker are actually visible",sites.repair_target==SITE and sites.repair_pad.visible and sites.repair_pad.global_position.distance_to(old)<.01 and sites.markers[SITE].visible)
	var paid:Dictionary=field.inventory.paid[COOKER].duplicate()
	var marker:Vector3=sites.markers[SITE].global_position
	verify("native placement can relocate a damaged cooker and preserve its purchase",layout.relocate(COOKER,point) and field.inventory.paid[COOKER]==paid and field.inventory.build_order.count(COOKER)==1)
	field.flush_saves()
	var new:Vector3=sites.repair_position(SITE)
	sites.update_notice(0.)
	verify("authoritative repair target follows the move",new.distance_to(old)>1.95 and new.distance_to(old)<3.15 and sites.repair_target==SITE and raid.clock.repair_bill(SITE)==bill)
	var live={"new":[new.x,new.z],"old":[old.x,old.z],"plot_stale":sites.repair_pad.global_position.distance_to(old)<.01,"marker_stale":sites.markers[SITE].global_position.distance_to(marker)<.01}
	verify("visible old plot cannot actually take payment",not sites.repair(SITE) and raid.clock.spend.is_empty())
	field.actor.global_position=new
	sites.update_notice(0.)
	verify("new service position accepts repair eligibility while holding stock",sites._nearby_repair_valid(SITE,bill))
	live["plot_stale_after_approach"]=sites.repair_pad.global_position.distance_to(old)<.01
	field.set_physics_process(true)
	field.carry.set_physics_process(true)
	for i in 30:await physics_frame
	live["plot_stale_after_ticks"]=is_instance_valid(sites.repair_pad) and sites.repair_pad.global_position.distance_to(old)<.01
	live["marker_stale_after_ticks"]=sites.markers.has(SITE) and sites.markers[SITE].global_position.distance_to(marker)<.01
	var f:=FileAccess.open(profile.path_join("moved-damage.json"),FileAccess.WRITE)
	report=live
	f.store_string(JSON.stringify(live))
	f.close()

func placement_cold(profile:String)->void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("moved-damage.json")))
	var raid=field.encounters.raids
	var sites=raid.sites
	var service:Vector3=sites.repair_position(SITE)
	var expected:=Vector3(report.new[0],service.y,report.new[1])
	var point:Vector3=sites.site_position(SITE)
	verify("cold boot keeps the moved, still-damaged cooker without a repair debit",not field.persist_blocked and service.distance_to(expected)<.01 and raid.clock.hp(SITE)==19 and raid.clock.spend.is_empty())
	report["cold_blocked"]=field.persist_blocked
	report["cold_error"]=field.persist_error
	report["cold_spend"]=raid.clock.spend
	report["cold_bill"]=raid.clock.repair_bill(SITE)
	report["cold_service"]=[service.x,service.y,service.z]
	report["cold_condition"]=raid.clock.condition
	field.actor.global_position=service
	raid.advance(0.)
	sites.update_notice(0.)
	report["cold_plot_correct"]=sites.repair_pad.global_position.distance_to(service)<.01
	report["cold_marker_correct"]=sites.markers.has(SITE) and sites.markers[SITE].global_position.distance_to(point+Vector3.UP*2.2)<.01
	verify("cold boot reconstructs the repair plot at new position",report.cold_plot_correct)
	verify("cold boot refreshes the damage marker",report.cold_marker_correct)
