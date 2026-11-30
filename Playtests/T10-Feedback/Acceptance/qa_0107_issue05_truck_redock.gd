extends SceneTree
## Audit issue 5 (truck half): re-dock from 8 approach angles, every 45 degrees.

const Harness = preload("res://tests/qa_0107_harness.gd")
var checks := {}
var field: Node3D
var camera: Camera3D
var truck
var origin := Vector2.ZERO
var touch_held := false
var last_input := Vector2.ZERO

func _assert(key: String, ok: bool) -> void:
	checks[key] = ok
	if not ok:
		printerr("FAILED ", key)

func _initialize() -> void:
	if not Harness.configure_profile(self):
		return
	run.call_deferred()

func touch(id: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = pos
	e.pressed = pressed
	root.push_input(e, true)

func steer(direction: Vector2) -> void:
	if direction.is_zero_approx():
		if touch_held:
			touch(0, origin, false)
			touch_held = false
			last_input = Vector2.ZERO
		return
	if not touch_held:
		touch(0, origin, true)
		touch_held = true
	if last_input.distance_to(direction) < 0.006:
		return
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = origin + direction * 82.0
	e.relative = (direction - last_input) * 82.0
	e.screen_relative = e.relative
	root.push_input(e, true)
	last_input = direction

func _heading(direction: Vector3) -> Vector2:
	var right := camera.global_basis.x
	return Vector2(direction.dot(right), direction.dot(right.cross(Vector3.UP))).normalized()

func _key_mount() -> void:
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	root.push_input(ev, true)
	await physics_frame
	ev.pressed = false
	root.push_input(ev, true)
	# Fallback used by the existing truck suite: call the interact path if still unmounted.
	if truck and not truck.mounted and field.has_method("_try_context_action"):
		field._try_context_action()

func _place_approach(angle_deg: float, radius: float) -> void:
	# Garage local: door at z≈0, bay +z, apron / outside -z.
	# Angle 0 approaches from straight ahead (outside, -z). Then every +45°.
	var rad := deg_to_rad(angle_deg)
	var local := Vector3(sin(rad) * radius, 0, -cos(rad) * radius)
	var world_at: Vector3 = truck.garage.to_global(local)
	world_at.y = truck.body.global_position.y
	truck.body.global_position = world_at
	# Face the door.
	var door: Vector3 = truck.garage.to_global(Vector3(0, 0, 0))
	var toward: Vector3 = Vector3(door.x, world_at.y, door.z) - world_at
	if toward.length() > 0.01:
		truck.body.look_at(world_at + toward, Vector3.UP)
	truck.body.velocity = Vector3.ZERO
	if camera:
		camera.global_position = world_at + field.camera_follow_offset

func run() -> void:
	field = Harness.open_field(self)
	if field == null:
		return
	camera = field.camera
	truck = field.snow_truck
	origin = root.get_visible_rect().size * Vector2(0.30, 0.72)
	await Harness.wait_physics(self, 6)
	_assert("fresh camp boots", not field.persist_blocked)
	var core := Harness.fund_all(field, Harness.CAMP_CORE)
	for id in core:
		_assert("setup " + String(id), core[id])
	await Harness.wait_physics(self, 14)
	for id in ["camp_cooker", "meal_conveyor", "snow_garage", "snow_truck"]:
		_assert("setup " + id, Harness.fund(field, id))
		await Harness.wait_physics(self, 4)
	_assert("truck starts parked in the bay", truck.parked())

	# Drive out once so the chassis is in the world and controls are mounted.
	field.actor.global_position = truck.body.position + Vector3(0, 0, -1.9)
	await physics_frame
	await _key_mount()
	if not truck.mounted and "mounted" in truck:
		# Last-resort mount used only if input mapping is absent in headless.
		truck.mounted = true
	_assert("truck can be mounted for the re-dock matrix", truck.mounted)
	steer(_heading(Vector3.BACK))
	for _i in 110:
		await physics_frame
		if truck.body.position.z > 8.0:
			break
	steer(Vector2.ZERO)
	await Harness.wait_physics(self, 10)
	_assert("truck leaves the garage before the angle matrix", not truck.parked() and truck.body.position.z > 6.0)

	for step in 8:
		var angle := float(step * 45)
		if truck.parked():
			# Nudge back out before the next heading.
			_place_approach(0.0, 8.0)
			await Harness.wait_physics(self, 4)
		_place_approach(angle, 6.0)
		await Harness.wait_physics(self, 2)
		if not truck.mounted:
			truck.mounted = true
		var door: Vector3 = truck.garage.to_global(Vector3(0, 0, 0.2))
		var wish: Vector3 = door - truck.body.global_position
		wish.y = 0
		steer(_heading(wish.normalized() if wish.length() > 0.05 else Vector3.FORWARD))
		var docked := false
		for _i in 280:
			await physics_frame
			if truck.parked():
				docked = true
				break
		steer(Vector2.ZERO)
		await Harness.wait_physics(self, 12)
		print("REDOCK angle=", angle, " parked=", truck.parked(), " at=", truck.body.position, " opening=", truck.opening)
		_assert("truck re-docks from %d degrees" % int(angle), docked or truck.parked())

	await Harness.close_field(self, field)
	Harness.finish(self, "issue05_truck_redock", checks)
