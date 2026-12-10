extends Panel


const Route: = preload("res://field_home_route.gd")
const TYPE: = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
const POINTER: = [Vector2(12, 0), Vector2(-8, 8), Vector2(-4, 0), Vector2(-8, -8)]
const OCTANTS: = ["right", "lower right", "down", "lower left", "left", "upper left", "up", "upper right"]
const PANEL_HEIGHT: = 47.0
const LABEL_LEFT: = 49.0
const LABEL_RIGHT: = 13.0
const TYPE_SIZE: = 24
var route: = Route.new()
var world
var hud
var needle: = Polygon2D.new()
var label: = Label.new()
var route_width: = 0.0
var meters: = -1
var destination: = ""
var octant: = -1
var at_plot: = false
var spoken_destination: = ""
var cargo_path: = PackedVector2Array()
var cargo_origin: = Vector2.INF
var cargo_apron: = Vector2.INF
var cargo_gate: = -2
var cargo_revision: = -1
var cargo_build_count: = -1
const CARGO_REPLAN_DISTANCE: = 0.16
const CARGO_CHOICE: = "Gather more or return to the storehouse."
var cargo_choice_shown: = false
var colors: = preload("res://field_aurora.gd").LIGHT

func install(host, owner_hud) -> void :
	world = host
	hud = owner_hud
	name = "HomeCompass"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


	var longest: = 0.0
	for title: String in ["Camp gate", "Camp plot", "Snow garage", "Storehouse"]:
		for digit in 10:
			var example: = "%s  %s m" % [title, str(digit).repeat(4)]
			longest = maxf(longest, TYPE.get_string_size(example, HORIZONTAL_ALIGNMENT_LEFT, -1, TYPE_SIZE).x)
	route_width = LABEL_LEFT + ceilf(longest) + LABEL_RIGHT
	size = Vector2(route_width, PANEL_HEIGHT)
	var skin: = StyleBoxFlat.new()
	skin.bg_color = Color("#214359ee")
	skin.border_color = Color("#a3bbc1")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(18)
	skin.border_width_bottom = 2
	add_theme_stylebox_override("panel", skin)
	needle.polygon = POINTER
	needle.color = Color("#ffcf80")
	needle.position = Vector2(25, 23.5)
	add_child(needle)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", TYPE)
	label.add_theme_font_size_override("font_size", TYPE_SIZE)
	label.add_theme_color_override("font_color", Color("#f5f6ed"))
	label.position = Vector2(LABEL_LEFT, 0)
	label.size = Vector2(size.x - LABEL_LEFT - LABEL_RIGHT, size.y)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(label)
	hide()
	hud.layout_finished.connect(reflow)
	reflow()

func set_palette(palette: Dictionary) -> void :
	colors = palette
	var skin: = get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	skin.bg_color = colors.panel
	skin.border_color = colors.edge
	add_theme_stylebox_override("panel", skin)
	needle.color = colors.accent
	label.add_theme_color_override("font_color", colors.ink)
	queue_redraw()

func _draw() -> void :
	draw_circle(Vector2(25, 23.5), 16.0, colors.track, true, -1, true)
	draw_arc(Vector2(25, 23.5), 16.0, 0.0, TAU, 40, colors.edge, 1.0, true)

func reflow() -> void :
	var safe: Rect2 = hud._safe_rect()
	var ticket_bottom: float = hud.objective.position.y + hud.objective.size.y
	position = Vector2(roundf(safe.position.x), roundf(ticket_bottom + 8.0))

	var chosen: bool = destination.is_empty() and not hud.camp_dock.tracking.is_empty()
	if world.field_ready and (hud.nearby_threat or destination == "Storehouse" or chosen):
		var right: Vector2 = hud.counts_area.end
		var aligned_x: = right.x - size.x
		var minimum_x: = ceilf(maxf(hud.plate.position.x + hud.plate.size.x, hud.objective.position.x + hud.objective.size.x) + 8.0)

		var x: = maxf(floorf(aligned_x), minimum_x)
		var pane: Rect2 = hud.hud_pane(safe, true)
		if x >= pane.position.x and x <= ceilf(aligned_x) and x + size.x <= safe.end.x:
			position = Vector2(x, ceilf(right.y + 8.0))

	# Large text can push the objective and its compass onto the horizontal
	# Fold crease. Resume directly below the reserved band in that case.
	var band: Rect2 = hud._fold_band()
	if band.size.x > band.size.y and Rect2(position,size).intersects(band):
		position.y = ceilf(band.end.y)

func _process(_dt: float) -> void :
	refresh()

func refresh() -> void :
	_refresh_destination()
	if cargo_choice_shown and not world.context.can_unload(world, false):
		cargo_choice_shown = false
	if hud.event_caption and hud.event_caption.visible and hud.event_caption.accessibility_name == CARGO_CHOICE:
		if hud.nearby_threat or not hud.camp_dock.tab.is_empty() or world.field_env.is_inside_camp(world.actor.global_position) or world.player_hp <= 0 or not cargo_choice_shown:
			hud.hide_event_caption()

	if hud.prioritize_compass(visible and (destination == "Storehouse" or destination.is_empty())):
		reflow()

