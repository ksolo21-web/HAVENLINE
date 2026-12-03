extends SceneTree
## Invoke with a guarded profile and a software-GL display. The same scene
## driver captures the PR base and the candidate at the native camera size.

const Session = preload("res://tests/lifecycle_test_profile.gd")
const Profile = preload("res://opening_save.gd")
const WorkshopProfile = preload("res://tests/qa_workshop_profile.gd")
const SUBJECT_LAYER := 1 << 15
const COVER_LAYER := 1 << 16
const CAMPAIGN := [
	"center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat",
	"expansion_2", "orbit_upgrade", "camp_cooker", "saw_bench",
]

var game
var directory := ""
var candidate := false
var failures: Array[String] = []
var evidence := {}
var signal_color := StandardMaterial3D.new()


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error(label)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--capture-dir="): directory = arg.trim_prefix("--capture-dir=")
	candidate = "--scale-candidate" in args
	if not Profile.new().configure(args):
		push_error("A guarded disposable profile is required")
		quit(2)
		return
	if "--belt-diagnostics-only" in args and not directory.is_empty():
		await run_belt_probe(args)
		return
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		push_error("A capture directory and a display are required")
		quit(2)
		return

	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 18: await physics_frame
	check(game.field_ready and not game.persist_blocked, "field booted in the disposable profile")
	if not failures.is_empty():
		quit(1)
		return
	game.set_physics_process(false)
	check(is_equal_approx(game.camera.size, 13.0), "default camera starts at size 13.0")
	evidence["renderer"] = RenderingServer.get_video_adapter_name()
	evidence["camera_size"] = game.camera.size
	evidence["opening_poses"] = poses()
	await save_image("opening")
	pay(CAMPAIGN[0])
	game.set_physics_process(true)
	for frame in 60:
		await physics_frame
		if game.camp_active: break
	game.set_physics_process(false)
	for id: String in CAMPAIGN.slice(1):
		pay(id)
	game.flush_saves()
	# Let the ordinary fences and hearth complete their reveal animations.
	for i in 72: await process_frame
	check(game.camp_active and game.field_env.perimeter_stage > 0 and game.field_env.palisades.visible and game.depot.house.tier > 0, "native purchases revealed the camp and storehouse")
	evidence["revealed_poses"] = poses()
	await save_image("revealed-camp")
	evidence["walker_clearance"] = walk_clearance()
	if candidate:
		await sightline_probes()
	write_evidence("scene-measurements.json")
	await Session.drain_field_audio(self, game)
	quit(int(not failures.is_empty()))


func run_belt_probe(args: PackedStringArray) -> void:
	if not WorkshopProfile.install_earned_start(args, 10):
		push_error("Could not open the earned Level 10 layout with both belts")
		quit(2)
		return
	Session.prepare_headless_fields(self)
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for frame in 8: await physics_frame
	check(game.field_ready and not game.persist_blocked, "earned L10 camp loaded")
	check(game.inventory.complete("meal_conveyor") and game.inventory.complete("supply_conveyors"),
		"both conveyor purchases are present in the earned L10 save")
	evidence = belt_clearance()
	write_evidence("belt-measurements.json")
	await Session.drain_field_audio(self, game)
	quit(int(not failures.is_empty()))


func write_evidence(file_name: String) -> void:
	var output := FileAccess.open(directory.path_join(file_name), FileAccess.WRITE)
	if output:
		evidence["failures"] = failures
		output.store_string(JSON.stringify(evidence, "  ") + "\n")
		output.close()
	else:
		check(false, "write scene measurement evidence")


func pay(id: String) -> void:
	var due: Dictionary = game.inventory.remaining(id)
	for kind: String in due:
		for index in int(due[kind]):
			game.inventory.collect("capture-%s-%s-%d" % [id, kind, index], kind)
		check(game.inventory.payment(id, kind, false, int(due[kind])), "paid " + id + " " + kind)
	game._finish_purchase(id)


func poses() -> Dictionary:
	var points := {}
	for id in game.offer_floors:
		var at: Transform3D = game.offer_floors[id].global_transform
		points[id] = [str(at.origin), str(at.basis)]
	for id in game.carry.receivers:
		var at: Transform3D = game.carry.receivers[id].global_transform
		points["receiver:" + id] = [str(at.origin), str(at.basis)]
	return {"poses": points, "walls": game.layout.walls_xz.duplicate(true),
		"court": game.layout.camp_rect_xz.duplicate(), "gates": game.layout.gates.duplicate(true)}


