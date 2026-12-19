extends Node
## The field disables touch-to-mouse conversion. Own a single gesture in the
## embedded popup and activate only the same enabled button on release.
var list: ScrollContainer
var pointer := -1
var origin := Vector2.ZERO
var offset := 0
var scrolling := false
var target: Button

func bind(view: ScrollContainer) -> void:
	list = view
	pointer = -1
	target = null

func hit(point: Vector2) -> Button:
	for button: Button in get_parent().find_children("*", "Button", true, false):
		if button.disabled or not button.is_visible_in_tree(): continue
		if list.is_ancestor_of(button) and not list.get_global_rect().has_point(point): continue
		if button.get_global_rect().has_point(point): return button
	return null

func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag): return
	if not get_parent().visible or not is_instance_valid(list): return
	get_viewport().set_input_as_handled()
	if event is InputEventScreenTouch and event.pressed:
		if pointer != -1: return
		pointer = event.index
		origin = event.position
		offset = list.scroll_vertical
		target = hit(origin)
		scrolling = false
		return
	if pointer < 0 or event.index != pointer: return
	var delta: Vector2 = event.position - origin
	if delta.length() > get_parent().touch * 0.14: scrolling = true
	if scrolling and list.get_global_rect().has_point(origin):
		list.scroll_vertical = offset - roundi(delta.y)
	if event is InputEventScreenTouch:
		var button := target
		target = null
		pointer = -1
		if scrolling or event.canceled or not is_instance_valid(button): return
		if button == hit(event.position):
			button.grab_focus()
			button.pressed.emit()