func _refresh_destination() -> void :
	if not world.field_ready or hud.camp_dock.tab == "Accessibility" or (world.camp_layout and world.camp_layout.active) or world.closing or world.persist_blocked or world.player_hp <= 0 or world.reset_time > 0:
		hide()
		return
	var feet: Vector3 = world.actor.global_position
	if world.world_map and not world.world_map.data.waypoint.is_empty():
		var data = world.world_map.data
		var guide: Dictionary = data.guide
		if guide.has("aim"):
			var target: Vector3 = guide.aim
			var camera: Camera3D = world.camera
			var angle: = (camera.unproject_position(target) - camera.unproject_position(data.feet())).angle()
			var short_name: = str(guide.name)
			if guide.get("waiting", false): short_name = str(guide.via)
			if short_name.strip_edges().is_empty():
				hide()
				return
			label.text = "%s · ~%d m" % [short_name, maxi(1, roundi(guide.distance))]
			label.accessibility_name = "%s, %s on screen" % [label.text, OCTANTS[posmod(roundi(angle / (PI / 4.0)), 8)]]
			needle.rotation = angle
			needle.show()
			_fit_waypoint_label()
			return
		if guide.has("reason"):
			label.text = "Waypoint · " + str(guide.reason)
			label.accessibility_name = label.text
			needle.hide()
			_fit_waypoint_label()
			return
	if world.world_map and not world.world_map.data.arrival.is_empty():
		label.text = world.world_map.data.arrival
		label.accessibility_name = label.text
		needle.hide()
		_fit_waypoint_label()
		return
	needle.show()
	if world.snow_truck.mounted:
		feet = world.snow_truck.body.global_position
		if world.snow_truck.parked() or not route.update(world, Vector2(feet.x, feet.z), true):
			hide()
		else:
			_show_route(feet, "Snow garage")
		return
	var selected: Vector3 = hud.camp_dock.tracked_point()
	if selected.is_finite():
		var caption: String = hud.camp_dock.tracking_name.strip_edges()
		if caption.is_empty():
			hide()
			return
		if feet.distance_to(selected) < 1.65:
			hud.camp_dock.tracking = ""
		else:
			var aim_at: = selected
			var distance: = feet.distance_to(selected)
			var from_inside: bool = world.field_env.is_inside_camp(feet)
			var to_inside: bool = world.camp_active and world.camp_layout.bounds().has_point(Vector2(selected.x, selected.z))
			if to_inside and not from_inside and route.update(world, Vector2(feet.x, feet.z)):
				aim_at = Vector3(route.direction_target.x, feet.y, route.direction_target.y)
				distance = route.distance
			elif from_inside and not to_inside:
				var shortest: = INF
				for gate in world.gates:
					if not gate.active: continue
					var gate_at: Vector3 = gate.global_position
					var via: = feet.distance_to(gate_at) + gate_at.distance_to(selected)
					if via < shortest:
						shortest = via
						aim_at = gate_at
						distance = via
			elif from_inside and to_inside:
				aim_at = world.camp_layout.next_waypoint(feet, selected)
			var bearing: Vector2 = world.camera.unproject_position(aim_at) - world.camera.unproject_position(feet)
			needle.rotation = bearing.angle()
			label.text = "%s  %d m" % [caption, roundi(distance)]
			size.x = maxf(route_width, ceilf(TYPE.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TYPE_SIZE).x) + LABEL_LEFT + LABEL_RIGHT)
			label.size.x = size.x - LABEL_LEFT - LABEL_RIGHT
			label.accessibility_name = label.text
			destination = ""
			reflow()
			show()
			return
	if world.field_env.is_inside_camp(feet):
		if not _show_warehouse_route(feet, true): hide()
		return
	var flat: = Vector2(feet.x, feet.z)
	if not route.update(world, flat):
		hide()
		return
	if not world.camp_active:
		var ticket = hud.ticket
		var hearth: Vector3 = world.field_env.buy_anchor.global_position
		var direct_goal: bool = route.direction_target.distance_squared_to(Vector2(hearth.x, hearth.z)) < 0.03


		if route.distance < 9.0 and direct_goal and ticket.heading == "Build hearth" and not ticket.bearing.is_empty():
			if ticket.guide_supplies_bearing:
				ticket.guide_supplies_bearing = false
				hud.reflow()
			hide()
			return
		at_plot = route.distance < (2.05 if at_plot else 1.55)
		if at_plot:
			hide()
			return
	if hud.ticket.guide_supplies_bearing == world.camp_active:
		hud.ticket.guide_supplies_bearing = not world.camp_active
		hud.reflow()
	if not world.camp_active or not _show_warehouse_route(feet, false):
		_show_route(feet, "Camp gate" if world.camp_active else "Camp plot")

func _fit_waypoint_label() -> void :
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var desired: = ceilf(TYPE.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TYPE_SIZE).x)
	size.x = minf(hud._safe_rect().size.x, desired + LABEL_LEFT + LABEL_RIGHT)
	label.size.x = maxf(1.0, size.x - LABEL_LEFT - LABEL_RIGHT)
	destination = ""
	reflow()
	show()

