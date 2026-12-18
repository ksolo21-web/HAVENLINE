extends "res://tests/qa_worker_jobs.gd"

const TEST := "res://tests/qa_counter_exterior_service.gd"
const Catalog := preload("res://field_camp_catalog.gd")
const STEP := 1.0 / 60.0
const GUEST_RADIUS := 0.21

var worst_pitch := 0.0
var worst_roll := 0.0
var minimum_fence := INF
var inside_frames := 0
var gate_frames := 0
var maximum_visitors := 0

func _initialize() -> void:
	if not Session.isolated(self, TEST): run.call_deferred()

func _sample(fence: PackedVector2Array) -> void:
	var visitor_count := 0
	for group: Array in [game.counter.queue, game.counter.leaving]:
		for guest: Dictionary in group:
			var body: Node3D = guest.body
			if not body.is_visible_in_tree(): continue
			visitor_count += 1
			var at := Vector2(body.global_position.x, body.global_position.z)
			var distance := Catalog.nearest_edge(fence, at).distance_to(at)
			minimum_fence = minf(minimum_fence, distance)
			if Catalog.inside(fence, at) or distance < game.field_env.FENCE_DEPTH * 0.5 + GUEST_RADIUS:
				inside_frames += 1
			for gate in game.gates:
				if not gate.active: continue
				var local: Vector3 = gate.to_local(body.global_position)
				var sweep: float = Catalog.data.door_clear * 0.5 + GUEST_RADIUS
				if absf(local.x) < sweep and absf(local.z) < sweep:
					gate_frames += 1
			var rig: Skeleton3D = body.skeleton
			var chest := rig.find_bone("Chest")
			rig.force_update_all_bone_transforms()
			var up := (body.global_basis.inverse() * rig.global_basis * rig.get_bone_global_pose(chest).basis.y).normalized()
			worst_pitch = maxf(worst_pitch, rad_to_deg(absf(atan2(up.z, up.y))))
			worst_roll = maxf(worst_roll, rad_to_deg(absf(atan2(up.x, up.y))))
	maximum_visitors = maxi(maximum_visitors, visitor_count)

func _route(level: int, at: Vector2) -> void:
	var counter = game.counter
	var fence := Catalog.polygon(Catalog.plan(level).fence)
	counter.set_active(false, 0)
	counter.set_active(true, 0)
	counter.move_to_civilian_lane(at)
	var label := "L%d %s" % [level, at]
	var before_inside := inside_frames
	var before_gate := gate_frames
	for tick in 1160:
		counter.advance(STEP)
		_sample(fence)
	check(counter.front_ready(1), label + " admissions reach the actual counter head")
	check(counter.queue.size() == 6, label + " all authored queue positions fill")
	game.encounters.raids.clock.phase = "warning"
	var saw_departure := false
	for tick in 400:
		counter.advance(STEP)
		_sample(fence)
		saw_departure = saw_departure or not counter.leaving.is_empty()
		if counter.queue.is_empty() and counter.leaving.is_empty(): break
	game.encounters.raids.clock.phase = "quiet"
	check(saw_departure and counter.queue.is_empty() and counter.leaving.is_empty(), label + " guests leave the queue during a warning")
	check(inside_frames == before_inside and gate_frames == before_gate, label + " every sample clears the palisade and gate swings")

func check_board_rays() -> void:
	var counter = game.counter
	var faces := PackedVector3Array()
	for part: MeshInstance3D in counter.model.find_children("*", "MeshInstance3D", true, false):
		faces.append_array(part.global_transform * part.mesh.get_faces())
	check(not faces.is_empty(), "Imported roof and posts included in sightline test")
	for socket: Node3D in [counter.food_rest, counter.payment_rest, counter.hatch_shelf]:
		var start := socket.global_position + Vector3.UP * 0.05
		var blocked := false
		for i in range(0, faces.size(), 3):
			if Geometry3D.segment_intersects_triangle(start, start + Vector3(7,11,11), faces[i], faces[i+1], faces[i+2]) != null:
				blocked = true
				break
		check(not blocked, str(socket.name) + " visible from the interior camera")


