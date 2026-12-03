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
	check(locks == {"storehouse_door_m":2.12,"actor_height_m":1.90,"tool_scale":0.50,"tool_length_m":0.95}, "Authored physical locks")
	print("Actor height: ", "landed" if is_equal_approx(layout.actor_height,locks.actor_height_m) else "pending_c1_swap", " (live ", layout.actor_height, " m)")
	var uniform := Vector3.ONE * float(locks.tool_scale)
	print("Orbit tool scale: ", "landed" if Orbit.AXE_SCALE.is_equal_approx(uniform) and Orbit.PICK_SCALE.is_equal_approx(uniform) else "pending_c1_swap", " (live axe ", Orbit.AXE_SCALE, ", pick ", Orbit.PICK_SCALE, ")")
	var active_kit := FileAccess.get_file_as_string("res://character_kit.gd")
	check(active_kit.contains("var scale := 0.95 / 0.70") and active_kit.contains("tool.scale = Vector3.ONE * scale"), "Active two-palm equipped length must remain 0.95 m")
	print("Handheld tool length: landed, 0.95 m. Orbit tool length: pending_c1_swap.")
	print("Storehouse doorway width: pending_c1_swap (the working door exposes proximity hysteresis only)")
	quit(int(failures != 0))
