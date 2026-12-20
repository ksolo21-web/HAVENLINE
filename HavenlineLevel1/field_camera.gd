extends RefCounted



const FOLLOW_RATE: = 8.6
const VELOCITY_RATE: = 10.0
const LEAD_SECONDS: = 0.35
const MAX_LEAD_METRES: = 2.1
const FOLLOW_SPEED_LIMIT: = 10.5
const DISCONTINUITY_METRES: = 4.5
const TARGET_RANGE: = 6.8
const MIN_SUBJECT_DEPTH := 3.0

var previous_feet: = Vector3.INF
var travel: = Vector3.ZERO
var last_camera_position := Vector3.INF
var warned_invalid_view := false
var depot_extra_span := 0.0

func _warn_view() -> void:
	if warned_invalid_view: return
	warned_invalid_view = true
	push_warning("The field camera ignored an invalid follow view.")

static func view_span(short_span: float, size: Vector2) -> Vector2:
	if not size.is_finite() or size.x <= 0.0 or size.y <= 0.0: return Vector2.ONE * short_span
	var aspect: = size.x / size.y
	return short_span * Vector2(maxf(aspect, 1.0), maxf(1.0 / aspect, 1.0))

static func screen_offset(value: Vector3, basis: Basis) -> Vector2:
	return Vector2(value.dot(basis.x), - value.dot(basis.y))

static func _screen_rect(area: Rect2, canvas: Rect2, span: Vector2) -> Rect2:
	return Rect2(((area.position - canvas.position) / canvas.size - Vector2(0.5, 0.5)) * span, area.size / canvas.size * span)

static func _limits(subject: Rect2, window: Rect2) -> Rect2:
	var least: = subject.end - window.end
	var most: = subject.position - window.position
	return Rect2(least, most - least)

static func _box(at: Vector3, feet: Vector3, basis: Basis, margin: Vector2) -> Rect2:
	return Rect2(screen_offset(at - feet, basis) - margin, margin * 2.0)

func _airborne_context(world, feet: Vector3, basis: Basis) -> Array[Rect2]:
	var owl = world.owl
	if not is_instance_valid(owl) or not owl.is_visible_in_tree():
		return []
	var action: String = owl.state
	var following_close: bool = action == "follow" and world.get_zoom_ratio() > 1.5
	var approaching: bool = action == "follow" and world.opening_hud.nearby_threat
	if not following_close and not approaching and action not in ["takeoff", "bank", "windup", "dive", "strike", "recover"]:
		return []
	var at: Vector3 = owl.global_position
	if feet.distance_to(at) > TARGET_RANGE:
		return []
	var lift: = 0.55 if following_close or action == "takeoff" else 0.18
	var subjects: Array[Rect2] = [_box(at + Vector3.UP * lift, feet, basis, Vector2(0.98, 0.68))]
	if is_instance_valid(owl.target) and feet.distance_to(owl.target.global_position) <= TARGET_RANGE:
		var target: Vector3 = owl.target.global_position


		if action in ["bank", "windup"]:
			var crest: Vector3 = target + owl.approach + Vector3.UP * 0.42
			subjects[0] = subjects[0].merge(_box(crest, feet, basis, Vector2(0.98, 0.58)))
		subjects.append(_box(target + Vector3.UP * 0.75, feet, basis, Vector2(0.65, 0.63)))
	return subjects

func _counter_closeup(counter, feet: Vector3, basis: Basis) -> Array[Rect2]:
	# At this zoom, keep the live order, meal and guest faces readable first.
	# Full-body silhouette coverage stays secondary to those interaction points.
	var points: Array[Rect2] = []
	var margin := Vector2(0.025, 0.025)
	for item in counter.queue:
		var order: Node3D = item.request
		if is_instance_valid(order) and order.visible:
			points.append(_box(order.global_position, feet, basis, margin))
			break
	points.append(_box(counter.transfer_focus(), feet, basis, margin))
	for index in mini(3, counter.queue.size()):
		var guest: Node3D = counter.queue[index].body
		if is_instance_valid(guest):
			points.append(_box(guest.global_position + Vector3.UP * 1.52, feet, basis, margin))
	return points

