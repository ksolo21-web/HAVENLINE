extends PopupPanel

const Prefs = preload("res://settings/field_settings.gd")
const Aurora = preload("res://field_aurora.gd")
const Face = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
const LABELS := {"haptics":"Haptics", "contrast":"High contrast", "cues":"Colour-safe cues",
	"text":"Text size", "stick":"Stick sensitivity", "fps":"Frame limit"}

# The field disables mouse emulation on Android. Handle raw touches inside
# the popup viewport. Mouse, keyboard and controller use native GUI focus.
class TouchLayer extends Control:
	func _input(event: InputEvent) -> void:
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			get_viewport().set_input_as_handled()
			get_parent().handle_touch(event)

var dock
var mix
var colors: Dictionary
var touch: float
var layer := TouchLayer.new()
var box: Control
var options: ScrollContainer
var dragged_list: ScrollContainer
var scroll: ScrollContainer
var body: VBoxContainer
var confirm := false
var finger := -1
var pressed: Control
var origin: Vector2
var initial_scroll := 0
var scrolling := false
var adjusting := false

func open(host) -> void:
	dock = host
	mix = dock.world.sound
	dock.add_child(self)
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popup_hide.connect(_finish_gesture)
	popup_hide.connect(queue_free)
	dock.hud.get_viewport().size_changed.connect(draw_page, CONNECT_DEFERRED)
	popup(Rect2i(dock.hud.get_viewport_rect()))
	draw_page()

func _finish_gesture() -> void:
	if adjusting:
		mix.save_controls()
	adjusting = false
	scrolling = false
	pressed = null
	finger = -1

func _hit(point: Vector2) -> Control:
	for item in box.find_children("*", "Control", true, false):
		if not (item is Button or item is HSlider): continue
		if not item.is_visible_in_tree() or not item.get_global_rect().has_point(point): continue
		for list in [scroll, options]:
			if list.is_ancestor_of(item) and not list.get_global_rect().has_point(point): return null
		return item
	return null

