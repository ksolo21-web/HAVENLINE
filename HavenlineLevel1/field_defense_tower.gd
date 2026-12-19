extends Node3D
## Only a paid tower fires. Flight resolves against the same living enemy it targeted.
const EAST_SITE := Vector3(8.1,0,-2.4)
const FOOTPRINT := Rect2(-.98,-.98,1.96,2.04)
const Pressure := preload("res://field_camp_pressure.gd")
const BOLT_SPEED := 13.0
var world: Node3D
var guard: StaticBody3D
var art: Node3D
var active := false
var presented := false
var raising := 1.0
var reload := .45
var last_campaign_level := 1
var flights: Array[Dictionary] = []

func setup(host: Node3D) -> void:
	world=host
	last_campaign_level = int(world.inventory.settlement.level)
	position=EAST_SITE
	# The footing body allocates its physics RID in the constructor. Create it
	# here, where it is parented, so a tower that is only queried never leaks it.
	guard = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var base := BoxShape3D.new()
	base.size = Vector3(FOOTPRINT.size.x,1.75,FOOTPRINT.size.y)
	shape.shape = base
	shape.position = Vector3(FOOTPRINT.get_center().x,.875,FOOTPRINT.get_center().y)
	guard.add_child(shape)
	guard.name = "TowerFootings"
	guard.collision_layer = 0
	guard.collision_mask = 0
	add_child(guard)
	if ResourceLoader.exists("res://field_tower_art.gd"):
		art=load("res://field_tower_art.gd").new()
		art.viewer=world.camera
		add_child(art)
		art.hide()
		if last_campaign_level >= 15: sync_fittings()

func sync_fittings() -> void:
	if not art: return
	# These two physical work receipts do not buy the separate tower_L2 rank.
	var paid := 0
	if world.inventory.settlement.level >= 15:
		if world.inventory.work_owned("tower_tier_2_fittings"): paid = 2
		elif world.inventory.work_owned("tower_tier_2_fittings_step1"): paid = 1
	art.fit_cabin(paid)


## Built watchtower tier. 0 in the ledger means the paid tower is tier 1 (spec §1 R4).
## L10's +0.5 m is applied in tower_stats, not by bumping the tier (spec §1 A7 / Q3).
static func tier_from(recorded: int) -> int:
	if recorded > 0:
		return clampi(recorded, 1, Pressure.data.towers.size())
	return 1

func tier() -> int:
	if world.inventory.settlement.level >= 15:
		for rank in range(5,1,-1):
			if world.inventory.work_owned("tower_L%d" % rank): return rank
	return tier_from(int(world.inventory.settlement.get("tower_level", 0)))

func body_anchor(hostile: Node3D) -> Vector3:
	return hostile.global_position + Vector3.UP * .72 * hostile.size_factor()

func nearest(stats: Dictionary = {}) -> Node3D:
	if stats.is_empty(): stats = Pressure.tower_stats(tier(), int(world.inventory.settlement.level))
	var point := global_position + Vector3.UP * float(stats.firing_point_m)
	var reach_squared := float(stats.radius_m) * float(stats.radius_m)
	var best: Node3D
	var distance := INF
	for enemy in world.enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0 or not enemy.active or not enemy.visible: continue
		var next := Pressure.target_distance(point, body_anchor(enemy), reach_squared)
		if next == INF: continue
		if next < distance or (next == distance and enemy.spawn_id < best.spawn_id):
			best = enemy
			distance = next
	return best

func advance(dt: float, paid: bool) -> void:
	var level := int(world.inventory.settlement.level)
	if paid and last_campaign_level < 10 and level >= 10:
		var reach: float = Pressure.tower_stats(tier(), level).radius_m
		world.opening_hud.show_event_caption("Watchtower range increased to %.1f m" % reach)
	last_campaign_level = level
	paid = paid and not world.encounters.is_structure_down("tower")
	if active!=paid:
		active=paid
		guard.collision_layer = 1 if paid else 0
		# The offer lies at the tower's future feet. Give the purchaser a
		# solid stance on the camp-facing side as the foundation rises.
		if paid:
			var p:Vector3 = to_local(world.actor.global_position)
			var span := FOOTPRINT.grow(float(world.layout.actor_radius)+.05)
			if span.has_point(Vector2(p.x,p.z)):
				p.x=span.position.x-.01
				world.actor.global_position=to_global(p)
		if art:
			art.visible=paid
			if not paid: art.player_marker.hide()
			raising=0.0 if paid and presented else 1.0
			art.set_build_progress(raising)
	presented=true
	if not active or not art: return
	art.animate(dt)
	if world.hero_model.is_visible_in_tree() and not (world.camp_layout and world.camp_layout.active):
		art.update_sightline(world.actor.global_position,world.camera,float(world.layout.actor_height))
	else:
		art.player_marker.hide()
	if raising<1.0:
		raising=minf(1.0,raising+dt*1.6)
		art.set_build_progress(raising)
		return
	reload=maxf(0.0,reload-dt)
	# Spec §7 / Q3: radius follows the built tier (13 / 14.5 / 16 / 17.5 / 19), plus the L10 tier-1 bonus.
	var stats := Pressure.tower_stats(tier(), level)
	var target := nearest(stats)
	if is_instance_valid(target):
		var aim: Vector3=body_anchor(target)
		var aligned: bool = art.aim_at_world(aim,dt)
		if aligned and reload<=0.0:
			var model: Node3D = art.projectile()
			if model:
				world.add_child(model)
				model.global_transform=art.bolt.global_transform
				art.fire(aim)
				flights.append({"mesh":model,"target":weakref(target),"spawn_id":target.spawn_id,"damage":int(stats.bolt_damage),"at":aim,"life":2.0})
				world._event("tower_fire",model.global_position)
				reload = float(stats.interval_s)
	for i in range(flights.size()-1,-1,-1):
		var f: Dictionary=flights[i]
		var target_node = f.target.get_ref()
		var alive: bool=is_instance_valid(target_node) and target_node.active and target_node.hp>0 and target_node.spawn_id == f.spawn_id
		if alive: f.at=body_anchor(target_node)
		var model: Node3D=f.mesh
		if model.global_position.distance_squared_to(f.at)>.001:
			model.look_at(f.at,Vector3.UP,true)
		model.global_position=model.global_position.move_toward(f.at,BOLT_SPEED*dt)
		f.life-=dt
		var arrived := model.global_position.distance_squared_to(f.at)<.003
		if not arrived and f.life>0: continue
		model.queue_free()
		flights.remove_at(i)
		if arrived and alive and target_node.receive_hit(f.damage,global_position):
			var spark: Sprite3D = art.impact()
			world.add_child(spark)
			spark.global_position = _visible_contact(target_node,f.at)
			art.play_impact(spark)
			world._event("tower_hit",f.at)

# The damage point is inside the torso. Keep its screen position, but draw
# the contact on the camera-facing fur so the wolf cannot hide the burst.
func _visible_contact(target: Node3D, at: Vector3) -> Vector3:
	var fur: MeshInstance3D = target.surface
	var toward_camera: Vector3 = world.camera.global_basis.z.normalized()
	var front: Vector3 = at + toward_camera * 3.0 * target.size_factor()
	if fur:
		var contact = fur.get_aabb().intersects_segment(fur.to_local(front),fur.to_local(at))
		if contact != null:
			return fur.to_global(contact) + toward_camera * .08
	return at + toward_camera * .84 * target.size_factor()
