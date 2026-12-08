extends SceneTree
## Replay the registered Round 3 quarry captures using the live field.

const Profile := preload("res://opening_save.gd")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const Field := preload("res://field_opening.tscn")
const SEED := 113001
const ENTRANCE_STEP := Vector3(0.025, 0, 0)
# Registered camera origins from the pinned Round 2 base at 984×1092.
# Live camera composition is measured separately; it must not change the
# viewpoint for a paired world/asset pixel comparison.
const CAMERA_ORIGINS := {
	"quarry-normal": Vector3(2.274605, 11.74563, 13.90079),
	"quarry-pinch": Vector3(2.271357, 11.74563, 13.93002),
}

var field
var directory := ""
var shots := {}
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)


func _wait_ticks(count: int) -> void:
	for tick in count:
		await physics_frame


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)


func _drag(index: int, from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = to
	event.relative = to - from
	event.screen_relative = event.relative
	root.push_input(event, true)


func _pinch() -> void:
	var center := root.get_visible_rect().get_center()
	var first := center - Vector2(47.0, 0.0)
	var second := center + Vector2(47.0, 0.0)
	var spread := second + Vector2(94.0, 0.0)
	_touch(0, first, true)
	_touch(1, second, true)
	_drag(1, second, spread)
	_touch(0, first, false)
	_touch(1, spread, false)
	_check(is_equal_approx(float(field.camera.size), 6.5), "Two-finger spread reached 2× zoom")
	_check(int(field.touch_id) < 0, "Pinch released the movement stick")


func _draw_frame() -> void:
	await process_frame
	RenderingServer.force_draw(false)


func _save_quarry(label: String) -> void:
	await process_frame
	_check(field.actor.global_position.is_equal_approx(Vector3(-4.75, 0.0, 3.0)), label + " actor stayed on the quarry mark")
	var zoom: float = 13.0 if label == "quarry-normal" else 6.5
	_check(is_equal_approx(field.camera.size, zoom) and field.touch_id < 0, label + " camera zoom and released stick")
	var live_camera_origin: Vector3 = field.camera.global_position
	field.camera.global_position = CAMERA_ORIGINS[label]
	RenderingServer.force_draw(false)
	var frame := root.get_texture().get_image()
	_check(frame != null and not frame.is_empty(), "Captured native " + label)
	if frame and not frame.is_empty():
		_check(frame.save_png(directory.path_join(label + ".png")) == OK, "Saved " + label)
	shots[label] = {
		"time": field.simulation_time,
		"actor": str(field.actor.global_transform),
		"camera": str(field.camera.global_transform),
		"orthographic_size": field.camera.size,
		"visible_stick": field.touch_id,
		"live_camera_origin": str(live_camera_origin),
	}
	field.camera.global_position = live_camera_origin


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var revision := ""
	for arg: String in args:
		if arg.begins_with("--capture-dir="): directory = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--revision="): revision = arg.trim_prefix("--revision=")
	if directory.is_empty() or revision.is_empty() or not Profile.new().configure(args) \
			or DisplayServer.get_name() == "headless":
		push_error("The quarry capture requires a display, output directory and guarded disposable profile")
		quit(2)
		return

	seed(SEED)
	Engine.physics_ticks_per_second = 60
	field = Field.instantiate()
	root.add_child(field)
	current_scene = field
	field.encounters.rng.seed = SEED
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	field.encounters.launch(false)
	_check(field.field_ready and not field.persist_blocked and field.player_character() == 1,
		"Booted a disposable C1 opening")
	_check(root.size == Vector2i(984, 1092), "Registered half-resolution Fold7 inner viewport")
	print("Opening camera size ", field.camera.size, ", collider height ", field.actor_collider.shape.height)
	# The quarry RGB comparison registers the original framing on both
	# revisions. The gameplay camera keeps its authored camp-wide span.
	if "play_span" in field.trial_camera:
		field.trial_camera.play_span = 13.0
	field.set_zoom_ratio(1.0)
	_check(is_equal_approx(float(field.camera.size), 13.0), "Registered quarry camera uses size 13.0")
	for frame in 14: await RenderingServer.frame_post_draw

	# Match the visual review's rendered checkpoints and camera approach
	# before staging the quarry position from the Ultra inner profile.
	RenderingServer.render_loop_enabled = false
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	field.encounters.remaining = 120.0
	await _draw_frame()
	var start: Vector3 = field.actor.global_position
	# Register the same collision-checked camera approach on both revisions.
	# Player input and braking are measured separately in the locomotion suites.
	field.set_physics_process(false)
	for tick in 15:
		await physics_frame
		field.actor.move_and_collide(ENTRANCE_STEP)
	await _draw_frame()
	await _wait_ticks(18)
	await _draw_frame()
	var movement := start.distance_to(field.actor.global_position)
	_check(movement > 0.15 and int(field.touch_id) < 0, "Quarry entrance traversed")
	field.set_physics_process(true)
	_pinch()
	await _draw_frame()

	field.set_zoom_ratio(1.0)
	var quarry := Vector3(-4.75, 0.0, 3.0)
	field.actor.global_position = quarry
	field.actor.velocity = Vector3.ZERO
	field.previous_dry_position = quarry
	field.actor.rotation.y = -PI * 0.5
	field.camera.global_position = quarry + field.camera_follow_offset
	await _wait_ticks(8)
	await _save_quarry("quarry-normal")
	_pinch()
	await _save_quarry("quarry-pinch")

	var receipt := {
		"revision": revision,
		"renderer": RenderingServer.get_video_adapter_name(),
		"viewport": [root.size.x, root.size.y],
		"preset": field.graphics.preset_name(),
		"seed": SEED,
		"movement_m": movement,
		"shots": shots,
		"failures": failures,
	}
	var file := FileAccess.open(directory.path_join("receipt.json"), FileAccess.WRITE)
	if not file:
		push_error("Could not write quarry receipt")
		quit(1)
		return
	file.store_string(JSON.stringify(receipt, "  ") + "\n")
	file.close()
	field.set_physics_process(false)
	RenderingServer.render_loop_enabled = true
	await Session.drain_field_audio(self, field)
	quit(int(not failures.is_empty()))
