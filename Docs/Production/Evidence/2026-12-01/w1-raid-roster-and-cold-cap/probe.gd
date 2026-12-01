extends "res://tests/qa_t11_basic_placement.gd"
const GATE:="gate-south"

func writer(profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	var raids=field.encounters.raids
	var clock=raids.clock
	var repeated:bool="--repeat" in OS.get_cmdline_user_args()
	if repeated:
		clock.raids_started=1
	field.actor.global_position=Vector3(2.7,0,-2.0)
	var warn:int=clock.FIRST_WARNING_AFTER
	var warning:String=clock.advance(warn,true,true,func():return GATE)
	verify("native warning selects the real paid gate",warning=="warning" and clock.phase=="warning" and clock.entrance==GATE)
	verify("native wave spawns from valid points without enemy injection",raids._spawn() and clock.phase=="attack")
	var snapshot:Dictionary=field.encounters.snapshot()
	var member_count:int=snapshot.raid_live.size()
	var bosses:int=snapshot.raid_live.filter(func(w):return w[1]).size()
	verify("native roster is three on first assault or four on repeats and has exactly one alpha",member_count==(4 if repeated else 3) and bosses==1)
	verify("both native gate maxima are 26",clock.hp("gate-south")==26 and clock.hp("gate-east")==26)
	var excess:Dictionary=snapshot.duplicate(true)
	while excess.raid_live.size()<5:
		excess.serial+=1
		var row:Array=excess.raid_live[-1].duplicate()
		row[0]=excess.serial
		excess.raid_live.append(row)
	verify("restore rejects a fifth uniquely identified raider and retains the original live wave",not field.encounters.restore(excess) and field.encounters.snapshot().raid_live.size()==member_count)
	var excess_hp:Dictionary=clock.snapshot()
	excess_hp.condition[GATE]=49
	verify("native director rejects a persisted 49 HP remaining in the 50 HP draft case",not clock.restore(excess_hp) and clock.hp(GATE)==26)
	field._persist_world()
	field.flush_saves()
	verify("the real native wave commits with all canonical IDs",not field.persist_blocked and field.last_good.world.pack.raid_live.size()==member_count)
	report={"repeated":repeated,"members":member_count,"alphas":bosses,"gate_hp":clock.hp(GATE),"ids":snapshot.raid_live.map(func(row):return row[0]),"writer":OS.get_process_id()}
	var out:=FileAccess.open(profile.path_join("raid-roster.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(report))
	out.close()

func placement_cold(profile:String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("raid-roster.json")))
	var original:Array=report.ids.map(func(id):return int(id))
	var rs:Dictionary=field.encounters.snapshot()
	verify("fresh process restores exactly the original living roster and IDs",not field.persist_blocked and report.writer!=OS.get_process_id() and rs.raid_live.map(func(row):return int(row[0]))==original and rs.raid_live.filter(func(w):return w[1]).size()==1)
	verify("fresh process retains actual max gate health and active raid",field.encounters.raids.clock.hp(GATE)==26 and field.encounters.raids.clock.phase=="attack")
