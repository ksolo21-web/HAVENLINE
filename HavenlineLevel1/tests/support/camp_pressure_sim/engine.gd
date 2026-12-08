extends RefCounted
## Deterministic test projection. The caller supplies lane targets, live tower
## positions and a fixture walkability check from the same layout revision.
const Pressure := preload("res://field_camp_pressure.gd")
const STEP := .02
const PLAYER_PATH := "res://tests/fixtures/camp_pressure_sim/player.json"
static var player: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLAYER_PATH))

static func _nearest(bodies: Array[Dictionary], point: Vector3, reach: float) -> int:
	var index := -1
	var best := INF
	for i in bodies.size():
		var enemy := bodies[i]
		if int(enemy.hp) <= 0: continue
		var kind: Dictionary = Pressure.data.enemy_types[enemy.type]
		var anchor: Vector3 = enemy.position + Vector3.UP * (.72 * float(kind.stand_in.scale))
		var d := Pressure.target_distance(point, anchor, reach * reach)
		# Bodies stay in spawn-ID order, including after kills.
		if d < best:
			best = d
			index = i
	return index

static func run(cell: Dictionary, sites: Array[Dictionary], towers: Array[Dictionary],
		walkable: Callable, seed_value: int) -> Dictionary:
	var spawn_rng := RandomNumberGenerator.new()
	spawn_rng.seed = seed_value
	var player_rng := RandomNumberGenerator.new()
	player_rng.seed = seed_value ^ 63721
	var scheduler := Pressure.new(spawn_rng)
	var lowest := 5
	var coverage_sites := []
	var shots := PackedFloat64Array()
	shots.resize(towers.size())
	var stats_list: Array[Dictionary] = []
	for tower in towers:
		var tier := int(tower.tier)
		lowest = mini(lowest, tier)
		var stats := Pressure.tower_stats(tier, cell.level)
		if cell.has("radius_m"): stats.radius_m = cell.radius_m
		stats_list.append(stats)
		coverage_sites.append({"position": tower.position, "radius": stats.radius_m})
	if towers.is_empty(): lowest = 0
	var hp := {}
	var by_id := {}
	var peak_hp := {}
	for site in sites:
		by_id[site.id] = site
		hp[site.id] = int(site.hp)
		peak_hp[site.id] = int(site.hp)
	var live: Array[Dictionary] = []
	var alive := {"total": 0}
	var spawn_count := {}
	var leak_by_type := {}
	var deaths := {"tower": 0, "player": 0}
	var first_breach := -1.0
	var surge_breaches := 0
	var base_breaches := 0
	var peak := 0
	var max_alpha := 0
	var invalid_spawns := 0
	var cap_violations := 0
	var path_distance := 0.0
	var player_at: Vector3 = cell.player_origin
	var warn_site := ""
	var drawn := 0
	var placement := func(at: Vector3, site: Dictionary) -> bool:
		if at.distance_to(player_at) + .00001 < float(Pressure.data.placement.min_player_gap_m): return false
		for enemy in live:
			if at.distance_to(enemy.position) < float(Pressure.data.placement.separation_m): return false
		return walkable.call(at, site)
	scheduler.advance(0.0, cell.level, lowest, sites, coverage_sites, placement, alive)
	if cell.has("surge_at_s"): scheduler.surge_s = cell.surge_at_s
	if not cell.get("surges", true): scheduler.surge_s = INF
	var seconds := float(cell.seconds)
	var chance := 1.0 - pow(1.0 - float(cell.contact), int(cell.axes))
	for tick in ceili(seconds / STEP):
		var time := float(tick) * STEP
		var event := scheduler.advance(STEP, cell.level, lowest, sites, coverage_sites, placement, alive)
		if not event.warning.is_empty(): warn_site = event.warning
		if not event.spawn.is_empty():
			var unit: Dictionary = event.spawn
			var site: Dictionary = by_id[unit.target]
			var source: Vector3 = site.position
			var distance: float = unit.position.distance_to(source)
			if distance < 21.999 or distance > 28.001 or not placement.call(unit.position, site): invalid_spawns += 1
			var kind: Dictionary = Pressure.data.enemy_types[unit.type]
			live.append({"type": unit.type, "target": unit.target, "position": unit.position,
				"hp": int(kind.hp), "surge": unit.surge, "bite": float(kind.tell_f) / 60.0})
			alive.total += 1
			alive[unit.type] = int(alive.get(unit.type, 0)) + 1
			spawn_count[unit.type] = int(spawn_count.get(unit.type, 0)) + 1
			drawn += 1
			peak = maxi(peak, alive.total)
			max_alpha = maxi(max_alpha, int(alive.get("alpha_wolf", 0)))
			var limits: Dictionary = Pressure.data.levels[str(Pressure.pacing_level(cell.level, lowest))]
			if int(alive.total) > int(limits.max_alive) * (int(Pressure.data.surge.cap_mult) if unit.surge else 1):
				cap_violations += 1
		if scheduler.hold_s > 0.0:
			warn_site = ""
			if cell.has("surge_at_s"): scheduler.surge_s = INF
		var player_goal: Vector3 = by_id[warn_site].position if by_id.has(warn_site) else cell.player_origin
		var next := player_at.move_toward(player_goal, float(player.speed_mps) * STEP)
		path_distance += player_at.distance_to(next) if not warn_site.is_empty() else float(player.speed_mps) * STEP
		player_at = next
		if path_distance >= float(cell.lap_m):
			path_distance = fmod(path_distance, float(cell.lap_m))
			for site in sites:
				if player_at.distance_to(site.position) > float(player.engage_m): continue
				for enemy in live:
					if enemy.target != site.id or int(enemy.hp) <= 0: continue
					if player_rng.randf() < chance:
						enemy.hp -= int(player.damage_per_hit)
						if int(enemy.hp) <= 0: deaths.player += 1
					break
		for i in towers.size():
			if time + .00001 < shots[i]: continue
			var stats := stats_list[i]
			var point: Vector3 = towers[i].position + Vector3.UP * float(stats.firing_point_m)
			var target := _nearest(live, point, float(stats.radius_m))
			if target < 0: continue
			var body := live[target]
			shots[i] = time + float(stats.interval_s) / float(player.tower_availability)
			body.hp -= int(stats.bolt_damage)
			if int(body.hp) <= 0: deaths.tower += 1
		var contacts := {}
		for enemy in live:
			if int(enemy.hp) <= 0: continue
			var type: Dictionary = Pressure.data.enemy_types[enemy.type]
			var gate: Vector3 = by_id[enemy.target].position
			enemy.position = enemy.position.move_toward(gate, float(type.speed) * STEP)
			if enemy.position.distance_squared_to(gate) > .01: continue
			var used := int(contacts.get(enemy.target, 0))
			if used == int(player.contact_slots_per_gate): continue
			contacts[enemy.target] = used + 1
			enemy.bite -= STEP
			if float(enemy.bite) > 0.0 or int(hp[enemy.target]) <= 0: continue
			enemy.bite += float(type.cycle_s)
			var loss := mini(int(hp[enemy.target]), int(type.site_dmg))
			hp[enemy.target] -= loss
			leak_by_type[enemy.type] = int(leak_by_type.get(enemy.type, 0)) + loss
			if int(hp[enemy.target]) == 0:
				if first_breach < 0.0: first_breach = time
				if enemy.surge: surge_breaches += 1
				else: base_breaches += 1
		for i in range(live.size() - 1, -1, -1):
			var enemy := live[i]
			if int(enemy.hp) > 0: continue
			alive[enemy.type] -= 1
			alive.total -= 1
			live.remove_at(i)
	var worst_hp := 100.0
	var lost := 0
	for id in hp:
		worst_hp = minf(worst_hp, 100.0 * int(hp[id]) / int(peak_hp[id]))
		lost += int(peak_hp[id]) - int(hp[id])
	var leak_per_spawn := {}
	for type in spawn_count:
		leak_per_spawn[type] = float(leak_by_type.get(type, 0)) / int(spawn_count[type])
	return {"worst_gate_hp_percent": worst_hp, "breach_s": first_breach, "base_breaches": base_breaches,
		"surge_breaches": surge_breaches, "leak_hp_per_minute": lost * 60.0 / seconds,
		"spawns_per_minute": drawn * 60.0 / seconds, "spawn_counts": spawn_count,
		"kills": deaths, "peak_alive": peak, "max_alpha": max_alpha, "leak_per_spawn": leak_per_spawn,
		"invalid_spawns": invalid_spawns, "cap_violations": cap_violations}
