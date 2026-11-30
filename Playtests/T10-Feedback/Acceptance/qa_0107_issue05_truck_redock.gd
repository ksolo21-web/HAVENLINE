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
	# Official Crude-Oil truck suite mounts with KEY_T, which field_snow_truck.handle_input
	# listens for. An "interact" action is not mapped and does not call interact().
	var event := InputEventKey.new()
	event.physical_keycode = KEY_T
	event.pressed = true
	root.push_input(event, true)
	await physics_frame
	event.pressed = false
	root.push_input(event, true)
	await physics_frame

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

	# Same boarding pose and KEY_T mount as the official test_truck.gd suite,
	# which already drives out of this garage in headless on 0.10.7. Forcing
	# truck.mounted = true skips interact() (collision layers, hidden hero,
	# door / drive path) and was a test-setup flaw: the truck never left.
	field.actor.global_position = truck.body.position + Vector3(0, 0, -1.9)
	await physics_frame
	await _key_mount()
	_assert("truck can be mounted for the re-dock matrix", truck.mounted)
	if truck.mounted:
		steer(_heading(Vector3.BACK))
		for _i in 100:
			await physics_frame
		steer(Vector2.ZERO)
		for _i in 23:
			await physics_frame
	print("TRUCK_OUT parked=", truck.parked(), " at=", truck.body.position, " opening=", truck.opening, " mounted=", truck.mounted)
	_assert("truck leaves the garage before the angle matrix", truck.mounted and not truck.parked() and truck.body.position.z > 8.0 and not field.field_env.is_inside_camp(truck.body.position))

	for step in 8:
		var angle := float(step * 45)
		if truck.parked():
			# Nudge back out before the next heading.
			_place_approach(0.0, 8.0)
			await Harness.wait_physics(self, 4)
		_place_approach(angle, 6.0)
		await Harness.wait_physics(self, 2)
		if not truck.mounted:
			await _key_mount()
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
	Harness.finish(self, "issue05_truck_redock", checks, ["fresh camp boots", "truck starts parked in the bay", "truck can be mounted for the re-dock matrix", "truck leaves the garage before the angle matrix", "truck re-docks from 0 degrees", "truck re-docks from 45 degrees", "truck re-docks from 90 degrees", "truck re-docks from 135 degrees", "truck re-docks from 180 degrees", "truck re-docks from 225 degrees", "truck re-docks from 270 degrees", "truck re-docks from 315 degrees"])
