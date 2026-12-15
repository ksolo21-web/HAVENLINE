extends SceneTree

const Session = preload("res://tests/lifecycle_test_profile.gd")
const TreeSource = preload("res://resource_tree.gd")
const Quality = preload("res://orbit_visual_quality.gd")
var checks := {}
var measured := {}


func _initialize() -> void:
	run.call_deferred()


func check(label: String, condition: bool) -> void:
	checks[label] = condition
	if not condition: push_error(label)


func projected_height(camera: Camera3D, ground: Vector3, height: float) -> float:
	return absf(camera.unproject_position(ground).y -
		camera.unproject_position(ground + Vector3.UP * height).y)


func buy(game: Node, id: String) -> void:
	var due: Dictionary = game.inventory.remaining(id)
	for kind: String in due:
		for index in int(due[kind]):
			game.inventory.collect("scale-%s-%s-%d" % [id, kind, index], kind)
		check("paid " + id + " " + kind, game.inventory.payment(id, kind, false, int(due[kind])))
	game._finish_purchase(id)


func run() -> void:
	if Session.isolated(self, get_script().resource_path): return
	var game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	for frame in 8: await physics_frame
	game.set_physics_process(false)
	check("fresh field boots", game.field_ready and not game.persist_blocked)
	if not game.field_ready:
		quit(1)
		return

	var camera: Camera3D = game.camera
	var collider: CapsuleShape3D = game.actor_collider.shape
	check("native opening camera and actor dimensions", camera.projection == Camera3D.PROJECTION_ORTHOGONAL
		and is_equal_approx(camera.size, 13.0) and is_equal_approx(collider.height, 1.90))
	game.set_zoom_ratio(2.0)
	check("native opening keeps its 6.5 m close-up", is_equal_approx(camera.size, 6.5))
	game.set_zoom_ratio(1.0)
	check("shipping shadow distances retained", Quality.SHADOW_MAX_DISTANCE == [36.0, 30.0, 22.0])

	var heights: Array[float] = []
	var ratios: Array[float] = []
	var placements: Array[String] = []
	var uniform := true
	for row: Dictionary in game.forest.records:
		var at: Transform3D = row.transform
		var size: Vector3 = at.basis.get_scale()
		uniform = uniform and size.is_equal_approx(Vector3.ONE * size.y)
		var height: float = game.field_env.pine_shapes[row.variant].y * size.y
		# Undo only the approved square-core translation to compare the
		# original receipt. Independently require the full 7.10 m shift.
		if absf(at.origin.x) <= 17.0 and at.origin.z >= 12.0:
			check("south row follows square wood-a " + str(row.id), is_equal_approx(float(row.get("south_shift", 0.0)), 7.10))
			at.origin.z -= 5.50
		placements.append("%s %s variant %d %.3f m" % [row.id, str(at.origin), row.variant, height])
		heights.append(height)
		ratios.append(projected_height(camera, at.origin, height) / projected_height(camera, at.origin, collider.height))
	placements.sort()
	# The complete sorted opening placement receipt at base 8d5a1152, world-scale
	# artifact 16052676713. Includes source id, root, variant and height.
	# Re-registered for the 3.0 m storehouse-to-gate gap: the south gate and
	# wood-a moved 1.6 m south, so the 52 south rows follow wood-a by +1.6 m in z.
	# Every other placement, variant and height is byte-identical to 83547f48.
	check("opening forest matches all 228 registered baseline placements",
		"\n".join(placements).sha256_text() == "1a8e09d1d6f73c651cc4ec25aadd691890be58d866d0e6e71060a5ce8173e4d5")
	check("uniform scale on every forest placement", uniform)
	check("every forest tree tip stays within 4.60–5.40 m", not heights.is_empty()
		and heights.min() >= 4.599 and heights.max() <= 5.401 and heights.max() - heights.min() >= 0.65)
	check("projected tree height is 2.4–2.9 times the actor", not ratios.is_empty()
		and ratios.min() >= 2.4 and ratios.max() <= 2.9)
	measured["forest"] = {"count": heights.size(), "tip_m": [heights.min(), heights.max()],
		"screen_ratio": [ratios.min(), ratios.max()]}

	var geometry: MeshInstance3D = game.surfaces[game.resource_tree][0]
	var ratio: float = geometry.global_basis.get_scale().y / TreeSource.TREE_SCALE
	check("starter pine is 5 m with a trunk query at most 1.25 times baseline",
		is_equal_approx(game.resource_tree.visual_dimensions().y, 5.0) and ratio <= 1.251)
	check("manual harvest reach unchanged", TreeSource.MIN_REACH == 0.52 and TreeSource.MAX_REACH == 1.65)
	for slot: Node in game.trees:
		var height: float = slot.visual_dimensions().y
		if height < 4.599 or height > 5.401: check("live tree height matches the proxy range", false)
	if not checks.has("live tree height matches the proxy range"):
		check("live tree height matches the proxy range", true)

	buy(game, "center_hearth")
	game.set_physics_process(true)
	for frame in 60:
		await physics_frame
		if game.camp_active: break
	game.set_physics_process(false)
	check("the paid hearth reveals the starter camp", game.camp_active)
	var reveal: Tween = game.field_env.reveal_tween
	if reveal and reveal.is_running(): await reveal.finished
	check("the revealed starter camp uses its 10.62 m play span", is_equal_approx(camera.size, 10.62))
	game.set_zoom_ratio(2.0)
	check("the revealed starter camp keeps an exact 2× zoom", is_equal_approx(camera.size, 5.31))
	game.set_zoom_ratio(1.0)
	var panels: MultiMesh = game.field_env.palisades.multimesh
	var top: float = game.field_env.palisade_transforms[0].basis.y.length() * panels.mesh.get_aabb().end.y
	var at: Vector3 = game.field_env.palisade_transforms[0].origin
	var panel_ratio := projected_height(camera, at, top) / projected_height(camera, at, collider.height)
	check("palisade tip is 2.10 m and projects to 1.05–1.15 actor heights",
		is_equal_approx(top, 2.10) and panel_ratio >= 1.05 and panel_ratio <= 1.15)
	measured["palisade"] = {"tip_m": top, "screen_ratio": panel_ratio}
	for gate in game.gates:
		var posts: Array[float] = []
		for part: Node in gate.get_children():
			if part is MeshInstance3D and part.mesh == game.field_env.POST:
				posts.append(part.position.y + part.scale.y * part.mesh.get_aabb().end.y)
		check(gate.gate_id + " retains 2.4 m hinge span and 2.20 m posts",
			is_equal_approx(gate.HALF_SPAN * 2.0, 2.4) and posts.size() == 2
			and posts.all(func(height: float): return is_equal_approx(height, 2.20)))
		gate.angle = PI * 0.5
		gate._update_hinges()
		var clear_width: float = gate.HALF_SPAN * 2.0 - gate.LEAF_DEPTH
		check(gate.gate_id + " open leaves leave a 1.40 m wide opening with 2.12 m headroom",
			clear_width >= 1.40 and game.field_env.GATE_POST_HEIGHT >= 2.12)
		measured[gate.gate_id] = {"span_m": gate.HALF_SPAN * 2.0, "open_width_m": clear_width,
			"post_top_m": posts}
	var largest_trunk_ratio := 0.0
	var tested_trunks := 0
	for row: Dictionary in game.forest.records:
		if row.get("occupied", false): continue
		var streamed := is_instance_valid(row.live)
		if not streamed: game.forest._open_pine(row)
		var trunk := game.surfaces.get(row.live, []) as Array
		if not trunk.is_empty():
			var scale: Vector3 = trunk[0].global_basis.get_scale()
			largest_trunk_ratio = maxf(largest_trunk_ratio, maxf(scale.x, scale.z) / row.trunk_scale)
			tested_trunks += 1
		if not streamed:
			game.unload_resource_source(row.id)
			row.live = null
	check("promoted trees cap trunk growth relative to each original placement",
		tested_trunks > 100 and largest_trunk_ratio <= 1.251)
	measured["grove_trunks"] = {"tested": tested_trunks, "max_growth": largest_trunk_ratio}

	print("W1_WORLD_SCALE ", JSON.stringify({"checks": checks, "measured": measured}))
	await Session.drain_field_audio(self, game)
	game.queue_free()
	await process_frame
	quit(int(not checks.values().all(func(p): return p)))
