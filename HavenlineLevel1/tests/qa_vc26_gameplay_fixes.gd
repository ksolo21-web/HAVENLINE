extends SceneTree

const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const Progress := preload("res://field_progression.gd")
const Director := preload("res://field_context_director.gd")
const Reach := preload("res://field_reach.gd")

const DT := 1.0 / 60.0
var failures: Array[String] = []

func _initialize() -> void:
	if not Session.isolated(self, "res://tests/qa_vc26_gameplay_fixes.gd"):
		run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		printerr("FAIL: ", label)

func _fund(book, id: String) -> bool:
	var due: Dictionary = book.remaining(id)
	for kind: String in due:
		var need := int(due[kind])
		if need <= 0: continue
		book.carried[kind] = int(book.carried.get(kind, 0)) + need
		if not book.payment(id, kind, false, need):
			return false
	return book.complete(id)

func run() -> void:
	var world = Scene.instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.persist_requested = false

	# --- 1. Swirling axe AoE & multi-axe hit rate ---
	var origin := Vector3(24.0, 0.0, 24.0)
	world.actor.global_position = origin
	world.character_kit.rest()
	world.character_kit.set_count(1)
	world.character_kit.begin("axe")

	var tree_a = world.add_resource_source("vc26-tree-a", "wood", Vector2(origin.x + 1.25, origin.z))
	var tree_b = world.add_resource_source("vc26-tree-b", "wood", Vector2(origin.x - 1.25, origin.z))
	var rock_a = world.add_resource_source("vc26-rock-a", "stone", Vector2(origin.x - 1.35, origin.z - 0.40))
	var rock_b = world.add_resource_source("vc26-rock-b", "stone", Vector2(origin.x, origin.z - 1.15))
	var wolf_a = world.encounters._add(origin + Vector3(1.10, 0.0, 1.10), true, 9901, origin + Vector3(1.10, 0.0, 1.10))
	wolf_a.hp = 20
	var wolf_b = world.encounters._add(origin + Vector3(-1.10, 0.0, -1.10), true, 9902, origin + Vector3(-1.10, 0.0, -1.10))
	wolf_b.hp = 20

	# Run 1 full lap with 1 axe: every tree, rock, and enemy inside radius must take 1 hit.
	var lap_ticks := floori(world.character_kit.duration / DT)
	for tick in lap_ticks:
		world.simulation_time += DT
		world._step_character(DT, 0.0)
	check(tree_a.strikes == 1, "1-axe lap hits tree_a (%d)" % tree_a.strikes)
	check(tree_b.strikes == 1, "1-axe lap hits tree_b (%d)" % tree_b.strikes)
	check(rock_a.strikes == 1, "1-axe lap hits rock_a (%d)" % rock_a.strikes)
	check(rock_b.strikes == 1, "1-axe lap hits rock_b (%d)" % rock_b.strikes)
	check(wolf_a.hp == 19, "1-axe lap hits wolf_a once (hp=%d)" % wolf_a.hp)
	check(wolf_b.hp == 19, "1-axe lap hits wolf_b once (hp=%d)" % wolf_b.hp)

	# Now test 3 axes over 1 lap: each blade independently hits every target in radius!
	# Reset targets cleanly.
	tree_a.restore_notches(0)
	tree_a.phase = "rooted"
	tree_a.cooldown = 0.0
	rock_a.set_available(true)
	wolf_a.hp = 20
	wolf_a.last_turn = -1
	wolf_a.last_blade_turns.clear()
	world.character_kit.rest()
	world.character_kit.set_count(3)
	world.character_kit.begin("axe")
	var lap3_ticks := floori(world.character_kit.duration / DT)
	for tick in lap3_ticks:
		world.simulation_time += DT
		world._step_character(DT, 0.0)
	# Tree and rock have 3 strikes max (felled/mined in 1 lap by 3 independent blades, unblocked by 0.32 s cooldown).
	check(tree_a.strikes == 3, "3-axe lap lands 3 independent blade hits on tree_a (%d)" % tree_a.strikes)
	check(rock_a.strikes == 3, "3-axe lap lands 3 independent blade hits on rock_a (%d)" % rock_a.strikes)
	# Wolf takes 3 independent blade hits in 1 lap (1 damage per hit at base axe_hit_damage(1)=1 since inventory didn't buy upgrade).
	check(wolf_a.hp == 17, "3-axe lap lands 3 independent blade hits on wolf_a (hp=%d)" % wolf_a.hp)

	# Clean up swirl test entities.
	for id: String in ["vc26-tree-a", "vc26-tree-b", "vc26-rock-a", "vc26-rock-b"]:
		world.unload_resource_source(id)
	world.encounters._remove(wolf_a)
	world.encounters._remove(wolf_b)

	# --- 2. Storehouse stores ALL resources from the beginning ---
	var book = world.inventory
	book.staged = true
	check(_fund(book, Progress.HEARTH), "Fund hearth")
	check(_fund(book, Progress.FIRST), "Fund expansion_1")
	check(_fund(book, "storage_wood"), "Fund starter storehouse (storage_wood)")
	check(not book.complete("storage_stone"), "storage_stone is still not purchased")
	check(not book.complete("storage_meat"), "storage_meat is still not purchased")
	for kind: String in book.KINDS:
		check(book.storage_open(kind), "Storehouse accepts %s from the start" % kind)
	book.carried["stone"] = int(book.carried.get("stone", 0)) + 5
	check(book.deposit("stone", 5) and int(book.stored["stone"]) >= 5, "Stone deposits into starter storehouse before storage_stone")
	world.depot.refresh(true)
	check(world.depot.bins["stone"].visible, "Stone shelf bin is visible in starter storehouse")

	# --- 3. Buy & deposit transfer trigger zones ---
	check(Reach.NEAR > 0.72 and is_equal_approx(Reach.NEAR, Progress.PAYMENT_REACH), "PAYMENT_REACH widened cleanly (%.2f)" % Reach.NEAR)
	check(is_equal_approx(world.context.NEAR, Reach.NEAR), "field_context.NEAR matches Reach.NEAR")
	check(Progress.STOP_SPEED > 0.20 and is_equal_approx(Director.STOP_SPEED, Progress.STOP_SPEED), "STOP_SPEED widened cleanly (%.2f)" % Progress.STOP_SPEED)
	check(Director.ACQUIRE_DWELL_SECONDS < 0.12 and Director.ACQUIRE_DWELL_SECONDS > 0.0, "ACQUIRE_DWELL_SECONDS tightened cleanly (%.2f)" % Director.ACQUIRE_DWELL_SECONDS)

	# Director accepts slow drift (< STOP_SPEED) after short dwell, blocks full speed (>= STOP_SPEED) and active stick.
	var dir := Director.new()
	var pad_cand := {"kind": "build", "id": "pad:test", "position": Vector2(0.0, 0.90), "radius": Reach.NEAR, "eligible": true, "capability": "build", "priority": 0.0, "progress": 0.0}
	var fast := dir.advance(0.05, Vector2.ZERO, Vector2.DOWN, Vector2.ZERO, Vector2(0.0, Progress.STOP_SPEED + 0.1), "player_lead", [pad_cand])
	check(fast.state == "blocked_movement" and not fast.actionable, "Full speed blocks drive-by payment")
	var slow_acq := dir.advance(0.02, Vector2.ZERO, Vector2.DOWN, Vector2.ZERO, Vector2(0.0, 0.50), "player_lead", [pad_cand])
	check(slow_acq.state == "acquiring" and not slow_acq.actionable, "Slow drift enters acquiring without dead stop")
	var slow_act := dir.advance(0.03, Vector2.ZERO, Vector2.DOWN, Vector2.ZERO, Vector2(0.0, 0.50), "player_lead", [pad_cand])
	check(slow_act.state == "active" and slow_act.actionable, "Slow drift activates after snappier dwell")

	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	print("VC26_GAMEPLAY_FIXES ", JSON.stringify({"passed": failures.is_empty(), "failures": failures}))
	quit(0 if failures.is_empty() else 1)