func _wolf_subjects(world, feet: Vector3, basis: Basis) -> Array[Rect2]:
	var bodies: Array[Rect2] = []
	for enemy in world.enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0: continue
		if feet.distance_to(enemy.global_position) > 8.0: continue
		var low := _box(enemy.global_position + Vector3.UP * 0.2, feet, basis, Vector2(0.55, 0.22))
		var high := _box(enemy.global_position + Vector3.UP * 0.85, feet, basis, Vector2(0.48, 0.24))
		bodies.append(low.merge(high))
	return bodies

func _context(world, feet: Vector3, basis: Basis) -> Array[Rect2]:
	var counter = world.counter
	if counter.active and counter.sale_order != 0 and counter.at_service(feet):
		return _counter_closeup(counter, feet, basis)
	var tracked: Vector3 = world.opening_hud.camp_dock.tracked_point()
	if tracked.is_finite() and feet.distance_to(tracked) <= TARGET_RANGE:
		return [_box(tracked, feet, basis, Vector2(0.52, 0.35))]
	if counter.active and not counter.queue.is_empty() and world.field_env.is_inside_camp(feet):
		if feet.distance_to(counter.service_point.global_position) <= 3.8 or counter.at_service(feet):
			if world.opening_hud.counter_objective_relocated:
				return _counter_closeup(counter, feet, basis)
			# The fence separates the guest from the worker. Preserve the handoff
			# and faces before fitting the full bodies on opposite sides of it.
			var result := _counter_closeup(counter, feet, basis)
			result.append(_box(counter.transfer_focus(), feet, basis, Vector2(0.48, 0.26)))
			var waiting: Array[Rect2] = []
			for item in counter.queue:
				var customer: Node3D = item.body
				if not is_instance_valid(customer): continue
				var sides: = Vector2(0.37, 0.075)
				var guest: = _box(customer.global_position, feet, basis, sides).merge(_box(customer.global_position + Vector3.UP * 1.59, feet, basis, sides))
				var order: Node3D = item.request
				if is_instance_valid(order) and order.visible:
					guest = guest.merge(_box(order.global_position + Vector3.UP * 0.31, feet, basis, Vector2(0.4, 0.22)))
					result.append(guest)
				else:
					result.append(_box(customer.global_position + Vector3.UP * 1.35, feet, basis, Vector2(0.34, 0.27)))
					waiting.append(guest)
			result.append_array(waiting)
			return result

	var focus: Dictionary = world.context.descriptor
	if focus.get("kind", "") in ["gather", "enemy"] and focus.has("position"):
		var point: Vector2 = focus.position
		var target: = Vector3(point.x, feet.y + 0.67, point.y)
		if Vector2(feet.x, feet.z).distance_to(point) <= TARGET_RANGE:
			return [_box(target, feet, basis, Vector2(0.78, 0.59))]
	var project: Node3D = world.carry.receivers.get(world.next_project)
	if is_instance_valid(project) and project.is_visible_in_tree() and feet.distance_to(project.global_position) <= TARGET_RANGE:
		var center: = screen_offset(project.global_position - feet, basis)
		var outline: = Rect2(center, Vector2.ZERO)
		var border: = project.get_node_or_null("Brackets") as MeshInstance3D
		if border and border.mesh:
			var box: = border.get_aabb()
			for x in [box.position.x, box.end.x]:
				for z in [box.position.z, box.end.z]:
					outline = outline.expand(screen_offset(border.to_global(Vector3(x, box.end.y, z)) - feet, basis))
		return [outline.grow(0.17)]
	var entrance: = Vector3.INF
	var distance: = 3.35
	for gate in world.gates:
		if not gate.active: continue
		var at: Vector3 = gate.global_position
		var reach: = feet.distance_to(at)
		if reach < distance:
			entrance = at + Vector3.UP * 0.64
			distance = reach
	if entrance.is_finite(): return [_box(entrance, feet, basis, Vector2(0.68, 0.44))]
	return []

static func quality_plate(button: Button) -> Rect2:
	var rect: = button.get_global_rect()
	var skin: = button.get_theme_stylebox("normal") as StyleBoxFlat

	if skin:
		rect = rect.grow_individual(skin.expand_margin_left, skin.expand_margin_top, skin.expand_margin_right, skin.expand_margin_bottom)
	return rect.grow(4.0)

