extends RefCounted
const Wolf = preload("res://field_enemy.gd")
const PackRoute = preload("res://field_pack_route.gd")
# Spec §2 / §11: raids.advance drives the camp-pressure scheduler. The clock on
# this object still reports quiet/warning/attack for HUD consumers. RaidClock
# remains the phase, HP and repair ledger.
const RaidWave = preload("res://field_raid_wave.gd")
const RaidClock = preload("res://field_raid_director.gd")
var raids := RaidWave.new()
var routes := {}
const LIVE_CAP := 4
const WAVE_SECONDS := 24.0
const BOSS_CHANCE := .18
const MIN_PLAYER_GAP := 26.0
const SPAWN_SEPARATION := 6.0
const RETIRE_RANGE := 32.0
var world: Node3D
var rng := RandomNumberGenerator.new()
var encounter_seconds := WAVE_SECONDS
var boss_chance := BOSS_CHANCE
var remaining := 0.0
var wave := 0
var serial := 0
var boss_rolls := 0
var last_roll := false
var repath := 0.0

func setup(host: Node3D) -> void:
	world = host
	raids.setup(host, self)
	world.field_env.perimeter_changed.connect(_reconcile_perimeter)
	rng.randomize()

func _reconcile_perimeter() -> void:
	raids.reconcile_perimeter()
	for wolf in world.enemies.duplicate():
		if wolf.raid_member: continue
		# Expansion floors extend beyond the square sanctuary. Retire wildlife
		# caught on the new floor without extending the movement barrier.
		var on_floor := false
		for outline: Array in world.field_env.camp_plan().apron:
			if Geometry2D.is_point_in_polygon(Vector2(wolf.position.x, wolf.position.z),
					preload("res://field_camp_catalog.gd").polygon(outline)):
				on_floor = true
				break
		if on_floor or not outside(wolf.position, wolf.sanctuary_margin()):
			_remove(wolf)

func allows_inside_contact(wolf: Node3D, at: Vector3) -> bool:
	return raids.allows_inside_contact(wolf, at)

func is_structure_down(id: String) -> bool:
	return raids.clock.is_down(id)

func wall_breached(index: int) -> bool:
	return world.field_env.wall_is_breached(index)

func is_machine_down(kind: String) -> bool:
	match kind:
		"meat": return is_structure_down("cooker")
		"wood": return is_structure_down("saw")
		"stone": return is_structure_down("drill")
	return false

func _point_inside(p: Vector3) -> bool:
	if world.field_env.has_method("is_inside_camp"):
		return world.field_env.is_inside_camp(p)
	var rect: Array = world.layout.camp_rect_xz
	return world.camp_active and p.x >= rect[0] and p.x <= rect[2] and p.z >= rect[1] and p.z <= rect[3]

func _terrain(radius: float) -> PackRoute:
	if not routes.has(radius): routes[radius]=PackRoute.new()
	var terrain: PackRoute = routes[radius]
	terrain.configure(world,radius,true)
	return terrain

func _steer(wolf: Wolf, goal: Vector3) -> Vector3:
	var terrain := _terrain(wolf.sanctuary_margin())
	var feet := Vector2(wolf.position.x,wolf.position.z)
	var destination := Vector2(goal.x,goal.z)
	var moved_goal := wolf.route_destination.distance_squared_to(destination)>.60*.60
	if wolf.route_stage != terrain.stage or wolf.route_destination==Vector2.INF or (moved_goal and wolf.route_clock<=0):
		wolf.waypoints = terrain.route(feet,destination)
		wolf.route_destination = destination
		wolf.route_clock = .22
		wolf.route_stage = terrain.stage
	while wolf.waypoints.size()>1 and feet.distance_squared_to(wolf.waypoints[0]) < .19*.19:
		wolf.waypoints.remove_at(0)
	if wolf.waypoints.is_empty(): return Vector3.ZERO
	var waypoint := wolf.waypoints[0]
	if wolf.waypoints.size()==1 and terrain.is_clear_ground(destination) and terrain.clear_segment(feet,destination):
		waypoint = destination
	var d := waypoint-feet
	return Vector3(d.x,0.,d.y)

func outside(p: Vector3, radius: float) -> bool:
	var limit := float(world.layout.snow_extent_half)-radius
	if absf(p.x)>limit or absf(p.z)>limit: return false
	return _terrain(radius).is_clear_ground(Vector2(p.x,p.z))

