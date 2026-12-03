extends Node
## Test fixture only. Observe actual viewport dispatch without consuming input.

var scene: Node
var clock: Callable
var recorded: Array[Dictionary] = []


func install(world: Node, phase_time: Callable) -> void:
	scene = world
	clock = phase_time
	name = "T09FixtureInputAudit"
	process_mode = Node.PROCESS_MODE_ALWAYS
	world.get_viewport().add_child(self)
	set_process_input(true)


func _input(event: InputEvent) -> void:
	if not is_instance_valid(scene) or not clock.is_valid():
		return
	var at: Dictionary = clock.call()
	var row := {
		"class": event.get_class(),
		"engine_physics_frame": Engine.get_physics_frames(),
		"native_process_frame": Engine.get_process_frames(),
		"local_tick": int(at.get("tick", -1)),
		"phase": String(at.get("phase", "")),
		"menu_before_dispatch": String(scene.opening_hud.camp_dock.tab),
	}
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		row.pointer = event.index
		row.position = [event.position.x, event.position.y]
		if event is InputEventScreenTouch:
			row.pressed = event.pressed
		else:
			row.displacement = [event.relative.x, event.relative.y]
	elif event is InputEventMouseButton:
		row.button = event.button_index
		row.pressed = event.pressed
		row.position = [event.position.x, event.position.y]
	elif event is InputEventKey:
		row.code = event.physical_keycode
		row.pressed = event.pressed
	recorded.append(row)


func write(path: String) -> void:
	var out := FileAccess.open(path, FileAccess.WRITE)
	assert(out, "Actual input report could not be written")
	out.store_string(JSON.stringify({"events": recorded}, "  "))
	out.close()
