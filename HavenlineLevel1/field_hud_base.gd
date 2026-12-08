extends Control
## Visual-only canvas rail. All button intent stays with the field input controller.
const MARGIN := 22.0
const INSET := 18.0
const GUTTER := 12.0
const ACTION_HEIGHT := 96.0

var stock: Label
var prompt: Label
var gate: Button
var tree: Button
var plate: Panel
var save_banner: Panel
var save_message: Label
var save_retry: Button

signal save_retry_requested


func _ready() -> void:
	name = "OpeningResponsiveHUD"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate = Panel.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", _plate_style(Color("#14283c"), Color("#5781a0")))
	add_child(plate)
	stock = _text_line(36, Color("#fff3d2"))
	prompt = _text_line(32, Color("#e7f3ff"))
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gate = _button()
	tree = _button()
	reflow()

func set_save_error(message: String) -> void:
	if message.is_empty():
		if save_banner: save_banner.hide()
		return
	if not save_banner:
		save_banner = Panel.new()
		save_banner.name = "SaveErrorBanner"
		save_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		save_banner.add_theme_stylebox_override("panel", _plate_style(Color("#482634"), Color("#efad91")))
		add_child(save_banner)
		save_message = Label.new()
		save_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
		save_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		save_message.add_theme_font_size_override("font_size", 17)
		save_message.accessibility_live = AccessibilityServer.LIVE_ASSERTIVE
		save_banner.add_child(save_message)
		save_retry = Button.new()
		save_retry.name = "RetrySave"
		save_retry.text = "Retry"
		save_retry.pressed.connect(func(): save_retry_requested.emit())
		save_banner.add_child(save_retry)
		get_viewport().size_changed.connect(_place_save_banner)
	save_message.text = message + " Progress isn’t being saved."
	save_banner.show()
	_place_save_banner()

func _save_banner_bounds() -> Rect2:
	return get_viewport_rect().grow(-MARGIN)

func _place_save_banner() -> void:
	if not save_banner or not save_banner.visible: return
	var bounds := _save_banner_bounds()
	var width := minf(480.0, bounds.size.x)
	const BUTTON_WIDTH := 74.0
	const PADDING := 10.0
	save_message.position = Vector2(PADDING, PADDING)
	save_message.size = Vector2(maxf(1.0, width - BUTTON_WIDTH - 3.0 * PADDING), 0.0)
	var height := maxf(save_message.size.y, 48.0) + 2.0 * PADDING
	save_retry.size = Vector2(BUTTON_WIDTH, 48)
	save_retry.position = Vector2(width - BUTTON_WIDTH - PADDING, (height - 48.0) * 0.5)
	save_banner.position = Vector2(bounds.get_center().x - width * 0.5, bounds.end.y - height)
	save_banner.size = Vector2(width, height)

func _plate_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.content_margin_left = INSET
	style.content_margin_right = INSET
	return style

func _text_line(font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	add_child(label)
	return label

func _button() -> Button:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	button.add_theme_font_size_override("font_size", 33)
	button.add_theme_color_override("font_color", Color("#fff8e9"))
	button.add_theme_stylebox_override("normal", _plate_style(Color("#264662"), Color("#86b5cc")))
	add_child(button)
	button.hide()
	return button

func show_status(wood: int, message: String) -> void:
	stock.text = "Wood: %d" % wood
	prompt.text = message
	reflow()

func reflow() -> void:
	# Visible rect is expressed in the same logical canvas as the field input controller.
	# Keep the status rail and both action slots inside the viewport with a
	# permanent gutter. Reserving action slots avoids moving a held target.
	var viewport_size := get_viewport_rect().size
	var rail_width := minf(880.0, maxf(1.0, viewport_size.x - 2.0 * MARGIN))
	var content_width := maxf(1.0, rail_width - 2.0 * INSET)
	plate.position = Vector2(MARGIN, MARGIN)
	stock.position = Vector2(MARGIN + INSET, MARGIN + INSET)
	stock.size = Vector2(content_width, 46.0)
	prompt.position = Vector2(MARGIN + INSET, stock.position.y + stock.size.y + 4.0)
	prompt.size = Vector2(content_width, 0.0)
	prompt.size.y = maxf(43.0, prompt.get_minimum_size().y)
	plate.size = Vector2(rail_width, prompt.position.y + prompt.size.y + INSET - MARGIN)
	var action_top := MARGIN + plate.size.y + GUTTER
	gate.position = Vector2(MARGIN, action_top)
	gate.size = Vector2(rail_width, ACTION_HEIGHT)
	tree.position = Vector2(MARGIN, action_top + gate.size.y + GUTTER)
	tree.size = Vector2(rail_width, ACTION_HEIGHT)
