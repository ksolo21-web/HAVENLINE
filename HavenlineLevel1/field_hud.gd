extends "res://field_orbit_hud.gd"

signal layout_finished

const Ledger = preload("res://field_inventory.gd")
const FACE = preload("res://assets/field_ui/c1_coatA190_portrait.png")
const PORTRAITS = {
	1: FACE, 
	2: preload("res://assets/field_ui/camp_portrait_c2.png"), 
	3: preload("res://assets/field_ui/camp_portrait_c3.png"), 
	4: preload("res://assets/field_ui/camp_portrait_c4.png"), 
	5: preload("res://assets/t06/midnight-man-portrait.png"), 
	6: preload("res://assets/t06/briar-vale-portrait.png"), 
}
const FRAME = preload("res://assets/field_ui/portrait_medallion.gdshader")
const TYPE = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
const MATERIAL_ICONS: = {
	"crude_oil": preload("res://assets/fuel_salvage/fuel_icon.svg"),
	"fuel": preload("res://assets/fuel_salvage/fuel_icon.svg"), 
	"wood": preload("res://assets/field_ui/wood.png"), 
	"stone": preload("res://assets/field_ui/stone.png"), 
	"meat": preload("res://assets/field_ui/meat.png"), 
	"coal": preload("res://assets/field_ui/coal.png"), 
	"slate": preload("res://assets/field_ui/slate.png"), 
	"metal": preload("res://assets/field_ui/metal.png"), 
}
const NAVY: = Color("#15314a")
const HEALTH_CUE_INSET := 10.0
const ICE: = Color("#7396a9")
const AMBER: = Color("#ffcb76")
const WHITE: = Color("#f5f6ed")
const RUBY: = Color("#ff6c59")
const HEALTH: = Color("#69db96")

const ObjectiveTicket = preload("res://field_hud_objective.gd")
const Aurora = preload("res://field_aurora.gd")
const MovementStick = preload("res://field_thumbstick.gd")
const PAPER: = Color("#fbf1e8")
const INK: = Color("#142236")
const OCHRE: = Color("#a15d22")

class DisplayMark extends Control:
	const GEAR = preload("res://assets/field_ui/modern/gear.png")
	func _draw() -> void :
		draw_texture_rect(GEAR, Rect2(Vector2.ZERO, size), false)

class Supply extends Control:
	var art: TextureRect
	var amount: Label
	func install(icon: TextureRect, label: Label) -> void :
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		art = icon
		amount = label
		add_child(art)
		add_child(amount)
		resized.connect(arrange)
		measure()
	func measure() -> void :
		custom_minimum_size = Vector2(ceilf(amount.get_minimum_size().x) + 69, 55)
		arrange()
	func arrange() -> void :
		art.position = Vector2(5, 3)
		art.size = Vector2(41, 47)
		amount.position = Vector2(54, 3)
		amount.size = Vector2(maxf(1.0, size.x - 58), 44)
		queue_redraw()
	func _draw() -> void :
		if get_index() > 0: draw_line(Vector2(0, 12), Vector2(0, size.y - 12), Color("#d0c5c2"), 1.1, true)

var portrait: = TextureRect.new()
var camp_dock = preload("res://field_camp_dock.gd").new()
var chapter_detail: = Label.new()
var pack_notice: Label
var health_cue: Label
var objective_caption: = Label.new()
var accent: = ColorRect.new()
var rail_backs: Array[Panel] = []
var overflow: = Label.new()
var counts_area: = Rect2()
var group_rule: = ColorRect.new()
var objective: = Panel.new()
var ticket: = ObjectiveTicket.new()
var tutorial_prompt := Label.new()
var objective_activity := Label.new()
var tutorial_skip := Button.new()
var thumbstick: = MovementStick.new()
var row: HBoxContainer
var mineral_row: HBoxContainer
var numbers: = {}
var cells: = {}
var pulses: = {}
var health_bar: = ProgressBar.new()
var health_trail: = ProgressBar.new()
var level_continue: Button
var level_continue_offline: Button
var level_complete_panel: Panel
var level_complete_compact := false
var complete_caption: Label
var complete_teaser: Label
var complete_rewards: Label
var complete_reward_copy := ""
var complete_test_label: Label
var chapter: Label
const GOODS = {"cash": 8, "planks": 9, "blocks": 10, "meals": 11}
var stock_row: HBoxContainer
var outputs: = {}
var objective_icons: = MATERIAL_ICONS.duplicate()
var display_goods: = {}
var operation: = ProgressBar.new()
var payment_track: = ProgressBar.new()
var health_text: Label
var damage_text: Label
var threat_text: Label
var health_fill: = StyleBoxFlat.new()
var threat_chip: = Panel.new()
var nearby_face: StyleBoxFlat
var attack_face: StyleBoxFlat
var quality_help: = Label.new()
var quality_fade: Tween
var quality_initialized: = false
var graphics_profile: = ""
var health_tween: Tween
var hit_tween: Tween
var shown_hp: = -1
var hp_capacity: = -1
var nearby_threat: = false
var objective_message: = ""
var objective_offer := ""
var objective_home := Rect2()
enum TutorialSkip { BESIDE_HINT, BESIDE_CAPTION, BELOW_CAPTION }
var objective_skip_layout := TutorialSkip.BESIDE_HINT
var counter_camera_focus := false
var counter_objective_relocated := false
var shown_balances: Array[int] = []
var shown_level: = -1
var quality: Button
var display_mark: = DisplayMark.new()
var reduced_motion: = false
var event_caption: Label
var caption_timer: Tween
var caption_in_header: = false
var arrival_timer: Tween
var recent_pickups: Dictionary = {}
var last_pickup_tick: = -1000
var aurora: Dictionary = Aurora.LIGHT
var focus_before_map: = {}

func set_map_focus(active: bool) -> void :
	if active:
		var map_node: Node = get_node("WorldMap")
		for node in find_children("*", "BaseButton", true, false):
			if not map_node.is_ancestor_of(node):
				focus_before_map[node] = node.focus_mode
				node.focus_mode = Control.FOCUS_NONE
	else:
		for node in focus_before_map:
			if is_instance_valid(node): node.focus_mode = focus_before_map[node]
		focus_before_map.clear()

func apply_aurora(mode: String) -> void :
	aurora = Aurora.palette(mode)
	for panel in [plate, objective] + rail_backs:
		panel.add_theme_stylebox_override("panel", _skin(aurora.panel, aurora.edge, 14))
	for label in [chapter, health_text, prompt, overflow] + numbers.values() + outputs.values():
		label.add_theme_color_override("font_color", aurora.ink)
	for label in [chapter_detail, objective_caption]:
		label.add_theme_color_override("font_color", aurora.muted)
	tutorial_prompt.add_theme_color_override("font_color", aurora.ink)
	objective_activity.add_theme_color_override("font_color", aurora.ink)
	Aurora.button(tutorial_skip, aurora)
	accent.color = aurora.accent
	group_rule.color = aurora.edge
	ticket.ink = aurora.ink
	ticket.secondary_ink = aurora.muted
	ticket.divider = aurora.edge
	ticket.queue_redraw()
	thumbstick.queue_redraw()
	health_fill.bg_color = RUBY if shown_hp * 3 <= hp_capacity else aurora.health
	health_trail.add_theme_stylebox_override("background", _skin(aurora.track, aurora.track, 4, false))
	if quality:
		for state: String in ["normal", "pressed", "hover", "hover_pressed"]:
			var skin: = quality.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			skin.bg_color = aurora.panel
			skin.border_color = aurora.edge
			quality.add_theme_stylebox_override(state, skin)
		Aurora.tint_icon(display_mark, aurora.ink)
	if event_caption: _theme_caption()
	camp_dock.apply_aurora(aurora)
	var compass: = get_node_or_null("HomeCompass")
	if compass: compass.set_palette(aurora)
	var map_node: = get_node_or_null("WorldMap")
	if map_node:
		map_node.set_palette(aurora)
		reflow()

func _theme_caption() -> void :
	event_caption.add_theme_color_override("font_color", aurora.ink)
	event_caption.add_theme_stylebox_override("normal", _skin(aurora.solid, aurora.edge, 11))

func set_reduced_motion(enabled: bool) -> void :
	reduced_motion = enabled
	ticket.reduced_motion = enabled
	if enabled:
		if health_tween: health_tween.kill()
		if is_instance_valid(health_trail): health_trail.value = health_bar.value
		if ticket.intro_tween: ticket.intro_tween.kill()
		ticket.intro = 1.0
		ticket.queue_redraw()
		for kind: String in pulses:
			(pulses[kind] as Tween).kill()
			cells[kind].modulate = Color.WHITE
		pulses.clear()