func sweep(from: Vector3,to: Vector3,radius: float) -> bool:
	var count := maxi(1,ceili(from.distance_to(to)/.4))
	for i in range(1,count+1):
		if not outside(from.lerp(to,float(i)/count),radius): return false
	return true

func can_walk(from: Vector3,to: Vector3,wolf: Wolf) -> bool:
	if not sweep(from,to,wolf.sanctuary_margin()): return false
	for other in world.enemies:
		if other==wolf or other.hp<=0: continue
		var clearance: float=wolf.sanctuary_margin()+other.sanctuary_margin()
		var d: float=to.distance_squared_to(other.position)
		if d<clearance*clearance and d<from.distance_squared_to(other.position):
			return false
	return true

func spawn_clear(pos: Vector3, player: Vector3, occupied: Array) -> bool:
	if pos.distance_squared_to(player) < MIN_PLAYER_GAP * MIN_PLAYER_GAP or not outside(pos,2.0): return false
	for other: Vector3 in occupied:
		if pos.distance_squared_to(other) < SPAWN_SEPARATION * SPAWN_SEPARATION: return false
	var camera: Camera3D = world.camera
	var viewport := camera.get_viewport().get_visible_rect()
	# Leave a whole wolf outside the window, including its head on sloping ground.
	var pixel_margin := 2.0 * maxf(viewport.size.x,viewport.size.y) / camera.size
	for height: float in [0.0,2.0]:
		var at := pos + Vector3.UP * height
		if not camera.is_position_behind(at) and viewport.grow(pixel_margin).has_point(camera.unproject_position(at)): return false
	for trunk in world.trees:
		if trunk.global_position.distance_squared_to(pos) < 4.0: return false
	for row in world.forest.records:
		if not row.get("occupied",false) and pos.distance_squared_to(row.transform.origin) < 4.0: return false
	for flight in world.carry.flights:
		var dest: Vector3 = world.carry._place(flight.to,flight.kind,flight.index)
		if pos.distance_squared_to(Geometry3D.get_closest_point_to_segment(pos,flight.start,dest)) < 4.0: return false
	return true

func _plan(anchor: Vector3, player: Vector3, occupied: Array, capacity: int) -> Array:
	var result: Array = []
	if capacity <= 0: return result
	var count := mini(capacity,rng.randi_range(2,4))
	# Consider the largest footprint before rolling. A blocked spawn never consumes a boss roll.
	var base_angle := atan2(anchor.z-player.z,anchor.x-player.x)
	var sectors := {}
	for attempt in range(56):
		# Sample alternating sectors around the player. At a map corner the
		# remaining attempts fan inward along the two accessible edges.
		var angle := base_angle + float(attempt % 4) * PI/2.0 + rng.randf_range(-PI/4,PI/4)
		var radius := rng.randf_range(MIN_PLAYER_GAP,RETIRE_RANGE-1.0)
		var pos := player + Vector3(cos(angle)*radius,0,sin(angle)*radius)
		var sector := floori(fposmod(angle+PI/4,TAU)/(PI/2))
		if result.size() >= 2 and sectors.size() == 1 and sectors.has(sector): continue
		if not spawn_clear(pos,player,occupied+result): continue
		sectors[sector] = true
		result.append(pos)
		if result.size()==count: break
	if not result.is_empty():
		last_roll = rng.randf()<boss_chance
		boss_rolls += 1
	return result

func anchor_for(pos: Vector3) -> Vector3:
	var east := maxf(8.0,float(world.layout.camp_rect_xz[2]))
	if pos.distance_squared_to(Vector3.ZERO)<19.0*19.0:
		return Vector3(east+4.2,0,1.8)
	var limit := float(world.layout.snow_extent_half)-7.3
	var offset := Vector3(-8.8 if pos.x+8.8>limit else 8.8,0,-1.8 if pos.z>0 else 1.8)
	return Vector3(clampf(pos.x+offset.x,-limit,limit),0,clampf(pos.z+offset.z,-limit,limit))

func _add(p: Vector3, boss: bool, id: int, home: Vector3, member := false, pressure_type := "") -> Wolf:
	var wolf := Wolf.new()
	wolf.name = ("AlphaWolf" if boss else "RidgeWolf")+str(id)
	wolf.is_boss=boss
	wolf.raid_member=member
	if not pressure_type.is_empty():
		wolf.set_pressure_type(pressure_type)
	wolf.spawn_id=id
	wolf.position=p
	world.add_child(wolf)
	wolf.configure(world.actor)
	wolf.home=home
	wolf.player_hit.connect(_enemy_contact.bind(wolf))
	if member: wolf.defeated.connect(_raid_defeat.bind(wolf))
	wolf.defeated.connect(world._wolf_defeated.bind(wolf))
	wolf.damaged.connect(world._wolf_damage_feedback.bind(wolf))
	world.enemies.append(wolf)
	if wolf.contact_mesh(): world.register_hostile(wolf,wolf.contact_mesh())
	if "tracks" in world and world.tracks and world.tracks.has_method("register_actor"):
		world.tracks.register_actor(wolf,"wolf",wolf.size_factor())
	return wolf

