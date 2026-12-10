extends "res://tests/qa_worker_jobs.gd"

const STEP := 1.0 / 60.0

func run() -> void:
	Session.prepare_headless_fields(self)
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for frame in 4: await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	worker = game.survivor
	setup_camp()
	game.actor.position = Vector3(-3.1, 0, -3.9)
	var measured: Array[float] = []
	var source: Node3D
	var start := 0
	var contacts := 0
	for frame in 60 * 240:
		tick(STEP)
		if worker.phase == "chopping" and not is_instance_valid(source):
			source = worker.tree
			start = frame
			contacts = worker.contacts
		elif worker.phase == "falling" and is_instance_valid(source):
			var elapsed := (frame - start) * STEP
			measured.append(elapsed)
			check(worker.tree == source and worker.contacts - contacts == 3 and elapsed <= 6.0,
				"A pine falls in three real contacts and at most six seconds")
			source = null
		elif is_instance_valid(source) and worker.phase != "chopping":
			check(false, "A normal swing cycle never leaves its pine unfinished")
			source = null
		if measured.size() >= 3: break
	check(measured.size() == 3, "Three live pines completed")
	check(game.events.filter(func(event): return event.event == "survivor_chop_contact").size() >= 9,
		"Each normal swing publishes its contact")
	for frame in 60 * 120:
		tick(STEP)
		if worker.phase == "chopping" and not worker.swing_landed: break
	check(worker.phase == "chopping", "Found a live tree at first swing")
	var target: Node3D = worker.tree
	var feet: Vector3 = worker.actor.global_position
	worker.swing_time = worker.Human.CHOP_SECONDS
	worker._step_swing(STEP)
	check(worker.phase == "to_tree" and worker.tree == target and not worker.route.is_empty() and
		feet.distance_to(worker.route[-1]) > 0.1, "A missed contact replants at the same trunk")
	var finished := false
	for frame in 60 * 20:
		tick(STEP)
		if is_instance_valid(target) and target.phase == "falling":
			finished = true
			break
	check(finished, "The recovered stance fells the original target")
	print("SURVIVOR_TREE_RECOVERY ", JSON.stringify({"tree_seconds": measured, "errors": errors}))
	await Session.drain_field_audio(self, game)
	game.queue_free()
	await process_frame
	quit(int(not errors.is_empty()))
