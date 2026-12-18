extends SceneTree

const Session = preload("res://tests/lifecycle_test_profile.gd")
const Lifecycle = preload("res://field_lifecycle.gd")
const Scene = preload("res://field_opening.tscn")
const OVERFLOW := 1.0e300
# Re-registered for the 3.0 m storehouse-to-gate gap: the only byte change in
# the base snapshot is navigation.resources.wood:-1:1 z 9.10 -> 10.70 (wood-a
# followed the south gate 1.6 m south). Was 97fc7df5...ea34.
const FIXTURE_SHA256 := "2c970722cbe0471b13cd6dd340136fce689a5826726b1f47616d6aa965af229c"

var world
var base: Dictionary
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	if not Session.isolated(self, get_script().resource_path):
		run.call_deferred()

func check(passed: bool, label: String) -> void:
	checks += 1
	if not passed:
		failures.append(label)
		if failures.size() <= 24:
			push_error(label)

func boot() -> void:
	world = Scene.instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	while not world.get_node("BootWarmup").finished:
		await process_frame
	for wolf in world.enemies.duplicate():
		world.encounters._remove(wolf)
	world.encounters.rng.seed = 20261202
	world.encounters.remaining = 41.0
	world.encounters.wave = 0
	world.encounters.serial = 0
	world.camp_active = true
	world.field_env.set_perimeter(3, false)
	world.actor.position = Vector3(1.72, 0, 1.8)
	world.actor.rotation = Vector3.ZERO
	world.player_hp = world.MAX_HP - 2
	world.camp_heal_elapsed = 0.25
	world.river.flow_time = 5.0
	world.fuel_salvage.supply = 0
	world.fuel_salvage.return_left = 0.5
	world.lifecycle.cooling = {"pine@matrix": 1.0, "starter-stone": 2.0}
	world.lifecycle.partial = {"pine@notched": 1}
	world.lifecycle.falling_timber = {"pine@falling": [0.1, 0.0, 1.0, 0.0]}
	var dropped: Array[String] = world._make_drops("wood", Vector3(17, 0, 16), 1, false)
	world.drops[dropped[0]].age = 1.0
	# Preserve the e2de6033 byte fixture's saved pine sighting, not the
	# position of a live object. Check that the live map already discovered
	# the authored pine before replaying this one historical map record.
	var map = world.world_map.data
	# The actual trunk is offset from the authored gather point by its crown.
	var trunk: Vector3 = world.resource_tree.global_position
	var authored_sightings := 0
	for area: String in map.resources.keys():
		var sighting: Array = map.resources[area]
		if sighting[0] != "starter-wood": continue
		if sighting[2].is_equal_approx(Vector2(trunk.x, trunk.z)):
			authored_sightings += 1
		map.resources.erase(area)
	check(authored_sightings == 1, "live map discovers the authored starter pine")
	# The worker pine moved out of initial discovery range in the square.
	# Replay its historical sighting as well, preserving the original hash.
	map.restore({"world":"world_01", "resources":{
		"wood:-1:0":["starter-wood","wood",-2.0,6.0],
		"wood:-1:1":["survivor-work-pine","wood",-3.6,10.7]}})
	base = world.lifecycle.snapshot()
	check(world.lifecycle.restore(base), "initial played-in fixture restores")
	base = world.lifecycle.snapshot()

func finish(label: String, extra := {}) -> void:
	await Session.drain_field_audio(self, world)
	world.queue_free()
	for i in 4:
		await process_frame
	var result := {"checks": checks, "failures": failures}
	result.merge(extra)
	print(label, " ", JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)

func memory() -> Dictionary:
	return {
		"journal": world.lifecycle.snapshot().duplicate(true),
		"drops": world.drops.duplicate(true),
		"serial": world.drop_id,
		"availability_revision": world.lifecycle.availability_revision,
		"fuel": [world.fuel_salvage.supply, world.fuel_salvage.return_left,
			world.fuel_salvage.working, world.fuel_salvage.elapsed, world.fuel_salvage.handoff],
		"encounters": world.encounters.snapshot().duplicate(true),
		"enemies": world.enemies.duplicate(),
		"position": world.actor.position,
		"rotation": world.actor.rotation,
		"camera": world.camera.position,
		"hp": world.player_hp,
		"reset_time": world.reset_time,
		"camp_heal_elapsed": world.camp_heal_elapsed,
	}

func finite(value: Variant) -> bool:
	if value is float:
		return is_finite(value)
	if value is Vector3 or value is Vector2:
		return value.is_finite()
	if value is Dictionary:
		return value.values().all(finite)
	if value is Array:
		return value.all(finite)
	return true