func _raid_defeat(_at: Vector3, wolf: Wolf) -> void:
	if raids.clock.phase == "attack" and world.inventory.get("campaign"):
		var type := wolf.pressure_type if not wolf.pressure_type.is_empty() else "alpha_wolf" if wolf.is_boss else "wolf"
		load("res://campaign/records.gd").add(world.inventory,"defeated",type)

func launch(announce := true) -> bool:
	var points: Array = []
	var ambient_count := 0
	for wolf in world.enemies: points.append(wolf.position)
	for wolf in world.enemies:
		if not wolf.raid_member:
			ambient_count+=1
	var player: Vector3 = world.actor.position
	var plans := _plan(anchor_for(player),player,points,LIVE_CAP-ambient_count)
	if plans.is_empty(): return false
	wave+=1
	for i in plans.size():
		serial+=1
		# Enter from outside the view and travel to a normal patrol ground.
		var home := player + player.direction_to(plans[i]) * 10.0
		if not outside(home,2.0): home = plans[i]
		var wolf = _add(plans[i],last_roll and i==0,serial,home)
		if announce and wolf.is_boss: world._event("boss_arrival",wolf.position)
	if announce: world._event("wolf_return",plans[0])
	world.enemy=world.enemies.front()
	remaining=encounter_seconds
	return true

func _remove(wolf: Wolf) -> void:
	world.surfaces.erase(wolf)
	world.enemies.erase(wolf)
	wolf.active=false
	wolf.clear_gate_passage()
	wolf.hide()
	wolf.remove_from_group("swirl_hostiles")
	wolf.queue_free()
	world.enemy=world.enemies.front() if not world.enemies.is_empty() else null

func _gate_flank(wolf: Wolf, runner: Vector3) -> Vector3:
	if wolf.global_position.distance_squared_to(runner) > 16.0:
		return Vector3.ZERO
	for gate in world.gates:
		if not gate.active or gate.breached: continue
		var player_at: Vector3 = gate.to_local(runner)
		# Diagonal approaches are committed by passage_heading before the
		# player reaches the aperture or the leaves are halfway open.
		var approaching: bool = gate.approach_side != 0.0
		var in_open_passage: bool = gate.angle >= PI * .25 and absf(player_at.x) <= gate.HALF_SPAN + world.layout.actor_radius
		if not (approaching or in_open_passage) or absf(player_at.z) > gate.APPROACH_DEPTH + .15:
			continue
		var wolf_at: Vector3 = gate.to_local(wolf.global_position)
		var margin := wolf.sanctuary_margin()
		if absf(wolf_at.x) <= gate.HALF_SPAN + margin and absf(wolf_at.z) <= gate.APPROACH_DEPTH + margin:
			return gate.global_basis.x.normalized()
	return Vector3.ZERO

func prepare_gate_passage() -> void:
	var runner: CharacterBody3D = world.actor
	for wolf: Wolf in world.enemies:
		if not wolf.raid_member and wolf.active and wolf.hp > 0:
			wolf.update_gate_passage(runner, _gate_flank(wolf, runner.global_position))

func advance(dt: float) -> bool:
	var pos: Vector3 = world.actor.position
	var danger := raids.advance(dt)
	var hero_safe := _point_inside(pos)
	repath -= dt
	var scan := repath<=0
	if scan: repath=.25
	for wolf in world.enemies.duplicate():
		if wolf.raid_member:
			continue
		if wolf.hp<=0:
			wolf.advance(dt)
			if not wolf.visible: _remove(wolf)
			continue
		var retire: bool = scan and wolf.position.distance_squared_to(pos) > RETIRE_RANGE * RETIRE_RANGE
		if retire and _worker_exposed(wolf):
			retire = wolf.position.distance_squared_to(world.survivor.actor.global_position) > RETIRE_RANGE * RETIRE_RANGE
		if not outside(wolf.position,wolf.sanctuary_margin()) or retire:
			_remove(wolf)
			continue
		var prev: String=wolf.state
		var allowed := _ambient_target(wolf, not hero_safe)
		wolf.advance(dt,can_walk.bind(wolf),allowed,_steer)
		_observe_transition(wolf, prev)
		# Guard is the one-tick handoff out of stagger/recovery during an ongoing pursuit.
		var engaged_guard: bool = wolf.state == "guard" and wolf.pursuing and allowed
		danger = danger or engaged_guard or wolf.state in ["stalk","windup","lunge","recover","stagger"]
	remaining=maxf(0.0,remaining-dt)
	if remaining<=0.0:
		if launch(): world._checkpoint_lifecycle()
		else: remaining=1.0
	return danger

