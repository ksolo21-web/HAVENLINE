extends RefCounted
## Binds a timed camp assault to the real wolf bodies and existing camp perimeter.

const Wolf = preload("res://field_enemy.gd")
const Clock = preload("res://field_raid_director.gd")
const Sites = preload("res://field_raid_sites.gd")
const Pressure = preload("res://field_camp_pressure.gd")
const Pilfer = preload("res://field_pilfer.gd")
const Progress = preload("res://field_progression.gd")
const WAVE_LIMIT := 3
## Spec §2 surge unit cap is 4 × max_alive (32 at L50). Saves may restore that many.
const PRESSURE_LIVE_CAP := 32
const SIDE_FACES := {
	"south": ["gate-south", "fence-south-west", "fence-south-east"],
	"east": ["gate-east", "fence-east-north", "fence-east-south"],
	"north": ["fence-north"],
}
const SPAWN_LANES := [
	Vector2(-9,27), Vector2(9,27), Vector2(0,29),
	Vector2(-17,30), Vector2(17,30), Vector2(0,37)
]
var world
var encounter_ref: WeakRef
var encounters:
	get: return encounter_ref.get_ref()
var clock := Clock.new()
var sites := Sites.new()
## Spec §2 continuous scheduler. Replaces the legacy timed wave as the spawn source.
var pressure := Pressure.new()
## Spec §2a. Camp-seconds until another successful theft is allowed.
var pilfer_cooldown := 0.0
var checkpoint_in := 15.
var sync_paid_layout := false

func setup(host: Node3D, handler: RefCounted) -> void:
	world = host
	encounter_ref = weakref(handler)
	sites.setup(host, clock)

func hp(id: String) -> int:
	return clock.hp(id)

func _camp_unattended() -> bool:
	if world.field_env.perimeter_stage < 1:
		return false
	var court: PackedVector2Array = world.field_env.camp_fence
	if not _away(world.actor.global_position, court):
		return false
	var owl = world.owl
	return not is_instance_valid(owl) or owl.state in ["locked", "dead", "defeated"] or _away(owl.global_position, court)

func permits_worker_target(wolf: Wolf) -> bool:
	var worker = world.survivor
	return is_instance_valid(worker) and worker.can_defend() and (worker.provoked(wolf) or _camp_unattended())

func _away(at: Vector3, court: PackedVector2Array) -> bool:
	if world.field_env.is_inside_camp(at): return false
	var feet := Vector2(at.x, at.z)
	var closest: Vector2 = world.field_env.Catalog.nearest_edge(court, feet)
	return closest.distance_to(feet) >= Clock.AWAY_DISTANCE

func _spawn_points(door: Node3D) -> PackedVector3Array:
	var result := PackedVector3Array()
	var outward := sites.outside_normal(door)
	var right := door.global_basis.x.normalized()
	var occupied: Array = []
	for wolf: Wolf in world.enemies:
		if wolf.hp > 0: occupied.append(wolf.global_position)
	for lane: Vector2 in SPAWN_LANES:
		var spot := door.global_position + outward * lane.y + right * lane.x
		if not encounters.spawn_clear(spot,world.actor.global_position,occupied): continue
		occupied.append(spot)
		result.append(spot)
		if result.size() == WAVE_LIMIT:
			break
	return result

func _pick_entrance() -> String:
	var selected := ""
	var best := -INF
	var ids: Array[String] = ["gate-south"]
	var sides: Array = world.field_env.camp_plan().raid_sides
	if "east" in sides:
		ids.append_array(["gate-east", "fence-east-north", "fence-east-south"])
	if "north" in sides: ids.append("fence-north")
	var choices: Array[Node3D] = []
	for id in ids: choices.append(sites.gate(id))
	for door: Node3D in choices:
		if not is_instance_valid(door):
			continue
		if not door.active or _spawn_points(door).size() < WAVE_LIMIT:
			continue
		var choice := door.global_position.distance_to(world.actor.global_position)
		choice += (float(clock.maximum(door.gate_id)) - clock.hp(door.gate_id)) * .18
		if door.gate_id.begins_with("fence-"):
			choice += 2.1
		if choice > best:
			best = choice
			selected = door.gate_id
	return selected