func _show_route(feet: Vector3, next_name: String) -> void :
	var aim: = Vector3(route.direction_target.x, feet.y, route.direction_target.y)
	_point_to(feet, aim, route.distance, next_name)

func _show_warehouse_route(feet: Vector3, inside: bool) -> bool:
	if hud.nearby_threat or not world.depot.house or world.depot.house.tier < 1: return false
	if world.depot.at_loading_area(feet) or not world.context.can_unload(world): return false

	var focus: Dictionary = world.context.descriptor
	if not String(focus.get("kind", "")).is_empty():
		if focus.kind != "gather" or focus.state not in ["blocked_range", "blocked_movement"]: return false
	if not _prepare_warehouse_path(feet, inside): return false
	var origin: = Vector2(feet.x, feet.z) if inside else cargo_origin
	var distance: = origin.distance_to(cargo_path[1]) if inside else route.distance + origin.distance_to(cargo_path[1])
	for i in range(2, cargo_path.size()): distance += cargo_path[i - 1].distance_to(cargo_path[i])
	var waypoint: Vector2 = cargo_path[1] if inside else route.direction_target
	var aim: = Vector3(waypoint.x, feet.y, waypoint.y)
	if not inside and not cargo_choice_shown and hud.camp_dock.tab.is_empty() and world.context.can_unload(world, false):
		show_cargo_choice()
	_point_to(feet, aim, distance, "Storehouse", "Storehouse" if inside else "Storehouse via camp gate")
	return true

func _prepare_warehouse_path(feet: Vector3, inside: bool) -> bool:
	var start: = feet
	if not inside:
		if route.gate_index < 0: return false
		start = world.gates[route.gate_index].global_position
	var apron: Vector3 = world.depot.apron.global_position
	var origin: = Vector2(start.x, start.z)
	var gate: = -1 if inside else route.gate_index
	var floor_plan = world.camp_layout
	var current_map: bool = cargo_revision == floor_plan.route_revision and cargo_build_count == world.inventory.build_order.size()
	var reuse: bool = current_map and gate == cargo_gate and Vector2(apron.x, apron.z) == cargo_apron
	if reuse and not origin.is_equal_approx(cargo_origin):

		reuse = inside and origin.distance_squared_to(cargo_origin) < CARGO_REPLAN_DISTANCE * CARGO_REPLAN_DISTANCE and cargo_path.size() >= 2
		if reuse:
			var corner: = cargo_path[1]
			reuse = (corner - origin).dot(corner - cargo_origin) > 0.0 and is_equal_approx(floor_plan.route_radius, 0.26) and floor_plan._clear(origin, corner)
	if not reuse:
		cargo_path = floor_plan.walking_path(start, apron)
		cargo_origin = origin
		cargo_apron = Vector2(apron.x, apron.z)
		cargo_gate = gate
		cargo_revision = floor_plan.route_revision
		cargo_build_count = world.inventory.build_order.size()
	return cargo_path.size() >= 2

func can_offer_cargo_choice() -> bool:
	if not world.field_ready or not world.camp_active or not world.depot.house or world.depot.house.tier < 1: return false
	if hud.nearby_threat or world.player_hp <= 0 or world.reset_time > 0.0 or world.persist_blocked or world.closing or world.snow_truck.mounted: return false
	var feet: Vector3 = world.actor.global_position
	if world.field_env.is_inside_camp(feet) or not world.context.can_unload(world, false): return false
	return route.update(world, Vector2(feet.x, feet.z)) and _prepare_warehouse_path(feet, false)

func show_cargo_choice() -> void :

	if hud.event_caption and hud.event_caption.visible and hud.event_caption.accessibility_name != CARGO_CHOICE: return
	hud.show_event_caption("Gather more or store cargo", CARGO_CHOICE, true)
	cargo_choice_shown = true

func _point_to(feet: Vector3, aim: Vector3, distance: float, next_name: String, direction_name: = "") -> void :
	if next_name.strip_edges().is_empty():
		hide()
		return
	var camera: Camera3D = world.camera
	var angle: = (camera.unproject_position(aim) - camera.unproject_position(feet)).angle()
	if absf(angle_difference(needle.rotation, angle)) > 0.003: needle.rotation = angle
	var next_meters: = maxi(1, roundi(distance))
	var spoken: String = next_name if direction_name.is_empty() else direction_name
	var next_octant: = posmod(roundi(angle / (PI / 4.0)), 8)
	if destination != next_name or meters != next_meters:
		destination = next_name
		meters = next_meters
		label.text = "%s  %d m" % [destination, meters]
		size.x = route_width
		label.size.x = size.x - LABEL_LEFT - LABEL_RIGHT
		octant = -1
	if octant != next_octant or spoken_destination != spoken:
		octant = next_octant
		spoken_destination = spoken
		label.accessibility_name = "%s, %d metres, %s on screen" % [spoken, meters, OCTANTS[octant]]
	reflow()
	show()
