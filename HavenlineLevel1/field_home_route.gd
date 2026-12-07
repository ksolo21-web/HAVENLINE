extends RefCounted
## Static sightlines around the palisade and the lake. Distances follow the outside of the
## fence to an actual entrance, even when the closest point on the wall is behind camp.
const CLEARANCE := .76
const GATE_APPROACH := 1.12

var stage := -1
var camp_level := -1
var gate_mask := -1
var points := PackedVector2Array()
var cost := PackedFloat32Array()
var exit_id := PackedInt32Array()
var goal_count := 0
var fence := Rect2()
var fence_outline := PackedVector2Array()
var lake_bounds := Rect2()
var bank := PackedVector2Array()
var river: Node3D
var actor_radius := .31
var last_feet := Vector2.INF
var via := -1
var shore_detour := Vector2.INF
var direction_target := Vector2.ZERO
var distance := 0.
var gate_index := -1
var vehicle_route := false
var route_clearance := CLEARANCE

func _rect_vertices(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x,r.position.y), r.end, Vector2(r.position.x,r.end.y)])

func _crosses(a: Vector2, b: Vector2, outline: PackedVector2Array) -> bool:
	for i in outline.size():
		if Geometry2D.segment_intersects_segment(a,b,outline[i],outline[(i+1)%outline.size()]) != null:
			return true
	return false

func _clear(a: Vector2,b: Vector2) -> bool:
	if river and not river.travel_clear(a,b,actor_radius): return false
	var span := Rect2(a,Vector2.ZERO).expand(b)
	if stage>0 and span.intersects(fence,true) and _crosses(a,b,fence_outline):
		return false
	return bank.is_empty() or not span.intersects(lake_bounds,true) or not _crosses(a,b,bank)

func _rebuild(world, perimeter_stage: int, active_gates: int, vehicle: bool) -> void:
	stage = perimeter_stage
	camp_level = world.field_env.camp_layout_level
	gate_mask = active_gates
	vehicle_route = vehicle
	actor_radius = world.snow_truck.HALF_WIDTH if vehicle else float(world.layout.actor_radius)
	route_clearance = maxf(CLEARANCE,actor_radius+.12)
	var garage_tail := 0.
	last_feet = Vector2.INF
	via = -1
	points.clear()
	if stage == 0:
		var plot: Vector3 = world.field_env.buy_anchor.global_position
		points.append(Vector2(plot.x,plot.z))
		goal_count = 1
	else:
		var outlines := Geometry2D.offset_polygon(world.field_env.camp_fence, route_clearance)
		fence_outline = outlines[0] if not outlines.is_empty() else world.field_env.camp_fence
		fence = world.field_env.Catalog.bounds(fence_outline)
		if vehicle:
			var approach: Vector3 = world.snow_truck.garage_return_approach()
			points.append(Vector2(approach.x,approach.z))
			garage_tail = approach.distance_to(world.snow_truck.garage_return_park())
		else:
			for i in world.gates.size():
				var pos: Vector3 = world.gates[i].global_position
				var forward: Vector3 = world.gates[i].global_basis.z
				if world.field_env.is_inside_camp(pos + forward): forward = -forward
				var outward := Vector2(forward.x, forward.z)
				points.append(Vector2(pos.x,pos.z)+outward*GATE_APPROACH)
		goal_count = points.size()
		var outer := Geometry2D.offset_polygon(fence_outline, .18)
		if not outer.is_empty(): points.append_array(outer[0])
	if world.lakeshore:
		var shore: Array[PackedVector2Array] = Geometry2D.offset_polygon(world.lakeshore.shore,actor_radius)
		if not shore.is_empty():
			bank = shore[0]
			lake_bounds = world.lakeshore.bounds.grow(actor_radius+.04)
		points.append_array(_rect_vertices(lake_bounds.grow(.65)))
	river = world.river
	if river: points.append_array(river.navigation_points(actor_radius))
	var graph := AStar2D.new()
	for i in points.size(): graph.add_point(i,points[i])
	for i in points.size():
		for j in range(i):
			if _clear(points[i],points[j]): graph.connect_points(i,j)
	cost.resize(points.size())
	exit_id.resize(points.size())
	for i in points.size():
		cost[i] = INF
		exit_id[i] = -1
		for goal in goal_count:
			if stage>0 and not (gate_mask & (1<<goal)): continue
			var path := graph.get_point_path(i,goal)
			if path.is_empty(): continue
			var length := garage_tail if vehicle else (GATE_APPROACH if stage>0 else 0.)
			for j in range(1,path.size()): length += path[j-1].distance_to(path[j])
			if length < cost[i]:
				cost[i] = length
				exit_id[i] = goal

func _outside_for_routing(feet: Vector2) -> Vector2:
	if stage == 0 or not fence.has_point(feet) or not Geometry2D.is_point_in_polygon(feet, fence_outline):
		return feet
	# A wall-adjacent actor can already be inside our planning clearance.
	# Use the closest actual face, including faces in a concave part of the camp.
	var edge := preload("res://field_camp_catalog.gd").nearest_edge(fence_outline, feet)
	return edge + feet.direction_to(edge) * 0.01


func update(world, feet: Vector2, vehicle := false) -> bool:
	var active := 0
	if vehicle:
		if not world.snow_truck.ready_garage(): return false
		active = 1
		if world.snow_truck.garage_return_aligned():
			var park: Vector3 = world.snow_truck.garage_return_park()
			direction_target = Vector2(park.x,park.z)
			distance = feet.distance_to(direction_target)
			gate_index = -1
			return true
	elif world.camp_active:
		for i in world.gates.size():
			if world.gates[i].active: active |= 1<<i
	var current_stage: int = world.field_env.perimeter_stage if world.camp_active else 0
	if current_stage != stage or camp_level != world.field_env.camp_layout_level or active != gate_mask or vehicle != vehicle_route:
		_rebuild(world,current_stage,active,vehicle)
	if stage > 0 and active == 0: return false
	var start := _outside_for_routing(feet)
	if not last_feet.is_finite() or start.distance_squared_to(last_feet)>.19*.19:
		last_feet = start
		var best := INF
		via = -1
		shore_detour = Vector2.INF
		for i in points.size():
			if exit_id[i]<0: continue
			if i>=goal_count and start.distance_squared_to(points[i])<.16*.16: continue
			var total := start.distance_to(points[i])+float(cost[i])
			if total<best and _clear(start,points[i]):
				best = total
				via = i
		if via < 0 and river:
			var detour: Vector2 = river.shore_detour(start,actor_radius)
			if start.distance_squared_to(detour) > .16*.16 and _clear(start,detour):
				for i in points.size():
					if exit_id[i] < 0: continue
					var total := detour.distance_to(points[i])+float(cost[i])
					if total < best and _clear(detour,points[i]):
						best = total
						via = i
						shore_detour = detour
	if via < 0: return false
	gate_index = exit_id[via] if stage>0 and not vehicle else -1
	if shore_detour.is_finite():
		direction_target = shore_detour
		distance = feet.distance_to(shore_detour)+shore_detour.distance_to(points[via])+float(cost[via])
		return true
	direction_target = points[via]
	distance = feet.distance_to(points[via])+float(cost[via])
	if via < goal_count and stage>0 and not vehicle:
		var center: Vector3 = world.gates[gate_index].global_position
		var gate := Vector2(center.x,center.z)
		var outwards := (points[via]-gate).normalized()
		var difference := feet-gate
		if absf(difference.cross(outwards)) < .62 and difference.dot(outwards) < GATE_APPROACH+.3:
			direction_target = gate-outwards*.55
			distance = feet.distance_to(gate)
	return true