func _spawn() -> bool:
	var door := sites.gate(clock.entrance)
	if not door:
		return false
	var points := _spawn_points(door)
	if points.size() < WAVE_LIMIT:
		return false
	var count := WAVE_LIMIT
	clock.begin_attack()
	if world.inventory.get("campaign"): load("res://campaign/records.gd").begin(world.inventory,clock)
	for i in count:
		encounters.serial += 1
		encounters._add(points[i], i == 0, encounters.serial, points[i], true)
	world._event("raid_started", world.actor.position, "enemy_attack")
	world._checkpoint_lifecycle()
	return true

func _resolve_committed_entrance() -> Node3D:
	var door := sites.gate(clock.entrance)
	if is_instance_valid(door) or clock.entrance != "gate-east":
		return door
	# Supported older saves could commit to East before its new L11 gate
	# exists. Keep the raid and the original East damage/repair ledger,
	# routing only its approach to a live opening, preferring the same side.
	for replacement: String in ["fence-east-south", "fence-east-north", "gate-south"]:
		door = sites.gate(replacement)
		if is_instance_valid(door):
			clock.entrance = replacement
			return door
	return null

func _entrance_id(wolf: Wolf) -> String:
	if not wolf.pressure_target.is_empty():
		return wolf.pressure_target
	return clock.entrance

func _door(wolf: Wolf) -> Node3D:
	return sites.gate(_entrance_id(wolf))

## Spec §1 A4 / §2: site_dmg is the gate hit. Wolf 2, alpha 5. No x2 multiplier.
func gate_damage_for(wolf: Wolf, bite: int) -> int:
	if not wolf.pressure_type.is_empty():
		return wolf.site_damage()
	return bite

func _pressure_targets() -> Array:
	# Spec §1 A5 / §2: sides come from the camp catalog raid_sides, not a fixed list.
	var sides: Array = world.field_env.camp_plan().get("raid_sides", [])
	var openings: Array = []
	for side in sides:
		for id in SIDE_FACES.get(String(side), []):
			var door := sites.gate(String(id))
			if not is_instance_valid(door) or not door.active:
				continue
			var outward := sites.outside_normal(door)
			var flat := Vector2(outward.x, outward.z)
			if flat.length_squared() < 0.0001:
				flat = Vector2.RIGHT
			openings.append({
				"id": String(id), "side": String(side), "active": true,
				"position": door.global_position, "normal": flat.normalized(),
			})
	return Pressure.openings_on_sides(sides, openings)

func _pressure_towers() -> Array:
	if not world.inventory.complete("watchtower"):
		return []
	var level := int(world.inventory.settlement.level)
	var stats := Pressure.tower_stats(world.defense_tower.tier(), level)
	# Towers defend whenever they are built (24/7 while the session is live), by radius.
	return [{"position": world.defense_tower.global_position, "radius": float(stats.radius_m)}]

func _alive_counts() -> Dictionary:
	var alive := {"total": 0}
	for wolf in world.enemies:
		if not wolf.raid_member or wolf.hp <= 0:
			continue
		alive.total += 1
		var id: String = wolf.pressure_type if not wolf.pressure_type.is_empty() else ("alpha_wolf" if wolf.is_boss else "wolf")
		alive[id] = int(alive.get(id, 0)) + 1
	return alive

func _validate_spawn(at: Vector3, _target: Dictionary) -> bool:
	var occupied: Array = []
	for wolf in world.enemies:
		if wolf.hp > 0:
			occupied.append(wolf.global_position)
	return encounters.spawn_clear(at, world.actor.global_position, occupied)

