extends RefCounted
## Shared, scene-independent camp pressure scheduler (spec §2, camp-enemy-spec v3).
## The caller owns targets, collision checks and enemy life cycles. Only active
## session time enters here. A closed or paused session does not catch up (§1 R3).

const DATA_PATH := "res://levels/data/camp_pressure.json"
static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
var rng: RandomNumberGenerator

var armed := false
var rhythm_s := 0.0
var group_s := 0.0
var surge_s := 0.0
var hold_s := 0.0
var warning_target := ""
var surge_pending := false
var group := {}
## Spec §1 R3. While false, advance() consumes no time (offline / paused).
var session_open := true

func _init(random: RandomNumberGenerator = null) -> void:
	rng = random if random else RandomNumberGenerator.new()

# Compass camp pressure spec v3, section 2. Interpolate the published
# pacing points, as for the existing starter rows. Spawn sides still come
# from the live plan. Never substitute an unshipped enemy model.
const LATE_INTERVALS := {10:90,15:75,20:80,24:80,25:62,30:55,40:50,50:45}
const LATE_GROUP_TP := {10:2.6,15:3.4,20:3.6,24:3.8,25:4.4,30:5.0,40:6.0,50:7.0}
const LATE_ALIVE := {10:4,20:5,30:6,40:7,50:8}
var late_pacing := 0
var late_row := {}

static func _curve(points: Dictionary, level: int) -> float:
	var previous := int(points.keys()[0])
	for key in points:
		var ordinal := int(key)
		if ordinal == level: return float(points[key])
		if ordinal > level:
			return lerpf(float(points[previous]),float(points[key]),inverse_lerp(previous,ordinal,level))
		previous = ordinal
	return float(points[previous])

static func gate_limit(level: int) -> int:
	if level <= 10: return int(data.gate_hp["10"])
	var points := {}
	for key in data.gate_hp: points[int(key)] = data.gate_hp[key]
	return roundi(_curve(points,level))

func pacing_row(level: int) -> Dictionary:
	if level <= int(data.max_level): return data.levels[str(level)]
	if late_pacing != level:
		late_pacing = level
		late_row = {"interval_s":snappedf(_curve(LATE_INTERVALS,level),0.1),
			"group_tp":snappedf(_curve(LATE_GROUP_TP,level),0.01),"max_alive":roundi(_curve(LATE_ALIVE,level))}
	return late_row

static func pacing_level(camp_level: int, lowest_tier: int) -> int:
	var tier: Dictionary = data.towers[clampi(lowest_tier, 1, data.towers.size()) - 1]
	return mini(camp_level, int(tier.pacing_cap))

static func tower_stats(tier: int, camp_level: int) -> Dictionary:
	var stats: Dictionary = data.towers[clampi(tier, 1, data.towers.size()) - 1].duplicate()
	if tier == 1 and camp_level >= 10:
		stats.radius_m += data.chapter_10_range_bonus_m
	return stats

static func weight(kind: Dictionary, level: int) -> float:
	if level < int(kind.unlock) or level > int(kind.get("retire", 50)):
		return 0.0
	var ramp := minf(1.0, float(level - int(kind.unlock) + 1) / float(kind.ramp_levels))
	var fade: Array = kind.get("fade", [])
	if not fade.is_empty():
		ramp *= lerpf(1.0, float(fade[2]), clampf(inverse_lerp(fade[0], fade[1], level), 0.0, 1.0))
	return kind.weight * ramp

static func target_distance(origin: Vector3, anchor: Vector3, reach_squared: float) -> float:
	var distance := origin.distance_squared_to(anchor)
	return distance if distance <= reach_squared else INF

static func coverage(target: Vector3, towers: Array) -> float:
	var score := 0.0
	var point := Vector2(target.x, target.z)
	for tower: Dictionary in towers:
		var position: Vector3 = tower.position
		score += maxf(0.0, float(tower.radius) - Vector2(position.x, position.z).distance_to(point))
	return score

## Openings whose side is listed in the camp catalog raid_sides (spec §1 A5, §2).
static func openings_on_sides(sides: Array, openings: Array) -> Array:
	var allowed := {}
	for side in sides:
		allowed[String(side)] = true
	var result := []
	for row: Dictionary in openings:
		if not bool(row.get("active", true)):
			continue
		if not allowed.has(String(row.get("side", ""))):
			continue
		result.append(row)
	return result

## Alive threat points. Spawns stop at credit_cap (400) so a group cannot stack past it.
static func alive_credit(alive: Dictionary) -> float:
	var total := 0.0
	for id: String in data.enemy_types:
		total += float(alive.get(id, 0)) * float(data.enemy_types[id].tp)
	return total

static func best_target(targets: Array, towers: Array) -> String:
	var best := ""
	var score := -1.0
	for target: Dictionary in targets:
		var next := coverage(target.position, towers)
		var id: String = target.id
		if next > score or (is_equal_approx(next, score) and id < best):
			best = id
			score = next
	return best

static func arc_point(target: Dictionary, distance: float, jitter: float) -> Vector3:
	var offset: float = data.placement.lane_offset_deg[target.side]
	var outward: Vector2 = target.normal.rotated(deg_to_rad(offset + jitter))
	return target.position + Vector3(outward.x, 0.0, outward.y) * distance

