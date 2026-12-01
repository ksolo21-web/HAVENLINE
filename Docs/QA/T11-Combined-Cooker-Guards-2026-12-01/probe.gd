extends "res://tests/qa_t11_basic_placement.gd"
const MID:=Vector2(3.75,0.)
const SITE:="cooker"

func writer(profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	field.actor.global_position=Vector3(-.6,0.,1.8)
	verify("inside starting placement works",layout.relocate(COOKER,MID))
	var raid=field.encounters.raids
	var sites=raid.sites
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return "gate-south")
	raid.clock.begin_attack()
	verify("real raid damages the paid machine",raid.damage_site(SITE,9))
	raid.clock.end_attack(false,2800.)
	var bill:Dictionary=raid.clock.repair_bill(SITE)
	for k in bill:supply(k,int(bill[k]))
	field.actor.global_position=Vector3(3.75,0.,1.)
	sites.update_notice(0.)
	verify("repair pad and damage tag exist before movement",sites.repair_target==SITE and sites.repair_pad.visible and sites.markers[SITE].visible)
	if checks.values().has(false):return
	var prev_pad:Vector3=sites.repair_pad.global_position
	var prev_tag:Vector3=sites.markers[SITE].global_position
	var pad_id:int=sites.repair_pad.get_instance_id()
	var tag_id:int=sites.markers[SITE].get_instance_id()
	var before_ledger:=ledger()
	field._persist_world()
	field.flush_saves()
	var disk:String=profile.path_join(field.FieldSave.PRIMARY)
	var hash_before:=FileAccess.get_sha256(disk)
	var fault:bool="--fault" in OS.get_cmdline_user_args()
	var control:bool="--control" in OS.get_cmdline_user_args()
	var lock:String=profile.path_join(field.FieldSave.LOCK)
	var owner:=lock.path_join("owner-%d"%OS.get_process_id())
	if fault:
		verify("acquire real journal lock",DirAccess.make_dir_absolute(lock)==OK)
		var file:=FileAccess.open(owner,FileAccess.WRITE)
		if file==null:return
		file.close()
	field.set_physics_process(true)
	field.carry.set_physics_process(true)
	field.save_scheduler.last_start_msec=-1000000
	key(KEY_L)
	verify("normal Camp Move selects the live damaged cooker",layout.active and select_cooker_by_keys())
	var edge:=Vector2(-8.25,3.25)
	tap(layout.map_camera.unproject_position(layout.on_ground(edge)))
	verify("edge preview denies placement and explains why",layout.preview_set and layout.candidate_reason=="Keep the repair point inside the camp" and layout.overlay.place.disabled)
	key(KEY_ENTER)
	verify("rejecting unsafe placement does not queue a save or move either cue",not layout.placement_pending() and locations(sites,prev_pad,prev_tag) and FileAccess.get_sha256(disk)==hash_before)
	verify("actual legal placement preview remains selectable",preview_cooker())
	if checks.values().has(false):return
	tap(layout.overlay.place.get_global_rect().get_center())
	verify("pending request leaves both cues at the original position",layout.placement_pending() and locations(sites,prev_pad,prev_tag) and layout.center(COOKER)==MID)
	field._service_saves()
	verify("save worker submission still leaves both cues in place",layout.placement_submitted and locations(sites,prev_pad,prev_tag))
	field.flush_saves()
	var dest:=MID if fault else DEST
	var shift:Vector3=layout.on_ground(dest-MID)
	var after_hash:=FileAccess.get_sha256(disk)
	verify("durable acknowledgement or refusal determines actual placement",field.persist_blocked==fault and layout.center(COOKER).is_equal_approx(dest) and (after_hash==hash_before)==fault)
	verify("durable result preserves the damage bill, HP, receipts and inventory",raid.clock.hp(SITE)==19 and raid.clock.repair_bill(SITE)==bill and raid.clock.spend.is_empty() and ledger()==before_ledger)
	var cues_should_follow:=not fault and not control
	verify("already-visible cue nodes are shifted on success only",locations(sites,prev_pad+(shift if cues_should_follow else Vector3.ZERO),prev_tag+(shift if cues_should_follow else Vector3.ZERO)) and sites.repair_pad.get_instance_id()==pad_id and sites.markers[SITE].get_instance_id()==tag_id)
	if fault:
		DirAccess.remove_absolute(owner)
		DirAccess.remove_absolute(lock)
	report={"fault":fault,"control":control,"dest":[dest.x,dest.y],"sha":after_hash,"cue_follows":locations(sites,prev_pad+shift,prev_tag+shift)}
	var f:=FileAccess.open(profile.path_join("repair-cues-ack.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func placement_cold(profile:String)->void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("repair-cues-ack.json")))
	var raid=field.encounters.raids
	var sites=raid.sites
	var service:Vector3=sites.repair_position(SITE)
	field.actor.global_position=service
	raid.advance(0.)
	sites.update_notice(0.)
	verify("cold boot reconstructs both cues at the committed site",locations(sites,service+Vector3.UP*.009,sites.site_position(SITE)+Vector3.UP*2.2))
	verify("cold boot keeps damage, ownership and the exact recorded journal",not field.persist_blocked and raid.clock.hp(SITE)==19 and raid.clock.spend.is_empty() and field.inventory.build_order.count(COOKER)==1 and FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))==report.sha)

func locations(sites, pad:Vector3, tag:Vector3)->bool:
	return is_instance_valid(sites.repair_pad) and sites.markers.has(SITE) and sites.repair_pad.global_position.distance_to(pad)<.01 and sites.markers[SITE].global_position.distance_to(tag)<.01