func exercise(label: String, data: Dictionary, expected: Variant = null) -> bool:
	if not world.lifecycle.restore(base):
		check(false, label + " resets the pristine fixture")
		return false
	var before := memory()
	var accepted: bool = world.lifecycle.restore(data)
	if expected is bool:
		check(accepted == expected, label + " disposition")
	check(finite(world.actor.position) and finite(world.actor.rotation) and finite(world.camera.position)
		and finite(world.river.flow_time) and finite(world.lifecycle.cooling) and finite(world.lifecycle.partial)
		and finite(world.lifecycle.falling_timber) and finite(world.drops), label + " finite state")
	if not accepted:
		check(memory() == before, label + " rejects without side effects")
		return false
	var feet: Vector3 = world.actor.position
	var limit: float = world.layout.snow_extent_half - world.layout.private_travel_inset - world.layout.actor_radius
	check(absf(feet.x) <= limit and absf(feet.z) <= limit and not world.lifecycle._near_closed_boundary(feet)
		and world.river.safe_feet(feet, world.layout.actor_radius).is_equal_approx(feet), label + " safe feet")
	check(world.player_hp >= 0 and world.player_hp <= world.MAX_HP, label + " health in range")
	for id: String in world.lifecycle.cooling:
		var kind: String = world.lifecycle._saved_source_kind(id, world.lifecycle.loaded.get(id))
		if kind == "wood" or kind in Lifecycle.MiningResources.KINDS:
			var cap: float = world.lifecycle.wood_seconds if kind == "wood" else world.lifecycle.mining_seconds
			if world.lifecycle.cooling[id] > cap:
				check(false, label + " cooling at or below source cap")
				break
	var canonical: Dictionary = world.lifecycle.snapshot()
	check(world.lifecycle.restore(canonical) and world.lifecycle.snapshot() == canonical, label + " canonical restore is idempotent")
	return true

func replace(key: String, value: Variant, expected: bool, suffix := "") -> void:
	var data := base.duplicate(true)
	data[key] = value
	exercise(key + " " + (str(value) if suffix.is_empty() else suffix), data, expected)

func player(key: String, value: Variant) -> void:
	var data := base.duplicate(true)
	data.player[key] = value
	exercise("player %s %s" % [key, value], data, true)

func matrix() -> void:
	exercise("empty historical state", {}, true)
	for version in [0, -1, 1, 2, 3, 4, "3", 3.5, null]:
		replace("version", version, (version is int) and version in [1, 2, 3])
	replace("version", 3.0, true, "JSON number")
	for key: String in ["cooling", "drops", "pack", "partial", "falling_timber", "oil_site", "player"]:
		var missing := base.duplicate(true)
		missing.erase(key)
		exercise(key + " missing", missing, key not in ["cooling", "drops", "pack"])
		replace(key, "wrong", key == "player")
	for t in [-0.001, 0, 399.999, 400, NAN, INF]:
		replace("river_time", t, is_finite(float(t)) and t >= 0 and t < 400)
	replace("river_layout", "mismatched-river-layout", false)
	replace("river_layout", 17, false, "wrong type")
	for serial in [-1, 0, 9007199254740991, 9007199254740992, 1.5]:
		replace("serial", serial, serial in [0, 9007199254740991])
	var big := {}
	for i in 8192:
		big["pine@limit-%d" % i] = 0.0
	replace("cooling", big, true, "8192 rows")
	big["pine@over-limit"] = 0.0
	replace("cooling", big, false, "8193 rows")
	for t in [-1, 0, 86400, 86400.001, NAN]:
		replace("cooling", {"pine@range": t}, t == 0 or t == 86400)
	var row := ["matrix-drop", "wood", 14.0, 14.0, 30.0]
	replace("drops", [row, row.duplicate()], false, "duplicate ID")
	replace("drops", [row.slice(0, 4)], false, "wrong arity")
	for mutation in [[0, ""], [1, "unknown"], [2, NAN], [3, INF], [2, OVERFLOW], [3, -OVERFLOW], [4, -0.01], [4, 100.01]]:
		var bad := row.duplicate()
		bad[mutation[0]] = mutation[1]
		var label := "invalid field %d" % mutation[0]
		if typeof(mutation[1]) == TYPE_FLOAT and absf(mutation[1]) == OVERFLOW:
			label += " overflowing float32 position"
		replace("drops", [bad], false, label)
	for lifetime in [0.0, 100.0]:
		var valid := row.duplicate()
		valid[4] = lifetime
		replace("drops", [valid], true)
	var old_drop := base.duplicate(true)
	old_drop.version = 2
	old_drop.drops = [["legacy-fuel", "fuel", 16, 16, 90.0]]
	if exercise("legacy loose fuel becomes oil", old_drop, true):
		check(world.drops.get("legacy-fuel", {}).get("kind") == "crude_oil", "legacy loose oil migration")
	for count in [0, 1, 2, 3, 1.5]:
		replace("partial", {"pine@partial": count}, count in [1, 2])
	replace("partial", {"pine@matrix": 1}, false, "also cooling")
	for fall in [[0.1, 0.0, 1.0], [-0.1, 0.0, 1.0, 0.0], [100, 0.0, 1.0, 0.0],
			[0.1, -1.0, 1.0, 0.0], [0.1, 100, 1.0, 0.0], [0.1, 0.1, 1.0, 0.0],
			[0.1, 0.0, 1.0, 1.0], [0.1, 0.0, NAN, 0.0]]:
		replace("falling_timber", {"pine@matrix-fall": fall}, false)
	var fall := [0.1, 0.0, 1.0, 0.0]
	for id: String in ["pine@matrix", "pine@notched", "starter-stone"]:
		replace("falling_timber", {id: fall}, false)
	replace("falling_timber", {"pine@valid": fall}, true)
	replace("falling_timber", {"pine@settled": [Lifecycle.ResourceTree.FALL_SECONDS,
		Lifecycle.ResourceTree.SETTLE_SECONDS, 0.0, -1.0]}, true)
	var rejects_pack := base.duplicate(true)
	rejects_pack.pack.remaining = -1
	rejects_pack.oil_site = {}
	exercise("invalid pack leaves changed oil and the world untouched", rejects_pack, false)
	var rejects_oil := base.duplicate(true)
	rejects_oil.pack.wave += 1
	rejects_oil.oil_site = {"stock": -1, "return_left": 1.0}
	exercise("invalid oil leaves changed encounters and the world untouched", rejects_oil, false)
	for axis in ["x", "z"]:
		for value in [-10000, 10000, NAN, INF, OVERFLOW, null]:
			player(axis, value)
	player("yaw", INF)
	player("yaw", 3.25)
	var camp: Array = world.layout.camp_rect_xz
	for at in [Vector2(camp[0] + .01, 0), Vector2(camp[0] - .01, 0),
			Vector2(camp[2] + .01, 0), Vector2(0, camp[3] + .01),
			Vector2(world.field_env.counter_center_x, camp[1] - .01)]:
		var near := base.duplicate(true)
		near.player.x = at.x
		near.player.z = at.y
		exercise("fence recovery %s" % at, near, true)
	for version in [1, 3]:
		var max_hp: int = Lifecycle.V1_PLAYER_MAX_HP if version == 1 else world.MAX_HP
		for hp in [-1, 0, max_hp, max_hp + 1]:
			var data := base.duplicate(true)
			data.version = version
			data.player.hp = hp
			data.player.fall_left = .49
			if exercise("player v%d HP %d" % [version, hp], data, true):
				check(world.player_hp == (0 if hp == 0 else world.MAX_HP), "historical HP migration or safe default")
				if hp == 0:
					check(is_equal_approx(world.reset_time, .49), "historical fall timer resumes")
	var halfway := base.duplicate(true)
	halfway.version = 1
	halfway.player.hp = 2
	exercise("v1 midpoint health", halfway, true)
	check(world.player_hp == roundi(world.MAX_HP / 2.0), "v1 midpoint HP scales to the live maximum")
	for value in [-1, 0, 0.25, 10000, NAN, INF]:
		player("protection_left", value)
		player("camp_heal_elapsed", value)
		var down := base.duplicate(true)
		down.player.hp = 0
		down.player.fall_left = value
		exercise("fall timer " + str(value), down, true)

