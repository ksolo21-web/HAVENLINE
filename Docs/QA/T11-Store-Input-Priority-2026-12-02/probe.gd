extends SceneTree
const Store = preload("res://test_store.gd")
var host := Node2D.new()
var hud := Control.new()
var store := Store.new()
var field_ready := true
class Camp:
	var active := false
	var events := 0
	func handle_input(_event: InputEvent) -> void:
		events += 1
var camp_layout := Camp.new()
var assertions := 0
var failures := 0
func _initialize() -> void:
	run.call_deferred()
func store_first(event: InputEvent) -> void:
	if store and store.handle(event):
		host.get_viewport().set_input_as_handled()
		return
	if field_ready and camp_layout.active:
		camp_layout.handle_input(event)
		host.get_viewport().set_input_as_handled()
		return
func camp_first(event: InputEvent) -> void:
	if field_ready and camp_layout.active:
		camp_layout.handle_input(event)
		host.get_viewport().set_input_as_handled()
		return
	if store and store.handle(event):
		host.get_viewport().set_input_as_handled()
		return
func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error(label)
func input_at(mouse: bool, pressed: bool, point: Vector2) -> InputEvent:
	if mouse:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		return event
	var event := InputEventScreenTouch.new()
	event.index = 7
	event.position = point
	event.pressed = pressed
	return event
func run() -> void:
	root.add_child(host)
	host.add_child(hud)
	hud.add_child(store)
	for mouse: bool in [false, true]:
		var point: Vector2 = store.launcher.get_global_rect().get_center()
		var down := input_at(mouse, true, point)
		var up := input_at(mouse, false, point)
		camp_layout.active = true
		hud.hide()
		check(store.launcher.visible and not store.launcher.is_visible_in_tree(), "hidden inherited but locally visible launcher")
		var before: int = camp_layout.events
		store_first(down)
		check(store.panel.visible and camp_layout.events == before, "store-first lets a stale hit intercept the active modal")
		store_first(up)
		store.close_store()
		check(store.finger == -2, "store reset after control group")
		var start: int = camp_layout.events
		camp_first(down)
		check(not store.panel.visible and camp_layout.events == start + 1 and store.finger == -2, "camp first gets the active modal press")
		camp_first(up)
		check(not store.panel.visible and camp_layout.events == start + 2, "camp first gets release")
		camp_layout.active = false
		hud.show()
		camp_first(up)
		check(not store.panel.visible, "old release cannot open the store after closing camp")
		camp_first(down)
		check(store.panel.is_visible_in_tree(), "fresh normal press can open store after camp closes")
		camp_first(up)
		store.close_store()
	print(JSON.stringify({"assertions":assertions, "failures":failures}))
	quit(0 if failures == 0 else 1)
