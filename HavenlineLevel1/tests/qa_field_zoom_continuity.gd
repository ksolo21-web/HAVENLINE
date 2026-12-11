extends SceneTree

const Session := preload("res://tests/lifecycle_test_profile.gd")
const TEST := "res://tests/qa_field_zoom_continuity.gd"
const SCREENS := [Vector2i(1080, 2520), Vector2i(1968, 2184), Vector2i(1080, 2520), Vector2i(948, 1048)]
const DT := 1.0 / 60.0

var world
var failures := PackedStringArray()
var maximum_player_fraction := 0.0
var maximum_pine_fraction := 0.0
var minimum_depth := INF

func _initialize() -> void:
	if not Session.isolated(self, TEST): run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok: failures.append(label)

func _touch(index: int, at: Vector2, held: bool) -> void:
	var tap := InputEventScreenTouch.new()
	tap.index = index
	tap.position = at
	tap.pressed = held
	world.trial_camera.consume(tap, world.camera)

func _drag(index: int, at: Vector2) -> void:
	var swipe := InputEventScreenDrag.new()
	swipe.index = index
	swipe.position = at
	world.trial_camera.consume(swipe, world.camera)

func _measure(label: String) -> void:
	var camera: Camera3D = world.camera
	var feet: Vector3 = world.actor.global_position
	var depth := (camera.global_position - feet).dot(camera.global_basis.z)
	minimum_depth = minf(minimum_depth, depth)
	_check(camera.global_position.is_finite() and depth >= 3.0 and camera.size >= 4.0 and camera.size <= 18.0, label + " uses a finite play view")
	var viewport := camera.get_viewport().get_visible_rect().size
	var short_side := minf(viewport.x, viewport.y)
	var height := float(world.layout.actor_height)
	var fraction := camera.unproject_position(feet).distance_to(camera.unproject_position(feet + Vector3.UP * height)) / short_side
	maximum_player_fraction = maxf(maximum_player_fraction, fraction)
	_check(fraction <= height / 4.0 + 0.01, label + " keeps the player inside the designed zoom bounds")
	var base: Vector3 = world.resource_tree.global_position
	var tree_height: float = world.resource_tree.visual_dimensions().y
	var tree := camera.unproject_position(base).distance_to(camera.unproject_position(base + Vector3.UP * tree_height)) / short_side
	maximum_pine_fraction = maxf(maximum_pine_fraction, tree)
	_check(tree <= tree_height / 4.0 + 0.01, label + " does not magnify the nearest harvest pine beyond the camera limit")

func run() -> void:
	world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	while not world.get_node("BootWarmup").finished: await process_frame
	world.persist_requested = false
	var camera: Camera3D = world.camera
	root.size = SCREENS[-1]
	await process_frame
	world.set_zoom_ratio(8.0)
	var before := camera.size
	var book = world.inventory
	for kind: String in book.remaining("center_hearth"):
		var amount: int = book.remaining("center_hearth")[kind]
		for i in amount: book.collect("zoom-hearth-%d" % i, kind)
		_check(book.payment("center_hearth", kind, false, amount), "Real hearth payment")
	world._finish_purchase("center_hearth")
	world._apply_hearth(true, false)
	var after := camera.size
	_check(is_equal_approx(before, 6.5) and is_equal_approx(after, before), "Buying the first camp preserves the currently zoomed world span")
	var rng := RandomNumberGenerator.new()
	rng.seed = 81124
	var guard_before := camera.size
	world.set_zoom_ratio(NAN)
	_check(camera.size == guard_before, "Non-finite pinch input leaves the valid zoom intact")
	for size: Vector2i in SCREENS:
		root.size = size
		await process_frame
		for i in 20:
			var focus: Vector3 = world.resource_tree.global_position + Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20))
			world.actor.global_position = focus
			world._sync_play_camera()
			_touch(7, Vector2(110, 150), true)
			_touch(8, Vector2(110 + rng.randf_range(0.1, 60), 150), true)
			_drag(8, Vector2(rng.randf_range(-300, 2400), rng.randf_range(-300, 2400)))
			_touch(7, Vector2.ZERO, false)
			_touch(8, Vector2.ZERO, false)
			world.field_camera.update(world, DT)
			_measure("%s sample %d" % [size, i])
	print("FIELD_ZOOM_CONTINUITY ", JSON.stringify({"before_m": before, "after_m": after,
		"max_player_fraction": maximum_player_fraction, "max_pine_fraction": maximum_pine_fraction,
		"min_depth_m": minimum_depth, "failures": Array(failures)}))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
