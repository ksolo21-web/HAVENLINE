extends Control


const MapData = preload("res://field_map_data.gd")
const Aurora = preload("res://field_aurora.gd")
const TYPE = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
const FULL_LEGEND: = "◆ Camp   ■ Build   ▲ Resources   ● Crew   ◇ Prey   ! Danger   + Cargo"
const COMPACT_LEGEND: = "◆ Camp   ■ Build   ▲ Resources   ● Crew\n◇ Prey   ! Danger   + Cargo"
const MARK_COLORS: = {"Camp": Color("#ffad6d"), "Build": Color("#ffd081"), "Resources": Color("#89d4a1"), 
	"Crew": Color("#b7d9ff"), "Prey": Color("#efdbac"), "Danger": Color("#ffb0a4"), "Cargo": Color("#ded0fc")}

class Plot extends Control:
	var owner_map: Control
	var miniature: = false
	func _draw() -> void :
		owner_map.draw_plot(self, miniature)

var world
var hud
var data: = MapData.new()
var colors: Dictionary = Aurora.LIGHT
var expanded: = false
var mini: = Button.new()
var preview: = Plot.new()
var mini_label: = Label.new()
var modal: = Panel.new()
var shade: = ColorRect.new()
var map: = Plot.new()
var title: = Label.new()
var clock_line: = Label.new()
var status: = Label.new()
var detail: = Label.new()
var legend: = Label.new()
var close_button: = Button.new()
var filter_button: = Button.new()
var next_button: = Button.new()
var center_button: = Button.new()
var zoom_in: = Button.new()
var zoom_out: = Button.new()
var waypoint_button: = Button.new()
var clear_button: = Button.new()
var fingers: = {}
var blocked: = {}
var captured: = -2
var candidate: = ""
var center: = Vector2.ZERO
var span: = 48.0
var elapsed: = 0.0
var shore: = PackedVector2Array()
var trees: = PackedVector2Array()
var water: = PackedVector2Array()
## 0.10.9 perf: the river outline has ~2350 points. Triangulating it on every
## minimap redraw (every 0.28 s and on every HUD reflow, i.e. each pickup) cost
## ~14 ms of main-thread CPU. The outline is fixed in world space and the map
## only scales and offsets it, so triangulate once and reuse the indices.
var fill_indices: = {}
var cluster_centers: = {}
var keyboard_reset: = false
var previous_go_back: = true

func install(host, owner_hud) -> void :
	world = host
	hud = owner_hud
	data.world = host
	name = "WorldMap"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(mini)
	_button(mini, "", "Open World 1 map", open_map)
	mini_label.text = "Map  ↗"
	mini_label.mouse_filter = MOUSE_FILTER_IGNORE
	mini_label.add_theme_font_override("font", TYPE)
	mini_label.add_theme_font_size_override("font_size", 23)
	mini_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview.owner_map = self
	preview.miniature = true
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	preview.clip_contents = true
	mini.add_child(preview)
	mini.add_child(mini_label)
	mini_label.minimum_size_changed.connect(reflow, CONNECT_DEFERRED)
	add_child(shade)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.color = Color("#1122359b")
	add_child(modal)
	modal.mouse_filter = MOUSE_FILTER_IGNORE
	modal.accessibility_name = "World 1 map. World stays active."
	map.owner_map = self
	map.clip_contents = true
	map.mouse_filter = MOUSE_FILTER_IGNORE
	modal.add_child(map)
	for label in [title, clock_line, status, detail, legend]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.add_theme_font_override("font", TYPE)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		modal.add_child(label)
	title.text = "World 1"
	clock_line.add_theme_font_size_override("font_size", 20)
	clock_line.text = "World stays active"
	legend.text = FULL_LEGEND
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legend.accessibility_name = "Map legend. Diamond Camp, square Build, triangle Resources, circle Crew, hollow diamond Prey, exclamation Danger, plus Cargo."
	legend.add_theme_font_size_override("font_size", 21)
	title.add_theme_font_size_override("font_size", 31)
	detail.add_theme_font_size_override("font_size", 24)
	status.add_theme_font_size_override("font_size", 24)
	for button in [close_button, filter_button, next_button, center_button, zoom_in, zoom_out, waypoint_button, clear_button]:
		modal.add_child(button)
	_button(close_button, "Close", "Close map", close_map)
	_button(filter_button, "All", "Filter map markers", _next_filter)
	_button(next_button, "Next", "Select next map marker", _next_marker)
	_button(center_button, "Center", "Center map on player", _recenter)
	_button(zoom_in, "+", "Zoom map in", _step_zoom.bind(0.76))
	_button(zoom_out, "−", "Zoom map out", _step_zoom.bind(1.32))
	_button(waypoint_button, "Set waypoint", "Set selected waypoint", _set_waypoint)
	_button(clear_button, "Clear", "Clear waypoint", _clear_waypoint)
	shade.hide()
	modal.hide()
	data.restore(world.inventory.world_state.get("navigation"))
	set_palette(hud.aurora)
	reflow()