func _apply_phase(step: Dictionary) -> void:
	# Spec §2 / §3: warning is the 20 s banner, attack is the surge arrival,
	# quiet covers ordinary groups and the single 60 s calm. HUD readers of
	# raids.clock.phase keep the quiet/warning/attack set.
	var warning := String(step.get("warning", ""))
	var spawned: Dictionary = step.get("spawn", {})
	var surging := (not pressure.group.is_empty() and bool(pressure.group.get("surge", false))) or bool(spawned.get("surge", false))
	if not warning.is_empty() and clock.phase == "quiet":
		clock.phase = "warning"
		clock.entrance = warning
		clock.seconds_left = maxf(0.0, pressure.surge_s)
		clock.breaches_during_attack = false
		world._event("raid_warning", world.actor.position, "boss_arrival")
		world._checkpoint_lifecycle()
	if clock.phase == "warning":
		clock.seconds_left = maxf(0.0, pressure.surge_s)
		if not warning.is_empty():
			clock.entrance = warning
	if surging and clock.phase != "attack":
		clock.phase = "attack"
		clock.entrance = String(pressure.group.get("target", spawned.get("target", clock.entrance)))
		clock.raids_started += 1
		if world.inventory.get("campaign"): load("res://campaign/records.gd").begin(world.inventory,clock)
		clock.seconds_left = 0.0
		world._event("raid_started", world.actor.position, "enemy_attack")
		world._checkpoint_lifecycle()
	elif clock.phase == "attack" and not surging:
		# Spec §2 hold: exactly one 60 s calm. No legacy 2100–3000 s gap.
		clock.phase = "quiet"
		clock.seconds_left = pressure.hold_s
		clock.entrance = ""
		if world.inventory.has_method("mission_event"):
			world.inventory.mission_event("raid", {"intact":not clock.breaches_during_attack,
				"broken": ["tower","furnace"].filter(func(site): return clock.is_down(site))})
		if int(world.inventory.settlement.level) >= 11 and not clock.breaches_during_attack:
			load("res://levels/world_orders.gd").goal(world.inventory,"raid")
		if world.inventory.get("campaign"):
			load("res://campaign/records.gd").finish(world.inventory,clock,"Breach" if clock.breaches_during_attack else "Held")
		clock.breaches_during_attack = false
		world._event("raid_repelled", world.actor.position, "victory")
		world._checkpoint_lifecycle()

func _spawn_from(step: Dictionary) -> void:
	var spawn: Dictionary = step.get("spawn", {})
	if spawn.is_empty():
		return
	var at: Vector3 = spawn.position
	var kind := String(spawn.type)
	encounters.serial += 1
	var wolf: Wolf = encounters._add(at, kind == "alpha_wolf", encounters.serial, at, true, kind)
	wolf.pressure_target = String(spawn.target)
	var door := sites.gate(wolf.pressure_target)
	if is_instance_valid(door):
		wolf.retarget(door, wolf.pressure_target)

func _retired(wolf: Wolf, delta: float) -> bool:
	# Spec §2: retire after 10 s more than 32 m from every gate.
	var nearest := INF
	for gate in world.gates:
		if gate.active:
			nearest = minf(nearest, wolf.global_position.distance_to(gate.global_position))
	if not wolf.pressure_target.is_empty():
		var door := sites.gate(wolf.pressure_target)
		if is_instance_valid(door):
			nearest = minf(nearest, wolf.global_position.distance_to(door.global_position))
	var limit := float(Pressure.data.retire.range_m)
	if nearest > limit:
		wolf.gate_away += delta
		return wolf.gate_away >= float(Pressure.data.retire.time_s)
	wolf.gate_away = 0.0
	return false

func _reserve_bill() -> Dictionary:
	var next_id := Progress.next_build(world.inventory)
	if next_id.is_empty():
		return {}
	return world.inventory.remaining(next_id)

func _resolve_pilfer(wolf: Wolf) -> void:
	# Spec §2a. A foiled grab still runs off with an empty sack.
	var bill := _reserve_bill()
	var stored: Dictionary = world.inventory.stored
	var plan := Pilfer.choose(int(world.inventory.settlement.level), int(stored.get("wood", 0)), int(stored.get("stone", 0)),
		int(bill.get("wood", 0)), int(bill.get("stone", 0)), pilfer_cooldown, Progress.house_tier(world.inventory))
	if plan.foiled:
		wolf.loot_kind = ""
		wolf.loot_amount = 0
		wolf.finish_grab(false)
		return
	var kind := String(plan.kind)
	var amount := int(plan.amount)
	stored[kind] = maxi(0, int(stored.get(kind, 0)) - amount)
	wolf.loot_kind = kind
	wolf.loot_amount = amount
	wolf.finish_grab(true)
	pilfer_cooldown = Pilfer.COOLDOWN_S
	if world.has_method("_combat_number"):
		world._combat_number(wolf.global_position + Vector3.UP * 2.0, "−%d %s" % [amount, kind], Color("#ffbc7c"))

