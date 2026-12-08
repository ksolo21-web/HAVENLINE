extends SceneTree

const Guard = preload("res://tests/lifecycle_test_profile.gd")
const Clock = preload("res://field_raid_director.gd")
const Wolf = preload("res://field_enemy.gd")
const Progress = preload("res://field_progression.gd")
const WorkshopProfile = preload("res://tests/qa_workshop_profile.gd")
var field
var results := {}

func _initialize() -> void:
	if not Guard.isolated(self, "res://tests/qa_camp_raid.gd"):
		call_deferred("run")

func check(label: String, passed: bool) -> void:
	results[label] = passed
	if not passed:
		push_error("Raid check failed: " + label)

func _clock_checks() -> void:
	var state := Clock.new()
	var pick := func(): return "gate-east"
	state.advance(1500., false, true, pick)
	check("unbuilt camp doesn't advance first cooldown", state.seconds_left == 1200.)
	state.advance(1200., true, false, pick)
	check("a defender near camp prevents a due raid from starting", state.phase == "quiet")
	check("exposed camp receives its full warning", state.advance(.016, true, true, pick) == "warning" and state.seconds_left == 300.)
	check("no hit during warning", not state.damage("gate-east", 10))
	state.advance(94.25, true, false, pick)
	var in_progress: Dictionary = JSON.parse_string(JSON.stringify(state.snapshot()))
	var returned := Clock.new()
	check("warning survives JSON round trip", returned.restore(in_progress) and is_equal_approx(returned.seconds_left, 205.75))
	check("no launch a hundredth of a second early", returned.advance(205.74, true, false, pick).is_empty())
	check("launch only after all five minutes", returned.advance(.01, true, false, pick) == "launch")
	returned.begin_attack()
	returned.end_attack(false, 2800.)
	check("repelled raid starts independent cooldown", returned.seconds_left == 2800.)
	returned.end_attack(true, 2800.)
	# #137 freezes a 3,000-second failed wait plus the next 300-second warning.
	check("failed raid grants the frozen wait and warning", returned.seconds_left + Clock.WARNING_SECONDS == 3300.)

func _fund(id: String) -> void:
	for kind: String in field.inventory.remaining(id):
		var units := int(field.inventory.remaining(id)[kind])
		if units == 0: continue
		for i in units:
			field.inventory.collect("raid-fixture-" + id + "-" + kind + "-" + str(i), kind)
		assert(field.inventory.payment(id,kind,false,units))

func _live() -> Array:
	return field.enemies.filter(func(wolf: Wolf): return wolf.raid_member and wolf.hp > 0)

func _repair_site(id: String, total_spent: Dictionary) -> void:
	var raid = field.encounters.raids
	var bill: Dictionary = raid.clock.repair_bill(id)
	for kind: String in bill:
		total_spent[kind] = int(total_spent.get(kind, 0)) + int(bill[kind])
		for i in bill[kind]:
			field.inventory.collect("raid-repair-" + id + "-" + kind + "-" + str(total_spent[kind]) + "-" + str(i), kind)
	field.actor.global_position = raid.sites.repair_position(id)
	check("paid repair of " + id, raid.sites.repair(id))

func _crew_target_order() -> void:
	var worker = field.survivor
	var ledger = field.inventory
	check("earned L2 save retains the rescued defender", ledger.settlement.survivor_paid and ledger.settlement.rescued)
	worker.actor.global_position = Vector3(14.0, 0., -5.1)
	var wolf_position := Vector3(13.8, 0., -3.25)
	field.encounters.serial += 1
	var wolf: Wolf = field.encounters._add(wolf_position, false, field.encounters.serial, wolf_position)
	field.actor.global_position = Vector3.ZERO
	check("resident player protects the nearby unprovoking survivor", not field.encounters._ambient_target(wolf, false) and wolf.aim_role == "player")
	worker.retaliation[wolf.get_instance_id()] = field.simulation_time + 2.0
	check("a hostile already provoked by the survivor may retaliate", field.encounters._ambient_target(wolf, false) and wolf.aim_role == "survivor")
	worker.retaliation.clear()
	field.actor.global_position = Vector3(-44.0, 0., -29.0)
	check("isolated survivor is a legal target with both defenders far away", field.encounters._ambient_target(wolf, true) and wolf.aim_role == "survivor")
	var hp: int = ledger.settlement.survivor_hp
	for tick in 160:
		field.encounters.advance(1.0 / 60.)
		if ledger.settlement.survivor_hp < hp:
			break
	check("ordinary jaw contact reduces the isolated survivor's actual HP", ledger.settlement.survivor_hp < hp)
	if is_instance_valid(wolf): field.encounters._remove(wolf)
	worker.actor.global_position = Vector3(-6.4, 0., 3.8)

