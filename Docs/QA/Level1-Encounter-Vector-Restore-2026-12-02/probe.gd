extends SceneTree
const RaidClock = preload("res://field_raid_director.gd")
class RaidWave:
	const WAVE_LIMIT = 3
class Wolf:
	const BOSS_HEALTH = 20
	const MAX_HEALTH = 4
const LIVE_CAP = 4
var world := {"field_env":{"perimeter_stage":3}}
var checks := 0
var failed := 0
func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(label)

func stock(p: Dictionary) -> bool:
	if not p.get("live") is Array or p.live.size()>LIVE_CAP or not p.get("rng") is String or not p.rng.is_valid_int(): return false
	for key in ["remaining","wave","serial"]:
		var v: Variant = p.get(key)
		if (not v is int and not v is float) or not is_finite(float(v)) or v<0: return false
	if p.remaining>86400 or p.serial!=int(p.serial) or p.wave!=int(p.wave): return false
	var active_raid: Variant = p.get("raid_live", [])
	if not active_raid is Array or active_raid.size() > RaidWave.WAVE_LIMIT: return false
	var verified := RaidClock.new()
	if not verified.restore(p.get("raid")) or (not active_raid.is_empty() and verified.phase != "attack"): return false
	if verified.phase != "quiet" and world.field_env.perimeter_stage < 3: return false
	var ids := {}
	for row in p.live + active_raid:
		if not row is Array or row.size()!=7 or not row[1] is bool: return false
		for i in [0,2,3,4,5,6]:
			if (not row[i] is float and not row[i] is int) or not is_finite(float(row[i])): return false
		if row[0]!=int(row[0]) or row[0]<1 or row[0]>p.serial or ids.has(int(row[0])) or row[2]!=int(row[2]) or row[2]<1 or row[2]>(Wolf.BOSS_HEALTH if row[1] else Wolf.MAX_HEALTH): return false
		ids[int(row[0])]=true
	return true

func candidate(p: Dictionary) -> bool:
	if not p.get("live") is Array or p.live.size()>LIVE_CAP or not p.get("rng") is String or not p.rng.is_valid_int(): return false
	for key in ["remaining","wave","serial"]:
		var v: Variant = p.get(key)
		if (not v is int and not v is float) or not is_finite(float(v)) or v<0: return false
	if p.remaining>86400 or p.serial!=int(p.serial) or p.wave!=int(p.wave): return false
	var active_raid: Variant = p.get("raid_live", [])
	if not active_raid is Array or active_raid.size() > RaidWave.WAVE_LIMIT: return false
	var verified := RaidClock.new()
	if not verified.restore(p.get("raid")) or (not active_raid.is_empty() and verified.phase != "attack"): return false
	if verified.phase != "quiet" and world.field_env.perimeter_stage < 3: return false
	var ids := {}
	for row in p.live + active_raid:
		if not row is Array or row.size()!=7 or not row[1] is bool: return false
		for i in [0,2,3,4,5,6]:
			if (not row[i] is float and not row[i] is int) or not is_finite(float(row[i])): return false
		if row[0]!=int(row[0]) or row[0]<1 or row[0]>p.serial or ids.has(int(row[0])) or row[2]!=int(row[2]) or row[2]<1 or row[2]>(Wolf.BOSS_HEALTH if row[1] else Wolf.MAX_HEALTH): return false
		if not Vector2(row[3], row[4]).is_finite() or not Vector2(row[5], row[6]).is_finite(): return false
		ids[int(row[0])]=true
	return true

func _initialize() -> void:
	var pack := {"live": [[1, false, 1, 8.0, 9.0, 10.0, 11.0]], "rng": "53", "remaining": 300.0, "wave": 0, "serial": 1}
	var raid_state := RaidClock.new()
	raid_state.phase = "attack"
	raid_state.entrance = "gate-south"
	raid_state.seconds_left = 60.0
	raid_state.raids_started = 1
	var raid := pack.duplicate(true)
	raid.raid_live = raid.live
	raid.live = []
	raid.raid = raid_state.snapshot()
	for key: String in ["live", "raid_live"]:
		var valid := pack if key == "live" else raid
		check(stock(valid) and candidate(valid), key + " valid state accepted by both")
		for i: int in [3, 4, 5, 6]:
			for magnitude: float in [1.0e100, -1.0e100]:
				var damaged: Dictionary = valid.duplicate(true)
				damaged[key][0][i] = magnitude
				var disk: Dictionary = JSON.parse_string(JSON.stringify(damaged))
				var row: Array = disk[key][0]
				check(is_finite(row[i]), key + " JSON numeric value remains finite as scalar")
				check(not Vector3(row[3], 0.0, row[4]).is_finite() or not Vector3(row[5], 0.0, row[6]).is_finite(), key + " point or anchor becomes non-finite in the vector")
				check(stock(disk) and not candidate(disk), key + " old check accepts, candidate rejects")
		var invalid: Dictionary = valid.duplicate(true)
		invalid[key][0][2] = 0
		check(not stock(invalid) and not candidate(invalid), key + " bad health rejected by both")
	print(JSON.stringify({"checks": checks, "failed": failed}))
	quit(0 if failed == 0 else 1)
