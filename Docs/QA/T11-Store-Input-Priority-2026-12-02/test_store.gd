extends Control
var panel := Panel.new()
var launcher := Button.new()
var confirm_box := Control.new()
var close_button := Button.new()
var confirm_button := Button.new()
var cancel_button := Button.new()
var restore_button := Button.new()
var pending_id := ""
var finger := -2
var rows := {}
func _ready() -> void:
	add_child(panel)
	add_child(launcher)
	panel.add_child(confirm_box)
	panel.add_child(close_button)
	panel.add_child(confirm_button)
	panel.add_child(cancel_button)
	panel.add_child(restore_button)
	panel.hide()
	launcher.position = Vector2(20, 30)
	launcher.size = Vector2(100, 64)
func _update_rows() -> void: pass
func _layout_panel() -> void: pass
func confirm_buy() -> void: pass
func cancel_buy() -> void: pass
func restore_purchases() -> void: pass
func _on_row_action(_id: String) -> void: pass

func handle(event: InputEvent) -> bool:
	if not is_inside_tree():
		return false
	if event is InputEventKey and event.pressed and not event.echo and panel.visible:
		if event.keycode in [KEY_ESCAPE, KEY_BACK]:
			close_store()
			return true
	if not (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventScreenDrag):
		return panel.visible
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return panel.visible
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		return panel.visible
	var idx := int(event.index) if event is InputEventScreenTouch or event is InputEventScreenDrag else -1
	if finger == idx:
		if not event is InputEventScreenDrag and not event.pressed:
			finger = -2
		return true
	if event is InputEventScreenDrag or not event.pressed or finger != -2:
		return panel.visible
	var point: Vector2 = event.position
	if panel.visible:
		finger = idx
		if _hit(close_button, point):
			close_store()
		elif confirm_box.visible and _hit(confirm_button, point):
			confirm_buy()
		elif confirm_box.visible and _hit(cancel_button, point):
			cancel_buy()
		elif _hit(restore_button, point):
			restore_purchases()
		else:
			for id in rows:
				var action: Button = rows[id].action
				if _hit(action, point):
					_on_row_action(String(id))
					break
		return true
	if launcher.visible and _hit(launcher, point):
		finger = idx
		open_store()
		return true
	return false

func _hit(control: Control, point: Vector2) -> bool:
	return is_instance_valid(control) and control.visible and control.get_global_rect().has_point(point)

func open_store() -> void:
	if not launcher.visible:
		return
	pending_id = ""
	confirm_box.hide()
	panel.show()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_filter = Control.MOUSE_FILTER_STOP
	_update_rows()
	_layout_panel()

func close_store() -> void:
	pending_id = ""
	confirm_box.hide()
	panel.hide()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