func draw_type(level: int, remaining: float, seen: Dictionary, alive: Dictionary, surge: bool) -> String:
	var choices := {}
	var total := 0.0
	for id: String in data.enemy_types:
		var kind: Dictionary = data.enemy_types[id]
		if float(kind.tp) > remaining + 0.00001: continue
		if kind.get("surge_only", false) and (not surge or int(seen.get("@boss", 0)) >= int(data.surge.boss_cap)):
			continue
		if int(seen.get(id, 0)) >= int(kind.get("max_per_group", 1000)):
			continue
		if int(alive.get(id, 0)) >= int(kind.get("max_alive_type", 1000)):
			continue
		var share := weight(kind, level)
		if share <= 0.0: continue
		total += share
		choices[id] = total
	if choices.is_empty(): return ""
	var roll := rng.randf() * total
	for id: String in choices:
		if roll <= float(choices[id]): return id
	return choices.keys().back()

func _jitter(seconds: float, bounds: Array) -> float:
	return seconds * rng.randf_range(bounds[0], bounds[1])

func _start_group(target: String, row: Dictionary, surge: bool) -> void:
	group = {"target": target, "surge": surge, "budget": float(row.group_tp) * (float(data.surge.tp_mult) if surge else 1.0),
		"count": 0, "seen": {}, "delay": 0.0, "pending": "", "since_spawn": 0.0}

func _stagger(level: int) -> float:
	for band: Dictionary in data.surge.bands:
		if level >= int(band.from) and level <= int(band.to):
			return band.set.stagger_s
	return 0.0

func _finish_group(row: Dictionary) -> void:
	if bool(group.get("surge", false)):
		hold_s = maxf(0.0, float(data.surge.calm_after_s) - float(group.since_spawn))
		surge_pending = false
		warning_target = ""
	else:
		group_s = _jitter(row.interval_s, data.group.jitter)
	group.clear()

func advance(delta: float, level: int, lowest_tier: int, targets: Array, towers: Array,
		validate: Callable, alive: Dictionary) -> Dictionary:
	var result := {"spawn": {}, "warning": ""}
	# Spec §1 R3 / §2: no offline catch-up. A paused session holds the clocks.
	if not session_open:
		return result
	if lowest_tier < 1 or level < 2 or level > 50 or targets.is_empty():
		return result
	var pacing := pacing_level(level, lowest_tier)
	var row := pacing_row(pacing)
	if not armed:
		armed = true
		group_s = _jitter(row.interval_s, data.group.jitter)
		surge_s = _jitter(data.surge.every_s, data.surge.jitter)
	var dt := clampf(delta, 0.0, data.max_tick_s)
	if dt == 0.0: return result
	var cycle := float(data.rhythm.calm_s) + float(data.rhythm.busy_s)
	var calm := clampf(float(data.rhythm.calm_s) - rhythm_s, 0.0, dt)
	if rhythm_s + dt > cycle:
		calm += rhythm_s + dt - cycle
	rhythm_s = fposmod(rhythm_s + dt, cycle)
	hold_s = maxf(0.0, hold_s - dt)
	if level >= int(data.surge.from_level):
		surge_s -= dt
		if not surge_pending and hold_s == 0.0 and surge_s <= float(data.surge.warning_s):
			warning_target = best_target(targets, towers)
			surge_pending = true
			group.clear()
			group_s = _jitter(row.interval_s, data.group.jitter)
			result.warning = warning_target
		if surge_pending and surge_s <= 0.0 and group.is_empty():
			_start_group(warning_target, row, true)
			surge_s += _jitter(data.surge.every_s, data.surge.jitter)
	if not surge_pending and hold_s == 0.0 and group.is_empty():
		group_s -= calm * float(data.rhythm.calm_rate) + (dt - calm) * float(data.rhythm.busy_rate)
		if group_s <= 0.0:
			_start_group(targets[rng.randi_range(0, targets.size() - 1)].id, row, false)
	if group.is_empty():
		return result
	var cap := int(row.max_alive) * (int(data.surge.cap_mult) if group.surge else 1)
	group.since_spawn += dt
	if int(group.count) >= cap:
		_finish_group(row)
		return result
	if int(alive.get("total", 0)) >= cap:
		if not group.surge: _finish_group(row)
		return result
	group.delay -= dt
	if float(group.delay) > 0.0: return result
	var target: Dictionary = {}
	for site: Dictionary in targets:
		if site.id == group.target:
			target = site
			break
	if target.is_empty():
		_finish_group(row)
		return result
	var budget := float(group.budget)
	if int(group.count) == 0:
		budget += float(data.group.first_pick_overdraft_tp)
	var id: String = group.pending
	if id.is_empty() or int(alive.get(id, 0)) >= int(data.enemy_types[id].get("max_alive_type", 1000)):
		id = draw_type(level, budget, group.seen, alive, group.surge)
		group.pending = id
	if id.is_empty():
		_finish_group(row)
		return result
	# Credit cap: alive threat plus this draw stays at or under 400.
	var credit_cap := float(data.get("credit_cap", 400))
	if alive_credit(alive) + float(data.enemy_types[id].tp) > credit_cap + 0.00001:
		_finish_group(row)
		return result
	var ring: Array = data.placement.ring_m
	var jitter: float = data.placement.jitter_deg
	for attempt in int(data.placement.max_attempts):
		var at := arc_point(target, rng.randf_range(ring[0], ring[1]), rng.randf_range(-jitter, jitter))
		if not validate.call(at, target): continue
		result.spawn = {"type": id, "target": target.id, "position": at, "surge": group.surge}
		group.budget -= float(data.enemy_types[id].tp)
		group.count += 1
		group.seen[id] = int(group.seen.get(id, 0)) + 1
		if data.enemy_types[id].get("surge_only", false):
			group.seen["@boss"] = int(group.seen.get("@boss", 0)) + 1
		group.pending = ""
		group.since_spawn = 0.0
		group.delay = _stagger(pacing) if group.surge else 0.0
		if float(group.budget) <= 0.0 or int(group.count) >= cap:
			_finish_group(row)
		return result
	group.delay = data.placement.defer_s
	return result
