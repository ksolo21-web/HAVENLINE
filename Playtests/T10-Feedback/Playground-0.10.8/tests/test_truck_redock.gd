extends SceneTree
## Warden issue 5 (0.10.8): the truck leaves the garage and re-docks from all
## 8 approach headings (every 45 degrees, 6 m from the door), and leaves again
## after every dock. Headings 135-225 start inside the fence, where the door
## cannot be reached by driving; steering toward the garage glides the truck
## into the bay (and the Park button does the same with no stick input).
## Self-contained boot (same steps as the official Crude-Oil truck suite).

const CAMP_CORE := ["center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat", "expansion_2"]
var field: Node3D
var camera: Camera3D
var truck
var origin := Vector2.ZERO
var touch_held := false
var last_input := Vector2.ZERO
var failures: Array[String] = []

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

func _initialize() -> void:
	if not preload("res://opening_save.gd").new().configure(OS.get_cmdline_user_args()):
		quit(4)
		return
	run.call_deferred()

func touch(pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = origin
	e.pressed = pressed
	root.push_input(e, true)

func steer(direction: Vector2) -> void:
	if direction.is_zero_approx():
		if touch_held:
			touch(false)
			touch_held = false
			last_input = Vector2.ZERO
		return
	if not touch_held:
		touch(true)
		touch_held = true
	if last_input.distance_to(direction) < .006: return
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = origin + direction * 82.
	e.relative = (direction - last_input) * 82.
	e.screen_relative = e.relative
	root.push_input(e, true)
	last_input = direction

func heading(direction: Vector3) -> Vector2:
	var right := camera.global_basis.x
	return Vector2(direction.dot(right), direction.dot(right.cross(Vector3.UP))).normalized()

func frames(count: int) -> void:
	for _i in count: await physics_frame

func key_mount() -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_T
	e.pressed = true
	root.push_input(e, true)
	await physics_frame
	e.pressed = false
	root.push_input(e, true)
	await physics_frame

func fund(id: String) -> bool:
	var book = field.inventory
	if not book.remaining(id): return book.complete(id)
	for kind in book.remaining(id):
		var due: int = book.remaining(id)[kind]
		if kind in book.KINDS:
			for index in due: book.collect("%s-%s-forge-%d" % [id, kind, index], kind)
		else:
			var raw := "wood" if kind == "planks" else "stone"
			book.settlement["processed_" + raw] += due
			for index in due: book.collected["%s-%s-forge-%d" % [id, kind, index]] = raw
			book.settlement.hand_products[kind] += due
		if not book.payment(id, kind, false, due): return false
	field._inventory_changed()
	field._finish_purchase(id)
	return book.complete(id)

func place(angle_deg: float, radius: float) -> void:
	var rad := deg_to_rad(angle_deg)
	var at: Vector3 = truck.garage.to_global(Vector3(sin(rad) * radius, 0, -cos(rad) * radius))
	at.y = truck.body.global_position.y
	truck.body.global_position = at
	var door: Vector3 = truck.garage.to_global(Vector3.ZERO)
	var toward := Vector3(door.x, at.y, door.z) - at
	if toward.length() > .01: truck.body.look_at(at + toward, Vector3.UP)
	truck.body.velocity = Vector3.ZERO
	truck.drive_speed = 0.
	camera.global_position = at + field.camera_follow_offset

func dock_by_stick() -> bool:
	var wish: Vector3 = truck.garage.to_global(Vector3(0, 0, .2)) - truck.body.global_position
	wish.y = 0
	steer(heading(wish.normalized()))
	for _i in 280:
		await physics_frame
		if truck.parked():
			steer(Vector2.ZERO)
			return true
	steer(Vector2.ZERO)
	await frames(12)
	return truck.parked()

func leave() -> bool:
	steer(heading(Vector3.BACK))
	await frames(100)
	steer(Vector2.ZERO)
	await frames(23)
	return truck.mounted and not truck.parked() and truck.body.position.z > 8. and not field.field_env.is_inside_camp(truck.body.position)

func run() -> void:
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene = field
	camera = field.camera
	truck = field.snow_truck
	origin = root.get_visible_rect().size * Vector2(.30, .72)
	await frames(6)
	for id in CAMP_CORE: fund(id)
	await frames(14)
	for id in ["camp_cooker", "meal_conveyor", "snow_garage", "snow_truck"]:
		check(fund(id), "setup " + id)
		await frames(4)
	check(truck.parked(), "truck starts parked in the bay")
	field.actor.global_position = truck.body.position + Vector3(0, 0, -1.9)
	await physics_frame
	await key_mount()
	check(truck.mounted, "truck mounts with T")
	check(await leave(), "truck leaves the garage to the outside")
	for step in 8:
		var angle := float(step * 45)
		place(angle, 6.)
		await frames(2)
		check(await dock_by_stick(), "re-docks from %d degrees (stick toward the door)" % int(angle))
		check(await leave(), "leaves the garage again after the %d degree dock" % int(angle))
	# Park button with no stick input, from inside the fence and from the apron.
	for angle in [180., 0.]:
		place(angle, 6.)
		await frames(2)
		truck.start_auto_park()
		var ok := false
		for _i in 280:
			await physics_frame
			if truck.parked():
				ok = true
				break
		check(ok, "Park button docks from %d degrees with no stick" % int(angle))
		check(await leave(), "leaves after the Park-button dock from %d degrees" % int(angle))
	field.set_physics_process(false)
	field.sound.stop_playback()
	for _i in 12:
		OS.delay_msec(20)
		await process_frame
	print("RESULT ", "PASS" if failures.is_empty() else "FAIL %s" % [failures])
	quit(0 if failures.is_empty() else 1)