func _button(button: Button, caption: String, description: String, action: Callable) -> void :
	button.text = caption
	button.accessibility_name = description
	button.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_theme_font_override("font", TYPE)
	button.add_theme_font_size_override("font_size", 23)
	button.pressed.connect(action)

func set_palette(palette: Dictionary) -> void :
	colors = palette
	for button in [mini, close_button, filter_button, next_button, center_button, zoom_in, zoom_out, waypoint_button, clear_button]:
		Aurora.button(button, colors, button == waypoint_button)
	for label in [title, clock_line, detail, status, legend, mini_label]:
		label.add_theme_color_override("font_color", colors.ink)
	modal.add_theme_stylebox_override("panel", Aurora.face(colors.solid, colors.edge, 18))
	preview.queue_redraw()
	map.queue_redraw()

func reflow() -> void :
	if not hud: return
	var safe: Rect2 = hud._safe_rect()
	var tap: float = maxf(hud.min_touch_canvas(), 46.0)
	var mini_width: = maxf(116.0, tap + 26.0)
	var mini_height: = maxf(112.0, tap + 28.0)
	mini.size = Vector2(mini_width, mini_height)
	mini.position = Vector2(safe.end.x - mini_width, safe.position.y)
	preview.position = Vector2(4, 4)
	# Keep the full enlarged label inside the existing map button.
	var label_height := maxf(29.0, ceilf(mini_label.get_minimum_size().y))
	var caption_top := mini_height - label_height - 2.0
	preview.size = Vector2(mini_width - 8.0, caption_top - preview.position.y - 2.0)
	_place(mini_label, 10.0, caption_top, mini_width - 20.0, label_height)
	var changed: = modal.position != safe.position or modal.size != safe.size
	modal.position = safe.position
	modal.size = safe.size
	var margin: = 10.0
	var w: = maxf(1.0, safe.size.x - 2.0 * margin)
	var h: = safe.size.y
	var close_width: = maxf(80.0, tap)
	_place(title, margin, margin - 3.0, w - close_width - 8.0, 31.0)
	_place(clock_line, margin, margin + 27.0, w - close_width - 8.0, 24.0)
	_place(close_button, margin + w - close_width, margin, close_width, tap)
	var controls: = [filter_button, next_button, center_button, zoom_out, zoom_in]
	var lengths: = [maxf(124.0, tap), maxf(72.0, tap), maxf(84.0, tap), tap, tap]
	var tool_y: = margin + maxf(tap, 55.0) + 6.0
	var x: = margin
	for i in controls.size():
		if x + lengths[i] > w + margin and x > margin:
			x = margin
			tool_y += tap + 6.0
		_place(controls[i], x, tool_y, lengths[i], tap)
		x += lengths[i] + 5.0
	var legend_y: = tool_y + tap + 3.0
	var compact_legend: = w < 760.0
	var legend_height: = 54.0 if compact_legend else 28.0
	# 0.10.10: the legend's marker glyphs are not in TYPE, so every reshape asks
	# the system for fallback fonts (~16-25 ms on desktop, not cached). Sizing the
	# label forces that reshape, and a collapsed map reflowed with the HUD (for
	# example the first "Wolves nearby" chip after the player can move). Only lay
	# the legend out while the map is open; open_map() reflows first.
	if expanded:
		# 0.10.11: a legend first laid out on open still carried the minimum
		# height it wrapped to at its unplaced width (~1331 px), so _place was
		# clamped to that and the centred text drew over the map. Set the width,
		# drop the cached minimum, then size it so the wrap is measured at w.
		legend.size = Vector2(maxf(1.0, w), legend.size.y)
		legend.update_minimum_size()
		legend.text = COMPACT_LEGEND if compact_legend else FULL_LEGEND
		legend.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if compact_legend else TextServer.OVERRUN_TRIM_ELLIPSIS
		_place(legend, margin, legend_y, w, legend_height)
	var top: = legend_y + legend_height + 3.0
	var footer: = tap + 58.0
	_place(map, margin, top, w, maxf(1.0, h - top - footer - margin))
	var text_y: = h - footer - margin
	_place(status, margin, text_y, w, 29.0)
	_place(detail, margin, text_y + 29.0, w, 29.0)
	var clear_width: = maxf(70.0, tap)
	_place(waypoint_button, margin, text_y + 58.0, w - clear_width - 6.0, tap)
	_place(clear_button, margin + w - clear_width, text_y + 58.0, clear_width, tap)
	if changed: cancel_gestures()
	preview.queue_redraw()
	map.queue_redraw()

