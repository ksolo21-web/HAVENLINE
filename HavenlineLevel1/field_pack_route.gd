extends RefCounted
## Visibility graph for the two large impassable shapes. Each size of animal
## shares its static graph; only a moving origin and goal are added per search.
var obstacles: Array[PackedVector2Array] = []
var bounds: Array[Rect2] = []
var graph := AStar2D.new()
var fence := Rect2()
var fence_outline := PackedVector2Array()
var layout_revision := -1
var stage := -1
var smokehouse := Rect2()
var bank := PackedVector2Array()
var bank_bounds := Rect2()
var river: Node3D
var actor_radius := 0.0

func _corners(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])

func configure(world, size: float, square_camp_footprint := false) -> void:
	var current: int = world.field_env.perimeter_stage
	var site: Rect2 = world.field_env.smokehouse_site if world.field_env.camp_layout_level >= 11 else Rect2()
	if stage == current and layout_revision == world.field_env.camp_layout_level and site == smokehouse and (not bank.is_empty() or not world.lakeshore): return
	smokehouse = site
	layout_revision = world.field_env.camp_layout_level
	stage = current
	river = world.river
	actor_radius = size
	if world.lakeshore and bank.is_empty():
		var polys: Array[PackedVector2Array] = Geometry2D.offset_polygon(world.lakeshore.shore,size,Geometry2D.JOIN_ROUND)
		if not polys.is_empty():
			bank = polys[0]
			bank_bounds = world.lakeshore.bounds.grow(size+.01)
	obstacles.clear()
	bounds.clear()
	graph.clear()
	if current>0:
		# Ambient wolves' full XZ shoulder box clears diagonal fence returns;
		# a circular offset of one half-width can clip a corner of that box.
		var camp_clearance := size * sqrt(2.) if square_camp_footprint else size
		var outlines := Geometry2D.offset_polygon(world.field_env.camp_fence, camp_clearance)
		if not outlines.is_empty():
			fence_outline = outlines[0]
			fence = world.field_env.Catalog.bounds(fence_outline)
			obstacles.append(fence_outline)
			bounds.append(fence)
	else:
		fence = Rect2()
		fence_outline.clear()
	if not bank.is_empty():
		obstacles.append(bank)
		bounds.append(bank_bounds)
	if smokehouse.has_area():
		var clearance := smokehouse.grow(size)
		obstacles.append(_corners(clearance))
		bounds.append(clearance)
	for box in bounds:
		for p in _corners(box.grow(.20)):
			if is_clear_ground(p): graph.add_point(graph.get_available_point_id(),p)
	if river:
		for p: Vector2 in river.navigation_points(size):
			if is_clear_ground(p): graph.add_point(graph.get_available_point_id(),p)
	var ids := graph.get_point_ids()
	for i in ids.size():
		for j in i:
			if clear_segment(graph.get_point_position(ids[i]),graph.get_point_position(ids[j])):
				graph.connect_points(ids[i],ids[j])

func is_clear_ground(p: Vector2) -> bool:
	if river and not river.is_dry(p,actor_radius): return false
	if smokehouse.has_area() and smokehouse.grow(actor_radius).has_point(p): return false
	return (not fence.has_area() or not Geometry2D.is_point_in_polygon(p, fence_outline)) and (bank.is_empty() or not bank_bounds.has_point(p) or not Geometry2D.is_point_in_polygon(p,bank))

func clear_segment(a: Vector2,b: Vector2) -> bool:
	if river and not river.travel_clear(a,b,actor_radius): return false
	var span := Rect2(a,Vector2.ZERO).expand(b).grow(.001)
	for i in obstacles.size():
		if not span.intersects(bounds[i],true): continue
		var poly := obstacles[i]
		for k in poly.size():
			if Geometry2D.segment_intersects_segment(a,b,poly[k],poly[(k+1)%poly.size()]) != null:
				return false
	return true

func _stand_off(at: Vector2) -> Vector2:
	if river: at = river.dry_position(at,actor_radius)
	# Players can stand directly outside a wall or at the water's edge closer
	# than a wolf's shoulder width. Aim for the nearest dry position on that face.
	for i in obstacles.size():
		if not bounds[i].has_point(at): continue
		var poly := obstacles[i]
		if not Geometry2D.is_point_in_polygon(at,poly): continue
		var near := at
		var smallest := INF
		for k in poly.size():
			var p := Geometry2D.get_closest_point_to_segment(at,poly[k],poly[(k+1)%poly.size()])
			var d := at.distance_squared_to(p)
			if d < smallest: near=p; smallest=d
		var out := (near-at).normalized()
		if out.length_squared() < .01: out=(near-bounds[i].get_center()).normalized()
		return near+out*.04
	return at

func route(a: Vector2,goal: Vector2) -> PackedVector2Array:
	var b := _stand_off(goal)
	if clear_segment(a,b): return PackedVector2Array([b])
	var start := graph.get_available_point_id()
	graph.add_point(start,a)
	var end := graph.get_available_point_id()
	graph.add_point(end,b)
	var temporary := PackedInt32Array([start,end])
	if river:
		for endpoint in [a,b]:
			var detour: Vector2 = river.shore_detour(endpoint,actor_radius)
			if not detour.is_equal_approx(endpoint) and is_clear_ground(detour) and clear_segment(endpoint,detour):
				var id := graph.get_available_point_id()
				graph.add_point(id,detour)
				temporary.append(id)
	for id in graph.get_point_ids():
		var vertex := graph.get_point_position(id)
		for endpoint in temporary:
			if endpoint != id and not graph.are_points_connected(endpoint,id) and clear_segment(graph.get_point_position(endpoint),vertex):
				graph.connect_points(endpoint,id)
	var path := graph.get_point_path(start,end)
	for id in temporary: graph.remove_point(id)
	return path.slice(1) if path.size()>1 else PackedVector2Array()
