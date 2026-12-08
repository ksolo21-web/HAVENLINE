extends RefCounted

var fixture: Dictionary
var walls: Array[Dictionary] = []
var tower: AABB
var kiln: AABB

func _init(data: Dictionary) -> void:
	fixture = data
	var fence: Array = data.fence
	var east := flat(data.gates.east)
	var opening_segment := -1
	var nearest := INF
	var opening := Vector2.ZERO
	for i in fence.size():
		var a := flat(fence[i])
		var b := flat(fence[(i+1) % fence.size()])
		var probe := Geometry2D.get_closest_point_to_segment(east,a,b)
		if probe.distance_squared_to(east) < nearest:
			nearest = probe.distance_squared_to(east)
			opening_segment = i
			opening = probe
	for i in fence.size():
		var a := flat(fence[i])
		var b := flat(fence[(i+1) % fence.size()])
		if i != opening_segment:
			add_wall(a,b)
			continue
		var axis := a.direction_to(b)
		var center := a.distance_to(opening)
		var half := float(data.east_opening) / 2.0
		add_wall(a, a + axis * maxf(0,center-half))
		add_wall(a + axis * minf(a.distance_to(b),center+half),b)
	var width: float = data.tower_occluder[0]
	var height: float = data.tower_occluder[1]
	tower = AABB(point(data.towers[1][3]) - Vector3(width*.5,0,width*.5), Vector3(width,height,width))
	var size := point(data.kiln.size)
	kiln = AABB(point(data.kiln.center) - size*.5 - Vector3.UP, size + 2.0*Vector3.UP)

static func flat(row: Array) -> Vector2:
	return Vector2(row[0],row[1])

static func point(row: Array, height := 0.0) -> Vector3:
	return Vector3(row[0],height,row[1])

func add_wall(a: Vector2, b: Vector2) -> void:
	if a.is_equal_approx(b): return
	walls.append({"start": a, "angle": a.angle_to_point(b), "length": a.distance_to(b)})

static func clip(a: Vector3, b: Vector3, low: Vector3, high: Vector3, axes: Array) -> Vector2:
	var start := 0.0
	var end := 1.0
	var delta := b-a
	for axis: int in axes:
		if absf(delta[axis]) < 1e-8:
			if a[axis] < low[axis] or a[axis] > high[axis]: return Vector2(1,0)
			continue
		var first := (low[axis]-a[axis])/delta[axis]
		var last := (high[axis]-a[axis])/delta[axis]
		start = maxf(start,minf(first,last))
		end = minf(end,maxf(first,last))
	return Vector2(start,end)

func above_fence(a: Vector3, b: Vector3, padding: float) -> float:
	var low := Vector3(-padding,0,-float(fixture.fence_thickness)*.5-padding)
	var margin := INF
	for wall in walls:
		var from := (Vector2(a.x,a.z)-Vector2(wall.start)).rotated(-float(wall.angle))
		var to := (Vector2(b.x,b.z)-Vector2(wall.start)).rotated(-float(wall.angle))
		var cover := clip(Vector3(from.x,0,from.y),Vector3(to.x,0,to.y),low,Vector3(wall.length+padding,0,-low.z),[0,2])
		if cover.x <= cover.y:
			var altitude := minf(lerpf(a.y,b.y,cover.x),lerpf(a.y,b.y,cover.y))
			margin = minf(margin,altitude-float(fixture.fence_top)-padding)
	return margin

func kiln_plan_hit(a: Vector3, b: Vector3) -> bool:
	var cover := clip(a,b,kiln.position,kiln.end,[0,2])
	return cover.x <= cover.y

func ray(a: Vector3, b: Vector3) -> Dictionary:
	var margin := above_fence(a,b,float(fixture.padding))
	var expanded := tower.grow(float(fixture.padding))
	var cover := clip(a,b,expanded.position,expanded.end,[0,1,2])
	return {"clear": cover.x > cover.y and margin > 0.0, "margin": margin}

func screen(bands: Array, offset: Vector3) -> Array:
	var result := []
	for band: Array in bands:
		var base := point(band[2])
		var head := base+offset
		var clear := 0
		var in_range := 0
		var pitch := 0.0
		var minimum := INF
		var unpadded := INF
		var overlaps := int(band[1]) >= int(fixture.kiln.from) and kiln_plan_hit(base,head)
		for pos: Array in fixture.anchors_xz:
			for height: float in fixture.heights:
				var target := point(pos,height)
				if base.distance_to(target) > 13.0 or head.distance_to(target) > 13.0: continue
				in_range += 1
				var tested := ray(head,target)
				if int(band[1]) >= int(fixture.kiln.from) and kiln_plan_hit(head,target): overlaps = true
				if not tested.clear: continue
				clear += 1
				minimum = minf(minimum,float(tested.margin))
				unpadded = minf(unpadded,above_fence(head,target,0.0))
				pitch = maxf(pitch,rad_to_deg(atan2(head.y-target.y,Vector2(head.x-target.x,head.z-target.z).length())))
		result.append({
			"from": band[0], "to": band[1], "geometry_source": "L50 fence and supplied anchor grid",
			"in_range": in_range, "out_of_range": 90-in_range, "clear": clear,
			"margin_m": snappedf(minimum,0.000001) if is_finite(minimum) else null,
			"margin_unpadded_m": snappedf(unpadded,0.000001) if is_finite(unpadded) else null,
			"pitch_deg": snappedf(pitch,0.000001), "kiln_overlap": overlaps, "kiln_vertical_gap_m": null
		})
	return result
