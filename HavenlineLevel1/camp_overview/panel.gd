extends PopupPanel
## Overview tabs are read-only. The Journal handles explicit player choices.

const Report = preload("res://camp_overview/report.gd")
const Aurora = preload("res://field_aurora.gd")
const Objective = preload("res://field_hud_objective.gd")
const Face = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
const TABS := ["Production", "Raids", "Build", "Journal"]
var journal

var gestures := preload("res://camp_overview/panel_touch.gd").new()
var details: VBoxContainer
var summary_area: VBoxContainer
var dock
var colors: Dictionary
var layer := Control.new()
var page: VBoxContainer
var scroll: ScrollContainer
var body: VBoxContainer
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
	host.add_child(self)
	popup_hide.connect(queue_free)
	layer.theme = Theme.new()
	layer.theme.default_font = Face
	add_child(layer)
	add_child(gestures)
	host.hud.get_viewport().size_changed.connect(layout, CONNECT_DEFERRED)
	popup(Rect2i(host.hud.get_viewport_rect()))
	layout()
	var pulse := Timer.new()
	add_child(pulse)
	pulse.timeout.connect(refresh)
	pulse.start(1.0)

func layout() -> void:
	if not visible or is_queued_for_deletion(): return
	var y := scroll.scroll_vertical if scroll else 0
	var focused := gui_get_focus_owner()
	var tab_focus := tabs.find(focused) if is_instance_valid(focused) else -1
	var hud = dock.hud
	var safe: Rect2 = hud.dock_pane(hud._safe_rect())
	var area: Rect2 = hud.hud_pane(safe, false)
	var right: Rect2 = hud.hud_pane(safe, true)
	var split := right != area
	# Fractional stretch can truncate the embedded window by a physical pixel.
	# Extend only the backing surface. All controls still use the safe pane.
	size = Vector2i(hud.get_viewport_rect().size.ceil()) + Vector2i.ONE
	position = Vector2i.ZERO
	colors = dock.colors
	touch = ceilf(hud.min_touch_canvas())
	gap = maxi(6, roundi(minf(touch * 0.14, area.size.x * 0.018)))
	area = area.grow(-gap * 1.5)
	right = right.grow(-gap * 1.5)
	var scale := maxf(hud.applied_font_scale, 1.15 if dock.world.access.values.large_ui else 1.0)
	font = roundi(minf(area.size.x / 21.5, touch * 0.36) * scale)
	layer.theme.default_font_size = font
	var paper := Aurora.face(colors.solid, colors.solid, 0)
	paper.set_content_margin_all(0)
	paper.set_border_width_all(0)
	add_theme_stylebox_override("panel", paper)
	if page:
		if details != page:
			layer.remove_child(details)
			details.queue_free()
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
	details = page
	if split:
		details = VBoxContainer.new()
		details.add_theme_constant_override("separation", gap)
		layer.add_child(details)
		details.position = right.position
		details.size = right.size
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	var rail := scroll.get_v_scroll_bar()
	var track := Aurora.face(colors.solid, colors.solid, 5)
	var thumb := Aurora.face(colors.track, colors.track, 5)
	for style in [track, thumb]:
		style.content_margin_left = 5
		style.content_margin_right = 5
	rail.add_theme_stylebox_override("scroll", track)
	for part in ["grabber", "grabber_highlight", "grabber_pressed"]:
		rail.add_theme_stylebox_override(part, thumb)
	details.add_child(scroll)
	gestures.bind(scroll)
	body = stack(scroll)
	body.add_theme_constant_override("separation", gap)
	summary_area = stack(page) if split else body
	summary_area.add_theme_constant_override("separation", gap)
	select_tab(selected, true)
	scroll.set_deferred("scroll_vertical", y)
	if tab_focus >= 0: tabs[tab_focus].grab_focus()

func select_tab(index: int, resize := false) -> void:
	if not resize: journal = null
	selected = index
	for i in tabs.size():
		Aurora.button(tabs[i], colors, i == index)
		tabs[i].accessibility_name = TABS[i] + (" selected" if i == index else "")
	current = {}
	scroll.scroll_vertical = 0
	if index == 3:
		if not journal: journal = load("res://campaign/journal.gd").new()
		journal.draw(self)
	else: refresh()

func refresh() -> void:
	if selected == 3 or not visible or not is_instance_valid(dock.world): return
	var world = dock.world
	var view: Dictionary
	match selected:
		0: view = Report.production(dock)
		1: view = Report.readiness(world.encounters.raids.clock, world.inventory.carried, world.inventory.complete(Report.P.TOWER))
		2: view = Report.planner(world)
	if current == view: return
	current = view
	var offset := scroll.scroll_vertical
	for group in [body, summary_area] if body != summary_area else [body]:
		for child in group.get_children():
			group.remove_child(child)
			child.queue_free()
	match selected:
		0: production()
		1: raids()
		2: build_plan()
	scroll.set_deferred("scroll_vertical", offset)

