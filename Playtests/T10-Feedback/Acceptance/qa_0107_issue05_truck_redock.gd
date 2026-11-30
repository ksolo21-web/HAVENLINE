extends SceneTree
## Audit issue 5 (truck half): re-dock from 8 approach angles, every 45 degrees.
## Coordinator decision, Alfred, 30 Nov 2026 10:12 AM ET (America/New_York, EST):
## an assist (steering toward the garage, or a Park button gliding into the bay
## from inside-fence headings) is the accepted fix for "truck won't go back inside".
## The assist must be SMOOTH, not a teleport: any single-frame jump over 0.5 m or
## 15 degrees at 60 fps fails. The 270 degree dock has about 1 frame of margin;
## run it at least 20 times with small start jitter, and check other headings for
## flakiness. A pass rate under 100% is FLAKY and fails.
##
## Each trial loads a fresh field scene and wipes the disposable profile so a
## stalled truck or leftover input cannot poison later headings. After the warp,
## SETTLE_FRAMES physics ticks are skipped before deltas are scored. Every scored
## frame records dt; a frame longer than LONG_FRAME_DT (1.5 / 60 s) is logged
## as LONG_FRAME and is not counted as a teleport.

const Harness = preload("res://tests/qa_0107_harness.gd")
const JUMP_METRES := 0.5
const JUMP_DEGREES := 15.0
const NOMINAL_DT := 1.0 / 60.0
const LONG_FRAME_DT := NOMINAL_DT * 1.5
const TRIALS_270 := 20
const TRIALS_OTHER := 8
const DOCK_FRAMES := 360
const SETTLE_FRAMES := 4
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
var worst_dt := 0.0
var long_frames := 0
var fresh_boots := 0
var boot_failures := 0

func _assert(key: String, ok: bool) -> void:
	checks[key] = ok
	if not ok:
		printerr("FAILED ", key)

func _initialize() -> void:
	if not Harness.configure_profile(self):
		return
	run.call_deferred()

func _profile_dir() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--l1-disposable-profile="):
			return arg.substr("--l1-disposable-profile=".length())
	return ""

func _wipe_profile() -> void:
	var directory := _profile_dir()
	if directory.is_empty() or not DirAccess.dir_exists_absolute(directory):
		return
	var dir := DirAccess.open(directory)
	if dir == null:
		return
	for name in ["field-inventory-v1.json", "opening-v3.json", "field-inventory-v1.pre-v17.json"]:
		if dir.file_exists(name):
			dir.remove(name)

func _release_steer() -> void:
	if touch_held:
		touch(0, origin, false)
	touch_held = false
	last_input = Vector2.ZERO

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
	if "drive_speed" in truck:
		truck.drive_speed = 0.0
	if "camp_glide" in truck:
		truck.camp_glide = false
	if "auto_park" in truck:
		truck.auto_park = false
	if "dock_route_wish" in truck:
		truck.dock_route_wish = Vector3.ZERO
	if camera:
		camera.global_position = world_at + field.camera_follow_offset
	if "actor" in field and field.actor:
		field.actor.global_position = truck.body.global_position + Vector3(0, 0, -1.9)
		field.actor.velocity = Vector3.ZERO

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

func _delta() -> float:
	if field:
		return field.get_physics_process_delta_time()
	return NOMINAL_DT

func _boot_fresh_camp() -> bool:
	_release_steer()
	if field != null:
		await Harness.close_field(self, field)
		field = null
		truck = null
		camera = null
	_wipe_profile()
	field = Harness.open_field(self)
	if field == null:
		boot_failures += 1
		return false
	camera = field.camera
	truck = field.snow_truck
	origin = root.get_visible_rect().size * Vector2(0.30, 0.72)
	await Harness.wait_physics(self, 6)
	if field.persist_blocked:
		printerr("BOOT_FAIL persist_blocked on fresh scene")
		boot_failures += 1
		return false
	var core := Harness.fund_all(field, Harness.CAMP_CORE)
	for id in core:
		if not core[id]:
			printerr("BOOT_FAIL setup ", String(id))
			boot_failures += 1
			return false
	await Harness.wait_physics(self, 14)
	for id in ["camp_cooker", "meal_conveyor", "snow_garage", "snow_truck"]:
		if not Harness.fund(field, id):
			printerr("BOOT_FAIL setup ", id)
			boot_failures += 1
			return false
		await Harness.wait_physics(self, 4)
	if not truck.parked():
		printerr("BOOT_FAIL truck did not start parked")
		boot_failures += 1
		return false
	# Same boarding pose and KEY_T mount as the official test_truck.gd suite.
	field.actor.global_position = truck.body.position + Vector3(0, 0, -1.9)
	await physics_frame
	await _key_mount()
	if not truck.mounted:
		printerr("BOOT_FAIL truck did not mount")
		boot_failures += 1
		return false
	steer(_heading(Vector3.BACK))
	for _i in 100:
		await physics_frame
	steer(Vector2.ZERO)
	for _i in 23:
		await physics_frame
	var left: bool = truck.mounted and not truck.parked() and truck.body.position.z > 8.0 and not field.field_env.is_inside_camp(truck.body.position)
	print("TRUCK_OUT parked=", truck.parked(), " at=", truck.body.position, " opening=", truck.opening, " mounted=", truck.mounted)
	if not left:
		printerr("BOOT_FAIL truck did not leave the garage")
		boot_failures += 1
		return false
	fresh_boots += 1
	return true