func _repeat_raid_fence(total_spent: Dictionary) -> void:
	var raid = field.encounters.raids
	for id: String in ["L2_project_1", "camp_cooker", "saw_bench", "quarry_drill", "watchtower"]:
		_fund(id)
	field._inventory_changed()
	field._sync_camp_plan(false)
	var sides: Array = field.field_env.camp_plan().raid_sides
	check("east stays a catalog raid side after the camp grows", "east" in sides)
	raid.clock.phase = "attack"
	for id_to_break: String in ["cooker", "saw", "drill", "tower"]:
		check("paid damageable site exists for " + id_to_break, is_instance_valid(raid.sites.building(id_to_break)))
		check("raid damage can destroy " + id_to_break, raid.damage_site(id_to_break, Clock.MAX_HP[id_to_break]))
	check("destroyed cooker cannot accept manual or automated input", not field.lakeshore.available and field.lakeshore.guard.collision_layer == 0)
	check("destroyed mills stop operating and open their hulls", not field.processors.available and field.processors.guards.wood.collision_layer == 0 and field.processors.guards.stone.collision_layer == 0)
	for site: String in ["cooker", "saw", "drill", "tower"]:
		_repair_site(site, total_spent)
	raid.clock.phase = "quiet"
	check("rebuilding restores each paid machine", field.lakeshore.available and field.processors.available and not field.encounters.is_structure_down("tower"))

func run() -> void:
	_clock_checks()
	# #137 arms raids only after the tower is paid in Level 2.
	if not WorkshopProfile.install_earned_start(OS.get_cmdline_user_args(),2):
		quit(2)
		return
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	field.set_physics_process(false)
	field.world_landscape.set_physics_process(false)
	field.carry.set_physics_process(false)
	_fund("watchtower")
	field._apply_hearth(true,false)
	for wolf: Wolf in field.enemies.duplicate():
		field.encounters._remove(wolf)
	await process_frame
	var raid = field.encounters.raids
	field.encounters.remaining = 999.
	field.actor.global_position = Vector3(0.,0.,-44.)
	field.survivor.actor.global_position = Vector3(-26.,0.,-14.)
	field.encounters.rng.seed = 113002
	raid.pressure.rng.seed = 113002
	raid.pressure.armed = false
	field.encounters.advance(.25)
	var sides: Array = field.field_env.camp_plan().raid_sides
	var targets: Array = raid._pressure_targets()
	check("paid camp arms the pressure scheduler in quiet", raid.pressure.armed and raid.clock.phase == "quiet")
	check("live targets use catalog raid_sides", not targets.is_empty() and targets.all(func(row): return String(row.side) in sides))
	check("no automatic hit on a distant player", field.player_hp == field.MAX_HP)
	field.encounters.serial += 1
	var wolf: Wolf = field.encounters._add(Vector3(70, 0, 70), false, field.encounters.serial, Vector3(70, 0, 70), true, "wolf")
	field.encounters.serial += 1
	var alpha: Wolf = field.encounters._add(Vector3(74, 0, 70), true, field.encounters.serial, Vector3(74, 0, 70), true, "alpha_wolf")
	check("wolf and alpha use site damage without the x2 multiplier", raid.gate_damage_for(wolf, 99) == 2 and raid.gate_damage_for(alpha, 99) == 5)
	var gate_id := "gate-south"
	var before_hp: int = raid.clock.hp(gate_id)
	raid.clock.phase = "attack"
	raid.clock.entrance = gate_id
	check("a pressure wolf deals 2 gate damage", raid.damage_site(gate_id, raid.gate_damage_for(wolf, 99), true) and raid.clock.hp(gate_id) == before_hp - 2)
	field.encounters._remove(wolf)
	field.encounters._remove(alpha)
	var total_spent := {}
	_repair_site(gate_id, total_spent)
	var entrance: Node3D = raid.sites.gate(gate_id)
	check("repaired south gate collides again", is_instance_valid(entrance) and not entrance.breached)
	raid.clock.phase = "quiet"
	for damaged: String in raid.clock.condition.keys():
		if not raid.clock.repair_bill(damaged).is_empty(): _repair_site(damaged, total_spent)
	_crew_target_order()
	_repeat_raid_fence(total_spent)
	check("repair accounting includes every used unit", raid.clock.spend == total_spent)
	var saved: Dictionary=JSON.parse_string(JSON.stringify(field.inventory.snapshot()))
	check("actual game inventory can restore the conserved repair journal", field.inventory.restore(saved))
	print("CAMP_RAID_TESTS ", JSON.stringify(results))
	await Guard.drain_field_audio(self,field)
	quit(0 if results.values().all(func(passed: bool): return passed) else 1)