func save_image(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(not image.is_empty() and image.save_png(directory.path_join(label + ".png")) == OK,
		"capture native viewport for " + label)


func sightline_probes() -> void:
	signal_color.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	signal_color.albedo_color = Color.MAGENTA
	game.field_env.set_process(false)
	var worker: Node3D = game.survivor.actor
	worker.show()
	var subjects := {"C1": game.actor, "survivor": worker}
	var reports := {}
	var eye: Vector3 = game.camera.global_basis.z
	var planar := Vector3(eye.x, 0.0, eye.z).normalized()
	var selected: Dictionary
	var closest := INF
	for row: Dictionary in game.forest.records:
		if row.index < 0 or row.get("occupied", false): continue
		var distance: float = row.transform.origin.distance_squared_to(game.actor.global_position)
		if distance < closest:
			selected = row
			closest = distance
	check(not selected.is_empty(), "find a batched grove tree near the revealed camp")
	if selected.is_empty(): return

	var tree_at: Vector3 = selected.transform.origin
	var fence: MultiMeshInstance3D = game.field_env.palisades
	fence.layers = COVER_LAYER
	var fence_at: Vector3 = fence.global_transform * fence.multimesh.get_instance_transform(0).origin
	var gate: Node3D = game.gates[0]
	gate.angle = 0.0
	gate._update_hinges()
	var gate_at := gate.to_global(Vector3(.55, 0, 0))
	var gate_parts := gate.find_children("*", "MeshInstance3D", true, false)
	for label in subjects:
		var subject: Node3D = subjects[label]
		var model: Node3D = game.hero_model if label == "C1" else worker
		var original := []
		for geom in model.find_children("*", "MeshInstance3D", true, false):
			original.append([geom, geom.layers, geom.material_override])
			geom.layers = SUBJECT_LAYER
			geom.material_override = signal_color

		var initial_position: Vector3 = subject.global_position
		# Perform the actual proximity/occlusion promotion of this grove proxy.
		subject.global_position = tree_at - planar
		follow(subject)
		game.forest.advance(.25)
		var live: Node3D = selected.live
		check(is_instance_valid(live), label + " promotes the foreground grove")
		if is_instance_valid(live):
			for part: MeshInstance3D in live.visual_parts: part.layers = COVER_LAYER
			fence.layers = 1
			reports[label + " behind grove"] = await measure_subject(label + " behind grove")
			if label == "survivor":
				game.inventory.settlement.rescued = true
				game.survivor.phase = "chopping"
				game.survivor.tree = live
				check(game.survivor.active_worksite() == live, "the survivor is assigned to the foreground tree")
				reports["survivor behind active work tree"] = await measure_subject("survivor behind active work tree")
				game.survivor.tree = null
				game.survivor.phase = "waiting_rescue"
				game.inventory.settlement.rescued = false
			for part: MeshInstance3D in live.visual_parts: part.layers = 1
		fence.layers = COVER_LAYER
		subject.global_position = fence_at - planar
		follow(subject)
		reports[label + " behind palisade"] = await measure_subject(label + " behind palisade")
		fence.layers = 1
		for part: MeshInstance3D in gate_parts: part.layers = COVER_LAYER
		subject.global_position = gate_at - planar
		follow(subject)
		reports[label + " behind closed gate"] = await measure_subject(label + " behind closed gate")
		for part: MeshInstance3D in gate_parts: part.layers = 1
		subject.global_position = initial_position
		for entry in original:
			entry[0].layers = entry[1]
			entry[0].material_override = entry[2]
	fence.layers = 1
	evidence["occlusion"] = reports


func follow(subject: Node3D) -> void:
	game.camera.global_position = subject.global_position + game.camera.global_basis.z * 23.0


func measure_subject(label: String) -> Dictionary:
	var eye: Vector3 = game.camera.global_basis.z.normalized()
	game.field_env.resource_sightline.update(game)
	game.camera.cull_mask = SUBJECT_LAYER
	var exposed := await subject_pixels()
	game.camera.cull_mask = SUBJECT_LAYER | COVER_LAYER
	RenderingServer.global_shader_parameter_set("field_player_eye", Vector3.ZERO)
	var obstructed := await subject_pixels()
	RenderingServer.global_shader_parameter_set("field_player_eye", eye)
	var visible := await subject_pixels()
	var fraction := float(visible) / maxf(exposed, 1.0)
	check(exposed > 250 and obstructed < exposed * 0.92, label + " uses a real foreground obstruction")
	check(fraction >= 0.50, label + " retains at least half the rendered silhouette")
	return {"unobstructed_px": exposed, "without_cutaway_px": obstructed,
		"with_cutaway_px": visible, "visible_fraction": fraction}


func subject_pixels() -> int:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var count := 0
	# The test camera follows the subject's feet at the viewport centre.
	var cx := image.get_width() / 2
	var cy := image.get_height() / 2
	for y in range(maxi(0, cy - 190), mini(image.get_height(), cy + 45)):
		for x in range(maxi(0, cx - 110), mini(image.get_width(), cx + 110)):
			var pixel := image.get_pixel(x, y)
			if pixel.r > 0.72 and pixel.g < 0.25 and pixel.b > 0.72: count += 1
	return count


# Use the same capsule sampling as the existing furnished-camp route test.
# These are paired measurements rather than changes to a locked layout.
func walk_clearance() -> Dictionary:
	var court: Vector4 = game.field_env.COURTS.back()
	var goals := {
		"saw feed": game.processors.APRONS.wood,
		"kitchen feed": game.lakeshore.APRON,
		"roast pickup": game.lakeshore.OUTPUT_APRON,
		"counter": game.counter.service_point.global_position,
		"storehouse": game.depot.APRON,
		"south gate": game.gates[0].position + Vector3.FORWARD * 1.6,
		"east gate": game.gates[1].position + Vector3.LEFT * 1.6,
	}
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.70
	capsule.height = 1.90
	query.shape = capsule
	query.collision_mask = game.actor.collision_mask
	var excluded: Array[RID] = [game.actor.get_rid()]
	for wolf in game.enemies:
		if is_instance_valid(wolf.body): excluded.append(wolf.body.get_rid())
	query.exclude = excluded
	var physics: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var free := {}
	const STEP := .26
	for x in range(1, ceili((court.z - court.x) / STEP)):
		for z in range(1, ceili((court.w - court.y) / STEP)):
			var floor_point := Vector3(court.x + x * STEP, 0, court.y + z * STEP)
			query.transform = Transform3D(Basis.IDENTITY, floor_point + Vector3.UP * 1.01)
			if physics.intersect_shape(query, 1).is_empty(): free[Vector2i(x, z)] = floor_point
	var seed := Vector2i(roundi((1.72 - court.x) / STEP), roundi((1.80 - court.y) / STEP))
	var reachable: Array[Vector2i] = []
	var seen := {}
	if free.has(seed):
		reachable.append(seed)
		seen[seed] = true
	var cursor := 0
	while cursor < reachable.size():
		var at := reachable[cursor]
		cursor += 1
		for direction in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = at + direction
			if free.has(next) and not seen.has(next):
				seen[next] = true
				reachable.append(next)
	var result := {}
	for name in goals:
		var nearest := INF
		for cell in reachable:
			var point: Vector3 = free[cell]
			nearest = minf(nearest, point.distance_to(goals[name]))
		result[name] = {"passes": nearest <= .32, "approach_error_m": snappedf(nearest, .001) if is_finite(nearest) else null}
	return {"diameter_m": 1.40, "grid_pitch_m": STEP, "goals": result}


func belt_clearance() -> Dictionary:
	var network = game.settlement_loop.conveyors.network
	var ready: bool = network and network.aisles and network.aisles.ready
	check(ready, "both conveyor purchases created physical aisle geometry")
	if not ready:
		return {"required_m": 0.96, "minimum_parallel_belt_fence_gap_m": null, "passes": false}
	check(network.routes.size() == 8, "all eight typed belt routes exist")
	var route_points := {}
	for lane in network.routes:
		var points: PackedVector3Array = network.routes[lane]
		route_points[lane] = Array(points).map(func(at: Vector3) -> Array: return [at.x, at.y, at.z])
	var closest := INF
	for segment in network.aisles.rail_segments:
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		var half_width: float = segment[2]
		var axis := 0 if absf(a.x - b.x) > absf(a.y - b.y) else 1
		var other := 1 - axis
		if absf(a[other] - b[other]) > absf(a[axis] - b[axis]) * 0.1: continue
		for panel: Rect2 in network.aisles.fence_panels:
			if panel.size[axis] <= panel.size[other]: continue
			var overlap := minf(maxf(a[axis], b[axis]), panel.end[axis]) - maxf(minf(a[axis], b[axis]), panel.position[axis])
			if overlap <= .05: continue
			var edge := (a[other] + b[other]) * .5
			var gap := absf(edge - clampf(edge, panel.position[other], panel.end[other])) - half_width
			if gap > 0.0: closest = minf(closest, gap)
	check(is_finite(closest), "measured a parallel belt-to-fence gap in the established camp")
	return {"required_m": 0.96, "rail_segments": network.aisles.rail_segments.size(),
		"route_points": route_points,
		"minimum_parallel_belt_fence_gap_m": snappedf(closest, .001) if is_finite(closest) else null,
		"passes": is_finite(closest) and closest >= .96}