func _place(control: Control, x: float, y: float, w: float, h: float) -> void :
	control.position = Vector2(x, y)
	control.size = Vector2(maxf(1.0, w), maxf(1.0, h))

func _process(delta: float) -> void :
	if not world.field_ready: return
	mini.visible = not expanded and not world.camp_layout.active and world.reset_time <= 0.0
	if expanded and (world.closing or world.reset_time > 0.0 or world.persist_blocked):
		close_map()
	data.advance_notice(delta)
	elapsed -= delta
	if elapsed <= 0.0:
		elapsed = 0.28
		data.refresh( not expanded)
		_refresh_text()
		preview.queue_redraw()
		map.queue_redraw()

func open_map() -> void :
	if expanded or not mini.visible or world.persist_blocked or hud.camp_dock.tab == "Accessibility": return
	expanded = true
	previous_go_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	world._release_field_gestures()
	world.actor.velocity = Vector3.ZERO
	hud.camp_dock.dismiss()
	hud.thumbstick.hide()
	_recenter()
	data.refresh()
	reflow()
	shade.show()
	modal.show()
	mini.hide()
	_refresh_text()
	hud.set_map_focus(true)
	close_button.grab_focus()

func close_map() -> void :
	if not expanded: return
	expanded = false
	get_tree().quit_on_go_back = previous_go_back
	world._release_field_gestures()
	keyboard_reset = true
	modal.hide()
	shade.hide()
	mini.show()
	hud.set_map_focus(false)
	mini.grab_focus()
	_save()

func cancel_gestures() -> void :
	for id in fingers: blocked[id] = true
	if captured != -2: blocked[captured] = true
	fingers.clear()
	captured = -2
	candidate = ""

func _save() -> void :
	world._checkpoint_lifecycle()

func _next_filter() -> void :
	var categories: Array = MapData.CATEGORIES
	data.category = categories[(categories.find(data.category) + 1) % categories.size()]
	_refresh_text()
	map.queue_redraw()
	_save()