func _observe_transition(wolf: Wolf, prev: String) -> void:
	if prev == wolf.state: return
	if wolf.state=="stalk" and prev in ["guard","return"]: world._event("approach",wolf.position)
	elif wolf.state=="windup": world._event("wolf_brace",wolf.position)
	elif wolf.state=="lunge": world._event("enemy_attack",wolf.position)

func _worker_exposed(wolf: Wolf) -> bool:
	return raids.permits_worker_target(wolf) and not _point_inside(world.survivor.actor.global_position)

func _ambient_target(wolf: Wolf, player_outside: bool) -> bool:
	if wolf.state not in ["windup", "lunge"]:
		if player_outside and wolf.global_position.distance_squared_to(world.actor.global_position) < Wolf.NOTICE_RADIUS * Wolf.NOTICE_RADIUS:
			wolf.retarget(world.actor, "player")
		else:
			var owl = world.owl
			var worker = world.survivor
			if is_instance_valid(owl) and owl.has_method("can_be_targeted") and owl.can_be_targeted() and not _point_inside(owl.global_position) and wolf.global_position.distance_squared_to(owl.global_position) < 9. * 9.:
				wolf.retarget(owl, "owl")
			elif is_instance_valid(world.get("pets")) and is_instance_valid(world.pets.dog) and world.pets.dog.can_be_targeted() and not _point_inside(world.pets.dog.global_position) and wolf.global_position.distance_to(world.pets.dog.global_position)<world.Pets.catalog.movement.leash:
				wolf.retarget(world.pets.dog,"dog")
			elif _worker_exposed(wolf):
				wolf.retarget(worker.actor, "survivor")
			else:
				wolf.retarget(world.actor, "player")
	match wolf.aim_role:
		"dog": return is_instance_valid(wolf.target) and wolf.target.can_be_targeted() and not _point_inside(wolf.target.global_position)
		"owl": return is_instance_valid(world.owl) and world.owl.can_be_targeted() and not _point_inside(world.owl.global_position)
		"survivor": return _worker_exposed(wolf)
	return player_outside

func _enemy_contact(amount: int, wolf: Wolf) -> void:
	if wolf.raid_member:
		raids.contact(amount,wolf)
		return
	match wolf.aim_role:
		"dog":
			if is_instance_valid(wolf.target): wolf.target.apply_enemy_contact(wolf,amount)
		"owl":
			if is_instance_valid(world.owl) and world.owl.can_be_targeted() and not _point_inside(world.owl.global_position) and world.field_env.travel_clear(wolf.global_position,world.owl.global_position,.02):
				world.owl.apply_enemy_contact(wolf,amount)
		"survivor":
			if _worker_exposed(wolf) and world.field_env.travel_clear(wolf.global_position,world.survivor.actor.global_position,.02):
				world.survivor.apply_enemy_contact(wolf,amount)
		_:
			world._player_hit(amount,wolf)

func snapshot() -> Dictionary:
	var list := []
	var active_raid := []
	for wolf in world.enemies:
		if wolf.hp<=0: continue
		if wolf.pressure_type == "pilferer":
			continue
		# Quiet pressure groups are not the legacy attack roster. Saving them
		# in raid_live makes a quiet camp fail to restore.
		if wolf.raid_member and raids.clock.phase != "attack":
			continue
		var row := [wolf.spawn_id,wolf.is_boss,wolf.hp,wolf.position.x,wolf.position.z,wolf.home.x,wolf.home.z]
		(active_raid if wolf.raid_member else list).append(row)
	# Spec §2a. Omit the keys when nothing is stolen so an idle camp snapshot
	# stays byte-identical for the lifecycle fixture.
	var result := {"remaining":remaining,"wave":wave,"serial":serial,"rng":str(rng.state),"live":list,"raid":raids.clock.snapshot(),"raid_live":active_raid}
	if raids.pilfer_cooldown > 0.0:
		result.pilfer_cooldown = raids.pilfer_cooldown
	var flight := raids.pilfer_flight_rows()
	if not flight.is_empty():
		result.pilfer_flight = flight
	return result

