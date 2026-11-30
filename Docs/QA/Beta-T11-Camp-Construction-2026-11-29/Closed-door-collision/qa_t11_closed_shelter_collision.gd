extends "res://tests/qa_t11_reinforced_door_view.gd"
## QA-only closed shell: demonstrates collision feasibility, not an entering door.
var measured := {}

func sweep(start: Vector2, finish: Vector2) -> Dictionary:
	var act: CharacterBody3D = field.actor
	var t := act.global_transform
	t.origin = Vector3(start.x, act.global_position.y, start.y)
	var d := finish - start
	var collision := KinematicCollision3D.new()
	var hit := act.test_move(t, Vector3(d.x, 0., d.y), collision, act.safe_margin)
	if not hit: return {"hit": false}
	var collider := collision.get_collider()
	return {"hit": true, "collider": str(collider.name) if collider is Node else str(collider), "travel": collision.get_travel().length()}

func read_frame(zoom:float,save:bool) -> void:
	await super(zoom,save)
	if selected_kind != "candidate" or zoom != 1.: return
	var site := selected_site
	var outcomes := [
		["closed_leaf_center", site + Vector2(0.,2.02), site + Vector2(0.,.55), true],
		["closed_leaf_left", site + Vector2(-.36,2.02), site + Vector2(-.36,.55), true],
		["closed_leaf_right", site + Vector2(.36,2.02), site + Vector2(.36,.55), true],
		["front_tread_approach", site + Vector2(0.,2.15), site + Vector2(0.,1.91), false],
		["lateral_tread_bypass", site + Vector2(-1.30,2.21), site + Vector2(.55,2.21), false],
	]
	var hull := StaticBody3D.new()
	hull.name = "QAClosedShelterHull"
	hull.collision_layer = 1
	hull.collision_mask = 0
	# Rectangular building shell only; keep the exterior stone tread outside.
	var volume := BoxShape3D.new()
	volume.size = Vector3(2.78, 1.7, 2.54)
	var collider := CollisionShape3D.new()
	collider.shape = volume
	hull.add_child(collider)
	field.add_child(hull)
	hull.global_position = Vector3(site.x,.85,site.y)
	hull.collision_layer = 0
	for i in 4: await physics_frame
	for row: Array in outcomes:
		measured[row[0]] = {"without_hull": sweep(row[1],row[2]), "expected_blocked": row[3]}
	hull.collision_layer = 1
	for i in 4: await physics_frame
	for row: Array in outcomes:
		var hit := sweep(row[1], row[2])
		measured[row[0]]["with_hull"] = hit
		var base: Dictionary = measured[row[0]].without_hull
		verify("closed-shell %s clear in art-only fixture"%row[0], not base.hit)
		verify("closed-shell %s exact physical result"%row[0], (hit.hit and hit.get("collider") == hull.name and hit.travel > .05) if row[3] else not hit.hit)
	hull.queue_free()
	for i in 4: await physics_frame
	var released := sweep(outcomes[0][1],outcomes[0][2])
	verify("closed-shell preview removal restores clear route",not released.hit)
	print("T11_CLOSED_SHELL_PHYSICS "+JSON.stringify({"sweeps":measured,"removed":released,"hull_m":str(volume.size),"actor_mask":field.actor.collision_mask,"site_xz":str(site)}))