func _visible_markers() -> Array[String]:
	var ids: Array[String] = []
	for id: String in data.markers:
		if data.category == "All" or data.markers[id].group == data.category:
			ids.append(id)
	return ids

func _next_marker() -> void :
	var ids: = _visible_markers()
	if ids.is_empty(): return
	ids.sort()
	_pick(ids[(ids.find(data.selected) + 1) % ids.size()])
	center = data.markers[data.selected].at
	map.queue_redraw()

func _pick(id: String) -> void :
	if id.is_empty() or not data.markers.has(id): return
	data.selected = id
	data.arrival = ""
	_refresh_text()
	map.queue_redraw()
	_save()

func _set_waypoint() -> void :
	if not data.markers.has(data.selected): return
	data.waypoint = data.selected
	data.arrival = ""
	data.refresh()
	_refresh_text()
	map.queue_redraw()
	_save()

func _clear_waypoint() -> void :
	data.waypoint = ""
	data.guide.clear()
	data.arrival = ""
	_refresh_text()
	map.queue_redraw()
	_save()

func _recenter() -> void :
	center = MapData.flat(data.feet())
	map.queue_redraw()

func _step_zoom(factor: float) -> void :
	_zoom(factor, map.size * 0.5, map.size * 0.5)

func _zoom(factor: float, old_point: Vector2, new_point: Vector2) -> void :
	var fixed: = _world_at(old_point)
	span = clampf(span * factor, 14.0, 1024.0)
	center += fixed - _world_at(new_point)
	_bound_center()
	map.queue_redraw()

func _bound_center() -> void :
	var limit: float = world.layout.snow_extent_half
	center = center.clamp(Vector2.ONE * - limit, Vector2.ONE * limit)

func _refresh_text() -> void :
	filter_button.text = data.category + "  ▾"
	filter_button.accessibility_name = "Filter map markers. " + data.category
	next_button.disabled = _visible_markers().is_empty()
	clock_line.text = "World stays active · Wolves nearby" if hud.nearby_threat else "World stays active"
	status.text = "No waypoint set"
	if not data.arrival.is_empty(): status.text = data.arrival
	if not data.waypoint.is_empty():
		var mark: Dictionary = data.markers.get(data.waypoint, {})
		var info: = data.guide
		if info.has("reason"): status.text = "Waypoint · " + info.reason
		elif info.has("distance"):
			status.text = "Waypoint · ~%d m" % roundi(info.distance)
			if info.get("waiting", false): status.text = "Waypoint · Waiting for " + info.via
		if not mark.is_empty(): status.accessibility_name = "%s. %s" % [mark.name, status.text]
	else:
		status.accessibility_name = status.text
	var selected: Dictionary = data.markers.get(data.selected, {})
	detail.text = "Select a marker" if selected.is_empty() else "%s %s%s" % [
		MapData.GLYPHS[selected.group], selected.name, " · " + selected.status if not selected.status.is_empty() else ""]
	detail.accessibility_name = detail.text
	waypoint_button.disabled = selected.is_empty()
	waypoint_button.text = "Replace waypoint" if not data.waypoint.is_empty() and data.waypoint != data.selected else "Set waypoint"
	clear_button.disabled = data.waypoint.is_empty()

func _factor() -> float:
	return maxf(1.0, minf(map.size.x, map.size.y)) / span

func _world_at(p: Vector2) -> Vector2:
	return center + (p - map.size * 0.5) / _factor()

func _as_point(area: Vector2, at: Vector2, origin: Vector2, factor: float) -> Vector2:
	return area * 0.5 + (at - origin) * factor

func _update_water() -> void :
	if water.is_empty() and not world.river.sections.is_empty():
		var lines: PackedVector3Array = world.river.sections
		for row in lines: water.append(Vector2(row.x, row.y))
		for i in range(lines.size() - 1, -1, -1): water.append(Vector2(lines[i].x, lines[i].z))
	if trees.is_empty():
		for p: Vector2 in world.field_env.FOREST_BANKS: trees.append(p)
		for p: Vector2 in world.field_env.FOREST_UNDERSTORY: trees.append(p)
	if shore.is_empty() and world.lakeshore:
		shore = world.lakeshore.shore