static func _panel_rects(hud, canvas: Rect2, span: Vector2) -> Array[Rect2]:
	var controls: = [hud.plate, hud.objective, hud.camp_dock.nav, hud.camp_dock.build, 
		hud.get_node_or_null("HomeCompass")]
	if not hud.level_complete_compact:
		controls.append_array([hud.level_continue, hud.level_continue_offline, hud.level_complete_panel])
	var map: = hud.get_node_or_null("WorldMap") as Control
	if map: controls.append(map.mini)
	var result: Array[Rect2] = [_screen_rect(hud.counts_area.grow(7.0), canvas, span)]
	for control in controls:
		if is_instance_valid(control) and control.visible:
			var rect: Rect2 = hud.objective_home if control == hud.objective and hud.tutorial_prompt.visible else control.get_global_rect()
			result.append(_screen_rect(rect.grow(7.0), canvas, span))
	if is_instance_valid(hud.quality) and hud.quality.visible:
		result.append(_screen_rect(quality_plate(hud.quality), canvas, span))
	return result

static func _subtract(choices: Array[Vector2], start: float, end: float) -> Array[Vector2]:
	var remaining: Array[Vector2] = []
	for interval in choices:
		if start > interval.x: remaining.append(Vector2(interval.x, minf(interval.y, start)))
		if end < interval.y: remaining.append(Vector2(maxf(interval.x, end), interval.y))
	return remaining

static func _horizontal(subject: Rect2, view: Rect2, y: float, choices: Array[Vector2], panels: Array[Rect2]) -> Array[Vector2]:
	var edges: = _limits(subject, view)
	var result: Array[Vector2] = []
	if y < edges.position.y - 0.001 or y > edges.end.y + 0.001: return result
	for interval in choices:
		var fit: = Vector2(maxf(interval.x, edges.position.x), minf(interval.y, edges.end.x))
		if fit.x <= fit.y: result.append(fit)
	for panel in panels:
		if panel.position.y < subject.end.y - y - 0.001 and panel.end.y > subject.position.y - y + 0.001:
			result = _subtract(result, subject.position.x - panel.end.x, subject.end.x - panel.position.x)
			if result.is_empty(): break
	return result

static func _compose(subjects: Array[Rect2], view: Rect2, panels: Array[Rect2], wish: Vector2, dispatch := Rect2()) -> Vector2:


	var first: = _limits(subjects[0], view.grow( - 0.04))
	if not first.has_area(): return wish
	# Reserve horizontal sight of both endpoints before trying HUD pockets.
	# The player remains the first priority if the usable pane is too narrow.
	if dispatch.has_area():
		var rail := _limits(dispatch, view)
		var left := maxf(first.position.x, rail.position.x)
		var right := minf(first.end.x, rail.end.x)
		if right > left:
			first.position.x = left
			first.size.x = right - left
	var heights: = PackedFloat32Array([clampf(wish.y, first.position.y, first.end.y), first.position.y, first.end.y])
	for subject in subjects:
		var available: = _limits(subject, view)
		for edge in [available.position.y, available.end.y]:
			if edge > first.position.y and edge < first.end.y: heights.append(edge)
		for panel in panels:
			for edge in [subject.end.y - panel.position.y, subject.position.y - panel.end.y]:
				if edge > first.position.y and edge < first.end.y: heights.append(edge)
	var best: = wish.clamp(first.position, first.end)
	var highest: = 0
	var closest: = INF
	var full: = (1 << subjects.size()) - 1
	for y in heights:
		if highest == full and (y - wish.y) * (y - wish.y) >= closest: continue
		var ranges: Array[Vector2] = [Vector2(first.position.x, first.end.x)]
		var score: = 0
		for i in subjects.size():
			var allowed: = _horizontal(subjects[i], view, y, ranges, panels)
			if allowed.is_empty():
				if i == 0: break
				continue
			ranges = allowed
			score |= 1 << (subjects.size() - 1 - i)
		if score < highest or score == 0: continue
		for interval in ranges:
			var point: = Vector2(clampf(wish.x, interval.x, interval.y), y)
			var distance: = point.distance_squared_to(wish)
			if score > highest or distance < closest:
				best = point
				highest = score
				closest = distance
	return best

