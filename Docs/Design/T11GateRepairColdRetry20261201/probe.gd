extends "res://tests/qa_t11_basic_placement.gd"
const GATE:="gate-south"

func gate_panel_layers(gate:Node3D) -> Array:
	return gate._leaf_bodies.map(func(b):return b.collision_layer)

func writer(profile:String) -> void:
	if "--retry" in OS.get_cmdline_user_args():
		retry(profile)
		return
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	var raid=field.encounters.raids
	var gate:Node3D=raid.sites.gate(GATE)
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return GATE)
	raid.clock.begin_attack()
	verify("native raid breaches the built gate",raid.damage_site(GATE,raid.clock.hp(GATE)) and gate.breached and gate_panel_layers(gate)==[0,0])
	raid.clock.end_attack(false,2800.)
	var bill:Dictionary=raid.clock.repair_bill(GATE)
	for kind in bill:supply(kind,bill[kind])
	field.actor.global_position=raid.sites.repair_position(GATE)
	field._persist_world()
	field.flush_saves()
	var disk:String=profile.path_join(field.FieldSave.PRIMARY)
	var before:=FileAccess.get_sha256(disk)
	var stock:Dictionary=field.inventory.carried.duplicate()
	var pre:Dictionary=raid.clock.spend.duplicate()
	verify("funded gate starts as a cold-safe breach",not field.persist_blocked and bill.size()>0 and gate.breached and pre.is_empty())
	var fault:bool="--fault" in OS.get_cmdline_user_args()
	var lock:String=profile.path_join(field.FieldSave.LOCK)
	var owner:=lock.path_join("owner-%d"%OS.get_process_id())
	if fault:
		verify("fixture holds native lock across real repair",DirAccess.make_dir_absolute(lock)==OK)
		var marker:=FileAccess.open(owner,FileAccess.WRITE)
		if marker==null:
			verify("lock owner file",false)
			return
		marker.close()
	field.set_physics_process(true)
	field.carry.set_physics_process(true)
	var before_events:int=field.events.filter(func(e):return e.event=="raid_site_repaired").size()
	var accepted_now:bool=raid.sites.repair(GATE)
	var immediate={"accepted":accepted_now,"panel_layers":gate_panel_layers(gate),"journal_unchanged":FileAccess.get_sha256(disk)==before,"sound_event_delta":field.events.filter(func(e):return e.event=="raid_site_repaired").size()-before_events,"spend":raid.clock.spend.duplicate()}
	verify("native ticking scene admits an otherwise eligible repair before worker acknowledgement",accepted_now and immediate.journal_unchanged)
	field.flush_saves()
	for i in 25:await physics_frame
	var after={"blocked":field.persist_blocked,"panel_layers":gate_panel_layers(gate),"is_down":raid.clock.is_down(GATE),"journal_unchanged":FileAccess.get_sha256(disk)==before,"carried":field.inventory.carried.duplicate(),"spend":raid.clock.spend.duplicate()}
	if fault:
		verify("locked write leaves original journal and stock intact",after.blocked and after.journal_unchanged and after.carried==stock)
		DirAccess.remove_absolute(owner)
		DirAccess.remove_absolute(lock)
		verify("same-session retry after lock release cannot double-debit or bypass frozen save",not raid.sites.repair(GATE) and field.inventory.carried==stock and FileAccess.get_sha256(disk)==before)
	else:
		verify("successful write changed disk and spent once",not after.blocked and not after.journal_unchanged and after.spend==bill and bill.keys().all(func(k):return after.carried[k]==stock[k]-bill[k]))
		verify("successful condition has solid panels",after.panel_layers==[1,1] and not after.is_down)
	report={"fault":fault,"before_sha":before,"bill":bill,"stock":stock,"immediate":immediate,"after":after}
	var f:=FileAccess.open(profile.path_join("gate-async.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func placement_cold(profile:String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("gate-async.json")))
	var raid=field.encounters.raids
	var gate:Node3D=raid.sites.gate(GATE)
	var rejected:bool=report.fault and "--final" not in OS.get_cmdline_user_args()
	var disk:String=profile.path_join(field.FieldSave.PRIMARY)
	var paid:Dictionary=raid.clock.spend
	var after={"panel_layers":gate_panel_layers(gate),"down":raid.clock.is_down(GATE),"spend":paid.duplicate(),"sha_unchanged":FileAccess.get_sha256(disk)==report.before_sha,"carried":field.inventory.carried.duplicate()}
	report["cold"]=after
	verify("independent process recovers journal condition and exact stock",not field.persist_blocked and after.down==rejected and after.sha_unchanged==rejected and after.panel_layers==([0,0] if rejected else [1,1]) and report.bill.keys().all(func(k):return int(after.carried[k])==int(report.stock[k])-(0 if rejected else int(report.bill[k]))))
	verify("independent process sees only durable spend",paid.is_empty() if rejected else report.bill.keys().all(func(k):return int(paid[k])==int(report.bill[k])))


func retry(profile:String) -> void:
	var first:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("gate-async.json")))
	var raid=field.encounters.raids
	var gate:Node3D=raid.sites.gate(GATE)
	var disk:String=profile.path_join(field.FieldSave.PRIMARY)
	var bill:Dictionary=raid.clock.repair_bill(GATE)
	var stock:Dictionary=field.inventory.carried.duplicate()
	verify("retry opens the original breached checkpoint and exact legacy bill",not field.persist_blocked and gate.breached and gate_panel_layers(gate)==[0,0] and FileAccess.get_sha256(disk)==first.before_sha and raid.clock.spend.is_empty() and bill.keys().all(func(k):return int(bill[k])==int(first.bill[k]) and int(stock[k])==int(first.stock[k])))
	field.actor.global_position=raid.sites.repair_position(GATE)
	var n:=cue_count()
	verify("one explicit player retry is admitted",raid.sites.repair(GATE))
	verify("same-frame duplicate is rejected",not raid.sites.repair(GATE))
	field.flush_saves()
	var new_sha:=FileAccess.get_sha256(disk)
	verify("exactly one durable debit and repaired collision are present together",not field.persist_blocked and new_sha!=first.before_sha and raid.clock.spend==bill and not gate.breached and gate_panel_layers(gate)==[1,1] and bill.keys().all(func(k):return stock[k]-bill[k]==field.inventory.carried[k]))
	verify("retry emitted exactly one repair event",cue_count()==n+1)
	verify("already-repaired gate stays unchanged on another request",not raid.sites.repair(GATE) and FileAccess.get_sha256(disk)==new_sha and cue_count()==n+1)
	report={"paid":raid.clock.spend.duplicate(),"carried":field.inventory.carried.duplicate(),"sha":new_sha,"cue_delta":cue_count()-n}

func cue_count()->int:
	return field.events.filter(func(e):return e.event=="raid_site_repaired").size()