func draw_plot(surface: Control, miniature: bool) -> void :
	if not world or not world.field_ready: return
	_update_water()
	var area: = surface.size
	var factor: = minf(area.x, area.y) / 33.0 if miniature else _factor()
	var here: = MapData.flat(data.feet())
	var origin: = here if miniature else center
	surface.draw_rect(Rect2(Vector2.ZERO, area), colors.land)
	if not miniature:
		var step: = 10.0 if span < 100.0 else 100.0
		var span_m: = area / factor
		var first: = ((center - span_m * 0.5) / step).floor() * step
		var start: = _as_point(area, first, origin, factor)
		for i in range(ceili(span_m.x / step) + 2):
			var x: = start.x + i * step * factor
			surface.draw_line(Vector2(x, 0), Vector2(x, area.y), colors.grid)
		for i in range(ceili(span_m.y / step) + 2):
			var y: = start.y + i * step * factor
			surface.draw_line(Vector2(0, y), Vector2(area.x, y), colors.grid)
	for shape: PackedVector2Array in [water, shore]:
		if shape.size() < 3: continue
		_draw_fill(surface, shape, area * 0.5 - origin * factor, factor, colors.water)
	var inside_plot: = Rect2(Vector2.ZERO, area)
	if miniature or span < 140.0:
		for p in trees:
			var projected: = _as_point(area, p, origin, factor)
			if inside_plot.has_point(projected):
				surface.draw_circle(projected, clampf(factor * 0.55, 1.5, 5.0), colors.grove, true, -1, true)
	var river = world.river
	var ford: PackedVector2Array = river.crossing_approaches(0.0)
	if ford.size() == 2 and span < 350.0:
		var a: = _as_point(area, ford[0], origin, factor)
		var b: = _as_point(area, ford[1], origin, factor)
		surface.draw_line(a, b, colors.solid, maxf(2.0, factor * river.CROSSING_HALF_WIDTH * 1.6), true)
	if world.camp_active:
		var bounds: Rect2 = world.camp_layout.bounds()
		surface.draw_rect(Rect2(_as_point(area, bounds.position, origin, factor), bounds.size * factor), colors.trail, false, 1.5)
	var on_map: = Rect2(Vector2.ZERO, area).grow(-8.0)
	var clusters: = {}
	if not miniature: cluster_centers.clear()
	var ids: Array = _visible_markers() if not miniature else data.markers.keys()
	for id: String in ids:
		var mark: Dictionary = data.markers[id]
		var point: = _as_point(area, mark.at, origin, factor)
		if not on_map.has_point(point): continue
		var cell: = (point / (17.0 if miniature else 39.0)).floor()
		if not clusters.has(cell): clusters[cell] = []
		clusters[cell].append([id, point])
	for items: Array in clusters.values():
		var entry: Array = items[0]
		for item: Array in items:
			if item[0] == data.selected or item[0] == data.waypoint:
				entry = item
				break
		var id: String = entry[0]
		var p: Vector2 = entry[1]
		if not miniature: cluster_centers[id] = p
		_draw_marker(surface, p, data.markers[id], id, items.size(), miniature)
	var player: = _as_point(area, here, origin, factor)
	if not miniature and data.guide.has("aim"):
		var next: = _as_point(area, MapData.flat(data.guide.aim), origin, factor)
		surface.draw_dashed_line(player, next, colors.trail, 2.5, 7.0, true, true)
	if on_map.has_point(player):
		var angle: = data.heading().angle()
		var arrow: = PackedVector2Array([Vector2(10, 0), Vector2(-6, 6), Vector2(-3, 0), Vector2(-6, -6)])
		for i in arrow.size(): arrow[i] = player + arrow[i].rotated(angle)
		surface.draw_colored_polygon(arrow, Color("#0c57a6"))
		arrow.append(arrow[0])
		surface.draw_polyline(arrow, Color.WHITE, 1.4, true)
	surface.draw_string(TYPE, Vector2(9, 19), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, colors.ink)
	if not miniature:
		var ruler: = clampf(span * 0.18, 3.0, 100.0)
		surface.draw_line(Vector2(12, area.y - 12), Vector2(12 + ruler * factor, area.y - 12), colors.ink, 2.0)
		surface.draw_string(TYPE, Vector2(12, area.y - 18), "%d m" % roundi(ruler), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, colors.ink)

