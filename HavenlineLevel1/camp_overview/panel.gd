extends PopupPanel
## Read-only. Even the refresh timer exists only for the lifetime of this popup.

const Report = preload("res://camp_overview/report.gd")
const Aurora = preload("res://field_aurora.gd")
const Objective = preload("res://field_hud_objective.gd")
const Face = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
const TABS := ["Production", "Raids", "Build"]

var dock
var colors: Dictionary
var layer := Control.new()
var page: VBoxContainer
var scroll: ScrollContainer
var body: VBoxContainer
var indicator: ProgressBar
var tabs: Array[Button] = []
var close: Button
var selected := 0
var current := {}
var touch: float
var font: int
var gap: int

func open(host) -> void:
	name = "CampOverview"
	dock = host
	host.world._release_field_gestures()
	host.add_child(self)
	popup_hide.connect(queue_free)
	layer.theme = Theme.new()
	layer.theme.default_font = Face
	add_child(layer)
	host.hud.get_viewport().size_changed.connect(layout, CONNECT_DEFERRED)
	popup(Rect2i(host.hud.get_viewport_rect()))
	layout()
	var pulse := Timer.new()
	add_child(pulse)
	pulse.timeout.connect(refresh)
	pulse.start(1.0)

func layout() -> void:
	if not visible: return
	var hud = dock.hud
	var area: Rect2 = hud.dock_pane(hud.hud_pane(hud._safe_rect(), false))
	# Fractional stretch can truncate the embedded window by a physical pixel.
	# Extend only the backing surface. All controls still use the safe pane.
	size = Vector2i(hud.get_viewport_rect().size.ceil()) + Vector2i.ONE
	position = Vector2i.ZERO
	colors = dock.colors
	touch = ceilf(hud.min_touch_canvas())
	gap = maxi(6, roundi(minf(touch * 0.14, area.size.x * 0.018)))
	area = area.grow(-gap * 1.5)
	var scale := 1.15 if dock.world.access.values.large_ui else 1.0
	font = roundi(minf(area.size.x / 21.5, touch * 0.36) * scale)
	layer.theme.default_font_size = font
	var paper := Aurora.face(colors.solid, colors.solid, 0)
	paper.set_content_margin_all(0)
	paper.set_border_width_all(0)
	add_theme_stylebox_override("panel", paper)
	if page:
		layer.remove_child(page)
		page.queue_free()
		tabs.clear()
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", gap)
	layer.add_child(page)
	page.position = area.position
	page.size = area.size
	var header := row(page)
	var title := stack(header)
	label(title, "LEVEL %d   /   SNOW CAMP" % dock.world.inventory.settlement.level, colors.accent, 0.78)
	label(title, "Camp overview", colors.ink, 1.37)
	close = button(header, "Close", hide)
	close.custom_minimum_size.x = touch * 1.55
	var nav := row(page)
	for index in TABS.size():
		var tab := button(nav, TABS[index], select_tab.bind(index))
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.append(tab)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	# Read-only scroll position. The whole list remains the swipe target.
	indicator = meter(page, 0.0)
	indicator.custom_minimum_size.y = maxf(3, gap * 0.32)
	scroll.get_v_scroll_bar().changed.connect(update_progress)
	scroll.get_v_scroll_bar().value_changed.connect(update_progress.unbind(1))
	body = stack(scroll)
	body.add_theme_constant_override("separation", gap)
	select_tab(selected)

func update_progress() -> void:
	var bar := scroll.get_v_scroll_bar()
	indicator.visible = bar.max_value > bar.page
	if indicator.visible: indicator.value = (bar.value + bar.page) / bar.max_value

func select_tab(index: int) -> void:
	selected = index
	for i in tabs.size():
		Aurora.button(tabs[i], colors, i == index)
		tabs[i].accessibility_name = TABS[i] + (" selected" if i == index else "")
	current = {}
	scroll.scroll_vertical = 0
	refresh()

func refresh() -> void:
	if not visible or not is_instance_valid(dock.world): return
	var world = dock.world
	var view: Dictionary
	match selected:
		0: view = Report.production(dock)
		1: view = Report.readiness(world.encounters.raids.clock, world.inventory.carried, world.inventory.complete(Report.P.TOWER))
		2: view = Report.planner(world)
	if current == view: return
	current = view
	var offset := scroll.scroll_vertical
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	match selected:
		0: production()
		1: raids()
		2: build_plan()
	scroll.set_deferred("scroll_vertical", offset)

func button(parent: Control, text: String, action: Callable) -> Button:
	var control := Button.new()
	control.text = text
	control.add_theme_font_size_override("font_size", mini(font, floori(page.size.x / 20)))
	control.custom_minimum_size = Vector2.ONE * touch
	control.pressed.connect(action)
	Aurora.button(control, colors)
	parent.add_child(control)
	return control