var display_metrics = preload("res://field_hud_display.gd").new()
var applied_font_scale := 1.0
var metrics_elapsed := 0.0

func _refresh_display() -> void:
	display_metrics.read(get_window())
	if not is_equal_approx(applied_font_scale, display_metrics.font_scale):
		apply_display_fonts()

func apply_display_fonts() -> void:
	applied_font_scale = display_metrics.font_scale
	var tree := get_tree()
	if not tree.node_added.is_connected(_watch_display_font):
		tree.node_added.connect(_watch_display_font)
	for control in find_children("*", "Control", true, false):
		_watch_display_font(control)
	if ticket:
		ticket.font_scale = applied_font_scale
	reflow.call_deferred()

func _watch_display_font(node: Node) -> void:
	if not (node is Label or node is Button) or not is_ancestor_of(node): return
	var control := node as Control
	var apply := _scale_display_font.bind(control)
	if not control.theme_changed.is_connected(apply):
		control.theme_changed.connect(apply, CONNECT_DEFERRED)
	apply.call_deferred()

func _scale_display_font(control: Control) -> void:
	if not is_instance_valid(control): return
	var current := control.get_theme_font_size("font_size")
	var nominal := current
	if current == int(control.get_meta(&"display_scaled_points", -1)):
		nominal = int(control.get_meta(&"display_nominal_points"))
	var scaled := maxi(1, roundi(nominal * applied_font_scale))
	control.set_meta(&"display_nominal_points", nominal)
	control.set_meta(&"display_scaled_points", scaled)
	if current != scaled:
		control.add_theme_font_size_override("font_size", scaled)
		if control in [chapter, chapter_detail, level_continue, level_continue_offline]: reflow.call_deferred()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and OS.has_feature("mobile") and is_inside_tree():
		_poll_display_metrics()

func _poll_display_metrics() -> void:
	metrics_elapsed = 0.0
	var before := [_safe_rect(), _fold_band(), min_touch_canvas()]
	_refresh_display()
	if before != [_safe_rect(), _fold_band(), min_touch_canvas()]:
		if is_instance_valid(camp_dock) and camp_dock.world:
			camp_dock.world._release_field_gestures()
		reflow()

func _process(delta: float) -> void:
	if not OS.has_feature("mobile"): return
	metrics_elapsed += delta
	if metrics_elapsed < 1.5: return
	_poll_display_metrics()

func min_touch_canvas() -> float:
	if DisplayServer.get_name() == "headless" and get_window().size == Vector2i(64, 64):
		return 48.0
	var scale := get_viewport().get_stretch_transform().get_scale().abs()
	return ceilf(52.0 * display_metrics.px_per_dp() / maxf(0.01, minf(scale.x, scale.y)))

func show_event_caption(message: String, spoken: String = "", in_header := false, announce := true) -> void:
	if not event_caption:
		event_caption = Label.new()
		event_caption.name = "GameplayCaption"
		event_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_type(event_caption, 26, WHITE)
		event_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		event_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		event_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_theme_caption()
		add_child(event_caption)
		event_caption.visibility_changed.connect(_refresh_caption_header)
	caption_in_header = in_header
	event_caption.accessibility_live = AccessibilityServer.LIVE_POLITE if announce else AccessibilityServer.LIVE_OFF
	event_caption.add_theme_stylebox_override("normal", StyleBoxEmpty.new() if in_header else _skin(NAVY, ICE, 11))
	event_caption.add_theme_color_override("font_color", INK if in_header else WHITE)
	event_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if in_header else HORIZONTAL_ALIGNMENT_CENTER
	event_caption.autowrap_mode = TextServer.AUTOWRAP_OFF if in_header else TextServer.AUTOWRAP_WORD_SMART
	event_caption.add_theme_font_size_override("font_size", 17 if in_header else 26)
	if caption_timer: caption_timer.kill()
	event_caption.text = message
	event_caption.accessibility_name = message if spoken.is_empty() else spoken
	event_caption.show()
	_refresh_caption_header()
	_place_event_caption()
	caption_timer = create_tween()
	caption_timer.tween_interval(2.2)
	caption_timer.tween_callback(event_caption.hide)

func hide_event_caption() -> void :
	if caption_timer: caption_timer.kill()
	if event_caption: event_caption.hide()

func _refresh_caption_header() -> void :
	objective_caption.visible = not (caption_in_header and event_caption and event_caption.visible)