## Same triangles draw_colored_polygon() would produce for the projected
## outline (_as_point is a uniform scale plus offset, which keeps the
## triangulation valid), drawn through a canvas transform.
func _draw_fill(surface: Control, shape: PackedVector2Array, offset: Vector2, factor: float, color: Color) -> void :
	var key: = [shape.size(), shape[0], shape[shape.size() - 1]]
	var cached: Array = fill_indices.get(shape.size(), [])
	if cached.is_empty() or cached[0] != key:
		cached = [key, Geometry2D.triangulate_polygon(shape)]
		fill_indices[shape.size()] = cached
	var indices: PackedInt32Array = cached[1]
	if indices.is_empty(): return
	surface.draw_set_transform(offset, 0.0, Vector2(factor, factor))
	RenderingServer.canvas_item_add_triangle_array(surface.get_canvas_item(), indices, shape, PackedColorArray([color]))
	surface.draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_marker(surface: Control, p: Vector2, mark: Dictionary, id: String, cluster: int, small: bool) -> void :
	var radius: = 8.0 if small else 13.0
	var active: = id == data.selected or id == data.waypoint
	if active: surface.draw_circle(p, radius + 4.0, colors.accent, true, -1, true)
	surface.draw_circle(p, radius, Color("#172b42"), true, -1, true)
	var glyph: String = MapData.GLYPHS[mark.group]
	if not small and cluster > 1 and not active: glyph = str(cluster)
	var size_px: = 14 if small else 20
	var glyph_width: = TYPE.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	surface.draw_string(TYPE, p + Vector2( - glyph_width * 0.5, 0.34 * size_px), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, MARK_COLORS[mark.group])
	if active and not small:
		var label_x: = p.x + radius + 6.0
		var width: = TYPE.get_string_size(mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 12.0
		if label_x + width > surface.size.x - 3.0: label_x = p.x - radius - 6.0 - width
		label_x = clampf(label_x, 1.0, maxf(1.0, surface.size.x - width - 1.0))
		var rect: = Rect2(Vector2(label_x, p.y - 13), Vector2(width, 26))
		surface.draw_rect(rect, colors.solid)
		surface.draw_string(TYPE, rect.position + Vector2(6, 19), mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, colors.ink)

func _pick_at(global_point: Vector2) -> void :
	var point: = global_point - map.global_position
	var nearest: = maxf(24.0, hud.min_touch_canvas() * 0.5)
	var selected: = ""
	for id: String in cluster_centers:
		var distance: = point.distance_to(cluster_centers[id])
		if distance < nearest:
			nearest = distance
			selected = id
	_pick(selected)

func allows_keyboard_movement() -> bool:
	if not keyboard_reset: return true
	for key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]:
		if Input.is_physical_key_pressed(key): return false
	keyboard_reset = false
	return true