static func project_bounds(camera: Camera3D, bounds: AABB) -> Rect2:
	var low := Vector2.INF
	var high := -Vector2.INF
	for i in 8:
		var at := bounds.get_endpoint(i)
		if camera.is_position_behind(at): continue
		var pixel := camera.unproject_position(at)
		low = low.min(pixel)
		high = high.max(pixel)
	return Rect2(low, high - low) if low.is_finite() else Rect2()

func tutorial_subjects(world, objective_only := false) -> Array[Rect2]:
	var feet: Vector3 = world.actor.global_position
	var camera: Camera3D = world.camera
	var bounds: Array[AABB] = [AABB(feet - Vector3(0.36, 0.0, 0.36), Vector3(0.72, world.layout.actor_height, 0.72))]
	var camp = world.camp_layout
	var objective: String = world.opening_hud.objective_offer
	var step: String = world.tutorial.active_step
	for station in ["camp_cooker", "saw_bench", "quarry_drill", "storage_wood", "north_counter"]:
		if not camp.owned(station): continue
		if objective_only and station != "camp_cooker" and station != objective \
				and not (step == "plank" and station == "saw_bench"): continue
		var footprint: Rect2 = camp.placement_footprint(station, camp.center(station))
		bounds.append(AABB(Vector3(footprint.position.x, 0.0, footprint.position.y),
			Vector3(footprint.size.x, world.counter.GUARD_HEIGHT if station == "north_counter" else camp.building_height(station), footprint.size.y)))
	# The card may move after camera composition. Keep its new pocket off
	# the exterior line too, especially on the nearly square inner display.
	if world.counter.active and world.counter.at_service(feet):
		for index in mini(3, world.counter.queue.size()):
			var guest: Node3D = world.counter.queue[index].body
			if is_instance_valid(guest):
				bounds.append(AABB(guest.global_position + Vector3(-0.32, 1.2, -0.32), Vector3(0.64, 0.7, 0.64)))
	var shelf: Node3D = world.counter.hatch_shelf
	if world.counter.active and is_instance_valid(shelf) and shelf.is_visible_in_tree() \
			and (not objective_only or step in ["serve", "L2_serve"]):
		bounds.append(AABB(shelf.global_position - Vector3(0.44, 0.12, 0.70), Vector3(0.88, 0.44, 1.40)))
	var tender: Node3D = world.carry.receivers.get(world.opening_hud.objective_offer)
	if is_instance_valid(tender) and tender.is_visible_in_tree() and tender.has_node("Brackets"):
		var platform := tender.get_node("Brackets") as MeshInstance3D
		bounds.append(platform.global_transform * platform.get_aabb())
	var result: Array[Rect2] = []
	var viewport := camera.get_viewport().get_visible_rect()
	for subject in bounds:
		var pixels := project_bounds(camera, subject)
		if pixels.intersects(viewport): result.append(pixels)
	return result


# Frame the dispatch half of the outfeed at the unload mat. Use fixed
# endpoints so individual shipments never pull the camera around.
func _dispatch_area(world, feet: Vector3, basis: Basis) -> Rect2:
	if not world.depot or not world.depot.house.visible or not world.depot.at_apron(feet):
		return Rect2()
	var belts = world.settlement_loop.conveyors
	if not belts or not belts.paths.has("wood") or belts.paths.wood.size() < 2:
		return Rect2()
	var start: Vector3 = belts.paths.wood[0]
	var mid: Vector3 = belts._sample("wood", .5)
	var margin := Vector2(.35, .35)
	return _box(start, feet, basis, margin).merge(_box(mid, feet, basis, margin))