func _refund_pilfer(wolf: Wolf) -> void:
	if wolf.loot_amount <= 0 or not wolf.loot_kind in Pilfer.KINDS:
		return
	var kind := wolf.loot_kind
	var amount := wolf.loot_amount
	var stored: Dictionary = world.inventory.stored
	stored[kind] = int(stored.get(kind, 0)) + amount
	wolf.loot_kind = ""
	wolf.loot_amount = 0
	if wolf.hp <= 0 and world.inventory.get("campaign"):
		load("res://campaign/milestones.gd").first(world.inventory.mission_book(),"danger")
		load("res://campaign/milestones.gd").progress(world.inventory,"frontier")
	if world.has_method("_combat_number"):
		world._combat_number(wolf.global_position + Vector3.UP * 2.0, "+%d %s recovered" % [amount, kind], Color("#83f4b1"))

func _step_pilfer(wolf: Wolf, delta: float) -> bool:
	if wolf.pressure_type != "pilferer":
		return false
	if wolf.state == "grab":
		wolf.timer = maxf(0.0, wolf.timer - delta)
		if wolf.timer <= 0.0:
			_resolve_pilfer(wolf)
		return true
	if wolf.state == "flee":
		var door := _door(wolf)
		if wolf.loot_amount > 0 and is_instance_valid(door) and wolf.global_position.distance_to(door.global_position) >= Pilfer.LOST_M:
			# Spec §2a: 28 m out and the sack is gone.
			wolf.loot_kind = ""
			wolf.loot_amount = 0
			wolf.set_loot_loaded(false)
			encounters._remove(wolf)
			return true
		var course := wolf.home - wolf.global_position
		course.y = 0.0
		var step := wolf.chase_speed() * Pilfer.FLEE_SCALE * delta
		if course.length() <= maxf(step, 0.2):
			wolf.global_position = Vector3(wolf.home.x, wolf.global_position.y, wolf.home.z)
		elif course.length_squared() > 0.0001:
			wolf.global_position += course.normalized() * step
			wolf.look_at(wolf.global_position + course, Vector3.UP)
		if wolf.animator:
			wolf.animator.speed_scale = Pilfer.FLEE_SCALE
			if wolf.animator.current_animation != "Run":
				wolf.animator.play("Run")
		return true
	var door := _door(wolf)
	if is_instance_valid(door) and wolf.state in ["stalk", "guard"] and wolf.global_position.distance_to(door.global_position) <= 2.4:
		if wolf.animator and wolf.animator.has_animation("Grab"):
			wolf.grab_loot()
			return true
	return false

## Used by the World 1 frame profile. Steps the live scheduler until one pressure
## enemy actually exists. The caller has already moved the player off the spawn ring.
func drive_profile_spawn() -> bool:
	if not world.inventory.has_method("complete") or not world.inventory.complete("watchtower"):
		return false
	# The profile sets encounters.rng.seed before this call. Apply it even when
	# boot already armed the scheduler, so the measured spawn uses that seed.
	pressure.rng.seed = encounters.rng.seed
	if not pressure.armed:
		advance(0.25)
	if not pressure.armed or _pressure_targets().is_empty():
		return false
	var before := 0
	for enemy in world.enemies:
		if enemy.raid_member and enemy.hp > 0 and not enemy.pressure_type.is_empty():
			before += 1
	pressure.hold_s = 0.0
	pressure.surge_pending = false
	pressure.group_s = 0.0
	pressure.group = {}
	for _tick in 80:
		advance(0.25)
		var live := 0
		for enemy in world.enemies:
			if enemy.raid_member and enemy.hp > 0 and not enemy.pressure_type.is_empty():
				live += 1
		if live > before:
			return true
	return false

## Used by the L09 cold probe. Steps the live scheduler until the surge warning
## banner is up (spec §2: 20 s before the best-defended gate). Returns true only
## when that banner is the real "Raid ·" notice.
func drive_profile_warning() -> bool:
	if not world.inventory.has_method("complete") or not world.inventory.complete("watchtower"):
		return false
	if not pressure.armed:
		pressure.rng.seed = encounters.rng.seed
	# 300 s ±15% plus the warning lead, stepped at the scheduler's max tick.
	for _tick in 1600:
		advance(0.25)
		if clock.phase == "warning" and String(sites.raid_label).begins_with("Raid ·"):
			return true
	return false

func pilfer_flight_rows() -> Array:
	var rows := []
	for wolf in world.enemies:
		if wolf.pressure_type != "pilferer" or wolf.hp <= 0:
			continue
		rows.append([wolf.spawn_id, wolf.hp, wolf.position.x, wolf.position.z, wolf.home.x, wolf.home.z, wolf.loot_kind, wolf.loot_amount, wolf.state])
	return rows