func handle(event: InputEvent) -> bool:
	if event is InputEventKey:
		if event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_BACK] and expanded:
			close_map()
			return true
		if event.pressed and not event.echo and event.physical_keycode == KEY_M:
			if expanded: close_map()
			else: open_map()
			return true
		return false
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse or event is InputEventGesture):
		return false
	if event.device == InputEvent.DEVICE_ID_EMULATION: return expanded
	if event is InputEventMagnifyGesture:
		if expanded and map.get_global_rect().has_point(event.position) and event.factor > 0.0:
			var local: Vector2 = event.position - map.global_position
			_zoom(1.0 / event.factor, local, local)
		return expanded
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if expanded and event.pressed and map.get_global_rect().has_point(event.position):
			var at: Vector2 = event.position - map.global_position
			_zoom(0.84 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.19, at, at)
		return expanded or (mini.visible and mini.get_global_rect().has_point(event.position))
	var drag: = event is InputEventScreenDrag or event is InputEventMouseMotion
	if not drag and not (event is InputEventScreenTouch or event is InputEventMouseButton): return expanded
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT: return expanded
	var id: int = event.index if event is InputEventScreenTouch or event is InputEventScreenDrag else -1
	var point: Vector2 = event.position
	if blocked.has(id):
		if not drag:
			if not event.pressed:
				blocked.erase(id)
				return true

			blocked.erase(id)
		else:
			return true
	if not expanded and not (id == captured or ( not drag and event.pressed and _can_open_at(point))):
		return false
	if drag:
		if fingers.has(id):
			var gesture: Dictionary = fingers[id]
			var previous: Vector2 = gesture.at
			var old_span: = _pinch_span()
			var old_mid: = _pinch_mid()
			gesture.at = point
			gesture.moved = gesture.moved or point.distance_squared_to(gesture.start) > 49.0
			if old_span > 5.0 and _pinch_span() > 5.0:
				_zoom(old_span / _pinch_span(), old_mid - map.global_position, _pinch_mid() - map.global_position)
			elif fingers.size() == 1 and gesture.moved:
				center -= (point - previous) / _factor()
				_bound_center()
				map.queue_redraw()
		return true
	var canceled: bool = event is InputEventScreenTouch and event.canceled
	if canceled or not event.pressed:
		if id == captured:
			var request: = candidate
			captured = -2
			candidate = ""
			if not canceled and not request.is_empty(): _activate(request, point)
		if fingers.has(id):
			var handled: Dictionary = fingers[id]
			fingers.erase(id)
			if not canceled and not handled.moved: _pick_at(point)
		return true
	if not expanded:
		if captured == -2:
			captured = id
			candidate = "open"
		elif id != captured:
			blocked[id] = true
	elif map.get_global_rect().has_point(point) and fingers.size() < 2 and captured == -2:
		fingers[id] = {"at": point, "start": point, "moved": false}
		if fingers.size() > 1:
			for item: Dictionary in fingers.values(): item.moved = true
	elif captured == -2 and fingers.is_empty():
		candidate = _button_at(point)
		if not candidate.is_empty(): captured = id
	return true

func _can_open_at(point: Vector2) -> bool:
	return mini.visible and hud.camp_dock.tab != "Accessibility" and mini.get_global_rect().has_point(point)

func _pinch_span() -> float:
	if fingers.size() != 2: return 0.0
	var pair: = fingers.values()
	return (pair[0].at as Vector2).distance_to(pair[1].at)

func _pinch_mid() -> Vector2:
	if fingers.size() != 2: return Vector2.ZERO
	var pair: = fingers.values()
	return ((pair[0].at as Vector2) + (pair[1].at as Vector2)) * 0.5

func _button_at(p: Vector2) -> String:
	for button in [close_button, filter_button, next_button, center_button, zoom_in, zoom_out, waypoint_button, clear_button]:
		if not button.disabled and button.get_global_rect().has_point(p): return str(button.get_index())
	return ""

func _activate(request: String, p: Vector2) -> void :
	if request == "open":
		if mini.get_global_rect().has_point(p): open_map()
	elif request == _button_at(p):
		var button: = modal.get_child(request.to_int()) as Button
		button.pressed.emit()
