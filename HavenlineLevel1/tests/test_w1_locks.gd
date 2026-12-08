extends SceneTree
const Orbit = preload("res://weapon_orbit.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	var locks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/data/locks.json"))
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://layout.json"))
	check(locks == {"storehouse_door_m":2.12,"actor_height_m":1.90,"survivor_height_m":1.75,"tool_scale":0.50,"tool_length_m":0.95}, "Authored physical locks")
	check(is_equal_approx(layout.actor_height,locks.actor_height_m), "C1 swap sets the live actor height to 1.90 m")
	check(is_equal_approx(Orbit.TOOL_SCALE,locks.tool_scale), "C1 swap uses the uniform visual orbit tool scale")
	var active_kit := FileAccess.get_file_as_string("res://character_kit.gd")
	check(active_kit.contains("var scale := 0.95 / 0.70") and active_kit.contains("tool.scale = Vector3.ONE * scale"), "Active two-palm equipped length must remain 0.95 m")
	print("Live actor height and uniform orbit scale checked. Handheld tool length is 0.95 m.")
	print("The 2.12 m storehouse doorway is a separate asset verification item.")
	quit(int(failures != 0))
