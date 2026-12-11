extends RefCounted
## Authored World 1 plan in metres. The XZ fence is the authority for occupancy.
const PATH := "res://levels/data/world1_camp_catalog.json"
const LOCKED_COPY := "resources, or Gems"
# The 3.0 m storehouse-to-gate gap moved every south gate 1.6 m south into a
# rectangular bulge; the rest of the south palisade stayed on its old line.
# Fixtures built into that line (the snow garage) use palisade_z(), not the gate.
const SOUTH_GATE_RECESS := 1.6
static var data: Dictionary = {}


static func _init_data() -> void:
	if data.is_empty():
		data = JSON.parse_string(FileAccess.get_file_as_string(PATH))


static func plan(level: int) -> Dictionary:
	_init_data()
	return data.levels[str(clampi(level, 1, 50))]


static func point(values: Array) -> Vector2:
	return Vector2(float(values[0]), float(values[1]))


static func conveyor_tender(id: String, level: int, extent: int) -> Vector2:
	_init_data()
	var tender: Dictionary = data.conveyor_tenders.get(id, {})
	if tender.is_empty() or tender.level != level or tender.extent != extent: return Vector2.INF
	return point(tender.xz)


static func polygon(values: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for value: Array in values:
		var vertex := point(value)
		if result.is_empty() or not result[-1].is_equal_approx(vertex):
			result.append(vertex)
	return result


static func bounds(fence: PackedVector2Array) -> Rect2:
	var result := Rect2(fence[0], Vector2.ZERO)
	for vertex in fence:
		result = result.expand(vertex)
	return result


static func overview_bounds(layout: Dictionary) -> Rect2:
	var result := bounds(polygon(layout.fence))
	for outline: Array in layout.apron:
		result = result.merge(bounds(polygon(outline)))
	return result


static func play_span(layout: Dictionary) -> float:
	var size := bounds(polygon(layout.fence)).size
	return clampf(0.45 * maxf(size.x, size.y), 8.0, 18.0)


static func slot(layout: Dictionary, key: String) -> Dictionary:
	for row: Dictionary in layout.slots:
		if key == row.offer or key == row.id:
			return row
	# Optional placements never replace the default provider's offer lookup.
	for row: Dictionary in layout.get("counter_alternates", []):
		if key == row.id:
			return row
	return {}


# Existing resource purchase receipts are the plot authority on this branch.
const PLOT_RECEIPTS := {
	2: "L2_project_1", 3: "L3_project_1", 4: "L4_project_1", 6: "L6_project_1",
	7: "meal_conveyor", 8: "L8_project_1", 9: "supply_conveyors", 10: "L10_project_2",
}

static func extent_level(inventory) -> int:
	var level := clampi(int(inventory.settlement.get("level", 1)), 1, 50)
	# Grandfathered workshops can own the drill or tower before the campaign
	# unlock. Use the published east-wing floor containing their service slots,
	# including the same paid slots in a Level 2 admission saved before the
	# plot is bought. Entering Level 2 or merely buying equipment there does
	# not open the wing; an existing supported save must attest its old slot.
	if level < 9 and inventory.complete("supply_conveyors"):
		return 9
	if level < 7 and inventory.complete("meal_conveyor"):
		return 7
	if level == 1 and (inventory.complete("quarry_drill") or inventory.complete("watchtower")):
		return 2
	if level == 2 and not inventory.complete(PLOT_RECEIPTS[2]):
		var saved_layout: Variant = inventory.world_state.get("layout", {})
		if saved_layout is Dictionary:
			for equipment: String in ["quarry_drill", "watchtower"]:
				var saved_slot: Variant = saved_layout.get(equipment)
				if not saved_slot is Dictionary or not inventory.complete(equipment): continue
				var authored := slot(plan(2), equipment)
				if not authored.is_empty() and saved_slot.get("slot") == authored.id:
					return 2
	var receipt: String = PLOT_RECEIPTS.get(level, "")
	# Admission implies earlier levels' required receipts, including saves
	# created before layouts stored a slot ID.
	return level - 1 if not receipt.is_empty() and not inventory.complete(receipt) else level


static func gate_position(layout: Dictionary, id: String) -> Vector2:
	match id:
		"gate-south":
			return Vector2(0.0, float(layout.south_gate_z))
		"gate-west-civilian":
			return point(data.west_gate)
		"gate-east":
			var fence := polygon(layout.fence)
			var east := bounds(fence).end.x
			for i in fence.size():
				var a := fence[i]
				var b := fence[(i + 1) % fence.size()]
				if is_equal_approx(a.x, east) and is_equal_approx(b.x, east) and absf(a.y - b.y) >= 4.0:
					return a.lerp(b, 0.5)
	return Vector2.INF


static func counter_site(layout: Dictionary, at: Vector2) -> Dictionary:
	for row: Dictionary in layout.get("counter_alternates", []):
		if point(row.xz).is_equal_approx(at):
			return row
	return {}


static func counter_lane(layout: Dictionary = {}, at := Vector2.INF) -> Dictionary:
	_init_data()
	var lane: Dictionary = data.lane
	var alternate := counter_site(layout, at)
	return lane.merged(alternate.lane, true) if not alternate.is_empty() else lane


static func exterior_counter_service(level: int, at: Vector2) -> Dictionary:
	var layout := plan(level)
	var alternate := counter_site(layout, at)
	var site: String = alternate.get("id", "")
	for route: Dictionary in data.exterior_counter_service:
		if level >= int(route.levels.front()) and level <= int(route.levels.back()) and route.get("slot", "") == site:
			return route
	return {}


static func west_fence_at(layout: Dictionary, z: float) -> Vector2:
	var fence := polygon(layout.fence)
	var extent := bounds(fence)
	var west := Vector2(extent.position.x - 1.0, z)
	var east := Vector2(extent.end.x + 1.0, z)
	var result := Vector2.INF
	for i in fence.size():
		var hit = Geometry2D.segment_intersects_segment(west, east, fence[i], fence[(i + 1) % fence.size()])
		if hit is Vector2 and hit.x < result.x:
			result = hit
	return result


static func lane_rect(layout: Dictionary = {}, at := Vector2.INF) -> Rect2:
	var lane := counter_lane(layout, at)
	return Rect2(float(lane.x) - 0.5 * float(lane.width), float(lane.z), float(lane.width),
		(float(lane.slots) - 1) * float(lane.pitch))


static func inside(fence: PackedVector2Array, at: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(at, fence)


static func nearest_edge(fence: PackedVector2Array, at: Vector2) -> Vector2:
	var best := Vector2.INF
	var distance := INF
	for i in fence.size():
		var edge := Geometry2D.get_closest_point_to_segment(at, fence[i], fence[(i + 1) % fence.size()])
		var candidate := at.distance_squared_to(edge)
		if candidate < distance:
			distance = candidate
			best = edge
	return best


static func fits_rect(fence: PackedVector2Array, rect: Rect2) -> bool:
	# The four corner tests alone miss a fence notch entering through an edge.
	var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)])
	for i in corners.size():
		var a := corners[i]
		var b := corners[(i + 1) % corners.size()]
		if not inside(fence, a):
			return false
		for j in fence.size():
			if Geometry2D.segment_intersects_segment(a, b, fence[j], fence[(j + 1) % fence.size()]) != null:
				return false
	return true


static func path_length(path: PackedVector2Array) -> float:
	var distance := 0.0
	for index in range(1, path.size()):
		distance += path[index - 1].distance_to(path[index])
	return distance


static func caps(level: int) -> Vector2:
	_init_data()
	var band := 0 if level <= 10 else (1 if level <= 30 else 2)
	return Vector2(float(data.laps[band]), float(data.belt_totals[band]))


static func palisade_z(layout: Dictionary) -> float:
	return float(layout.south_gate_z) - SOUTH_GATE_RECESS