func update(world, dt: float) -> void :
	var feet: Vector3 = world.actor.global_position
	var camera: Camera3D = world.camera
	var canvas: = camera.get_viewport().get_visible_rect()
	if not feet.is_finite() or not is_finite(dt) or dt <= 0.0 or not canvas.has_area() or not canvas.size.is_finite() or not is_finite(camera.size) or camera.size <= 0.0:
		_warn_view()
		return
	var basis: = camera.global_basis
	var ground_up: = basis.y.slide(Vector3.UP)
	if ground_up.length_squared() < 0.01: return
	var hud = world.opening_hud
	var inset := minf(canvas.size.x, canvas.size.y) * 0.027
	var usable: Rect2 = hud._safe_rect().intersection(canvas).grow(-inset)
	if not usable.has_area(): return
	var dispatch := _dispatch_area(world, feet, basis)
	var warp := not previous_feet.is_finite() or feet.distance_squared_to(previous_feet) > DISCONTINUITY_METRES * DISCONTINUITY_METRES
	if dispatch.has_area() or depot_extra_span > 0.0:
		var normal: float = world.trial_camera.play_span / world.get_zoom_ratio()
		var extra := 0.0
		if dispatch.has_area():
			var area := dispatch.merge(Rect2(-.55, -2.0, 1.1, 2.2))
			var needed := (area.size + Vector2(.2,.2)) / view_span(1.0, canvas.size) * canvas.size / usable.size
			var fit := maxf(needed.x, needed.y)
			extra = maxf(0.0, minf(fit, world.trial_camera.play_span) - normal)
		depot_extra_span = extra if warp else move_toward(depot_extra_span, extra, FOLLOW_SPEED_LIMIT * dt)
		camera.size = minf(world.trial_camera.play_span, normal + depot_extra_span)
	var span: = view_span(camera.size, canvas.size)
	var counter = world.counter
	var closeup: bool = int(world.inventory.settlement.level) == 1 and world.get_zoom_ratio() > 1.5 and counter.active and not counter.queue.is_empty() and counter.at_service(feet)
	hud.set_counter_camera_focus(closeup)
	var view := _screen_rect(usable, canvas, span)
	var measured: = Vector3.ZERO if warp else ((feet - previous_feet).slide(Vector3.UP) / maxf(dt, 0.0001)).limit_length(8.0)
	var time: = minf(dt, 0.1)
	travel = Vector3.ZERO if warp else travel.lerp(measured, 1.0 - exp( - VELOCITY_RATE * time))
	previous_feet = feet
	var head: = float(world.layout.actor_height) * basis.y.y
	var lead: = Rect2(Vector2( - 0.51, - head - 0.105), Vector2(1.02, head + 0.205))
	if world.snow_truck.mounted: lead = Rect2(Vector2(-1.15, -1.7), Vector2(2.3, 1.98))
	var wish: = screen_offset((travel * LEAD_SECONDS).limit_length(MAX_LEAD_METRES), basis)
	wish.y -= minf(span.y * 0.05, camera.size * 0.13)
	if world.settlement_loop: wish.x += world.settlement_loop.completion.camera_shift
	var subjects: Array[Rect2] = [lead]
	var context: = _airborne_context(world, feet, basis)
	if dispatch.has_area():
		context.append(dispatch)
	else:
		context.append_array(_context(world, feet, basis))
	var wolves := _wolf_subjects(world, feet, basis)
	if not context.is_empty():
		wish += (context[0].get_center() * 0.23).limit_length(camera.size * 0.17)
	subjects.append_array(context)
	subjects.append_array(wolves)
	var panels := _panel_rects(hud, canvas, span)
	if not wolves.is_empty() and is_instance_valid(hud.thumbstick) and hud.thumbstick.visible:
		panels.append(_screen_rect(hud.thumbstick.get_global_rect().grow(10.0), canvas, span))
	var desired := _compose(subjects, view, panels, wish, dispatch)
	var base: Vector3 = feet + world.camera_follow_offset
	var from: = screen_offset(camera.global_position - base, basis)
	var shift: = desired if warp or not from.is_finite() else from.lerp(desired, 1.0 - exp( - FOLLOW_RATE * time))
	var permitted: = _limits(lead, view)
	if permitted.has_area(): shift = shift.clamp(permitted.position, permitted.end)
	var next: = base + basis.x * shift.x - ground_up * (shift.y / ground_up.length_squared())
	if not next.is_finite():
		_warn_view()
		if last_camera_position.is_finite(): camera.global_position = last_camera_position
		return
	var depth := (next - feet).dot(basis.z)
	next += basis.z * maxf(0.0, MIN_SUBJECT_DEPTH - depth)
	camera.global_position = next if warp or not camera.global_position.is_finite() else camera.global_position.move_toward(next, FOLLOW_SPEED_LIMIT * time)
	last_camera_position = camera.global_position
	if hud.tutorial_prompt.visible and world.camp_active:
		if not hud.place_tutorial_card(tutorial_subjects(world)):
			hud.place_tutorial_card(tutorial_subjects(world, true))
