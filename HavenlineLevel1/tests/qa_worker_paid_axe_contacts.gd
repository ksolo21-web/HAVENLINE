extends "res://tests/qa_worker_jobs.gd"

const TEST := "res://tests/qa_worker_paid_axe_contacts.gd"
const Progress := preload("res://field_progression.gd")
const STEP := 1.0 / 60.0
const STRENGTHS := [1, 1, 2, 2, 3]

var observations_by_rung := []

func _initialize() -> void:
	if not Session.isolated(self, TEST): run.call_deferred()

func _first_contact(source: Node3D, kind: String, angle: float) -> Dictionary:
	var mining := kind == "stone"
	var at := source.global_position + Vector3.BACK.rotated(Vector3.UP, angle) * (0.88 if mining else 0.936)
	worker.actor.global_position = at
	worker.actor.pose("idle", 0.0)
	worker.actor.work_strike_point = Vector3.INF
	worker.failed_swings = 0
	if mining:
		worker.assigned_bank = source
		worker._begin_mining()
	else:
		worker.tree = source
		worker._begin_swing()
	var travel := 0.0
	for tick_index in 155:
		if mining:
			if worker.phase != "mining": break
			worker._step_mining(STEP)
		else:
			if worker.phase != "chopping": break
			worker._step_swing(STEP)
		travel = maxf(travel, worker.actor.global_position.distance_to(at))
		if source.strikes == 0: continue
		var contact_time: float = worker.bank_swing if mining else worker.swing_time
		var facing_error := 0.0
		if not mining:
			var contact: Vector3 = worker.contact_position - worker.actor.global_position
			facing_error = rad_to_deg(worker.actor.global_basis.z.angle_to(contact.slide(Vector3.UP)))
		return {"strength": source.strikes, "contact_s": contact_time, "root_drift_m": travel, "facing_error_deg": facing_error}
	return {"strength": 0, "contact_s": -1.0, "root_drift_m": travel, "facing_error_deg": 180.0}

func run() -> void:
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.carry.set_physics_process(false)
	while not game.get_node("BootWarmup").finished:
		await process_frame
	game.persist_requested = false
	worker = game.survivor
	var book = game.inventory
	book.staged = false
	var upgrades := [Progress.AXES] + Progress.ADDITIONAL_AXES
	var tree_hits := 0
	var angles := [0.0, 0.20, 0.45, 0.70, 1.0]
	for rung in STRENGTHS.size():
		if rung > 0:
			var offer: String = upgrades[rung - 1]
			for kind: String in book.costs[offer]:
				var due: int = book.costs[offer][kind]
				book.carried[kind] += due
				check(book.payment(offer, kind, false, due), "Pay " + offer + " " + kind)
		check(book.equipped_axes() == 1 + 2 * rung, "The worker uses the paid player rung")
		for kind: String in ["wood", "stone"]:
			var id := "worker-rung-%d-%s" % [rung, kind]
			var position := Vector2(20.0 + rung * 2.0, 22.0 if kind == "wood" else 26.0)
			var source: Node3D = game.add_resource_source(id, kind, position)
			var sample := _first_contact(source, kind, angles[rung])
			sample["axes"] = book.equipped_axes()
			sample["kind"] = kind
			observations_by_rung.append(sample)
			check(sample.strength == STRENGTHS[rung], id + " applies the paid strength to real geometry")
			check(sample.contact_s >= 0.53 and sample.contact_s <= 1.14, id + " hits inside the authored contact window")
			check(sample.root_drift_m <= 0.03, id + " roots stay planted through contact")
			if kind == "wood" and sample.strength > 0: tree_hits += 1
			game.unload_resource_source(id)
			await process_frame
	check(tree_hits == 5, "All five trunks take a swept contact at five bearings")
	check(game.events.filter(func(event): return event.event == "survivor_chop_contact").size() >= tree_hits,
		"Each tree contact emits the survivor chopping event")
	print("WORKER_PAID_AXE_CONTACTS ", JSON.stringify({"observations": observations_by_rung, "failures": Array(errors)}))
	await Session.drain_field_audio(self, game)
	game.queue_free()
	await process_frame
	quit(int(not errors.is_empty()))