func restore_pilfer(cooldown: float, rows: Array) -> void:
	pilfer_cooldown = cooldown
	for row in rows:
		var at := Vector3(float(row[2]), 0.0, float(row[3]))
		var home := Vector3(float(row[4]), 0.0, float(row[5]))
		encounters.serial = maxi(encounters.serial, int(row[0]))
		var wolf: Wolf = encounters._add(at, false, int(row[0]), home, true, "pilferer")
		wolf.hp = int(row[1])
		wolf.loot_kind = String(row[6]) if String(row[6]) in Pilfer.KINDS else ""
		wolf.loot_amount = int(row[7]) if wolf.loot_kind != "" else 0
		wolf.set_loot_loaded(wolf.loot_amount > 0)
		var mode := String(row[8])
		if mode == "grab" and wolf.animator and wolf.animator.has_animation("Grab"):
			wolf.grab_loot()
		elif mode == "flee":
			wolf.finish_grab(wolf.loot_amount > 0)
		wolf._refresh_health()

func _advance_members(delta: float) -> bool:
	var danger := false
	for wolf in world.enemies.duplicate():
		if not wolf.raid_member:
			continue
		if wolf.hp <= 0:
			if wolf.pressure_type == "pilferer":
				_refund_pilfer(wolf)
			wolf.advance(delta)
			if not wolf.visible:
				encounters._remove(wolf)
			continue
		if wolf.pressure_type == "pilferer" and _step_pilfer(wolf, delta):
			danger = true
			continue
		if _retired(wolf, delta):
			encounters._remove(wolf)
			continue
		var previous: String = wolf.state
		_advance_raider(wolf, delta)
		encounters._observe_transition(wolf, previous)
		if wolf.state in ["stalk", "windup", "lunge", "recover", "stagger", "grab", "flee"]:
			danger = true
	return danger

func advance(delta: float) -> bool:
	if sync_paid_layout and world.camp_layout:
		sync_paid_layout = false
		sites.apply_condition()
	# Spec §7: L1 stays on ordinary field wolves. A saved assault with no
	# physical entrance does not spend its clock (legacy restore contract).
	var level := int(world.inventory.settlement.level)
	clock.set_level(level)
	if level < 2:
		return false
	if clock.phase != "quiet" and not is_instance_valid(_resolve_committed_entrance()):
		return false
	var tower_built := false
	if world.inventory.has_method("complete"):
		tower_built = bool(world.inventory.complete("watchtower"))
	# Spec §2: pressure runs continuously once the L2 watchtower is built.
	if tower_built:
		pilfer_cooldown = maxf(0.0, pilfer_cooldown - delta)
		# Spec §1 R3: a paused tree does not advance the scheduler.
		pressure.session_open = world.get_tree() == null or not world.get_tree().paused
		if not pressure.armed:
			pressure.rng.seed = encounters.rng.seed
		var tier: int = world.defense_tower.tier()
		var step := pressure.advance(delta, level, tier, _pressure_targets(), _pressure_towers(), _validate_spawn, _alive_counts())
		_apply_phase(step)
		_spawn_from(step)
	checkpoint_in -= delta
	if checkpoint_in <= 0.:
		checkpoint_in = 15.
		if clock.phase != "quiet":
			world._checkpoint_lifecycle()
	sites.update_notice(delta)
	return _advance_members(delta)

func _finish(failed: bool) -> void:
	var left: bool = world.enemies.any(func(wolf: Wolf): return wolf.raid_member and wolf.hp > 0)
	for wolf in world.enemies.duplicate():
		if wolf.raid_member and wolf.hp > 0:
			encounters._remove(wolf)
	if world.inventory.get("campaign"):
		load("res://campaign/records.gd").finish(world.inventory,clock,"Breach" if failed else "Withdrew" if left else "Held")
	clock.end_attack(failed, encounters.rng.randf_range(Clock.REPEAT_MIN_WAIT, Clock.REPEAT_MAX_WAIT))
	var message := "Raid ended · repair the camp" if failed else "Raid repelled"
	if left and not failed:
		message = "Raiders withdrew"
	sites.flash_status(message)
	world._event("raid_ended" if failed else "raid_repelled", world.actor.position, "wolf_return" if failed else "victory")
	world._checkpoint_lifecycle()

