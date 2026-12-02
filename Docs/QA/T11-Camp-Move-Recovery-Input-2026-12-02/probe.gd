extends SceneTree
const Stock = preload("res://stock.gd")
const Guard = preload("res://guard.gd")
var asserts := 0
var failed := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	asserts += 1
	if not ok:
		failed += 1
		push_error(label)
func touch(point: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = 4
	e.position = point
	e.pressed = pressed
	return e
func enter() -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_ENTER
	e.pressed = true
	return e
func run() -> void:
	for guarded: bool in [false, true]:
		for mode: String in ["held release down", "held release recovered", "enter while down", "touch begun while down"]:
			var l = Guard.new() if guarded else Stock.new()
			root.add_child(l)
			var point: Vector2 = l.overlay.place.get_global_rect().get_center()
			if mode.begins_with("held"): l.handle_input(touch(point,true))
			l.fatal(guarded)
			if mode == "held release recovered": l.world.reset_time = 0.0
			if mode == "enter while down":
				l.handle_input(enter())
			elif mode == "touch begun while down":
				l.handle_input(touch(point,true))
				l.world.reset_time = 0.0
				l.handle_input(touch(point,false))
			else:
				l.handle_input(touch(point,false))
			check(l.saves == (0 if guarded else 1), mode)
			check(l.position_done == (Vector2(4,2) if guarded else Vector2(4.5,2.5)), mode + " position")
			l.world.reset_time = 0.0
			l.chosen = "camp_cooker"
			l.preview_set = true
			l.candidate = Vector2(5,2.75)
			l.handle_input(touch(point,true))
			l.handle_input(touch(point,false))
			check(l.saves == (1 if guarded else 2), mode + " fresh move after recovery")
			root.remove_child(l)
			l.free()
	print(JSON.stringify({"assertions":asserts,"failures":failed}))
	quit(0 if failed == 0 else 1)
