extends RefCounted
## Interaction distance is measured from the printed plot edge or the building wall.
## All distances use the player's horizontal position in world metres.
const Tuning = preload("res://field_progression.gd")
const NEAR := Tuning.PAYMENT_REACH

static func distance_to_rect(point: Vector2, rect: Rect2) -> float:
	return point.distance_to(point.clamp(rect.position, rect.end))

static func plot_distance(anchor: Node3D, at: Vector3) -> float:
	var bounds: Rect2
	if anchor.has_meta(&"approach_rect"):
		bounds = anchor.get_meta(&"approach_rect")
	else:
		# 0.10.8 (spec e.1): reach is measured from the union of the
		# printed Brackets and the painted floor, so standing on the paint
		# or beside any edge of it is always in range.
		bounds = approach_bounds(anchor)
		anchor.set_meta(&"approach_rect", bounds)
	var local := anchor.to_local(at)
	var point := Vector2(local.x, local.z)
	var delta := point - point.clamp(bounds.position, bounds.end)
	return (anchor.global_basis * Vector3(delta.x, 0, delta.y)).length()

# A stopped carrier can unload from beside the printed boundary. Use the
# capsule edge so the same reach applies at a long side, short end or corner.
static func payment_distance(anchor: Node3D, at: Vector3, sole_radius: float) -> float:
	return maxf(0., plot_distance(anchor, at) - sole_radius)

static func _flat_rect(part: MeshInstance3D) -> Rect2:
	var aabb := part.transform * part.get_aabb()
	return Rect2(aabb.position.x, aabb.position.z, aabb.size.x, aabb.size.z)

static func approach_bounds(anchor: Node3D) -> Rect2:
	var edge := anchor.get_node("Brackets") as MeshInstance3D
	var bounds := _flat_rect(edge)
	var paint := anchor.get_node_or_null("Gray") as MeshInstance3D
	if paint and paint.mesh: bounds = bounds.merge(_flat_rect(paint))
	# Warden issue 3: once a machine stands on its plot, its hopper is fed from
	# any side of the building too (field_opening._sync_reach_footprints).
	if anchor.has_meta(&"building_footprint"):
		var world_rect: Rect2 = anchor.get_meta(&"building_footprint")
		for corner in [world_rect.position, world_rect.end, Vector2(world_rect.position.x, world_rect.end.y), Vector2(world_rect.end.x, world_rect.position.y)]:
			var local := anchor.to_local(Vector3(corner.x, anchor.global_position.y, corner.y))
			bounds = bounds.expand(Vector2(local.x, local.z))
	return bounds

## Plots that move (vehicle placement) drop their cached rect.
static func forget(anchor: Node3D) -> void:
	if anchor.has_meta(&"approach_rect"): anchor.remove_meta(&"approach_rect")