func _near_attack(wolf: Wolf, at: Vector3, reach: float) -> bool:
	var delta := at - wolf.global_position
	return absf(delta.y) <= 1.65 and Vector2(delta.x, delta.z).length() <= reach

func _choose_target(wolf: Wolf) -> void:
	# Committed windups retain their original target. An invalid contact misses
	# instead of redirecting a queued hit to a different person.
	if wolf.state in ["windup", "lunge"] and is_instance_valid(wolf.target):
		return
	var door := _door(wolf)
	if not is_instance_valid(door):
		return
	var is_in_camp: bool = world.field_env.is_inside_camp(wolf.global_position)
	var can_cross: bool = door.breached
	var actor: Node3D = world.actor
	var exposed: bool = is_in_camp or not world.field_env.is_inside_camp(actor.global_position)
	if exposed and world.player_hp > 0 and _near_attack(wolf, actor.global_position, 9.0):
		wolf.retarget(actor, "player")
		return
	if is_instance_valid(world.get("pets")) and is_instance_valid(world.pets.dog) and world.pets.dog.can_be_targeted() and _near_attack(wolf,world.pets.dog.global_position,world.Pets.catalog.movement.leash):
		if is_in_camp or not world.field_env.is_inside_camp(world.pets.dog.global_position):
			wolf.retarget(world.pets.dog,"dog")
			return
	var owl = world.owl
	if is_instance_valid(owl) and owl.has_method("can_be_targeted") and owl.can_be_targeted() and _near_attack(wolf, owl.global_position, 7.2):
		if is_in_camp or not world.field_env.is_inside_camp(owl.global_position):
			wolf.retarget(owl, "owl")
			return
	var worker = world.survivor
	if permits_worker_target(wolf) and _near_attack(wolf, worker.actor.global_position, 8.5):
		if is_in_camp or not world.field_env.is_inside_camp(worker.actor.global_position):
			wolf.retarget(worker.actor, "survivor")
			return
	if not can_cross:
		var lane := posmod(wolf.spawn_id, 3)
		var marker_name := "RaidContactLane%d" % lane
		var aim := door.get_node_or_null(marker_name) as Node3D
		if not is_instance_valid(aim):
			aim = Node3D.new()
			aim.name = marker_name
			door.add_child(aim)
			var span: float = door.half_span if door is not Sites.FencePort else door.HALF_SPAN
			# Leave room for the gate returns and the raider’s swept radius.
			aim.position.x = (lane - 1) * clampf(span - .30 - .395 * wolf.size_factor(), 0., .66)
		wolf.retarget(aim, _entrance_id(wolf))
		return
	var building := _nearest_objective(wolf)
	if not building.is_empty():
		wolf.retarget(sites.building(building), building)
		return
	# Guards within the breached interior are targetable. An adventurer far
	# from camp does not draw the raid pack out into ordinary wolf territory.
	var near_camp: bool = actor.global_position.distance_squared_to(door.global_position) < 17.0 * 17.0
	wolf.retarget(actor if near_camp and world.player_hp > 0 else door, "player" if near_camp and world.player_hp > 0 else "withdraw")

func _nearest_objective(wolf: Wolf) -> String:
	var target := ""
	var best := INF
	for id: String in Sites.BUILDINGS:
		var node := sites.building(id)
		if not is_instance_valid(node) or clock.is_down(id):
			continue
		var distance := wolf.global_position.distance_squared_to(node.global_position)
		if distance < best:
			target = id
			best = distance
	return target

func _advance_raider(wolf: Wolf, delta: float) -> void:
	_choose_target(wolf)
	if wolf.aim_role == "withdraw":
		var door := _door(wolf)
		if not is_instance_valid(door):
			encounters._remove(wolf)
			return
		var exit := door.global_position + sites.outside_normal(door) * 10.
		wolf._walk_to(exit, delta, _can_walk.bind(wolf), _steer)
		if wolf.global_position.distance_squared_to(exit) < .60:
			encounters._remove(wolf)
		return
	wolf.advance(delta, _can_walk.bind(wolf), _can_contact(wolf, false), _steer, _strike_ready)

func _strike_ready(wolf: Wolf, distance: float) -> bool:
	if wolf.aim_role != _entrance_id(wolf): return true
	var door := _door(wolf)
	if door is Sites.FencePort: return true
	# Close the distance before committing to a bite. The inset aperture
	# can require a lateral correction before the final lunge can reach it.
	return distance <= Wolf.BITE_RANGE + (0.54 if wolf.is_boss else 0.0) + 0.18