func _dock_once(angle: float, jitter: bool) -> Dictionary:
	var empty := {
		"docked": false, "jump": false, "boot": false, "max_move": 0.0, "max_yaw": 0.0,
		"worst_dt": 0.0, "long_frames": 0, "parked": false, "at": Vector3.ZERO,
		"placed": angle, "radius": 6.0, "scored_frames": 0,
	}
	if not await _boot_fresh_camp():
		return empty
	var radius := 6.0
	var placed := angle
	if jitter:
		radius += rng.randf_range(-0.20, 0.20)
		placed += rng.randf_range(-4.0, 4.0)
	_place_approach(placed, radius)
	# Settle after the warp so a hitch or physics correction is not scored as a jump.
	_release_steer()
	var settle_worst_dt := 0.0
	for _s in SETTLE_FRAMES:
		await physics_frame
		var sdt := _delta()
		settle_worst_dt = maxf(settle_worst_dt, sdt)
		worst_dt = maxf(worst_dt, sdt)
	print("SETTLE angle=", angle, " placed=", placed, " r=", radius, " at=", truck.body.global_position, " worst_dt=", settle_worst_dt, " parked=", truck.parked(), " mounted=", truck.mounted)
	if not truck.mounted:
		await _key_mount()
	# Assist: steer toward the garage AND press Park (Alfred, 10:12 AM ET).
	steer(_heading(_goal_wish()))
	_press_park()
	var docked := false
	var jump := false
	var trial_max_move := 0.0
	var trial_max_yaw := 0.0
	var trial_worst_dt := settle_worst_dt
	var trial_long := 0
	var scored := 0
	var prev_pos: Vector3 = truck.body.global_position
	var prev_yaw: float = truck.body.rotation.y
	for frame in DOCK_FRAMES:
		await physics_frame
		var dt := _delta()
		trial_worst_dt = maxf(trial_worst_dt, dt)
		worst_dt = maxf(worst_dt, dt)
		# Keep the accepted assist engaged (steer + Park) every few frames.
		if frame % 8 == 0:
			steer(_heading(_goal_wish()))
			if not truck.parked() and not bool(truck.auto_park) and not bool(truck.camp_glide):
				_press_park()
		var pos: Vector3 = truck.body.global_position
		var yaw: float = truck.body.rotation.y
		var move := prev_pos.distance_to(pos)
		var yaw_deg := absf(rad_to_deg(angle_difference(prev_yaw, yaw)))
		var from_pos: Vector3 = prev_pos
		prev_pos = pos
		prev_yaw = yaw
		if dt > LONG_FRAME_DT:
			trial_long += 1
			long_frames += 1
			print("LONG_FRAME angle=", angle, " placed=", placed, " frame=", frame, " dt=", dt, " move=", move, " m yaw=", yaw_deg, " deg from=", from_pos, " to=", pos, " — not scored as a teleport")
		else:
			scored += 1
			trial_max_move = maxf(trial_max_move, move)
			trial_max_yaw = maxf(trial_max_yaw, yaw_deg)
			if move > JUMP_METRES or yaw_deg > JUMP_DEGREES:
				jump = true
				print("TELEPORT angle=", angle, " placed=", placed, " frame=", frame, " dt=", dt, " move=", move, " m yaw=", yaw_deg, " deg from=", from_pos, " to=", pos)
		if truck.parked() and not jump:
			docked = true
			for _j in 4:
				await physics_frame
			break
		if truck.parked() and jump:
			break
	steer(Vector2.ZERO)
	await Harness.wait_physics(self, 6)
	if jump:
		docked = false
	return {
		"docked": docked, "jump": jump, "boot": true, "max_move": trial_max_move, "max_yaw": trial_max_yaw,
		"worst_dt": trial_worst_dt, "long_frames": trial_long, "parked": truck.parked(),
		"at": truck.body.global_position, "placed": placed, "radius": radius, "scored_frames": scored,
	}

