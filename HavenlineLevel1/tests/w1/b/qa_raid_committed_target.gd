extends "res://tests/qa_camp_layout.gd"

const Save = preload("res://field_save.gd")
const Wolf = preload("res://field_enemy.gd")

func run() -> void:
	var guard := Save.new()
	var args := OS.get_cmdline_user_args()
	if not guard.requested(args) or not guard.configure(args) or "--layout-cold" in args or "--layout-tier" in args:
		printerr("Requires a fresh marked disposable profile.")
		quit(2)
		return
	var dir := DirAccess.open(guard.directory)
	if not dir or dir.file_exists(Save.PRIMARY) or dir.file_exists(Save.BACKUP) or dir.is_link(Save.BACKUP):
		printerr("Requires a fresh marked disposable profile.")
		quit(2)
		return
	await super.run()

func live() -> void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:
		open_site(id)
	await physics_frame
	field.set_physics_process(false)
	var wave = field.encounters.raids
	var site := "gate-south" if "--south-gate" in OS.get_cmdline_user_args() else "gate-east"
	var gate:Node3D = wave.sites.gate(site)
	verify("Funded test camp has an intact gate",is_instance_valid(gate) and gate.active and not gate.breached)
	if checks.values().has(false):
		log_entries.append(layout.snapshot())
		return
	var normal:Vector3 = wave.sites.outside_normal(gate)
	var wolf_pos:Vector3 = gate.global_position + normal * 2.5
	var outside:Vector3 = gate.global_position + normal * 4.0
	var shelter:Vector3 = gate.global_position - normal * 2.5
	field.encounters.serial += 1
	var wolf:Wolf = field.encounters._add(wolf_pos,false,field.encounters.serial,wolf_pos,true)
	wave.clock.entrance=site
	wave.clock.begin_attack()
	var initial_hp:int = field.player_hp
	var initial_gate:int = wave.clock.hp(site)
	field.actor.global_position=outside
	verify("Witness places hunter and hero outside with a clear path",not field.field_env.is_inside_camp(wolf_pos)
		and not field.field_env.is_inside_camp(outside) and field.field_env.travel_clear(wolf_pos,outside,.02)
		and field.field_env.is_inside_camp(shelter))
	wave._choose_target(wolf)
	verify("An exposed hero is selected before an intact gate",wolf.target==field.actor and wolf.aim_role=="player")
	verify("Original exposed hero would admit contact",wave._can_contact(wolf,true))
	wolf.state="windup"
	field.actor.global_position=shelter
	wave._choose_target(wolf)
	verify("A committed windup retains its original hero target",wolf.target==field.actor and wolf.aim_role=="player")
	verify("The sheltered target invalidates that committed contact",not wave._can_contact(wolf,true))
	wave.contact(1,wolf)
	verify("Invalid hit does not silently switch to gate damage",field.player_hp==initial_hp and wave.clock.hp(site)==initial_gate)
	wolf.state="guard"
	wave._choose_target(wolf)
	verify("A fresh decision now selects the intact gate",wolf.aim_role==site and wolf.target!=field.actor)
	verify("Fresh gate contact is independently admitted",wave._can_contact(wolf,true))
	wave.contact(1,wolf)
	verify("Only the fresh gate contact reduces gate HP",wave.clock.hp(site)==initial_gate-2 and field.player_hp==initial_hp)
	print("RAID_TARGET_SAMPLE ",JSON.stringify({"gate":site,"delta":initial_gate-wave.clock.hp(site),"player_hp":field.player_hp}))
	log_entries.append(layout.snapshot())