func show_pack_landing(kind: String, bundles: int) -> void :

	if arrival_timer: arrival_timer.kill()
	var tick: = Engine.get_physics_frames()
	if tick - last_pickup_tick > roundi(0.45 * Engine.physics_ticks_per_second): recent_pickups.clear()
	last_pickup_tick = tick
	recent_pickups[kind] = int(recent_pickups.get(kind, 0)) + Ledger.display_units(kind, bundles)
	var parts: = PackedStringArray()
	for resource: String in Ledger.KINDS:
		if recent_pickups.has(resource): parts.append("+%d %s" % [recent_pickups[resource], str(Ledger.TITLES[resource]).to_lower()])
	var spoken: = "Pack " + " / ".join(parts)
	var fit: = spoken.replace("metal ore", "ore")
	var width: = plate.size.x - 86.0
	var points: = 17
	while points > 14 and TYPE.get_string_size(fit, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > width: points -= 1
	if TYPE.get_string_size(fit, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > width: fit = "Pack +%d types" % parts.size() if parts.size() > 1 else "Pack received " + str(Ledger.TITLES[kind]).to_lower()
	# The level title stays in the header. The delta is a separate notice.
	pack_notice.text = fit
	pack_notice.accessibility_name = spoken
	pack_notice.size = pack_notice.get_minimum_size()
	pack_notice.show()
	reflow()
	arrival_timer = create_tween()
	arrival_timer.tween_interval(1.35)
	arrival_timer.tween_callback(_finish_pack_landing)

func _finish_pack_landing() -> void :
	recent_pickups.clear()
	if pack_notice:
		pack_notice.hide()
	reflow()

func _place_event_caption() -> void :
	if not event_caption or not event_caption.visible: return
	if caption_in_header:

		var area: = objective_caption.get_global_rect()
		var text_size: = 17
		while text_size > 12 and TYPE.get_string_size(event_caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(text_size * applied_font_scale)).x > area.size.x:
			text_size -= 1
		event_caption.add_theme_font_size_override("font_size", text_size)
		event_caption.position = area.position
		event_caption.size = area.size
		return
	var safe := dock_pane(hud_pane(_safe_rect(), true))
	var font: = event_caption.get_theme_font("font")
	var points: = event_caption.get_theme_font_size("font_size")
	var line_width: = font.get_string_size(event_caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var width: = minf(safe.size.x - 8.0, maxf(210.0, ceilf(line_width) + 30.0))
	event_caption.size.x = width
	event_caption.size.y = maxf(48.0, event_caption.get_minimum_size().y)
	var dock_height: float = camp_dock.touch_height(safe) if camp_dock else 76.0
	var spot: = Vector2(safe.get_center().x - width * 0.5, safe.end.y - dock_height - event_caption.size.y - 12.0)
	if thumbstick.is_visible_in_tree():

		var radius: float = thumbstick.EDGE_MARGIN * thumbstick.scale.x + 6.0
		var exclusion: = Rect2(thumbstick.position - Vector2.ONE * radius, Vector2.ONE * 2.0 * radius)
		if Rect2(spot, event_caption.size).intersects(exclusion):
			if exclusion.end.x + width <= safe.end.x:
				spot.x = exclusion.end.x
			elif exclusion.position.x - width >= safe.position.x:
				spot.x = exclusion.position.x - width
			else:
				spot.y = maxf(safe.position.y, exclusion.position.y - event_caption.size.y)
	if camp_dock and camp_dock.sheet.visible:
		var panel: Rect2 = camp_dock.sheet.get_rect()
		if Rect2(spot, event_caption.size).intersects(panel):
			# P1-3: place toast cleanly above sheet or beside it without overlapping sheet or objective.
			var above_y := panel.position.y - event_caption.size.y - 10.0
			if above_y >= safe.position.y + 68.0:
				spot.y = above_y
			elif panel.end.x + 12.0 + event_caption.size.x <= safe.end.x:
				spot.x = panel.end.x + 12.0
			elif panel.position.x - 12.0 - event_caption.size.x >= safe.position.x:
				spot.x = panel.position.x - 12.0 - event_caption.size.x
			else:
				spot.y = maxf(safe.position.y, above_y)
	for action_button in [level_continue, level_continue_offline]:
		if is_instance_valid(action_button) and action_button.visible:
			var action_rect: Rect2 = action_button.get_rect()
			if Rect2(spot, event_caption.size).intersects(action_rect):
				spot.y = maxf(safe.position.y, action_rect.position.y - event_caption.size.y - 8.0)
	if counter_objective_relocated and Rect2(spot, event_caption.size).intersects(objective.get_rect()):
		spot.y = maxf(safe.position.y, objective.position.y - event_caption.size.y - 8.0)
	event_caption.position = spot


func set_character_portrait(number: int) -> void :
	portrait.texture = PORTRAITS.get(number, FACE)

func _skin(fill: Color, outline: Color, radius: int, shadow: = true) -> StyleBoxFlat:
	var skin: = StyleBoxFlat.new()
	skin.bg_color = fill
	skin.border_color = outline
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(radius)
	if shadow:
		skin.shadow_color = Color("#0b172c64")
		skin.shadow_size = 2
		skin.shadow_offset = Vector2(0, 2)
	return skin

func _type(label: Label, points: int, tint: Color) -> void :
	label.add_theme_font_override("font", TYPE)
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _label(points: int, tint: Color) -> Label:
	var label: = _text_line(points, tint)
	_type(label, points, tint)
	return label

func _action(button: Button, fill: Color, outline: Color, tint: Color) -> void :
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var face: = _skin(fill if state == "normal" else fill.lightened(0.13), outline, 17)
		face.border_width_bottom = 3
		face.expand_margin_top = -16.0
		face.expand_margin_bottom = -16.0
		if button == quality:
			face.expand_margin_left = -12.0
			face.expand_margin_right = -12.0
			face.content_margin_left = 29.0
			face.content_margin_right = 6.0
		button.add_theme_stylebox_override(state, face)
	button.add_theme_font_override("font", TYPE)
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", tint)
	button.add_theme_color_override("font_hover_color", tint)

func _material_row(kinds: Array, finished: = false) -> HBoxContainer:
	var group: = HBoxContainer.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_theme_constant_override("separation", 4)
	add_child(group)
	for kind: String in kinds:
		var cell: = Supply.new()
		cell.name = kind.capitalize()
		group.add_child(cell)
		var icon: = TextureRect.new()
		if finished:
			var atlas: = AtlasTexture.new()
			atlas.atlas = ObjectiveTicket.ATLAS
			var index: int = GOODS[kind]
			var side: = ObjectiveTicket.TILE
			atlas.region = Rect2((index % 4) * side, (index / 4) * side, side, side)
			icon.texture = atlas
			objective_icons[kind] = atlas
		else:
			icon.texture = MATERIAL_ICONS[kind]
			if kind == "crude_oil": icon.modulate = Color("#9babbe")
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var amount: = Label.new()
		_type(amount, 25, INK)
		amount.text = "0"
		amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.install(icon, amount)
		cell.accessibility_name = kind.capitalize()
		if finished:
			outputs[kind] = amount
			display_goods[kind] = cell
			cell.hide()
		else:
			numbers[kind] = amount
			cells[kind] = cell
	return group

# Font atlases are sized for the actual canvas. Drawing a new raid/status
# glyph can update a texture still in use by the previous GL frame. Prime
# those glyphs at the current display scale before the first encounter.
var glyph_canvas_scale := Vector2.ZERO

func _draw() -> void:
	if DisplayServer.get_name() == "headless": return
	var scale_now := get_viewport().get_stretch_transform().basis_xform(Vector2.ONE)
	if glyph_canvas_scale.is_equal_approx(scale_now): return
	glyph_canvas_scale = scale_now
	var item := RenderingServer.canvas_item_create()
	var start := Time.get_ticks_usec()
	const STATUS := "Wolves nearby Wolf attacking Raid · South East gate Northeast Southeast fence in breached HP Repair Rebuild −0123456789:/"
	for points in [16, 22, 24]:
		TYPE.draw_string(item, Vector2.ZERO, STATUS, HORIZONTAL_ALIGNMENT_LEFT, -1, points)
	RenderingServer.free_rid(item)
	preload("res://field_wait_trace.gd").finish(&"FieldHUD.prime_status_atlas", start)

func _ready() -> void :
	set_process(OS.has_feature("mobile"))
	_refresh_display()
	get_viewport().size_changed.connect(_refresh_display)
	super ()
	get_viewport().size_changed.connect(queue_redraw)
	stock.hide()
	plate.name = "SurvivorStatus"
	var hero_plate: = _skin(PAPER, Color("#bfbec1"), 13)
	hero_plate.border_width_bottom = 1
	plate.add_theme_stylebox_override("panel", hero_plate)
	thumbstick.install(get_parent().get_parent())
	add_child(thumbstick)
	move_child(thumbstick, 0)
	thumbstick.item_rect_changed.connect(_place_event_caption)
	thumbstick.visibility_changed.connect(_place_event_caption)
	portrait.name = "CharacterPortrait"
	portrait.texture = FACE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var enamel: = ShaderMaterial.new()
	enamel.shader = FRAME
	portrait.material = enamel
	add_child(portrait)
	chapter = _label(29, INK)
	chapter.text = "HAVENLINE"
	chapter.accessibility_live = AccessibilityServer.LIVE_POLITE
	_type(chapter_detail, 17, Color("#5a5a65"))
	chapter_detail.text = "Camp  ·  Level %d" % maxi(1, shown_level)
	chapter_detail.accessibility_live = AccessibilityServer.LIVE_POLITE
	add_child(chapter_detail)
	pack_notice = _label(17, INK)
	pack_notice.name = "PackNotice"
	pack_notice.hide()
	health_text = _label(15, INK)
	health_cue = _label(15, Color("#8c222a"))
	health_cue.name = "HealthCue"
	health_cue.text = "Return to the hearth to heal"
	health_cue.accessibility_name = health_cue.text
	health_cue.hide()
	threat_text = _label(16, Color("#ffbd9f"))
	threat_text.text = "Wolves nearby"
	threat_text.accessibility_name = threat_text.text
	threat_text.accessibility_live = AccessibilityServer.LIVE_ASSERTIVE
	threat_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nearby_face = _skin(Color("#753b35f6"), Color("#e7b67e"), 9)
	attack_face = _skin(Color("#8c222a"), Color("#ffe5a3"), 9)
	threat_chip.add_theme_stylebox_override("panel", nearby_face)
	add_child(threat_chip)
	move_child(threat_text, -1)
	threat_chip.hide()
	threat_text.hide()
	damage_text = _label(22, Color("#fff2df"))
	var damage_style: = _skin(Color("#71342f"), Color("#efb386"), 8)
	damage_style.content_margin_left = 7.0
	damage_style.content_margin_right = 7.0
	damage_style.content_margin_top = 0.0
	damage_style.content_margin_bottom = 0.0
	damage_text.add_theme_stylebox_override("normal", damage_style)
	damage_text.hide()
	for bar in [health_trail, health_bar, operation, payment_track]:
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.show_percentage = false
		bar.step = 0.0
		add_child(bar)
	health_trail.name = "HealthLost"
	health_bar.name = "PlayerHealth"
	health_trail.add_theme_stylebox_override("background", _skin(Color("#081d29"), Color("#3d5d6b"), 4, false))
	health_trail.add_theme_stylebox_override("fill", _skin(AMBER, AMBER, 4, false))
	health_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	health_fill.set_corner_radius_all(4)
	health_bar.add_theme_stylebox_override("fill", health_fill)
	row = _material_row(Ledger.ORIGINAL_KINDS)
	mineral_row = _material_row(Ledger.MINERALS + ["crude_oil", "fuel"])
	cells.fuel.hide()
	cells.crude_oil.hide()
	mineral_row.name = "CarriedMinerals"
	mineral_row.hide()
	objective.name = "ObjectiveStrip"
	objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var strip: = _skin(PAPER, Color("#cbbdbe"), 13)
	strip.border_width_bottom = 1
	objective.add_theme_stylebox_override("panel", strip)
	add_child(objective)
	objective.add_child(ticket)
	_type(objective_caption, 17, Color("#59505a"))
	objective_caption.text = "CAMP OBJECTIVE"
	objective.add_child(objective_caption)
	_type(tutorial_prompt, 23, INK)
	tutorial_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tutorial_prompt.custom_minimum_size.x = 140.0
	objective.add_child(tutorial_prompt)
	tutorial_prompt.hide()
	_type(objective_activity, 18, INK)
	objective_activity.name = "ObjectiveActivity"
	objective_activity.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	objective.add_child(objective_activity)
	objective_activity.hide()
	tutorial_skip.name = "SkipTutorial"
	tutorial_skip.text = "Skip tutorial"
	tutorial_skip.accessibility_name = "Skip tutorial"
	tutorial_skip.add_theme_font_override("font", TYPE)
	tutorial_skip.add_theme_font_size_override("font_size", 22)
	objective.add_child(tutorial_skip)
	tutorial_skip.hide()
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	accent.color = Color("#ff6907")
	objective.add_child(accent)
	_type(prompt, 24, INK)
	move_child(prompt, -1)
	payment_track.name = "PurchaseProgress"
	payment_track.max_value = 1.0
	payment_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	payment_track.add_theme_stylebox_override("background", _skin(Color("#d5ccae"), Color("#d5ccae"), 3, false))
	payment_track.add_theme_stylebox_override("fill", _skin(Color("#408b4e"), Color("#408b4e"), 3, false))
	move_child(payment_track, -1)
	payment_track.hide()
	operation.name = "WorkshopProgress"
	operation.accessibility_name = "Workshop cycle progress"
	operation.max_value = 1.0
	operation.add_theme_stylebox_override("background", _skin(Color("#1c3847"), Color("#1c3847"), 3, false))
	operation.add_theme_stylebox_override("fill", _skin(AMBER, AMBER, 3, false))
	move_child(operation, -1)
	operation.hide()
	stock_row = _material_row(GOODS.keys(), true)
	stock_row.name = "FinishedGoods"
	stock_row.hide()
	for group: HBoxContainer in [row, mineral_row, stock_row]:
		var rail: = Panel.new()
		rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rail.add_theme_stylebox_override("panel", _skin(PAPER, Color("#c5bdbe"), 11))
		add_child(rail)
		move_child(rail, group.get_index())
		rail_backs.append(rail)
	_type(overflow, 22, INK)
	overflow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overflow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overflow.hide()
	add_child(overflow)
	group_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group_rule.color = Color("#d0c5c2")
	add_child(group_rule)
	add_child(camp_dock)
	camp_dock.configure(get_parent().get_parent(), self)
	level_continue = _button()
	level_continue.name = "ContinueToLevel2"
	level_continue.clip_text = false
	level_continue.text = "Continue to Level 2"
	_action(level_continue, Color("#94551e"), AMBER, Color("#fff0cd"))
	level_continue.hide()
	level_continue_offline = _button()
	level_continue_offline.name = "ContinueOffline"
	level_continue_offline.text = "Continue offline"
	_action(level_continue_offline, Color("#94551e"), AMBER, Color("#fff0cd"))
	level_continue_offline.hide()
	level_complete_panel = Panel.new()
	level_complete_panel.name = "LevelCompleteVessel"
	level_complete_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_complete_panel.add_theme_stylebox_override("panel", _skin(PAPER, AMBER, 12))
	add_child(level_complete_panel)
	complete_caption = _complete_line("RecordStatus", 21)
	complete_caption.accessibility_live = AccessibilityServer.LIVE_POLITE
	complete_rewards = _complete_line("ConfirmedRewards", 19)
	complete_teaser = _complete_line("NextUnlockPreview", 17)
	complete_test_label = _complete_line("TestGrant", 17)
	level_complete_panel.hide()
	reflow()

func _complete_line(id: String, points: int) -> Label:
	var line := _label(points, INK)
	line.name = id
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_watch_display_font(line)
	line.reparent(level_complete_panel, false)
	return line

func present_level_complete(status: String, items: String, test_label: String, action: String, enabled: bool, teaser := "", allow_offline := false) -> void:
	if complete_teaser.text == teaser and complete_caption.text == status and complete_reward_copy == items and complete_test_label.text == test_label and level_continue.visible == not action.is_empty() and (action.is_empty() or level_continue.text == action) and level_continue.disabled == not enabled and level_continue_offline.visible == allow_offline:
		return
	complete_caption.text = status
	complete_teaser.text = teaser
	complete_teaser.visible = not teaser.is_empty()
	complete_reward_copy = items
	complete_rewards.text = items
	complete_rewards.accessibility_name = items
	complete_test_label.text = test_label
	complete_caption.visible = not status.is_empty()
	complete_rewards.visible = not items.is_empty()
	complete_test_label.visible = not test_label.is_empty()
	level_complete_panel.visible = not (status.is_empty() and items.is_empty() and test_label.is_empty())
	level_continue.visible = not action.is_empty()
	level_continue.disabled = not enabled
	level_continue_offline.visible = allow_offline
	if not action.is_empty(): level_continue.text = action
	reflow()

func _sheet_open() -> bool:
	return is_instance_valid(camp_dock) and camp_dock.sheet.visible

func _completion_obstacles() -> Array:
	var obstacles: Array = [plate, objective, event_caption]
	var map_node: Node = get_node_or_null("WorldMap")
	if map_node:
		var mini: Control = map_node.get("mini")
		if is_instance_valid(mini) and mini.visible:
			obstacles.append(mini)
		var modal: Control = map_node.get("modal")
		if map_node.get("expanded") and is_instance_valid(modal) and modal.visible:
			obstacles.append(modal)
	var compass := get_node_or_null("HomeCompass") as Control
	if is_instance_valid(compass) and compass.visible:
		obstacles.append(compass)
	if _sheet_open():
		obstacles.append(camp_dock.sheet)
	var host = camp_dock.world if is_instance_valid(camp_dock) else null
	if host and host.get("encounters"):
		obstacles.append(host.encounters.raids.sites.notice)
	return obstacles

func _place_level_complete(safe: Rect2) -> void:
	# A carried-resources sheet owns the lower screen. Continue/Retry must not
	# draw across "Storage details".
	if _sheet_open():
		level_continue.hide()
		level_continue_offline.hide()
	var stick_on_right: bool = is_instance_valid(thumbstick.world) and "access" in thumbstick.world and thumbstick.world.access.values.right_stick
	var pane := dock_pane(hud_pane(safe, not stick_on_right))
	var touch := min_touch_canvas()
	var dock_height: float = camp_dock.touch_height(safe) if camp_dock else 76.0
	var font := level_continue.get_theme_font("font")
	var label_width := font.get_string_size(level_continue.text, HORIZONTAL_ALIGNMENT_LEFT, -1, level_continue.get_theme_font_size("font_size")).x
	var button_width := maxf(touch, maxf(240.0, label_width + 24.0))
	level_continue.size = Vector2(minf(pane.size.x, button_width), maxf(82.0, touch))
	var button_bottom := pane.end.y - dock_height - 9.0
	level_continue.position = Vector2(
		pane.get_center().x - level_continue.size.x * 0.5,
		maxf(pane.position.y, button_bottom - level_continue.size.y))
	if level_continue_offline.visible:
		var offline_font := level_continue_offline.get_theme_font("font")
		var offline_width := offline_font.get_string_size(level_continue_offline.text, HORIZONTAL_ALIGNMENT_LEFT, -1, level_continue_offline.get_theme_font_size("font_size")).x + 24.0
		level_continue_offline.size = Vector2(minf(pane.size.x, maxf(touch, offline_width)), level_continue.size.y)
		level_continue_offline.position = Vector2(pane.get_center().x - level_continue_offline.size.x * 0.5, level_continue.position.y - level_continue_offline.size.y - 8.0)
		if level_continue.size.x + level_continue_offline.size.x + 8.0 <= pane.size.x:
			level_continue.position.x = pane.position.x
			level_continue_offline.position = Vector2(pane.end.x - level_continue_offline.size.x, level_continue.position.y)
	var has_caption := [complete_caption, complete_rewards, complete_teaser, complete_test_label].any(func(label): return label.visible and not label.text.is_empty())
	level_complete_panel.visible = has_caption
	if not has_caption: return
	level_complete_panel.scale = Vector2.ONE
	var panel_width := minf(382.0, pane.size.x)
	complete_rewards.text = complete_reward_copy
	_measure_completion_caption(panel_width, touch)
	var panel_x := pane.end.x - panel_width
	var column := Rect2(panel_x, pane.position.y, panel_width, pane.size.y)
	var resource_clear := maxf(pane.position.y, counts_area.end.y + 8.0)
	var panel_top := resource_clear
	var obstacles := _completion_obstacles()
	# Keep the completion card, including the offline sync toast, clear of Settings.
	# The horizontal fold fallback measures the upper pane separately.
	if is_instance_valid(quality) and quality.visible: obstacles.append(quality)
	for obstacle in obstacles:
		if is_instance_valid(obstacle) and obstacle.visible and obstacle.get_global_rect().intersects(column):
			panel_top = maxf(panel_top, obstacle.get_global_rect().end.y + 10.0)
	var panel_bottom := pane.end.y - dock_height - 10.0
	if level_continue_offline.visible:
		panel_bottom = minf(panel_bottom, minf(level_continue.position.y, level_continue_offline.position.y) - 8.0)
	elif level_continue.visible and pane.size.x < panel_width + level_continue.size.x + 10.0:
		panel_bottom = minf(panel_bottom, level_continue.position.y - 8.0)
	var latest_top := panel_bottom - level_complete_panel.size.y
	if latest_top < resource_clear:
		if _place_caption_above_fold(safe, touch, _completion_obstacles()): return
		level_complete_panel.hide()
		return
	level_complete_panel.position = Vector2(panel_x, minf(panel_top, latest_top))

	if level_continue.visible and level_complete_panel.get_rect().grow(8.0).intersects(level_continue.get_rect()):
		if pane.size.x >= panel_width + level_continue.size.x + 10.0:
			level_continue.position.x = pane.position.x
		else:
			level_continue.position.y = minf(level_complete_panel.get_rect().end.y + 8.0, pane.end.y - dock_height - level_continue.size.y - 10.0)

func _measure_completion_caption(width: float, touch: float, settings := Rect2()) -> void:
	var offset := 10.0
	for label: Label in [complete_caption, complete_rewards, complete_teaser, complete_test_label]:
		if not label.visible: continue
		label.size.x = width - 24.0
		if offset < settings.end.y and settings.position.x > 24.0:
			label.size.x = minf(label.size.x, settings.position.x - 18.0)
		var height := label.get_minimum_size().y
		label.size.y = height
		label.position = Vector2(12.0, offset)
		offset += height + (7.0 if not settings.has_area() else 3.0)
	level_complete_panel.size = Vector2(width, maxf(touch, offset + 3.0))

func _place_caption_above_fold(safe: Rect2, touch: float, obstacles: Array) -> bool:
	var band := _fold_band()
	if not band.intersects(safe) or band.size.x <= band.size.y: return false
	var top := maxf(safe.position.y, counts_area.end.y + 8.0)
	var bottom := floorf(band.position.y) - 4.0
	# Leave the objective on the left when the lower pane only fits the actions.
	var left := safe.position.x
	if objective.visible and objective.position.y < bottom:
		left = objective.get_rect().end.x + 10.0
	var width := minf(382.0, safe.end.x - left)
	if width < 240.0 or bottom <= top: return false
	complete_rewards.text = complete_reward_copy.replace("\n", " · ")
	_measure_completion_caption(width, touch)
	var x := safe.end.x - width
	var region := Rect2(x, top, width, bottom - top)
	for obstacle in obstacles:
		if is_instance_valid(obstacle) and obstacle.visible and obstacle.get_global_rect().intersects(region):
			top = maxf(top, obstacle.get_global_rect().end.y + 8.0)
	# In the upper pane wrap only the lines alongside Settings. Moving
	# the entire panel below the button would push it into the hinge.
	if complete_rewards.visible and is_instance_valid(quality) and quality.visible:
		var settings := quality.get_global_rect()
		if settings.intersects(region):
			settings.position -= Vector2(x, top)
			_measure_completion_caption(width, touch, settings)
			if level_complete_panel.size.y > bottom - top:
				_measure_completion_caption(width, touch)
	var factor := minf(1.0, (bottom - top) / level_complete_panel.size.y)
	# At large type, reclaim space from the enlarged caption before hiding it.
	# The legibility floor is its ordinary 100% size. The controls stay full size.
	if factor < 1.0 / maxf(1.0, display_metrics.font_scale): return false
	level_complete_panel.scale = Vector2.ONE * factor
	level_complete_panel.position = Vector2(safe.end.x - width * factor, top)
	return true


func set_health(amount: int, maximum: int) -> void :
	if not health_text or (amount == shown_hp and maximum == hp_capacity): return
	var before: = shown_hp
	shown_hp = amount
	hp_capacity = maximum
	health_text.text = "%d / %d" % [amount, maximum]
	health_bar.accessibility_name = "Health %d of %d" % [amount, maximum]
	# 20/30 is the low-health example: at or under two thirds, and still alive.
	var low := amount > 0 and amount * 3 <= maximum * 2
	if health_cue:
		var cue_changed: = health_cue.visible != low
		health_cue.visible = low
		health_cue.accessibility_name = "Health %d of %d. Return to the hearth to heal" % [amount, maximum] if low else ""
		if cue_changed: reflow()
	for bar in [health_bar, health_trail]: bar.max_value = maximum
	if health_tween: health_tween.kill()
	health_bar.value = amount
	health_fill.bg_color = RUBY if amount * 3 <= maximum else aurora.health
	if before > amount:
		if reduced_motion:
			health_trail.value = amount
		else:
			health_trail.value = maxf(before, health_trail.value)
			health_tween = create_tween()
			health_tween.tween_interval(0.18)
			health_tween.tween_property(health_trail, "value", float(amount), 0.43)
		if hit_tween: hit_tween.kill()
		damage_text.text = "−%d" % (before - amount)
		damage_text.accessibility_name = "%d damage received" % (before - amount)
		damage_text.size = damage_text.get_minimum_size()
		damage_text.modulate.a = 1.0
		damage_text.show()
		reflow()
		hit_tween = create_tween()
		hit_tween.tween_interval(0.58)
		hit_tween.tween_property(damage_text, "modulate:a", 0.0, 0.35)
		hit_tween.tween_callback(_finish_damage_notice)
	else:
		health_trail.value = amount
		_finish_damage_notice()

func _finish_damage_notice() -> void :
	if damage_text.visible:
		damage_text.hide()
		reflow()

func set_camp_entry(active: bool) -> void :

	var title: = "IN CAMP" if active else "HAVENLINE"
	if chapter.text == title: return
	chapter.text = title
	chapter.accessibility_name = "Entered camp" if active else title

func set_threat(nearby: bool, attacking: = false) -> void :
	var warning: = "Wolf attacking" if attacking else "Wolves nearby"
	var changed: = nearby_threat != nearby or (threat_text and threat_text.text != warning)
	nearby_threat = nearby
	if threat_text:
		threat_text.text = warning
		threat_text.accessibility_name = warning
		threat_text.visible = nearby
		threat_chip.visible = threat_text.visible
	if changed:
		threat_chip.add_theme_stylebox_override("panel", attack_face if attacking else nearby_face)
		reflow()

func prioritize_compass(active: bool) -> bool:
	if ticket.compass_has_priority == active: return false
	ticket.compass_has_priority = active
	_objective_copy()
	ticket.queue_redraw()
	reflow()
	return true

func _objective_copy() -> void :
	var message: = objective_message
	if ticket.compass_has_priority and not ticket.bearing.is_empty():
		message = message.replace(ticket.bearing, "").replace(" \n", "\n").strip_edges()
	prompt.text = message
	objective.accessibility_name = message

func set_tutorial_prompt(message: String, announce: bool, allow_skip := true) -> void:
	var live := AccessibilityServer.LIVE_POLITE if announce else AccessibilityServer.LIVE_OFF
	if tutorial_prompt.accessibility_live != live:
		tutorial_prompt.accessibility_live = live
	var completion_showing := (is_instance_valid(level_continue) and level_continue.visible) or (is_instance_valid(level_continue_offline) and level_continue_offline.visible) or (is_instance_valid(level_complete_panel) and level_complete_panel.visible)
	var want_skip := (not message.is_empty()) and allow_skip and not completion_showing
	if tutorial_prompt.text == message and tutorial_skip.visible == want_skip: return
	tutorial_prompt.text = message
	tutorial_prompt.accessibility_name = message
	tutorial_prompt.visible = not message.is_empty()
	tutorial_skip.visible = want_skip
	reflow()

func field_status(counts: Dictionary, message: String, activity := "", offer := "") -> void :
	objective_offer = offer
	var changed: = false
	for kind: String in numbers:
		var amount: Label = numbers[kind]
		var next: = str(Ledger.display_units(kind, counts.get(kind, 0)))
		if amount.text != next:
			if int(next) > int(amount.text) and not reduced_motion:
				if pulses.has(kind): (pulses[kind] as Tween).kill()
				var cell: Control = cells[kind]
				cell.modulate = Color(1.24, 1.19, 0.8)
				var pulse: = create_tween()
				pulse.tween_property(cell, "modulate", Color.WHITE, 0.35)
				pulses[kind] = pulse
			amount.text = next
			cells[kind].accessibility_name = "%s %s" % [Ledger.TITLES[kind], next]
			cells[kind].measure()
			changed = true
	var show_fuel: bool = counts.get("fuel", 0) > 0
	if cells.fuel.visible != show_fuel:
		cells.fuel.visible = show_fuel
		changed = true
	var show_oil: bool = counts.get("crude_oil", 0) > 0
	if cells.crude_oil.visible != show_oil:
		cells.crude_oil.visible = show_oil
		changed = true
	var show_minerals: = show_fuel or show_oil or Ledger.MINERALS.any( func(k): return counts.get(k, 0) > 0)
	if mineral_row.visible != show_minerals:
		mineral_row.visible = show_minerals
		changed = true
	if objective_message != message:
		objective_message = message
		ticket.set_message(message, objective_icons)
		_objective_copy()
		prompt.visible = ticket.fallback
		changed = true
	var id: Variant = Ledger.Progress.TITLES.find_key(ticket.heading) if offer.is_empty() else offer
	var world = get_parent().get_parent()
	var fraction: float = world.inventory.payment_fraction(id) if id is String else 0.0
	if not is_equal_approx(fraction, payment_track.value):
		payment_track.value = fraction
		payment_track.visible = fraction > 0.0
		payment_track.accessibility_name = "%d percent paid" % roundi(fraction * 100)
		changed = true
	if objective_activity.text != activity:
		objective_activity.text = activity
		objective_activity.accessibility_name = activity
		objective_activity.visible = not activity.is_empty()
		changed = true
	if changed: reflow()

func settlement_status(journal: Dictionary, activity: float) -> void :
	if not chapter: return
	var totals: Array[int] = [int(journal.pocket_cash), int(journal.hand_products.planks), 
		int(journal.hand_products.blocks), int(journal.held_meal)]
	operation.value = activity
	if shown_balances == totals and shown_level == int(journal.level) and operation.visible == (activity > 0):
		return
	shown_balances = totals
	shown_level = int(journal.level)
	var heading := "Camp  ·  Level %d" % maxi(1, shown_level)
	var quantity: = {"cash": totals[0], "planks": totals[1], "blocks": totals[2], "meals": totals[3]}
	chapter_detail.text = heading
	chapter_detail.accessibility_name = heading
	stock_row.visible = totals.max() > 0
	for kind: String in quantity:
		var amount: int = quantity[kind]
		var cell: Supply = display_goods[kind]
		cell.visible = amount > 0
		outputs[kind].text = str(amount)
		cell.accessibility_name = "%s %d" % [kind.capitalize(), amount]
		cell.measure()
	operation.visible = activity > 0
	reflow()

func _safe_rect() -> Rect2:
	var extent := Vector2(get_window().size)
	var ratio := get_viewport_rect().size / extent
	var pixels: Rect2 = display_metrics.usable_pixels(extent)
	return Rect2(pixels.position * ratio, pixels.size * ratio).intersection(get_viewport_rect().grow(-EDGE))

func _fold_band() -> Rect2:
	var extent := Vector2(get_window().size)
	var ratio := get_viewport_rect().size / extent
	var band: Rect2 = display_metrics.fold_band(extent)
	return Rect2(band.position * ratio, band.size * ratio)

func hud_pane(safe: Rect2, right: bool) -> Rect2:
	var band := _fold_band()
	if not band.intersects(safe): return safe
	if band.size.x >= band.size.y: return safe
	if right:
		return Rect2(Vector2(ceilf(band.end.x), safe.position.y), Vector2(safe.end.x-ceilf(band.end.x), safe.size.y))
	return Rect2(safe.position, Vector2(floorf(band.position.x)-safe.position.x, safe.size.y))

func dock_pane(safe: Rect2) -> Rect2:
	var band := _fold_band()
	if not band.intersects(safe) or band.size.y >= band.size.x: return safe
	var top := ceilf(band.end.y)
	return Rect2(safe.position.x, top, safe.size.x, safe.end.y-top)

func _anchor_right(control: Control, right: float, y: float, width: float) -> void :
	var natural: = control.get_combined_minimum_size()
	control.size = natural
	var factor: = minf(1.0, width / maxf(1.0, natural.x))
	control.scale = Vector2.ONE * factor
	control.position = Vector2(right - natural.x * factor, y)

func position_quality_button(button: Button, ultra: bool, profile_name: = "") -> void :
	var setting: = profile_name if not profile_name.is_empty() else ("Ultra" if ultra else "Standard")
	if not is_instance_valid(quality):
		quality = button
		display_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		quality.add_child(display_mark)
		display_mark.size = Vector2(32, 32)
		display_mark.position = Vector2(32, 20)
		_action(quality, PAPER, Color("#c5bdbe"), INK)
		for state: String in ["normal", "pressed", "hover", "hover_pressed"]:
			var gear_skin: = _skin(PAPER, Color("#c5bdbe"), 13)
			gear_skin.expand_margin_left = -18.0
			gear_skin.expand_margin_right = -18.0
			gear_skin.expand_margin_top = -10.0
			gear_skin.expand_margin_bottom = -30.0
			quality.add_theme_stylebox_override(state, gear_skin)
		_type(quality_help, 18, WHITE)
		quality_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		quality_help.add_theme_stylebox_override("normal", _skin(NAVY, ICE, 8))
		quality.add_child(quality_help)
		quality_help.hide()
	quality.text = ""
	quality.accessibility_name = "Graphics quality, " + setting + ". Tap to switch."
	quality.tooltip_text = quality.accessibility_name
	if quality_initialized and graphics_profile != setting:
		if quality_fade: quality_fade.kill()
		quality_help.text = setting
		quality_help.modulate.a = 1.0
		quality_help.show()
		quality_fade = create_tween()
		quality_fade.tween_interval(1.1)
		quality_fade.tween_property(quality_help, "modulate:a", 0.0, 0.25)
		quality_fade.tween_callback(quality_help.hide)
	graphics_profile = setting
	quality_initialized = true
	var safe: = _safe_rect()
	_place_quality(safe)
	quality_help.size = Vector2(74, 28)
	quality_help.position = Vector2(-12, 64)

func _place_quality(safe: Rect2) -> void :
	var edge: = maxf(96.0, min_touch_canvas())
	quality.size = Vector2.ONE * edge
	var inset: = 0.0
	var map_node: = get_node_or_null("WorldMap")
	if map_node: inset = map_node.mini.size.y + 5.0
	quality.position = Vector2(safe.end.x - edge, safe.position.y + inset)
	display_mark.position = Vector2(32.0, 20.0) + Vector2.ONE * (edge - 96.0) * 0.5

func set_counter_camera_focus(active: bool) -> void:
	if counter_camera_focus == active: return
	counter_camera_focus = active
	reflow()

func reflow() -> void :
	if not is_instance_valid(row) or not is_instance_valid(level_continue):
		super ()
		return
	var safe: = _safe_rect()
	var top: = safe.position
	var right: = safe.end.x
	var width: = safe.size.x
	var hero_width := 220.0
	var detail_y := 32.0
	var health_y := 51.0
	var extra_height := 0.0
	if applied_font_scale > 1.0:
		hero_width = maxf(hero_width, 88.0 + maxf(chapter.get_minimum_size().x, chapter_detail.get_minimum_size().x))
		detail_y = maxf(detail_y, chapter.get_minimum_size().y + 3.0)
		health_y = maxf(health_y, detail_y + chapter_detail.get_minimum_size().y + 2.0)
		extra_height = maxf(0.0, health_y + health_text.get_minimum_size().y + 4.0 - 78.0)
	# The low-health cue gets its own row inside the plate, under the portrait and
	# the x / 30 counter, so it never hangs off the plate or reaches the cards below.
	var cue_size := Vector2.ZERO
	var cue_y := 0.0
	if health_cue and health_cue.visible:
		cue_size = health_cue.get_minimum_size()
		hero_width = maxf(hero_width, cue_size.x + 2.0 * HEALTH_CUE_INSET)
		cue_y = maxf(72.0, health_y + health_text.get_minimum_size().y) + 5.0
		extra_height = maxf(extra_height, cue_y + cue_size.y + 5.0 - 78.0)
	plate.position = top
	plate.size = Vector2(hero_width, 78.0 + extra_height)
	portrait.position = top + Vector2(5, 5)
	portrait.size = Vector2(67, 67)
	chapter.position = top + Vector2(78, 1)
	chapter.size = chapter.get_minimum_size()
	chapter_detail.position = top + Vector2(79, detail_y)
	chapter_detail.size = chapter_detail.get_minimum_size()
	if pack_notice and pack_notice.visible:
		pack_notice.position = Vector2(top.x + 79.0, plate.position.y + plate.size.y + 4.0)
		pack_notice.size = pack_notice.get_minimum_size()
		if chapter_detail.get_global_rect().intersects(pack_notice.get_global_rect()):
			pack_notice.position.y = chapter_detail.get_global_rect().end.y + 4.0
	health_text.position = top + Vector2(hero_width - 62.0, health_y)
	if health_cue and health_cue.visible:
		health_cue.position = top + Vector2(HEALTH_CUE_INSET, cue_y)
		health_cue.size = cue_size
	health_text.size = health_text.get_minimum_size()
	for bar in [health_trail, health_bar]:
		bar.position = top + Vector2(79, health_y + 11.0)
		bar.size = Vector2(hero_width - 148, 7)
	threat_text.position = top + Vector2(16, 83 + extra_height)
	threat_chip.position = threat_text.position - Vector2(7, 1)
	threat_chip.size = threat_text.get_minimum_size() + Vector2(14, 2)
	threat_text.add_theme_color_override("font_color", Color("#ffddb0"))
	threat_text.add_theme_color_override("font_outline_color", Color("#79363a"))
	threat_text.add_theme_constant_override("outline_size", 0)
	# P1-3: keep damage/gain badge cleanly separated from "Wolf attacking" threat chip.
	var threat_right := (threat_chip.position.x - top.x + threat_chip.size.x + 12.0) if threat_chip.visible else 0.0
	damage_text.position = top + Vector2(maxf(hero_width - 62.0, threat_right), 80.0 + extra_height)
	damage_text.add_theme_constant_override("outline_size", 0)
	var map_node: = get_node_or_null("WorldMap")
	if map_node: map_node.reflow()
	var map_reserve: = maxf(96.0, min_touch_canvas())
	if map_node: map_reserve = map_node.mini.size.x
	var narrow: = width < 650.0 and map_node != null
	var rail_y: = top.y + ((112.0 if nearby_threat or damage_text.visible else 83.0) + extra_height if narrow else 0.0)
	var resource_width: = maxf(120.0, width - (0.0 if narrow else hero_width) - map_reserve - 12.0)
	var rail_right: = right - map_reserve - 7.0
	var right_pane := hud_pane(safe, true)
	if right_pane != safe:
		resource_width = rail_right - right_pane.position.x
	var groups: Array[HBoxContainer] = [row, stock_row, mineral_row]
	var full_width: = 0.0
	var extras: = 0
	for group in groups:
		if group.visible:
			full_width += group.get_combined_minimum_size().x
			if group != row:
				for cell in group.get_children():
					if cell.visible: extras += 1
	var compressed: = extras > 0 and full_width * 0.82 > resource_width
	var panel_width: = minf(full_width, resource_width)
	var chip_width: = 53.0 if compressed else 0.0
	if compressed: panel_width = minf(resource_width, row.get_combined_minimum_size().x + chip_width)
	if width > 1100.0: rail_right = minf(rail_right, safe.get_center().x + panel_width * 0.5)
	var x: = rail_right - panel_width
	if narrow:
		x = top.x
		rail_right = x + panel_width
	var start_x: = x
	var factor: = minf(1.0, (panel_width - chip_width) / maxf(1.0, row.get_combined_minimum_size().x if compressed else full_width))
	var rail_height: = 55.0 * factor
	for group in groups:
		group.modulate.a = 0.0 if compressed and group != row else 1.0
		if not group.visible: continue
		if group.modulate.a == 0.0:
			group.position = Vector2(start_x, rail_y)
			group.scale = Vector2.ONE * minf(1.0, panel_width / maxf(1.0, group.get_combined_minimum_size().x))
			continue
		group.size = group.get_combined_minimum_size()
		group.scale = Vector2.ONE * factor
		group.position = Vector2(x, rail_y)
		x += group.size.x * factor
	counts_area = Rect2(start_x, rail_y, panel_width, rail_height)
	for i in rail_backs.size(): rail_backs[i].visible = i == 0
	rail_backs[0].position = counts_area.position
	rail_backs[0].size = counts_area.size
	overflow.visible = compressed
	overflow.text = "+%d" % extras
	overflow.accessibility_name = "Show all carried resources and workshop goods"
	overflow.position = Vector2(rail_right - chip_width, rail_y)
	overflow.size = Vector2(chip_width, rail_height)
	group_rule.visible = stock_row.visible or mineral_row.visible
	group_rule.position = Vector2(start_x + row.size.x * factor, rail_y + 12.0 * factor)
	group_rule.size = Vector2(1.0, 31.0 * factor)
	var resource_end: = rail_y + rail_height
	operation.position = Vector2(rail_right - 87.0, resource_end + 2.0)
	operation.size = Vector2(87.0, 5.0)
	var available := minf(minf(width - 100.0, 500.0), hud_pane(safe, false).size.x - 12.0)
	var card_width: = clampf(ticket.natural_width(), 190.0, available)
	if ticket.fallback:
		card_width = clampf(ticket.text_width(prompt.text, 24) + 30.0, 190.0, available)
	if tutorial_prompt.visible:
		card_width = maxf(card_width, minf(400.0, available))
	var compass := get_node_or_null("HomeCompass") as Control
	var park_counter: bool = counter_camera_focus and camp_dock.tab.is_empty() and camp_dock.tracking.is_empty() and not nearby_threat and not level_continue.visible and not level_complete_panel.visible and (not compass or not compass.visible)
	if park_counter:
		# Narrow only if the heading, art, bearing, and upgrade row still fit.
		# Costs and the tutorial hint use their existing measured wrapping.
		var header: float = 0.0 if ticket.fallback else ticket.text_width(ticket.heading, ticket.CAPTION_SIZE)
		if ticket.shows_bearing(): header += ticket.text_width(ticket.bearing, 19) + 18.0
		var upgrade: float = ticket.text_width("Next · " + ticket.next_upgrade, 19) if not ticket.next_upgrade.is_empty() else 0.0
		var minimum_width: float = ticket.art_width() + ticket.PAD * 2.0 + maxf(header + 5.0, upgrade)
		card_width = minf(card_width, maxf(300.0, minimum_width))
	var notice_offset := 31.0 if nearby_threat or damage_text.visible else 0.0
	var objective_y := maxf(top.y + 89.0 + extra_height + notice_offset, resource_end + 6.0)
	_layout_objective_card(card_width, _default_skip_layout(card_width))
	_move_objective(Vector2(top.x, objective_y))
	objective_home = objective.get_rect()
	counter_objective_relocated = false
	if park_counter:
		# Park the full ticket just inboard of the movement stick while
		# leaving the upper counter view clear for the paying customer.
		var stick_on_right: bool = camp_dock.world.access.values.right_stick
		var dock_pane_rect := dock_pane(safe)
		var pane := hud_pane(dock_pane_rect, false)
		var dock_height := maxf(65.0, camp_dock.touch_height(safe))
		var stick_side := 0.0 if stick_on_right else 2.0 * MovementStick.EDGE_MARGIN + 8.0
		var corner := Vector2(pane.position.x + stick_side, pane.end.y - dock_height - objective.size.y - 10.0)
		if not stick_on_right and not pane.encloses(Rect2(corner, objective.size)):
			pane = hud_pane(dock_pane_rect, true)
			corner.x = pane.end.x - objective.size.x
		if corner.y >= objective_y and pane.encloses(Rect2(corner, objective.size)):
			_move_objective(corner)
			objective_home = objective.get_rect()
			counter_objective_relocated = true
	gate.position = Vector2(top.x, objective_y + objective.size.y + 56.0)
	gate.size = Vector2(200, 54)
	tree.position = gate.position + Vector2(0, 60)
	tree.size = gate.size
	_place_level_complete(safe)
	if is_instance_valid(quality):
		_place_quality(safe)
	if is_instance_valid(camp_dock): camp_dock.reflow()
	else: _place_event_caption()
	layout_finished.emit()

func _move_objective(at: Vector2) -> void:
	var translation := at - objective.position
	objective.position = at
	prompt.position += translation
	payment_track.position += translation

func _skip_width() -> float:
	return maxf(tutorial_skip.get_minimum_size().x, min_touch_canvas()) if tutorial_prompt.visible else 0.0

func _caption_fits_header(width: float, skip_width: float) -> bool:
	return width >= objective_caption.get_minimum_size().x + 28.0 + skip_width

func _default_skip_layout(width: float) -> TutorialSkip:
	var skip_width := _skip_width()
	var beside_hint := not tutorial_prompt.visible or (width >= skip_width + 150.0 and tutorial_skip.get_minimum_size().x <= min_touch_canvas() + 1.0)
	if beside_hint:
		return TutorialSkip.BESIDE_HINT
	if _caption_fits_header(width, skip_width): return TutorialSkip.BESIDE_CAPTION
	return TutorialSkip.BELOW_CAPTION

func _card_dimensions(width: float, skip_layout: TutorialSkip) -> Dictionary:
	var content: float = ticket.content_height(width)
	if ticket.fallback:
		prompt.size.x = width - 30.0
		content = maxf(48.0, prompt.get_minimum_size().y + 20.0)
	var skip_width := _skip_width()
	var caption_height := maxf(23.0, objective_caption.get_minimum_size().y)
	var top := caption_height + 4.0
	var skip_y := 4.0
	if skip_layout == TutorialSkip.BESIDE_CAPTION:
		top = maxf(top, min_touch_canvas() + 6.0)
	elif skip_layout == TutorialSkip.BELOW_CAPTION:
		skip_y = 8.0 + caption_height
		top = skip_y + min_touch_canvas() + 2.0
	var ticket_bottom := top + content + (6.0 if payment_track.visible else 0.0)
	var body_height := 0.0
	if tutorial_prompt.visible:
		var inline := skip_layout == TutorialSkip.BESIDE_HINT
		tutorial_prompt.size.x = width - 31.0 - (skip_width if inline else 0.0)
		body_height = maxf(tutorial_prompt.get_minimum_size().y + 6.0, min_touch_canvas() if inline else 0.0) + 9.0
		if inline: skip_y = ticket_bottom + 4.0
	var activity_height := objective_activity.get_minimum_size().y + 6.0 if objective_activity.visible else 0.0
	return {"top": top, "content": content, "ticket_bottom": ticket_bottom, "skip_width": skip_width,
		"skip_y": skip_y, "caption_height": caption_height,
		"body_height": body_height, "height": ticket_bottom + body_height + activity_height}

func _layout_objective_card(width: float, skip_layout: TutorialSkip) -> void:
	objective_skip_layout = skip_layout
	var card := _card_dimensions(width, skip_layout)
	objective.size = Vector2(width + 10.0, card.height)
	objective_caption.position = Vector2(18, 5)
	var caption_width := width - 28.0 - (float(card.skip_width) if skip_layout == TutorialSkip.BESIDE_CAPTION else 0.0)
	objective_caption.size = Vector2(caption_width, card.caption_height)
	ticket.position = Vector2(7, card.top - 2.0)
	ticket.size = Vector2(width, card.content)
	ticket.queue_redraw()
	prompt.position = objective.position + Vector2(19.0, card.top + 3.0)
	if ticket.fallback: prompt.size.y = prompt.get_minimum_size().y
	payment_track.position = objective.position + Vector2(15.0, card.ticket_bottom - 8.0)
	payment_track.size = Vector2(width - 24.0, 4.0)
	if tutorial_prompt.visible:
		tutorial_prompt.position = Vector2(19.0, card.ticket_bottom + 4.0)
		tutorial_prompt.size.y = card.body_height - 9.0
		tutorial_skip.position = Vector2(width - card.skip_width, card.skip_y)
		tutorial_skip.size = Vector2(card.skip_width, min_touch_canvas())
	if objective_activity.visible:
		objective_activity.position = Vector2(19.0, card.ticket_bottom + card.body_height)
		objective_activity.size = Vector2(width - 31.0, objective_activity.get_minimum_size().y)
	accent.position = Vector2(5, 9)
	accent.size = Vector2(4, card.height - 18.0)

# Subtract the projected models and HUD controls from the safe canvas. Keep
# rectangular pockets so the same text can wrap to the space available.
static func _card_pockets(safe: Rect2, blocked: Array[Rect2], minimum: Vector2) -> Array[Rect2]:
	var pockets: Array[Rect2] = [safe]
	for obstacle in blocked:
		var next: Array[Rect2] = []
		for area in pockets:
			var hit := area.intersection(obstacle)
			if not hit.has_area():
				next.append(area)
				continue
			for remainder: Rect2 in [
				Rect2(area.position, Vector2(hit.position.x - area.position.x, area.size.y)),
				Rect2(Vector2(hit.end.x, area.position.y), Vector2(area.end.x - hit.end.x, area.size.y)),
				Rect2(area.position, Vector2(area.size.x, hit.position.y - area.position.y)),
				Rect2(Vector2(area.position.x, hit.end.y), Vector2(area.size.x, area.end.y - hit.end.y))
			]:
				if remainder.size.x >= minimum.x and remainder.size.y >= minimum.y: next.append(remainder)
		pockets = []
		for area in next:
			if pockets.any(func(other: Rect2): return other.encloses(area)): continue
			pockets = pockets.filter(func(other: Rect2): return not area.encloses(other))
			pockets.append(area)
	return pockets

func place_tutorial_card(subjects: Array[Rect2]) -> bool:
	if not tutorial_prompt.visible or counter_objective_relocated or not objective.visible or not camp_dock.tab.is_empty(): return true
	var safe := _safe_rect()
	var reserved: Array[Rect2] = [counts_area.grow(4.0), plate.get_global_rect().grow(4.0), _fold_band()]
	for control: Control in [camp_dock.nav, camp_dock.build, event_caption,
			level_complete_panel, level_continue, level_continue_offline, get_node_or_null("HomeCompass"), quality]:
		if is_instance_valid(control) and control.is_visible_in_tree():
			reserved.append(control.get_global_rect().grow(4.0))
	if thumbstick.is_visible_in_tree():
		var radius: float = thumbstick.EDGE_MARGIN * thumbstick.scale.x
		reserved.append(Rect2(thumbstick.global_position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
	for subject in subjects: reserved.append(subject.grow(3.0))
	var current := objective.get_rect()
	if safe.encloses(current) and not reserved.any(func(box: Rect2): return current.intersects(box)): return true

	var skip_width := _skip_width()
	var caption_width := objective_caption.get_minimum_size().x + 32.0
	var heading_width: float = ticket.art_width() + ticket.text_width(ticket.heading, ticket.CAPTION_SIZE) + 2.0 * ticket.PAD
	var minimum_width := maxf(maxf(180.0, caption_width), 0.0 if ticket.fallback else heading_width)
	var best := Vector2.INF
	var best_width := 0.0
	var best_layout := TutorialSkip.BESIDE_HINT
	var score := INF
	var measured := {}
	for space in _card_pockets(safe, reserved, Vector2(minimum_width + 10.0, 75.0)):
		var width := minf(objective_home.size.x - 10.0, floorf(space.size.x - 10.0))
		for skip_layout: TutorialSkip in [TutorialSkip.BESIDE_HINT, TutorialSkip.BESIDE_CAPTION, TutorialSkip.BELOW_CAPTION]:
			if skip_layout == TutorialSkip.BESIDE_HINT and width < skip_width + 150.0: continue
			if skip_layout == TutorialSkip.BESIDE_CAPTION and not _caption_fits_header(width, skip_width): continue
			if width < skip_width + 48.0: continue
			var key := Vector2(width, float(skip_layout))
			if not measured.has(key): measured[key] = _card_dimensions(width, skip_layout).height
			var size := Vector2(width + 10.0, measured[key])
			if size.y > space.size.y: continue
			var at := objective_home.position.clamp(space.position, space.end - size)
			var movement := at.distance_squared_to(objective_home.position)
			if movement >= score: continue
			best = at
			best_width = width
			best_layout = skip_layout
			score = movement
	if best.is_finite():
		_layout_objective_card(best_width, best_layout)
		_move_objective(best)
		return true
	else:
		# Measuring alternate wraps updates the label's Control width.
		# Restore its current dimensions when the view has no open pocket.
		_layout_objective_card(current.size.x - 10.0, objective_skip_layout)
		return false

func _save_banner_bounds() -> Rect2:
	return hud_pane(_safe_rect(), true)