func _near_opening(wolf: Wolf, door: Node3D) -> bool:
	var at := door.to_local(wolf.global_position)
	return absf(at.x) <= door.HALF_SPAN + wolf.sanctuary_margin() and absf(at.z) < 4.3 + wolf.sanctuary_margin()

func _steer(wolf: Wolf, goal: Vector3) -> Vector3:
	var door := _door(wolf)
	if not is_instance_valid(door):
		return goal - wolf.global_position
	var here := wolf.global_position
	var from_inside: bool = world.field_env.is_inside_camp(here)
	var to_inside: bool = world.field_env.is_inside_camp(goal)
	var outward := sites.outside_normal(door)
	if door.breached and from_inside != to_inside:
		var pass_point := door.global_position + outward * (1.2 if from_inside else -1.2)
		if not from_inside and not _near_opening(wolf, door):
			return encounters._steer(wolf, door.global_position + outward * 2.45)
		if not from_inside and door is not Sites.FencePort and door.exterior_return_depth > .3:
			var local := door.to_local(here)
			# A recessed opening with two returns is single file at full wolf
			# footprint. Followers yield outward instead of trying to enter
			# abreast and mutually blocking the leading wolf's lateral re-fit.
			var lead := wolf
			var depth := local.z
			for other: Wolf in world.enemies:
				if other == wolf or not other.raid_member or other.hp <= 0: continue
				var candidate := door.to_local(other.global_position)
				if candidate.z < 0. or absf(candidate.x) > 3.: continue
				if candidate.z < depth - .001 or (absf(candidate.z - depth) <= .001 and other.spawn_id < lead.spawn_id):
					lead = other
					depth = candidate.z
			if lead != wolf:
				var yield_side := signf(local.x) if absf(local.x) > .1 else (1. if wolf.spawn_id % 2 == 0 else -1.)
				var queue_z: float = door.exterior_return_depth + 2.15
				if local.z >= queue_z: return Vector3.ZERO
				return door.to_global(Vector3(yield_side * 2., 0., queue_z)) - here
			var lateral_clearance := maxf(.06, door.half_span - world.field_env.FENCE_DEPTH * .5 - .395 * wolf.size_factor() - .05)
			if local.z > door.exterior_return_depth and absf(local.x) > lateral_clearance:
				# Align outside of the inset shoulders before the full-radius
				# body enters. A diagonal to the gate plane clips the return.
				return door.to_global(Vector3(0., 0., local.z)) - here
		return pass_point - here
	if from_inside:
		return goal - here
	if wolf.aim_role == _entrance_id(wolf) and door is not Sites.FencePort:
		var local := door.to_local(here)
		if door.exterior_return_depth > .3:
			# Route each wolf to its own contact lane before the inset timber
			# shoulder; aiming straight at the leaf from the flank clips it.
			var contact_lane := door.to_local(goal)
			var staging_z: float = door.exterior_return_depth + .96
			if local.z > door.exterior_return_depth and absf(local.x - contact_lane.x) > .15:
				var approach := door.to_global(Vector3(contact_lane.x, 0., minf(local.z, staging_z)))
				return approach - here
		else:
			var approach := door.global_position + outward * 3.0
			if absf(local.x) > .20 and (here - approach).dot(outward) > -.2:
				return approach - here
	if _near_opening(wolf, door) and wolf.aim_role == _entrance_id(wolf):
		return goal - here
	return encounters._steer(wolf, goal)

func _can_walk(from: Vector3, to: Vector3, wolf: Wolf) -> bool:
	var door := _door(wolf)
	var inside: bool = world.field_env.is_inside_camp(from) or world.field_env.is_inside_camp(to)
	var near_gate := is_instance_valid(door) and _near_opening(wolf, door)
	var radius := .395 * wolf.size_factor()
	if inside or near_gate:
		if not world.field_env.travel_clear(from, to, radius):
			return false
		for other in world.enemies:
			if other == wolf or other.hp <= 0:
				continue
			var clearance: float = radius + .395 * other.size_factor()
			var gap: float = to.distance_squared_to(other.global_position)
			if gap < clearance * clearance and gap < from.distance_squared_to(other.global_position):
				return false
		return true
	return encounters.can_walk(from, to, wolf)

