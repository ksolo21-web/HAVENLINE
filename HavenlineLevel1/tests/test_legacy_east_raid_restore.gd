extends SceneTree
## Validate the saved raid's clock and ledger against a temporarily absent East gate.

const RaidWave := preload("res://field_raid_wave.gd")
const RaidSites := preload("res://field_raid_sites.gd")
const RaidWolf := preload("res://field_enemy.gd")

class FixtureGate extends Node3D:
	var gate_id := "gate-east"
	var active := false

class FixtureEnvironment extends Node3D:
	var perimeter_stage := 3
	var has_east_fence := true

	func wall_rows(id: String) -> Array[int]:
		return [0] if has_east_fence and id == "fence-east-south" else []

	func is_inside_camp(_point: Vector3) -> bool:
		return false

class FixtureRaider extends RaidWolf:
	# Keep the production foe type without loading unrelated character art.
	func _ready() -> void:
		raid_member = true
		is_boss = true
		hp = 7
		spawn_id = 4

class FixtureInventory:
	var settlement := {"level": 2}

class FixtureField extends Node3D:
	var camp_active := false
	var field_env := FixtureEnvironment.new()
	var gates := [FixtureGate.new()]
	var enemies := [FixtureRaider.new()]
	var inventory := FixtureInventory.new()
	var layout := {"walls_xz": [[4.0, 0.0, 3.0, 0.20, PI / 2, "fence-east-south"]]}

	func _init() -> void:
		add_child(field_env)
		add_child(gates[0])
		add_child(enemies[0])

var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(passed: bool, label: String) -> void:
	checks += 1
	if not passed:
		failures.append(label)
		push_error(label)

func run() -> void:
	var host := FixtureField.new()
	root.add_child(host)
	var encounter := RefCounted.new()
	var raid := RaidWave.new()
	raid.setup(host, encounter)
	var old := raid.clock.snapshot()
	old.merge({"entrance":"gate-east", "phase":"warning", "seconds_left":12.5,
		"raids_started":3, "condition":{"gate-east":17, "gate-south":23},
		"repair_spend":{"wood":3, "stone":1}}, true)
	check(raid.clock.restore(old), "supported East warning state restores")
	raid.reconcile_perimeter()
	check(raid.clock.snapshot() == old.merged({"entrance":"fence-east-south"}, true),
		"warning changes only its committed opening")
	check(raid.sites.gate(raid.clock.entrance) is RaidSites.FencePort,
		"chosen opening resolves to a real authored fence contact port")
	var no_new_pick := func(): return ""
	check(raid.clock.advance(12.49, true, true, no_new_pick).is_empty(),
		"remapped warning cannot launch before the original deadline")
	check(raid.clock.advance(0.02, true, true, no_new_pick) == "launch",
		"remapped warning remains eligible to launch on time")

	old.merge({"phase":"attack", "seconds_left":86.25, "breaches":true}, true)
	var foe: FixtureRaider = host.enemies[0]
	check(raid.clock.restore(old), "supported East attack state restores")
	raid.reconcile_perimeter()
	check(raid.clock.snapshot() == old.merged({"entrance":"fence-east-south"}, true),
		"attack preserves the original East HP, repairs, phase, timers and counters")
	check(host.enemies.size() == 1 and host.enemies[0] == foe and foe.hp == 7 and foe.spawn_id == 4,
		"same live foe remains in the active attack")

	host.gates[0].active = true
	check(raid.clock.restore(old), "supported state remains readable when East exists")
	raid.reconcile_perimeter()
	check(raid.clock.snapshot() == old, "an active East gate is never remapped")

	host.gates[0].active = false
	host.field_env.has_east_fence = false
	check(raid.clock.restore(old), "supported state remains readable with no current entrance")
	check(not raid.advance(1.0) and raid.clock.snapshot() == old,
		"no valid entrance pauses the raid without spending time, clearing or repairing it")
	host.field_env.has_east_fence = true
	raid.reconcile_perimeter()
	check(raid.clock.snapshot() == old.merged({"entrance":"fence-east-south"}, true),
		"the same raid resumes when a physical entrance becomes available")
	host.inventory.settlement.level = 1
	check(raid.clock.restore(old), "older Level 1 attack remains readable")
	raid.reconcile_perimeter()
	check(not raid.advance(1.0) and raid.clock.snapshot() == old,
		"Level 1 cannot remap or start an older committed raid")
	print("LEGACY_EAST_RAID_RESTORE ", JSON.stringify({"checks":checks, "failures":failures}))
	host.free()
	quit(0 if failures.is_empty() else 1)