func handle_touch(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		if finger != -1: return
		origin = event.position
		finger = event.index
		dragged_list = options if options.get_global_rect().has_point(origin) else scroll
		initial_scroll = dragged_list.scroll_vertical
		pressed = _hit(origin)
		return
	if finger == -1 or finger != event.index: return
	if event is InputEventScreenTouch and event.canceled:
		_finish_gesture()
		return
	var delta: Vector2 = event.position - origin
	var released := event is InputEventScreenTouch
	if not scrolling and not adjusting and delta.length() > touch * 0.12:
		if pressed is HSlider and absf(delta.x) > absf(delta.y):
			adjusting = true
		else:
			scrolling = true
	if scrolling:
		dragged_list.scroll_vertical = initial_scroll - roundi(delta.y)
	elif pressed is HSlider and (adjusting or released):
		var rect := pressed.get_global_rect()
		adjusting = true
		pressed.value = roundf(100.0 * clampf((event.position.x - rect.position.x) / rect.size.x, 0, 1))
	elif released and pressed is Button and _hit(event.position) == pressed:
		var target := pressed as Button
		_finish_gesture()
		target.grab_focus()
		target.pressed.emit()
		return
	if released: _finish_gesture()

func action(title: String, fn: Callable, primary := false) -> Button:
	var button := Button.new()
	button.name = title.get_slice("   ·", 0).validate_node_name()
	button.text = title
	button.set_meta(&"owns_font_scale", true)
	button.custom_minimum_size = Vector2.ONE * touch
	button.pressed.connect(fn)
	Aurora.button(button, colors, primary)
	return button

func _label(title: String) -> Label:
	var label := Label.new()
	label.set_meta(&"owns_font_scale", true)
	label.text = title
	label.add_theme_color_override("font_color", colors.ink)
	return label

func _section(parent: VBoxContainer, title: String) -> void:
	var label := _label(title)
	label.add_theme_color_override("font_color", colors.muted)
	label.add_theme_font_size_override("font_size", roundi(box.theme.default_font_size * 0.87))
	parent.add_child(label)

func _pane(area: Rect2, heading: String, can_close: bool) -> ScrollContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	box.add_child(column)
	column.position = area.position
	column.size = area.size
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := _label(heading)
	title.add_theme_font_size_override("font_size", roundi(box.theme.default_font_size * 1.20))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.y = touch
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(title)
	if can_close: header.add_child(action("Close", hide))
	var list := ScrollContainer.new()
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.follow_focus = true
	var rail := list.get_v_scroll_bar()
	var track := Aurora.face(colors.solid, colors.solid, 5)
	var thumb := Aurora.face(colors.track, colors.track, 5)
	for style in [track, thumb]:
		style.content_margin_left = 5
		style.content_margin_right = 5
	rail.add_theme_stylebox_override("scroll", track)
	rail.add_theme_stylebox_override("grabber", thumb)
	column.add_child(list)
	var rows := VBoxContainer.new()
	rows.name = "SettingsRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 10)
	list.add_child(rows)
	return list

func draw_page() -> void:
	if not visible or is_queued_for_deletion(): return
	_finish_gesture()
	var offset := scroll.scroll_vertical if scroll else 0
	var other_offset := options.scroll_vertical if options else 0
	var focus := gui_get_focus_owner()
	var focus_name := str(focus.name) if focus else ""
	if box:
		layer.remove_child(box)
		box.queue_free()
	size = Vector2i(dock.hud.get_viewport_rect().size)
	position = Vector2i.ZERO
	colors = dock.hud.aurora
	touch = ceilf(dock.hud.min_touch_canvas())
	var safe: Rect2 = dock.hud.dock_pane(dock.hud._safe_rect())
	var left: Rect2 = dock.hud.hud_pane(safe, false).grow(-10)
	var right: Rect2 = dock.hud.hud_pane(safe, true).grow(-10)
	var split := left != right and not confirm
	var paper := Aurora.face(colors.solid, colors.solid, 0)
	paper.set_content_margin_all(0)
	add_theme_stylebox_override("panel", paper)
	box = Control.new()
	box.theme = Theme.new()
	box.theme.default_font = Face
	var nominal := minf(minf(left.size.x, right.size.x) / 21, touch * 0.36)
	box.theme.default_font_size = roundi(nominal * dock.hud.applied_font_scale)
	layer.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll = _pane(left, "Sound" if split else "Sound & accessibility", not split)
	body = scroll.get_node("SettingsRows")
	options = _pane(right, "Accessibility", true) if split else scroll
	if confirm:
		var question := _label("Reset sound and device settings to defaults?")
		question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(question)
		body.add_child(action("Reset", reset, true))
		var cancel := action("Cancel", ask.bind(false))
		body.add_child(cancel)
		cancel.grab_focus()
		return
	if not split: _section(body, "SOUND")
	for key in ["music", "ambience", "sfx"]:
		slider(key, "Effects" if key == "sfx" else key.capitalize())
	body.add_child(action("Mute all   ·   " + ("On" if mix._muted else "Off"), mute))
	var rows: VBoxContainer = options.get_node("SettingsRows")
	_section(rows, "ON THIS DEVICE")
	for key in LABELS:
		rows.add_child(action(LABELS[key] + "   ·   " + Prefs.values[key], cycle.bind(key)))
	rows.add_child(action("Reset to defaults", ask.bind(true)))
	scroll.set_deferred("scroll_vertical", offset)
	if split: options.set_deferred("scroll_vertical", other_offset)
	if focus_name:
		if focus_name in ["Reset", "Cancel"]: focus_name = "Reset to defaults"
		var next := box.find_child(focus_name, true, false) as Control
		if next: next.grab_focus()

func slider(key: String, title: String) -> void:
	var group := VBoxContainer.new()
	body.add_child(group)
	var row := HBoxContainer.new()
	group.add_child(row)
	var label := _label(title)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var bar := HSlider.new()
	bar.name = key
	bar.accessibility_name = title
	bar.custom_minimum_size = Vector2.ONE * touch
	bar.value = roundf(mix._levels[key] * 100)
	bar.scrollable = false
	var percentage := _label("%d%%" % bar.value)
	row.add_child(percentage)
	for part in ["slider", "grabber_area", "grabber_area_highlight"]:
		var fill: Color = colors.track if part == "slider" else colors.accent
		var skin := Aurora.face(fill, colors.edge, 8)
		skin.content_margin_top = touch * 0.12
		skin.content_margin_bottom = touch * 0.12
		bar.add_theme_stylebox_override(part, skin)
	for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
		bar.add_theme_icon_override(icon, ImageTexture.new())
	bar.add_theme_stylebox_override("focus", Aurora.face(Color.TRANSPARENT, colors.edge, 10))
	# A high-contrast handle stays fully inside the track at both endpoints.
	var handle := Panel.new()
	handle.name = "Handle"
	handle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := Aurora.face(colors.ink, colors.solid, 8)
	face.set_border_width_all(3)
	face.set_content_margin_all(0)
	handle.add_theme_stylebox_override("panel", face)
	bar.add_child(handle)
	var place := func():
		var width := ceilf(touch * 0.22)
		handle.size = Vector2(width, ceilf(touch * 0.55))
		handle.position = Vector2(roundf((bar.size.x - width) * bar.ratio), roundf((bar.size.y - handle.size.y) / 2.0))
	bar.resized.connect(place)
	bar.drag_started.connect(func(): adjusting = true)
	bar.drag_ended.connect(func(_changed): _finish_gesture())
	bar.value_changed.connect(func(value):
		place.call()
		var levels: Dictionary = mix._levels.duplicate()
		levels[key] = value / 100.
		mix.set_mix_levels(levels.music, levels.ambience, levels.sfx, not adjusting)
		percentage.text = "%d%%" % value)
	group.add_child(bar)

func mute() -> void:
	mix.set_muted(not mix._muted)
	draw_page()

func ask(value: bool) -> void:
	confirm = value
	draw_page()

func cycle(key: String) -> void:
	var choices: Array = Prefs.CHOICES[key]
	Prefs.values[key] = choices[(choices.find(Prefs.values[key]) + 1) % choices.size()]
	apply(key)

func reset() -> void:
	for key in Prefs.CHOICES: Prefs.values[key] = Prefs.CHOICES[key][0]
	mix.set_mix_levels(1., 1., 1., false)
	mix.set_muted(false)
	confirm = false
	apply()

func apply(key := "") -> void:
	if Prefs.save() != OK: push_warning("Device settings could not be saved")
	if key in ["", "fps"]: Prefs.cap()
	if key in ["", "contrast"]: dock.hud.apply_aurora(dock.world.access.appearance)
	if key in ["", "cues"]:
		dock.hud.refresh_health_cue()
		dock.hud.reflow()
	if key in ["", "text"]: dock.hud.apply_display_fonts()
	draw_page()
