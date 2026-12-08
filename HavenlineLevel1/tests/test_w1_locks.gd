extends SceneTree
const Pressure := preload("res://field_camp_pressure.gd")
const Orbit = preload("res://weapon_orbit.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	var locks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/data/locks.json"))
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://layout.json"))
	check(locks == {"storehouse_door_m":2.12,"actor_height_m":1.90,"survivor_height_m":1.90,"tool_scale":0.50,"tool_length_m":0.95}, "Authored physical locks")
	check(is_equal_approx(layout.actor_height,locks.actor_height_m), "C1 swap sets the live actor height to 1.90 m")
	check(is_equal_approx(Orbit.TOOL_SCALE,locks.tool_scale), "C1 swap uses the uniform visual orbit tool scale")
	var active_kit := FileAccess.get_file_as_string("res://character_kit.gd")
	check(active_kit.contains("var scale := 0.95 / 0.70") and active_kit.contains("tool.scale = Vector3.ONE * scale"), "Active two-palm equipped length must remain 0.95 m")
	print("Live actor height and uniform orbit scale checked. Handheld tool length is 0.95 m.")
	print("The 2.12 m storehouse doorway is a separate asset verification item.")
	check_pressure()
	quit(int(failures != 0))

func check_pressure() -> void:
	for row in [[10, 1, 10], [20, 1, 14], [30, 2, 24], [40, 3, 34], [50, 4, 44]]:
		check(Pressure.pacing_level(row[0], row[1]) == row[2], "Tower tier pacing cap %s" % [row])
	check(Pressure.tower_stats(1, 9).radius_m == 13.0 and Pressure.tower_stats(1, 10).radius_m == 13.5,
		"L10 extends the T1 tower radius by 0.5 m")
	var tower := {"position": Vector3(8.1, 0, -2.4), "radius": 13.0}
	var east := {"id": "gate-east", "side": "east", "position": Vector3(5, 0, 0), "normal": Vector2.RIGHT}
	var south := {"id": "gate-south", "side": "south", "position": Vector3(0, 0, 4), "normal": Vector2.DOWN}
	check(absf(Pressure.coverage(east.position, [tower]) - 9.08) < .05, "East surge target coverage")
	check(absf(Pressure.coverage(south.position, [tower]) - 2.70) < .05, "South surge target coverage")
	check(Pressure.best_target([south, east], [tower]) == east.id, "Surge chooses the best-covered target")
	check(Pressure.target_distance(Vector3.ZERO, Vector3(0, 5, 12), 169.0) == 169.0, "The 3D radius includes the boundary")
	check(Pressure.target_distance(Vector3.ZERO, Vector3(0, 5.1, 12), 169.0) == INF, "Height counts against tower radius")
	var rng := RandomNumberGenerator.new()
	rng.seed = 30841
	var schedule := Pressure.new(rng)
	var reject := func(_at: Vector3, _site: Dictionary) -> bool: return false
	schedule.advance(20.0, 1, 1, [east, south], [tower], reject, {})
	schedule.advance(20.0, 2, 0, [east, south], [tower], reject, {})
	check(not schedule.armed, "L1 and camps without a tower do not arm pressure")
	schedule.advance(20.0, 2, 1, [east, south], [tower], reject, {})
	check(schedule.armed and schedule.rhythm_s == .25, "Opening starts with the calm rhythm and clamps tick length")
	var attempts: Array[Vector3] = []
	var reject_and_record := func(at: Vector3, _site: Dictionary) -> bool:
		attempts.append(at)
		return false
	schedule.group_s = 0.0
	schedule.advance(.25, 2, 1, [east], [tower], reject_and_record, {})
	check(attempts.size() == 6 and schedule.group.delay == 2.0, "Blocked arcs use one six-sample batch and defer two seconds")
	for point in attempts:
		var offset: Vector3 = point - east.position
		check(offset.length() >= 22.0 and offset.length() <= 28.0 and offset.x > 0.0, "Placement stays in the outward ring")
