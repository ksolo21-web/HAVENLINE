extends SceneTree
## Spec §2a. Rules first, then one live camp for the sack, the refund and the save.
const Pilfer := preload("res://field_pilfer.gd")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const Enemy := preload("res://field_enemy.gd")
var failures: Array[String] = []
var passed := 0

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failures.append(label)
		push_error(label)

func _initialize() -> void:
	if not Session.isolated(self, "res://tests/qa_pilferer_theft.gd"):
		call_deferred("run")

func run() -> void:
	check_rules()
	await check_live()
	print("PILFERER_THEFT ", JSON.stringify({"passed": passed, "failed": failures.size(), "failures": failures}))
	quit(0 if failures.is_empty() and passed >= 20 else 1)

func check_rules() -> void:
	check(Pilfer.choose(8, 500, 500, 0, 0, 0.0, 1).blocked == "level", "L8 cannot steal")
	check(Pilfer.choose(11, 500, 500, 0, 0, 0.0, 1).blocked == "level", "above L10 is out of this cap")
	var rich := Pilfer.choose(10, 200, 30, 0, 0, 0.0, 1)
	check(not rich.foiled and rich.kind == "wood" and rich.amount == 5, "min(3% of 200, 5) is 5 wood")
	var stone := Pilfer.choose(9, 40, 180, 0, 0, 0.0, 1)
	check(not stone.foiled and stone.kind == "stone" and stone.amount == 5, "the larger unreserved pile is stone")
	var small := Pilfer.choose(9, 100, 10, 0, 0, 0.0, 1)
	check(not small.foiled and small.kind == "wood" and small.amount == 3, "3% of 100 rounds down to 3")
	check(Pilfer.choose(10, 39, 39, 0, 0, 0.0, 1).blocked == "under_40", "both stocks under 40 foil the theft")
	check(Pilfer.choose(10, 500, 500, 0, 0, 12.0, 1).blocked == "cooldown", "a live cooldown blocks the next theft")
	var reserved := Pilfer.choose(10, 100, 20, 80, 0, 0.0, 1)
	check(reserved.blocked == "under_40", "the objective reserve is not stealable")
	check(Pilfer.choose(10, 200, 0, 0, 0, 0.0, 3).amount == 3, "a tier-3 storehouse keeps 60% of the capped theft")
	check(Pilfer.choose(10, 0, 0, 0, 0, 0.0, 1).kind == "", "food and Gems are not a theft kind")
	check(is_equal_approx(Pilfer.FLEE_SCALE, 0.85) and Pilfer.LOST_M == 28.0 and Pilfer.COOLDOWN_S == 600.0, "flee scale, loss range and cooldown")