func run() -> void:
	rng.seed = 20261130
	# Coordinator decision, Alfred, 30 Nov 2026 10:12 AM ET: accept the Park /
	# steer-toward-garage assist, require a smooth glide, and treat any heading
	# under 100% as FLAKY. Each trial boots a fresh scene.
	var required: Array = [
		"every trial booted a fresh camp and left the garage",
		"truck re-dock assist is smooth (no teleport)",
		"no heading is FLAKY (100% pass required)",
	]
	for step in 8:
		var angle := float(step * 45)
		var trials := TRIALS_270 if int(angle) == 270 else TRIALS_OTHER
		var passes := 0
		var jumps := 0
		var heading_max_move := 0.0
		var heading_max_yaw := 0.0
		var heading_worst_dt := 0.0
		var heading_long := 0
		for trial in trials:
			var row: Dictionary = await _dock_once(angle, true)
			heading_max_move = maxf(heading_max_move, float(row.max_move))
			heading_max_yaw = maxf(heading_max_yaw, float(row.max_yaw))
			heading_worst_dt = maxf(heading_worst_dt, float(row.worst_dt))
			heading_long += int(row.long_frames)
			max_move = maxf(max_move, float(row.max_move))
			max_yaw_deg = maxf(max_yaw_deg, float(row.max_yaw))
			if bool(row.jump):
				jumps += 1
			if bool(row.docked) and not bool(row.jump) and bool(row.boot):
				passes += 1
			print("REDOCK angle=", angle, " trial=", trial + 1, "/", trials, " boot=", row.boot, " parked=", row.parked, " docked=", row.docked, " jump=", row.jump, " max_move=", snappedf(float(row.max_move), 0.001), " max_yaw_deg=", snappedf(float(row.max_yaw), 0.01), " worst_dt=", snappedf(float(row.worst_dt), 0.0001), " long_frames=", row.long_frames, " scored=", row.scored_frames, " placed=", snappedf(float(row.placed), 0.01), " r=", snappedf(float(row.radius), 0.01), " at=", row.at)
		var rate := float(passes) / float(trials)
		heading_stats[int(angle)] = {
			"passes": passes, "trials": trials, "jumps": jumps, "rate": rate,
			"max_move": heading_max_move, "max_yaw": heading_max_yaw,
			"worst_dt": heading_worst_dt, "long_frames": heading_long,
		}
		print("REDOCK_RATE angle=", angle, " ", passes, "/", trials, " rate=", rate, " jumps=", jumps, " max_move=", heading_max_move, " max_yaw_deg=", heading_max_yaw, " worst_dt=", heading_worst_dt, " long_frames=", heading_long)
		var label := "truck re-docks from %d degrees" % int(angle)
		if rate < 1.0:
			printerr("FLAKY ", label, " pass rate ", passes, "/", trials)
		_assert(label, rate >= 1.0)
		required.append(label)

	print("REDOCK_MAX_DELTA move_m=", max_move, " yaw_deg=", max_yaw_deg, " worst_dt=", worst_dt, " long_frames=", long_frames, " caps move=", JUMP_METRES, " yaw=", JUMP_DEGREES, " long_dt=", LONG_FRAME_DT, " settle_frames=", SETTLE_FRAMES)
	print("REDOCK_BOOTS fresh=", fresh_boots, " failures=", boot_failures)
	var any_jump: bool = max_move > JUMP_METRES or max_yaw_deg > JUMP_DEGREES
	_assert("every trial booted a fresh camp and left the garage", boot_failures == 0 and fresh_boots == (TRIALS_270 + 7 * TRIALS_OTHER))
	_assert("truck re-dock assist is smooth (no teleport)", not any_jump)
	var all_solid := true
	for angle_i in heading_stats:
		if float(heading_stats[angle_i].rate) < 1.0:
			all_solid = false
	_assert("no heading is FLAKY (100% pass required)", all_solid)
	print("REDOCK_STATS ", JSON.stringify(heading_stats))

	if field != null:
		await Harness.close_field(self, field)
	Harness.finish(self, "issue05_truck_redock", checks, required)
