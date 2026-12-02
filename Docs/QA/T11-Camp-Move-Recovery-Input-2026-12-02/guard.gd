extends Control
signal layout_changed
const COUNTER := "north_counter"
var world := {"persist_blocked":false, "reset_time":0.0, "camp_active":true, "persist_error":"","opening_hud":{"camp_dock":true}}
var ghost := Node3D.new()
var overlay := TestOverlay.new()
class TestOverlay:
	var place := Button.new()
	var done := Button.new()
	var back := Button.new()
	func sync() -> void: pass
var position_done := Vector2(4,2)
var saves := 0
var active := true
var keyboard_layout := false
var chosen := "camp_cooker"
var preview_set := true
var candidate := Vector2(4.5,2.5)
var candidate_reason := ""
var pointer := -2
var dragging := false
var on_button := false
var pending_place := false
var start_pointer := Vector2.ZERO
func _ready() -> void:
	add_child(ghost)
	add_child(overlay.place)
	add_child(overlay.done)
	add_child(overlay.back)
	overlay.place.position = Vector2(30,110)
	overlay.place.size = Vector2(100,38)
	overlay.done.position = Vector2(250,5)
	overlay.back.position = Vector2(250,200)
func _release_test_controls() -> void: pass
func close() -> void: active = false
func open() -> void: active = true
func _cycle_building(_forward: bool) -> void: pass
func _preview_position(_at: Vector2) -> void: pass
func _update_ghost() -> void: pass
func preview(_at: Vector2) -> void: pass
func select(_at: Vector2) -> void: pass
func center(_id: String) -> Vector2: return position_done
func owned(_id: String) -> bool: return true
func reason(_id: String,_at: Vector2) -> String: return ""
func _snap(_id: String,at: Vector2) -> Vector2: return at
func _apply(_id: String,at: Vector2) -> void: position_done = at
func _invalidate_routes() -> void: pass
func stash() -> void: saves += 1
func fatal(guarded: bool) -> void:
	world.reset_time = 1.05
	if guarded: interrupt_gesture() # mirrors proposed _player_hit hook after reset_time is set

func confirm() -> void:
	if not preview_set or not candidate_reason.is_empty(): return
	if not relocate(chosen,candidate):
		candidate_reason = world.persist_error if world.persist_blocked else reason(chosen,candidate)
		overlay.sync()
		return
	chosen=""
	ghost.hide()
	preview_set=false
	candidate_reason=""
	overlay.sync()

func cancel_gesture() -> void:
	pointer=-2
	dragging=false
	on_button=false
	pending_place=false

func interrupt_gesture() -> void:
	cancel_gesture()
	if not active or not preview_set: return
	preview_set=false
	candidate_reason=""
	if not chosen.is_empty(): candidate=center(chosen)
	_update_ghost()
	overlay.sync()

func handle_input(event:InputEvent) -> bool:
	if not overlay: return false
	if active and world.reset_time > 0.0: return true
	if event is InputEventKey and event.pressed:
		if active and event.physical_keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			if pointer==-2 and not chosen.is_empty():
				keyboard_layout=true
				var offset:Vector2 = {KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT,KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN}[event.physical_keycode]
				var at:=candidate if preview_set else center(chosen)
				var step:=.5 if chosen==COUNTER else .25
				_preview_position(at+offset*step)
			return true
		if not event.echo:
			if active and event.physical_keycode==KEY_ESCAPE:
				close()
				return true
			if active and event.physical_keycode==KEY_TAB:
				if pointer==-2:
					keyboard_layout=true
					_cycle_building(not event.shift_pressed)
				return true
			if active and event.physical_keycode==KEY_ENTER:
				if pointer==-2: confirm()
				return true
			if event.physical_keycode==KEY_L and world.camp_active:
				if active: close()
				else: open()
				return true
	if not active and world.opening_hud.camp_dock:return false
	if not (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventScreenDrag or event is InputEventMouseMotion): return active
	if event.device==InputEvent.DEVICE_ID_EMULATION: return active
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT: return active
	var idx:int = event.index if event is InputEventScreenTouch or event is InputEventScreenDrag else -1
	if event is InputEventScreenTouch and event.canceled:
		if idx==pointer: interrupt_gesture()
		return active
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if active and idx==pointer and not on_button and not chosen.is_empty() and event.position.distance_to(start_pointer)>12.:
			dragging=true
			preview(event.position)
		return active
	if not event.pressed:
		if idx!=pointer: return active
		if active and dragging and not on_button: preview(event.position)
		var place: bool = active and pending_place and overlay.place.visible and not overlay.place.disabled and overlay.place.get_global_rect().has_point(event.position)
		cancel_gesture()
		if place: confirm()
		return true
	if pointer!=-2: return active
	var point:Vector2 = event.position
	if not active:
		if not overlay.launcher.visible or not overlay.launcher.get_global_rect().has_point(point): return false
		open()
		pointer=idx
		on_button=true
		return true
	keyboard_layout=false
	pointer=idx
	start_pointer=point
	on_button=true
	if overlay.done.get_global_rect().has_point(point): close()
	elif overlay.place.visible and overlay.place.get_global_rect().has_point(point):
		pending_place=not overlay.place.disabled
	elif overlay.back.visible and overlay.back.get_global_rect().has_point(point):
		chosen=""
		ghost.hide()
		preview_set=false
		candidate_reason=""
		overlay.sync()
	else:
		on_button=false
		if chosen.is_empty(): select(point)
		else: preview(point)
	return true

func relocate(id:String, at:Vector2) -> bool:
	if world.reset_time > 0.0 or world.persist_blocked or not owned(id) or not at.is_finite(): return false
	var dest := _snap(id,at)
	if not reason(id,dest).is_empty(): return false
	var before := center(id)
	if before.is_equal_approx(dest): return true
	_apply(id,dest)
	stash()
	if world.persist_blocked:
		_apply(id,before)
		return false
	_invalidate_routes()
	layout_changed.emit()
	return true
