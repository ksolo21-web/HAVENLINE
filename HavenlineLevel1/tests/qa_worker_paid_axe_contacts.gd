extends "res://tests/qa_worker_jobs.gd"

const TEST := "res://tests/qa_worker_paid_axe_contacts.gd"
const Progress := preload("res://field_progression.gd")
const Harvest := preload("res://forester_harvest_pose.gd")
const STEP := 1.0 / 60.0
const STRENGTHS := [1, 1, 2, 2, 3]

var observations_by_rung := []
var planted_boots := PackedVector3Array()

func _measure_work_pose(sample: Dictionary) -> void:
	var actor: Node3D = worker.actor
	var rig: Skeleton3D = actor.skeleton
	var hips := rig.get_bone_global_pose(actor.bones.Pelvis).origin
	var chest := rig.get_bone_global_pose(actor.bones.Chest).origin
	var axis := actor.global_basis.inverse() * (rig.global_basis * (chest - hips))
	sample.pitch_deg = maxf(sample.get("pitch_deg", 0.0), absf(rad_to_deg(atan2(axis.z, axis.y))))
	sample.roll_deg = maxf(sample.get("roll_deg", 0.0), absf(rad_to_deg(atan2(axis.x, axis.y))))
	var boots := PackedVector3Array()
	for side: String in ["L", "R"]:
		boots.append(rig.to_global(rig.get_bone_global_pose(actor.bones["Foot." + side]).origin))
	if planted_boots.is_empty(): planted_boots = boots
	for side in boots.size():
		sample.boot_drift_m = maxf(sample.get("boot_drift_m", 0.0), boots[side].distance_to(planted_boots[side]))
	var beat := Harvest._axe_phase(clampf(worker.swing_time / actor.CHOP_SECONDS, 0.0, 1.0))
	for side_index in 2:
		var side := "L" if side_index == 0 else "R"
		var grip: Vector3 = Harvest.AXE_GRIPS[side_index]
		var socket: Vector3 = Harvest.AXE_GLOVES[side_index]
		if side_index == 1:
			var rear := Harvest._rear_grasp(beat, false)
			socket = rear[0]
			grip.y += rear[1].z
		var glove := rig.to_global(rig.get_bone_global_pose(actor.bones["Palm." + side]) * socket)
		var target: Vector3 = actor.tool.to_global(grip)
		sample.grip_gap_m = maxf(sample.get("grip_gap_m", 0.0), glove.distance_to(target))

func _initialize() -> void:
	if not Session.isolated(self, TEST): run.call_deferred()

func _first_contact(source: Node3D, kind: String, angle: float) -> Dictionary:
	var mining := kind == "stone"
	var at := source.global_position + Vector3.BACK.rotated(Vector3.UP, angle) * (0.88 if mining else 0.66)
	worker.actor.global_position = at
	worker.actor.pose("idle", 0.0)
	worker.actor.work_strike_point = Vector3.INF
	worker.failed_swings = 0
	planted_boots.clear()
	var sample := {"early_blade_contact": false}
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
			var before: PackedVector3Array = worker.actor.blade_points() if worker.actor.tool.visible else PackedVector3Array()
			worker._step_swing(STEP)
			if worker.swing_time < .53 and worker.actor.tool.visible and not before.is_empty():
				if not worker._swept_contact(source, before, worker.actor.blade_points()).is_empty():
					sample.early_blade_contact = true
			if worker.swing_time >= 0.0: _measure_work_pose(sample)
		travel = maxf(travel, worker.actor.global_position.distance_to(at))
		if source.strikes == 0: continue
		var contact_time: float = worker.bank_swing if mining else worker.swing_time
		var facing_error := 0.0
		if not mining:
			var contact: Vector3 = worker.contact_position - worker.actor.global_position
			facing_error = rad_to_deg(worker.actor.global_basis.z.angle_to(contact.slide(Vector3.UP)))
		sample.merge({"strength": source.strikes, "contact_s": contact_time, "root_drift_m": travel, "facing_error_deg": facing_error})
		return sample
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
			if kind == "wood" and sample.strength > 0:
				tree_hits += 1
				check(sample.facing_error_deg <= 15.0, id + " faces the real contact point")
				check(not sample.early_blade_contact, id + " clears the bark before the contact window")
				var previous: int = worker.contacts
				var feet: Vector3 = worker.actor.global_position
				var fell := false
				for tick in 310:
					if source.phase != "rooted":
						fell = true
						break
					if worker.phase != "chopping": break
					source.advance(STEP, feet, float(game.layout.actor_radius))
					worker._step_swing(STEP)
					_measure_work_pose(sample)
					sample.root_drift_m = maxf(sample.root_drift_m, feet.distance_to(worker.actor.global_position))
				sample.swings = worker.contacts - previous + 1
				check(fell and sample.swings == ceili(3.0 / STRENGTHS[rung]), id + " falls without an abandoned or extra swing")
				check(sample.root_drift_m <= .03, id + " roots stay planted until the tree falls")
				check(sample.boot_drift_m <= .03, id + " both boots stay planted until the tree falls")
				check(sample.grip_gap_m <= .03, id + " both gloves stay on the shaft")
				check(maxf(sample.pitch_deg, sample.roll_deg) <= 2.0, id + " keeps the torso upright during the swing")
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
