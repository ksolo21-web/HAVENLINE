extends SceneTree
## Audit issue 5 (truck half): re-dock from 8 approach angles, every 45 degrees.
## Coordinator decision, Alfred, 30 Nov 2026 10:12 AM ET (America/New_York, EST):
## an assist (steering toward the garage, or a Park button gliding into the bay
## from inside-fence headings) is the accepted fix for "truck won't go back inside".
## The assist must be SMOOTH, not a teleport: any single-frame jump over 0.5 m or
## 15 degrees at 60 fps fails. The 270 degree dock has about 1 frame of margin;
## run it at least 20 times with small start jitter, and check other headings for
## flakiness. A pass rate under 100% is FLAKY and fails.

const Harness = preload("res://tests/qa_0107_harness.gd")
const JUMP_METRES := 0.5
const JUMP_DEGREES := 15.0
const TRIALS_270 := 20
const TRIALS_OTHER := 8
const DOCK_FRAMES := 360
var checks := {}
var field: Node3D
var camera: Camera3D
var truck
var origin := Vector2.ZERO
var touch_held := false
var last_input := Vector2.ZERO
var rng := RandomNumberGenerator.new()
var heading_stats := {}
var max_move := 0.0
var max_yaw_deg := 0.0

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
	event = InputEventKey.new()
	event.physical_keycode = KEY_T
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

func _press_park() -> void:
	# Accepted assist: Park button (KEY_P / start_auto_park). KEY_P is only
	# handled when park_button.visible, so call the button handler directly.
	if truck.has_method("start_auto_park"):
		truck.start_auto_park()

func _goal_wish() -> Vector3:
	var goal: Vector3
	if truck.has_method("garage_return_park"):
		goal = truck.garage_return_park()
	else:
		goal = truck.garage.to_global(Vector3(0, 0, 0.2))
	var wish: Vector3 = goal - truck.body.global_position
	wish.y = 0.0
	return wish.normalized() if wish.length() > 0.05 else Vector3.FORWARD

func _dock_once(angle: float, jitter: bool) -> Dictionary:
	var radius := 6.0
	var placed := angle
	if jitter:
		radius += rng.randf_range(-0.20, 0.20)
		placed += rng.randf_range(-4.0, 4.0)
	if truck.parked():
		_place_approach(0.0, 8.0)
		await Harness.wait_physics(self, 4)
	_place_approach(placed, radius)
	await Harness.wait_physics(self, 2)
	if not truck.mounted:
		await _key_mount()
	# Assist: steer toward the garage AND press Park (Alfred, 10:12 AM ET).
	steer(_heading(_goal_wish()))
	_press_park()
	var docked := false
	var jump := false
	var trial_max_move := 0.0
	var trial_max_yaw := 0.0
	var prev_pos: Vector3 = truck.body.global_position
	var prev_yaw: float = truck.body.rotation.y
	for frame in DOCK_FRAMES:
		await physics_frame
		# Keep the accepted assist engaged (steer + Park) every few frames.
		if frame % 8 == 0:
			steer(_heading(_goal_wish()))
			if not truck.parked() and not bool(truck.auto_park) and not bool(truck.camp_glide):
				_press_park()
		var pos: Vector3 = truck.body.global_position
		var yaw: float = truck.body.rotation.y
		var move := prev_pos.distance_to(pos)
		var yaw_deg := absf(rad_to_deg(angle_difference(prev_yaw, yaw)))
		trial_max_move = maxf(trial_max_move, move)
		trial_max_yaw = maxf(trial_max_yaw, yaw_deg)
		if move > JUMP_METRES or yaw_deg > JUMP_DEGREES:
			jump = true
			print("TELEPORT angle=", angle, " placed=", placed, " frame=", frame, " move=", move, " m yaw=", yaw_deg, " deg from=", prev_pos, " to=", pos)
		prev_pos = pos
		prev_yaw = yaw
		if truck.parked() and not jump:
			docked = true
			# Drain a couple of frames after park to catch a late snap.
			for _j in 4:
				await physics_frame
			break
		if truck.parked() and jump:
			break
	steer(Vector2.ZERO)
	await Harness.wait_physics(self, 6)
	if jump:
		docked = false
	return {"docked": docked, "jump": jump, "max_move": trial_max_move, "max_yaw": trial_max_yaw, "parked": truck.parked(), "at": truck.body.global_position, "placed": placed, "radius": radius}

func run() -> void:
	rng.seed = 20261130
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

	# Coordinator decision, Alfred, 30 Nov 2026 10:12 AM ET: accept the Park /
	# steer-toward-garage assist, require a smooth glide, and treat any heading
	# under 100% as FLAKY.
	var required: Array = ["fresh camp boots", "truck starts parked in the bay", "truck can be mounted for the re-dock matrix", "truck leaves the garage before the angle matrix", "truck re-dock assist is smooth (no teleport)", "no heading is FLAKY (100% pass required)"]
	for step in 8:
		var angle := float(step * 45)
		var trials := TRIALS_270 if int(angle) == 270 else TRIALS_OTHER
		var passes := 0
		var jumps := 0
		var heading_max_move := 0.0
		var heading_max_yaw := 0.0
		for trial in trials:
			var row: Dictionary = await _dock_once(angle, true)
			heading_max_move = maxf(heading_max_move, float(row.max_move))
			heading_max_yaw = maxf(heading_max_yaw, float(row.max_yaw))
			max_move = maxf(max_move, float(row.max_move))
			max_yaw_deg = maxf(max_yaw_deg, float(row.max_yaw))
			if bool(row.jump):
				jumps += 1
			if bool(row.docked) and not bool(row.jump):
				passes += 1
			print("REDOCK angle=", angle, " trial=", trial + 1, "/", trials, " parked=", row.parked, " docked=", row.docked, " jump=", row.jump, " max_move=", snappedf(float(row.max_move), 0.001), " max_yaw_deg=", snappedf(float(row.max_yaw), 0.01), " placed=", snappedf(float(row.placed), 0.01), " r=", snappedf(float(row.radius), 0.01), " at=", row.at)
		var rate := float(passes) / float(trials)
		heading_stats[int(angle)] = {"passes": passes, "trials": trials, "jumps": jumps, "rate": rate, "max_move": heading_max_move, "max_yaw": heading_max_yaw}
		print("REDOCK_RATE angle=", angle, " ", passes, "/", trials, " rate=", rate, " jumps=", jumps, " max_move=", heading_max_move, " max_yaw_deg=", heading_max_yaw)
		var label := "truck re-docks from %d degrees" % int(angle)
		if rate < 1.0:
			printerr("FLAKY ", label, " pass rate ", passes, "/", trials)
		_assert(label, rate >= 1.0)
		required.append(label)

	print("REDOCK_MAX_DELTA move_m=", max_move, " yaw_deg=", max_yaw_deg, " caps move=", JUMP_METRES, " yaw=", JUMP_DEGREES)
	var any_jump: bool = max_move > JUMP_METRES or max_yaw_deg > JUMP_DEGREES
	_assert("truck re-dock assist is smooth (no teleport)", not any_jump)
	var all_solid := true
	for angle_i in heading_stats:
		if float(heading_stats[angle_i].rate) < 1.0:
			all_solid = false
	_assert("no heading is FLAKY (100% pass required)", all_solid)
	print("REDOCK_STATS ", JSON.stringify(heading_stats))

	await Harness.close_field(self, field)
	Harness.finish(self, "issue05_truck_redock", checks, required)