func _can_contact(wolf: Wolf, committed: bool) -> bool:
	# Spec §2: ordinary groups hit gates during quiet. The 20 s warning deals no damage.
	if not is_instance_valid(wolf.target) or clock.phase == "warning":
		return false
	if wolf.pressure_type.is_empty() and clock.phase != "attack":
		return false
	match wolf.aim_role:
		"player":
			if world.player_hp <= 0 or (world.field_env.is_inside_camp(world.actor.global_position) and not allows_inside_contact(wolf, world.actor.global_position)):
				return false
		"dog":
			if not wolf.target.can_be_targeted(): return false
		"owl":
			if not is_instance_valid(world.owl) or not world.owl.can_be_targeted():
				return false
		"survivor":
			if not permits_worker_target(wolf):
				return false
		_:
			if clock.is_down(wolf.aim_role):
				return false
	# A gate is the solid object we intend to strike. The other targets must
	# have the unobstructed real-world contact the jaw pose reports.
	if not committed or wolf.aim_role == _entrance_id(wolf):
		return true
	return world.field_env.travel_clear(wolf.global_position, wolf._target_point(), .02)

func allows_inside_contact(wolf: Node3D, at: Vector3) -> bool:
	if not is_instance_valid(wolf) or not ("raid_member" in wolf and wolf.raid_member):
		return false
	var pressure_member := "pressure_type" in wolf and not str(wolf.pressure_type).is_empty()
	if clock.phase == "warning" or (not pressure_member and clock.phase != "attack"):
		return false
	if not world.field_env.is_inside_camp(wolf.global_position):
		return false
	return world.field_env.travel_clear(wolf.global_position, at, .02)

func contact(amount: int, wolf: Wolf) -> void:
	if not _can_contact(wolf, true):
		return
	match wolf.aim_role:
		"player":
			world._player_hit(amount, wolf)
		"dog":
			wolf.target.apply_enemy_contact(wolf,amount)
		"owl":
			world.owl.apply_enemy_contact(wolf, amount)
		"survivor":
			var hp_before := int(world.inventory.settlement.get("survivor_hp",0))
			world.survivor.apply_enemy_contact(wolf, amount)
			var hurt := hp_before-int(world.inventory.settlement.get("survivor_hp",0))
			if hurt > 0 and world.inventory.get("campaign"):
				load("res://campaign/records.gd").add(world.inventory,"crew","Survivor",hurt)
		_:
			var from_pressure := not wolf.pressure_type.is_empty()
			damage_site(wolf.aim_role, gate_damage_for(wolf, amount), from_pressure)

func damage_site(id: String, amount: int, from_pressure := false) -> bool:
	var loss := mini(amount,clock.hp(id)) if id in clock.MAX_HP else 0
	if not sites.site_position(id).is_finite() or not clock.damage(id, amount, from_pressure):
		return false
	if clock.phase == "attack" and world.inventory.get("campaign"):
		load("res://campaign/records.gd").add(world.inventory,"damage",id,loss)
	var at := sites.site_position(id)
	world._event("raid_site_broken" if clock.is_down(id) else "raid_site_hit", at, "deplete_wood" if clock.is_down(id) else "impact_wood")
	if world.has_method("_combat_number"):
		world._combat_number(at + Vector3.UP * (float(world.layout.actor_height) + 0.15), "−%d" % amount, Color("#ffbc7c"))
	sites.apply_condition()
	world._checkpoint_lifecycle()
	return true

func reconcile_perimeter() -> void:
	if world.camp_active and not clock.condition.is_empty():
		sites.apply_condition()
	# The authored gate may move on camp expansion. A raised fence cannot
	# strand or erase a live raid actor associated with the same siege.
	if clock.phase == "quiet" or int(world.inventory.settlement.level) < 2:
		return
	var door := _resolve_committed_entrance()
	if not is_instance_valid(door) or clock.phase != "attack":
		return
	var outward := sites.outside_normal(door)
	var row := 0
	for wolf: Wolf in world.enemies:
		if wolf.raid_member and wolf.hp > 0 and world.field_env.is_inside_camp(wolf.global_position) and not door.breached:
			var right := door.global_basis.x.normalized()
			wolf.global_position = door.global_position + outward * (3.6 + row * 1.8) + right * (1.45 if row % 2 == 0 else -1.45)
			wolf.route_destination = Vector2.INF
			row += 1