func row(parent: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", gap)
	parent.add_child(line)
	return line

func stack(parent: Control) -> VBoxContainer:
	var group := VBoxContainer.new()
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_theme_constant_override("separation", gap / 3)
	parent.add_child(group)
	return group

func label(parent: Control, text: String, color: Color, factor := 1.0, wrap := true) -> void:
	var line := Label.new()
	line.text = text
	line.add_theme_color_override("font_color", color)
	line.add_theme_font_size_override("font_size", roundi(font * factor))
	if wrap:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(line)

func card(featured := false) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style := Aurora.face(colors.land if featured else colors.surface, colors.grid, gap + 4)
	style.set_content_margin_all(gap * 1.25)
	panel.add_theme_stylebox_override("panel", style)
	body.add_child(panel)
	return stack(panel)

func summary(art: String, heading: String, caption: String) -> void:
	var line := row(card(true))
	var tile: int = Objective.ART[art]
	var texture := AtlasTexture.new()
	texture.atlas = Objective.ATLAS
	texture.region = Rect2(tile % 4 * Objective.TILE, tile / 4 * Objective.TILE, Objective.TILE, Objective.TILE)
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2.ONE * touch * 1.14
	line.add_child(image)
	var copy := stack(line)
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	label(copy, heading, colors.ink, 1.2)
	label(copy, caption, colors.muted, 0.93)

func heading(parent: Control, title: String, status: String) -> void:
	var line := row(parent)
	label(line, title, colors.ink, 1.08)
	label(line, status, colors.accent, 0.94, false)

func meter(parent: Control, fraction: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = fraction
	bar.custom_minimum_size.y = gap * 0.65
	for key in ["background", "fill"]:
		var color: Color = colors.grid if key == "background" else colors.health
		var skin := Aurora.face(color, color, gap / 3)
		skin.set_content_margin_all(0)
		bar.add_theme_stylebox_override(key, skin)
	parent.add_child(bar)
	return bar

func price(bill: Dictionary) -> String:
	# Keep a quantity beside its material when the bill wraps on a cover screen.
	var words := PackedStringArray()
	for item in Report.P.price_text(bill).split(" · ", false):
		words.append(item.replace(" ", "\u00a0"))
	return " · ".join(words)

func production() -> void:
	var n: int = current.stations.size()
	if n == 0:
		summary("Build cooker", "No workshops yet", "Open Build to see your next projects.")
	else:
		var blocked := "1 blocked belt" if current.blocked == 1 else "%d blocked belts" % current.blocked
		summary("Build saw bench", "%d of %d workshops running" % [current.running, n],
			"%d low on supplies   ·   %s" % [current.low, blocked])
	for station: Dictionary in current.stations:
		var group := card()
		heading(group, station.title, station.state + (" · Low supply" if station.low else ""))
		label(group, "Input  %d / %d      Output  %d / %d" % [station.input, Report.Rules.HOPPER_CAPACITY,
			station.output, Report.Logistics.WORK_RACK], colors.muted, 0.94)
		if not station.hint.is_empty(): label(group, station.hint, colors.ink, 0.93)
	if current.has("refinery"):
		var refinery := card()
		heading(refinery, "Storehouse refinery", current.refinery.state)
		label(refinery, "%d crude oil   ·   %d fuel in storage" % [current.refinery.crude, current.refinery.fuel], colors.muted, 0.94)
	if current.belts.is_empty(): return
	label(body, "Conveyors", colors.ink, 1.16)
	body.get_child(-1).name = "Conveyors"
	for lane: Dictionary in current.belts:
		var group := card()
		heading(group, lane.title, lane.state)
		if not lane.hint.is_empty(): label(group, lane.hint, colors.muted)

func raids() -> void:
	summary("Build watchtower", current.status, "Watchtower   ·   " + current.tower)
	if current.repairs.is_empty():
		label(card(), "No damage to repair.", colors.ink)
		return
	var total := card()
	label(total, "All repairs   ·   " + price(current.total), colors.ink)
	var need := price(current.missing)
	label(total, "Enough in your pack" if need.is_empty() else "Pack short   ·   " + need, colors.accent)
	label(total, "Stand near each site inside camp to repair it.", colors.muted, 0.91)
	for site: Dictionary in current.repairs:
		var group := card()
		heading(group, site.title, "%d / %d HP" % [site.hp, site.max_hp])
		meter(group, float(site.hp) / site.max_hp)
		label(group, site.action + "   ·   " + price(site.bill), colors.ink)
		if not site.missing.is_empty():
			label(group, "Short   ·   " + price(site.missing), colors.muted, 0.93)

func build_plan() -> void:
	if current.projects.is_empty():
		summary("Build storehouse", "No open projects", "New plans appear when their plots open.")
		return
	summary("Build storehouse", "%d of %d supplied" % [current.ready, current.projects.size()],
		"Each plan checks the same pack and storehouse. Nothing is reserved.")
	for project: Dictionary in current.projects:
		var group := card()
		heading(group, project.title.replace("level-up pad", "level-up\u00a0pad"), "%d%% paid" % floori(snappedf(project.paid * 100.0, 0.0001)))
		meter(group, project.paid)
		label(group, "Remaining   ·   " + price(project.due), colors.ink)
		if project.missing.is_empty():
			label(group, "Materials ready. Visit the plot to pay.", colors.accent, 0.94)
		for kind: String in project.missing:
			var amount := price({kind: project.missing[kind]})
			label(group, "Need %s   ·   %s" % [amount, Report.SOURCES[kind]], colors.muted, 0.94)