func loaded_world_branches() -> void:
	world.add_resource_source("pine@notched", "wood", Vector2(34, 20))
	world.add_resource_source("pine@falling", "wood", Vector2(36, 20))
	exercise("loaded partial and falling trees", base, true)
	check(world.lifecycle.loaded["pine@notched"].strikes == 1 and
		world.lifecycle.loaded["pine@falling"].phase == "falling", "loaded tree visuals restore their stages")
	exercise("loaded tree stages cleared by a valid snapshot without them",
		base.merged({"partial": {}, "falling_timber": {}}, true), true)
	check(world.lifecycle.loaded["pine@notched"].strikes == 0 and
		world.lifecycle.loaded["pine@falling"].phase == "rooted", "loaded tree visuals clear old stages")

	world.field_env.hearth_fire.fired = true
	var healing := base.duplicate(true)
	healing.player.camp_heal_elapsed = 0.25
	exercise("valid camp heal timer", healing, true)
	check(is_equal_approx(world.camp_heal_elapsed, 0.25), "valid camp heal timer is preserved")
	world.field_env.hearth_fire.fired = false
	world.counter.active = true
	var by_counter := base.duplicate(true)
	by_counter.player.x = world.counter.position.x
	by_counter.player.z = world.counter.position.z
	exercise("active customer counter clearance", by_counter, true)
	world.counter.active = false

	var claimed := "already-collected-matrix-drop"
	var reserved := "reserved-matrix-drop"
	world.inventory.collect(claimed, "wood")
	world.inventory.settlement.worker_carry_token = reserved
	var looted := base.duplicate(true)
	for token in [claimed, reserved]:
		looted.drops.append([token, "wood", 16.0, 16.0, 90.0])
	exercise("skip already collected and worker-reserved drops", looted, true)
	check(not world.drops.has(claimed) and not world.drops.has(reserved), "claimed drops do not reappear")
	world.inventory.settlement.worker_carry_token = ""

func run() -> void:
	await boot()
	var fixture_sha := JSON.stringify(base).sha256_text()
	check(fixture_sha == FIXTURE_SHA256, "fixed fixture keeps the base snapshot bytes")
	matrix()
	loaded_world_branches()
	await finish("LIFECYCLE_RESTORE_MATRIX", {"fixture_sha256": fixture_sha})