func check_live() -> void:
	var game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	for _i in 8:
		await process_frame
	game.set_physics_process(false)
	game.field_env.set_perimeter(3, false)
	game.inventory.settlement.level = 10
	var raid = game.encounters.raids
	var bill: Dictionary = raid._reserve_bill()
	game.inventory.stored.wood = int(bill.get("wood", 0)) + 200
	game.inventory.stored.stone = int(bill.get("stone", 0)) + 30
	game.inventory.stored.meat = 80
	var meat_before := int(game.inventory.stored.meat)
	var wood_before := int(game.inventory.stored.wood)
	game.encounters.serial += 1
	var thief: Enemy = game.encounters._add(Vector3(20, 0, 4), false, game.encounters.serial, Vector3(20, 0, 4), true, "pilferer")
	thief.pressure_target = "gate-south"
	raid._resolve_pilfer(thief)
	check(int(game.inventory.stored.wood) == wood_before - 5 and thief.loot_kind == "wood" and thief.loot_amount == 5 and thief.carrying_loot, "the live grab takes 5 wood into the sack")
	check(is_equal_approx(raid.pilfer_cooldown, Pilfer.COOLDOWN_S), "a successful theft starts the 10 minute cooldown")
	check(int(game.inventory.stored.meat) == meat_before, "meat is untouched")
	var blocked_wood := int(game.inventory.stored.wood)
	raid._resolve_pilfer(thief)
	check(int(game.inventory.stored.wood) == blocked_wood and thief.loot_amount == 0, "the cooldown foils a second grab")
	thief.loot_kind = "wood"
	thief.loot_amount = 5
	thief.set_loot_loaded(true)
	raid.pilfer_cooldown = 30.0
	for other in game.enemies.duplicate():
		if other != thief:
			game.encounters._remove(other)
	var shot: Dictionary = game.encounters.snapshot()
	check(is_equal_approx(float(shot.pilfer_cooldown), 30.0) and shot.pilfer_flight.size() == 1 and int(shot.pilfer_flight[0][7]) == 5, "cooldown and the sack in flight are in the save")
	raid.pilfer_cooldown = 0.0
	thief.loot_amount = 0
	check(game.encounters.restore(shot), "the encounter save restores")
	var restored: Array = game.enemies.filter(func(wolf): return wolf.pressure_type == "pilferer" and wolf.hp > 0)
	check(restored.size() == 1 and is_equal_approx(raid.pilfer_cooldown, 30.0) and int(restored[0].loot_amount) == 5 and restored[0].loot_kind == "wood", "restore brings back the cooldown and the loaded sack")
	var body: Enemy = restored[0]
	var stock := int(game.inventory.stored.wood)
	game.persist_blocked = true
	body.receive_hit(body.hp)
	raid._refund_pilfer(body)
	check(int(game.inventory.stored.wood) == stock + 5 and body.loot_amount == 0, "killing the pilferer refunds all of the sack")
	game.encounters.serial += 1
	var runner: Enemy = game.encounters._add(Vector3(0, 0, 40), false, game.encounters.serial, Vector3(0, 0, 80), true, "pilferer")
	runner.pressure_target = "gate-south"
	runner.loot_kind = "stone"
	runner.loot_amount = 2
	runner.finish_grab(true)
	var gate = raid.sites.gate("gate-south")
	var before_stone := int(game.inventory.stored.stone)
	runner.global_position = gate.global_position + raid.sites.outside_normal(gate) * 28.5
	raid._step_pilfer(runner, 0.05)
	check(not is_instance_valid(runner) or runner.is_queued_for_deletion(), "28 m out despawns the carrier")
	check(int(game.inventory.stored.stone) == before_stone, "loot lost at 28 m is not refunded")
	game.encounters.serial += 1
	var mover: Enemy = game.encounters._add(Vector3(0, 0, 10), false, game.encounters.serial, Vector3(0, 0, 40), true, "pilferer")
	mover.finish_grab(true)
	var origin := mover.global_position
	raid._step_pilfer(mover, 1.0)
	var travelled := origin.distance_to(mover.global_position)
	check(absf(travelled - mover.chase_speed() * Pilfer.FLEE_SCALE) < 0.05, "the loaded flee moves at 0.85x speed")
	if game.inventory.costs.has("watchtower"):
		for kind in game.inventory.costs.watchtower:
			game.inventory.paid.watchtower[kind] = int(game.inventory.costs.watchtower[kind])
	game.inventory.settlement.level = 9
	game.encounters.rng.seed = 30841
	game.encounters.raids.pressure.rng.seed = 30841
	game.encounters.raids.pressure.armed = false
	var actor_away := Vector3(140, 0, 140)
	game.actor.global_position = actor_away
	game.camera.global_position = actor_away + Vector3(0, 12, 8)
	game.camera.force_update_transform()
	check(game.encounters.raids.drive_profile_spawn(), "the profile raid route spawns a real pressure enemy")
	await process_frame
	# The grab, the kill and the approach cues are still in the mixer's queue.
	# Fixed-FPS frames return before that thread drops the WAVs, so the four
	# streams (approach, defeat, meat, drop_meat) stay in use at exit.
	await Session.drain_field_audio(self, game)
	game.queue_free()
	for _frame in 4:
		await process_frame