func restore(p: Dictionary) -> bool:
	if not p.get("live") is Array or p.live.size()>LIVE_CAP or not p.get("rng") is String or not p.rng.is_valid_int(): return false
	for key in ["remaining","wave","serial"]:
		var v: Variant = p.get(key)
		if (not v is int and not v is float) or not is_finite(float(v)) or v<0: return false
	if p.remaining>86400 or p.serial!=int(p.serial) or p.wave!=int(p.wave): return false
	var active_raid: Variant = p.get("raid_live", [])
	if not active_raid is Array or active_raid.size() > maxi(RaidWave.WAVE_LIMIT, RaidWave.PRESSURE_LIVE_CAP): return false
	var verified := RaidClock.new()
	verified.set_level(int(world.inventory.settlement.level))
	if not verified.restore(p.get("raid")) or (not active_raid.is_empty() and verified.phase != "attack"): return false
	if verified.phase != "quiet" and world.field_env.perimeter_stage < 3: return false
	var flight: Variant = p.get("pilfer_flight", [])
	var cooldown: Variant = p.get("pilfer_cooldown", 0)
	if not flight is Array or flight.size() > RaidWave.PRESSURE_LIVE_CAP: return false
	if not (cooldown is int or cooldown is float) or not is_finite(float(cooldown)) or float(cooldown) < 0.0 or float(cooldown) > 86400.0: return false
	for row in flight:
		if not row is Array or row.size() != 9: return false
		for i in [0, 1, 2, 3, 4, 5]:
			if (not row[i] is float and not row[i] is int) or not is_finite(float(row[i])): return false
		if int(row[0]) < 1 or int(row[0]) > int(p.serial) or int(row[1]) < 1 or int(row[1]) > 2: return false
		if int(row[7]) < 0 or int(row[7]) > 5: return false
		if not String(row[6]) in ["", "wood", "stone"] or not String(row[8]) in ["stalk", "guard", "grab", "flee"]: return false
		if (String(row[6]) == "") != (int(row[7]) == 0): return false
	var ids := {}
	for row in p.live + active_raid:
		if not row is Array or row.size()!=7 or not row[1] is bool: return false
		for i in [0,2,3,4,5,6]:
			if (not row[i] is float and not row[i] is int) or not is_finite(float(row[i])): return false
		if row[0]!=int(row[0]) or row[0]<1 or row[0]>p.serial or ids.has(int(row[0])) or row[2]!=int(row[2]) or row[2]<1 or row[2]>(Wolf.BOSS_HEALTH if row[1] else Wolf.MAX_HEALTH): return false
		ids[int(row[0])]=true
	for row in flight:
		if ids.has(int(row[0])): return false
		ids[int(row[0])] = true
	for wolf in world.enemies.duplicate(): _remove(wolf)
	raids.clock.set_level(int(world.inventory.settlement.level))
	raids.clock.restore(p.get("raid"))
	raids.sync_paid_layout = not raids.clock.condition.is_empty() and not world.camp_layout
	for row in p.live:
		var point := Vector3(row[3],0,row[4])
		var anchor := Vector3(row[5],0,row[6])
		var radius := 1.975 if row[1] else 1.25
		if world.river:
			point = world.river.safe_feet(point,radius)
			anchor = world.river.safe_feet(anchor,radius)
		if not outside(point,radius): continue
		var wolf = _add(point,row[1],int(row[0]),anchor)
		wolf.hp=int(row[2])
		wolf._refresh_health()
	for row in active_raid:
		var at := Vector3(row[3],0,row[4])
		var home := Vector3(row[5],0,row[6])
		if world.river:
			var radius := 1.975 if row[1] else 1.25
			at = world.river.safe_feet(at,radius)
			home = world.river.safe_feet(home,radius)
		var wolf := _add(at,row[1],int(row[0]),home,true)
		wolf.hp=int(row[2])
		wolf._refresh_health()
	raids.restore_pilfer(float(cooldown), flight)
	raids.reconcile_perimeter()
	if not world.enemies.is_empty(): world.enemy=world.enemies.front()
	remaining=p.remaining
	wave=int(p.wave)
	serial=int(p.serial)
	rng.state=p.rng.to_int()
	return true
