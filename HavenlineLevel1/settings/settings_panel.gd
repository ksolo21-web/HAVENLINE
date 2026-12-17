extends PopupPanel
const Prefs = preload("res://settings/field_settings.gd")
const Aurora = preload("res://field_aurora.gd")
const Face = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
const LABELS := {"haptics":"Haptics","contrast":"High contrast","cues":"Colour-safe cues","text":"Text size","stick":"Stick sensitivity","fps":"Frame limit"}
var dock
var mix
var colors:Dictionary
var touch:float
var layer := Control.new()
var box:VBoxContainer
var scroll:ScrollContainer
var body:VBoxContainer
var confirm := false

func open(host) -> void:
	dock = host
	mix = dock.world.sound
	dock.add_child(self)
	add_child(layer)
	popup_hide.connect(queue_free)
	dock.hud.get_viewport().size_changed.connect(draw_page,CONNECT_DEFERRED)
	popup(Rect2i(dock.hud.get_viewport_rect()))
	draw_page()

func action(title:String, fn:Callable, primary:=false) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2.ONE*touch
	button.pressed.connect(fn)
	Aurora.button(button,colors,primary)
	return button

func draw_page() -> void:
	if not visible: return
	var offset := scroll.scroll_vertical if scroll else 0
	if box:
		layer.remove_child(box)
		box.queue_free()
	size = Vector2i(dock.hud.get_viewport_rect().size)
	position = Vector2i.ZERO
	colors = dock.hud.aurora
	touch = ceilf(dock.hud.min_touch_canvas())
	var area:Rect2 = dock.hud.dock_pane(dock.hud._safe_rect()).grow(-10)
	var paper := Aurora.face(colors.solid,colors.solid,0)
	paper.set_content_margin_all(0)
	add_theme_stylebox_override("panel",paper)
	box = VBoxContainer.new()
	box.theme = Theme.new()
	box.theme.default_font = Face
	box.theme.default_font_size = roundi(minf(area.size.x/21,touch*0.36)*Prefs.text_factor())
	layer.add_child(box)
	box.position = area.position
	box.size = area.size
	var header := HBoxContainer.new()
	box.add_child(header)
	var title := Label.new()
	title.text = "Sound & accessibility"
	title.add_theme_color_override("font_color",colors.ink)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(title)
	header.add_child(action("Close",hide))
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	scroll.add_child(body)
	if confirm:
		body.add_child(action("Reset sound and these settings?",reset,true))
		body.add_child(action("Cancel",ask.bind(false)))
		return
	for key in ["music","ambience","sfx"]:
		slider(key,"Effects" if key=="sfx" else key.capitalize())
	body.add_child(action("Mute all   ·   "+("On" if mix._muted else "Off"),mute))
	for key in LABELS:
		body.add_child(action(LABELS[key]+"   ·   "+Prefs.values[key],cycle.bind(key)))
	body.add_child(action("Reset to defaults",ask.bind(true),true))
	scroll.set_deferred("scroll_vertical",offset)

func slider(key:String,title:String) -> void:
	var group := VBoxContainer.new()
	body.add_child(group)
	var label := Label.new()
	group.add_child(label)
	label.add_theme_color_override("font_color",colors.ink)
	var bar := HSlider.new()
	bar.name = key
	bar.accessibility_name = title
	bar.custom_minimum_size = Vector2.ONE*touch
	bar.value = roundf(mix._levels[key]*100)
	bar.scrollable = false
	label.text = "%s   %d%%"%[title,bar.value]
	for part in ["slider","grabber_area","grabber_area_highlight"]:
		var fill:Color = colors.track if part=="slider" else colors.accent
		var skin := Aurora.face(fill,colors.edge,8)
		skin.content_margin_top = touch*0.12
		skin.content_margin_bottom = touch*0.12
		bar.add_theme_stylebox_override(part,skin)
	for icon in ["grabber","grabber_highlight","grabber_disabled"]:
		bar.add_theme_icon_override(icon,ImageTexture.new())
	bar.add_theme_stylebox_override("focus",Aurora.face(Color.TRANSPARENT,colors.edge,10))
	bar.value_changed.connect(func(value):
		var levels:Dictionary = mix._levels.duplicate()
		levels[key] = value/100.
		mix.set_mix_levels(levels.music,levels.ambience,levels.sfx)
		label.text = "%s   %d%%"%[title,value])
	group.add_child(bar)

func mute() -> void:
	mix.set_muted(not mix._muted)
	draw_page()

func ask(value:bool) -> void:
	confirm = value
	draw_page()

func cycle(key:String) -> void:
	var choices:Array = Prefs.CHOICES[key]
	Prefs.values[key] = choices[(choices.find(Prefs.values[key])+1)%choices.size()]
	apply()

func reset() -> void:
	for key in Prefs.CHOICES: Prefs.values[key] = Prefs.CHOICES[key][0]
	mix.set_mix_levels(1.,1.,1.)
	mix.set_muted(false)
	confirm = false
	apply()

func apply() -> void:
	if Prefs.save()!=OK: push_warning("Device settings could not be saved")
	Prefs.cap()
	dock.hud.apply_aurora(dock.world.access.appearance)
	dock.hud.health_cue.text = "Low HP · Heal at hearth" if Prefs.cues() else "Return to the hearth to heal"
	dock.hud.apply_display_fonts()
	draw_page()