func run() -> void:
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_physics_process(false)
	game.carry.set_physics_process(false)
	while not game.get_node("BootWarmup").finished:
		await process_frame
	var book = game.inventory
	worker = game.survivor
	setup_camp()
	check_board_rays()
	game.persist_requested = false
	for wolf in game.enemies.duplicate():
		game.encounters._remove(wolf)
	var till_before: int = book.till_balance()
	var stocked_inside := false
	var saw_served_guest := false
	var paid_meal_in_hand := false
	for tick_index in 3600:
		var meal_before: int = book.settlement.worker_meal
		var worker_at: Vector3 = worker.actor.global_position
		tick(STEP)
		_sample(game.field_env.camp_fence)
		if book.settlement.worker_meal < meal_before:
			stocked_inside = stocked_inside or (game.counter.at_service(worker_at) and game.field_env.is_inside_camp(worker_at))
		for guest: Dictionary in game.counter.leaving:
			if guest.get("food", []).is_empty(): continue
			saw_served_guest = true
			var rig: Skeleton3D = guest.body.skeleton
			var hand := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Palm.R")).origin)
			paid_meal_in_hand = paid_meal_in_hand or hand.distance_to(guest.food[0].global_position) <= 0.06
		if stocked_inside and saw_served_guest: break
	check(stocked_inside and saw_served_guest and book.till_balance() > till_before,
		"a survivor restocks inside and the exterior buyer departs with a paid meal")
	check(paid_meal_in_hand, "the delivered meal arrives at the solved glove instead of hovering beside it")
	check(inside_frames == 0 and gate_frames == 0, "the paid visit also clears the fence and the gate sweep")
	game.counter.freeze_order = func(_id: int) -> Dictionary: return {}
	# Materialize each fence through the same earned plot and wall builders.
	for level in range(1, 11):
		if level == 8:
			for tick_index in 950:
				game.counter.advance(STEP)
			check(game.counter.queue.size() == 6, "six guests are visible before the shore wing opens")
		book.settlement.level = level
		var receipt: String = Catalog.PLOT_RECEIPTS.get(level, "")
		if not receipt.is_empty():
			book.paid[receipt] = book.costs[receipt].duplicate()
		if level == 1:
			# The legacy test worker bought the drill and tower. Remove these
			# fixture-only bills so the starter extent loads for this pass.
			for id: String in ["quarry_drill", "watchtower"]:
				for material: String in book.paid[id]:
					book.paid[id][material] = 0
		game.field_env.set_perimeter(game.field_env.perimeter_stage, false)
		check(game.field_env.camp_layout_level == level, "L%d has its authored collision geometry" % level)
		var plan := Catalog.plan(level)
		if level == 8:
			var previous_inside := inside_frames
			game.counter.move_to_civilian_lane(Catalog.point(Catalog.slot(plan, "north_counter").xz))
			_sample(game.field_env.camp_fence)
			check(game.counter.queue.size() == 6 and game.counter.next_order == 7 and inside_frames == previous_inside,
				"shore growth immediately publishes a valid six-body lane and retains the next waiting order")
		_route(level, Catalog.point(Catalog.slot(plan, "north_counter").xz))
		for alternate: Dictionary in plan.get("counter_alternates", []):
			_route(level, Catalog.point(alternate.xz))
	check(maximum_visitors == 6, "the exterior queues fit the six-body cap")
	check(worst_pitch <= 2.0 and worst_roll <= 2.0, "all visitor poses remain within two degrees of upright")
	print("COUNTER_EXTERIOR_SERVICE ", JSON.stringify({
		"checks": checks.size(), "failures": Array(errors), "minimum_fence_m": minimum_fence,
		"max_visible": maximum_visitors, "max_pitch_deg": worst_pitch, "max_roll_deg": worst_roll,
		"inside_frames": inside_frames, "gate_frames": gate_frames,
	}))
	await Session.drain_field_audio(self, game)
	game.queue_free()
	await process_frame
	quit(int(not errors.is_empty()))