func button(parent: Control, text: String, action: Callable) -> Button:
	var control := Button.new()
	control.text = text
	control.set_meta(&"owns_font_scale", true)
	control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	line.set_meta(&"owns_font_scale", true)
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
	(summary_area if featured else body).add_child(panel)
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
	# Leave short statuses at their intrinsic width. Longer ones can wrap
	# alongside the title instead of pushing its last words off the pane.
	var width := Face.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(font * 0.94)).x
	label(line, status, colors.accent, 0.94, width > details.size.x * 0.45)
	line.get_child(-1).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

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
		var caption := "%d of %d workshops running" % [current.running, n]
		if not current.get("recipes", []).is_empty():
			caption = "%d of %d base workshops running" % [current.running, n]
		summary("Build saw bench", caption,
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
		if current.refinery.has("hint"): label(refinery, current.refinery.hint, colors.ink)
	if current.has("income"):
		if not current.recipes.is_empty():
			label(body, "Workshop recipes", colors.ink, 1.16)
			for recipe: Dictionary in current.recipes:
				var group := card()
				heading(group, String(recipe.kind).capitalize(), recipe.status)
				label(group, "%d in stock   ·   %s" % [recipe.stock, bundles(recipe.bill)], colors.muted)
				if not recipe.missing.is_empty(): label(group, "Need " + bundles(recipe.missing), colors.ink)
			work_orders_link()
		var income := card()
		label(income, "Storehouse income", colors.ink, 1.08)
		for kind: String in current.income:
			heading(income, kind.capitalize(), "%.2f / min" % current.income[kind])
	if current.belts.is_empty(): return
	label(body, "Conveyors", colors.ink, 1.16)
	body.get_child(-1).name = "Conveyors"
	for lane: Dictionary in current.belts:
		var group := card()
		heading(group, lane.title, lane.state)
		if lane.has("counts"): label(group, lane.counts, colors.muted)
		if not lane.hint.is_empty(): label(group, lane.hint, colors.muted)

func raids() -> void:
	var title: String = current.status
	if dock.world.encounters.raids.clock.phase == "warning": title = "Raid at " + title
	summary("Build watchtower", title, "Watchtower   ·   " + current.tower)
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
		heading(group, "Watchtower" if site.title == "Tower" else site.title, "%d / %d HP" % [site.hp, site.max_hp])
		meter(group, float(site.hp) / site.max_hp)
		label(group, site.action + "   ·   " + price(site.bill), colors.ink)
		if not site.missing.is_empty():
			label(group, "Short   ·   " + price(site.missing), colors.muted, 0.93)

func bundles(bill: Dictionary) -> String:
	var words := PackedStringArray()
	for kind: String in bill:
		var material := kind.replace("_", " ")
		if kind in ["planks", "blocks"] and bill[kind] == 1: material = material.trim_suffix("s")
		if kind == "frame" and bill[kind] != 1: material = "frames"
		words.append("%d %s" % [bill[kind], material])
	return " · ".join(words)

func work_orders_link() -> void:
	var link := button(summary_area, "Open work orders", open_orders)
	link.name = "OpenWorkOrders"

func open_orders() -> void:
	hide()
	dock.choose(Report.Orders.KEY)

func source_hint(kind: String, missing: Dictionary, rubber_selected: bool) -> String:
	# Fuel and rubber share one refinery. Keep the current recipe going
	# first when the bill needs both, then explain how to switch.
	if rubber_selected:
		if kind == "rubber": return "Keep Rubber selected and supply crude oil."
		if kind == "fuel":
			if missing.has("rubber"): return "After making rubber, stop Rubber in Work orders to resume fuel."
			return "Stop Rubber in Work orders to resume fuel production."
	elif kind == "rubber" and missing.has("fuel"):
		return "After making fuel, select Rubber in Work orders."
	return Report.SOURCES[kind]

func build_plan() -> void:
	var late: Dictionary = current.campaign
	if not late.is_empty():
		summary("Build storehouse", late.objective, "%d / %d orders served" % [late.served, late.goal])
		if not late.finished: work_orders_link()
	elif current.projects.is_empty():
		summary("Build storehouse", "No open projects", "New plans appear when their plots open.")
		return
	else:
		summary("Build storehouse", "%d of %d supplied" % [current.ready, current.projects.size()],
			"Each plan checks the same pack and storehouse. Nothing is reserved.")
	if current.projects.is_empty() and summary_area != body:
		label(card(), "All construction paid." if late.finished else "No open projects", colors.ink)
	for project: Dictionary in current.projects:
		var work: bool = project.get("work_order", false)
		var group := card()
		heading(group, project.title.replace("level-up pad", "level-up pad"), "%d%% paid" % floori(snappedf(project.paid * 100.0, 0.0001)))
		meter(group, project.paid)
		if work:
			label(group, "Bundles left   ·   " + bundles(project.due), colors.ink)
		else:
			label(group, "Remaining   ·   " + price(project.due), colors.ink)
		if project.missing.is_empty():
			label(group, "Materials ready. Pay in Work orders." if work else "Materials ready. Visit the plot to pay.", colors.accent, 0.94)
		for kind: String in project.missing:
			var shortfall := {kind: project.missing[kind]}
			var amount := bundles(shortfall) if work else price(shortfall)
			var hint := source_hint(kind, project.missing, late.get("fuel_paused", false))
			label(group, "Need %s   ·   %s" % [amount, hint], colors.muted, 0.94)
