extends SceneTree
const Pressure := preload("res://field_camp_pressure.gd")
const Levels := preload("res://levels/level_registry.gd")
const Simulation := preload("res://tests/support/camp_pressure_sim/engine.gd")

const SHARES := [
	[100.0,0.0,0.0,0.0,0.0], [93.8,6.2,0.0,0.0,0.0], [88.2,11.8,0.0,0.0,0.0],
	[71.4,14.3,14.3,0.0,0.0], [62.5,12.5,25.0,0.0,0.0],
	[55.6,11.1,33.3,0.0,0.0], [55.6,11.1,33.3,0.0,0.0], [55.6,11.1,33.3,0.0,0.0],
	[53.1,10.6,31.9,1.8,2.7], [50.8,10.2,30.5,3.4,5.1],
]
const KINDS := ["wolf", "alpha_wolf", "raider", "polar_bear", "pilferer"]
var failures := 0

func check(condition: bool, label: String) -> void:
	if condition: return
	failures += 1
	push_error(label)

func _initialize() -> void:
	var acceptance: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://tests/fixtures/camp_pressure_sim/acceptance.json"))
	var draws := int(acceptance.pool_draws_per_level)
	var rng := RandomNumberGenerator.new()
	rng.seed = 73429
	var scheduler := Pressure.new(rng)
	for i in SHARES.size():
		var actual := {}
		for _draw in draws:
			var type := scheduler.draw_type(i + 1, INF, {}, {}, false)
			actual[type] = int(actual.get(type, 0)) + 1
		for j in KINDS.size():
			var expected: float = SHARES[i][j]
			var observed := float(actual.get(KINDS[j], 0)) * 100.0 / draws
			var within := absf(observed - expected) <= float(acceptance.pool_share_slack_points) and observed >= 1.0 if expected > 0.0 else observed == 0.0
			check(within, "CP9 gates and weights L%d %s measured %.2f%%" % [i + 1, KINDS[j], observed])
		check(not actual.keys().any(func(type): return type not in KINDS), "CP9 draws no out-of-scope boss")
	# Compass coverage fixture. The authored-game lane and walkability inputs
	# will come from the live catalog after #166 lands.
	var sites: Array[Dictionary] = [
		{"id": "gate-east", "side":"east", "position":Vector3(5,0,0), "normal":Vector2.RIGHT, "hp":26},
		{"id": "gate-south", "side":"south", "position":Vector3(0,0,4), "normal":Vector2.DOWN, "hp":26},
	]
	var towers: Array[Dictionary] = [{"position": Vector3(8.1,0,-2.4), "tier": 1}]
	var walk := func(at: Vector3, _site: Dictionary) -> bool:
		return not Rect2(-6,-7,14,13).grow(2.0).has_point(Vector2(at.x,at.z)) and absf(at.x) < 32.0
	for seed_value in [323, 921, 4008]:
		var cell := {"seconds": 240.0, "level": 10, "axes": int(Levels.by_ordinal(10).end_state().axes), "contact": .075,
			"lap_m": 32.46, "player_origin": Vector3.ZERO, "surge_at_s": 30.0}
		var a := Simulation.run(cell, sites, towers, walk, seed_value)
		var b := Simulation.run(cell, sites, towers, walk, seed_value)
		check(scheduler.draw_type(10, INF, {"alpha_wolf": 1}, {}, true) != "alpha_wolf",
			"CP11 Alpha is excluded after one per group")
		check(a.spawns_per_minute > 0.0 and a.invalid_spawns == 0, "CP10 fixture placement")
		check(a.cap_violations == 0 and a.max_alpha <= 1, "CP11 fixture live caps")
		check(JSON.stringify(a) == JSON.stringify(b), "CP11 byte-identical seeded report")
	print("CAMP_PRESSURE_SIM ", JSON.stringify({"seeds": 3, "draws": draws * SHARES.size(), "failures": failures}))
	quit(int(failures > 0))
