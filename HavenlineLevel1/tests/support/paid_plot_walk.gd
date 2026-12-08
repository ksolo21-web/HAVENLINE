extends RefCounted
## Select a real touch approach to a displayed pad on the authored camp instead
## of assuming the camp still has a clear north-to-south axis. No mock purchases.
const Reach=preload("res://field_reach.gd")

static func approach(field, id: String, site: Node3D, final_solid := Rect2(), test_visible_neighbours := true, parcel_radius := 0.1, required_side := Vector2.ZERO) -> Dictionary:
	var bounds := Reach.approach_bounds(site)
	var r: float = field.layout.actor_radius
	var network = field.settlement_loop.conveyors.network
	var inside: bool = field.field_env.is_inside_camp(site.global_position) if id in field.Progress.LINES else not site.get_meta(&"outside_camp_payment", false)
	var near := INF
	var result := {}
	for dir: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
		if not required_side.is_zero_approx() and not dir.is_equal_approx(required_side): continue
		var perpendicular := dir.orthogonal()
		for along in [0.0, -0.35, 0.35, -0.80, 0.80]:
			var edge := bounds.get_center() + dir * bounds.size * 0.5 + perpendicular * bounds.size * float(along)
			var pre := site.to_global(Vector3(edge.x + dir.x * 1.45, 0., edge.y + dir.y * 1.45))
			for distance: float in [0.35, 0.26, 0.17, 0.08]:
				var goal := site.to_global(Vector3(edge.x + dir.x * distance, 0., edge.y + dir.y * distance))
				var xz := Vector2(goal.x, goal.z)
				if final_solid.has_area() and final_solid.has_point(xz): continue
				if Reach.payment_distance(site, pre, r) <= Reach.NEAR: continue
				if field.camp_active and (field.field_env.is_inside_camp(pre) != inside or field.field_env.is_inside_camp(goal) != inside): continue
				if not field.field_env.travel_clear(pre, goal, r): continue
				if not field.field_env.travel_clear(goal, site.global_position, parcel_radius): continue
				if network.aisles and not network.pedestrian_clear(pre, goal, r): continue
				if test_visible_neighbours and _other_offer(field, id, goal, r): continue
				var score: float = pre.distance_squared_to(field.actor.global_position)
				if score < near:
					near = score
					result = {"start":pre,"goal":goal}
	return result

static func _other_offer(field, wanted: String, goal: Vector3, radius: float) -> bool:
	for id: String in field.offer_floors:
		if id == wanted or not field.inventory.offer_open(id): continue
		var candidate: Node3D = field.offer_floors[id]
		if not candidate.is_visible_in_tree(): continue
		if Reach.payment_distance(candidate, goal, radius) <= Reach.NEAR: return true
	return false
