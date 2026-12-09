extends SceneTree
## Headless checks for the live camp-pressure wiring (spec v3 §1–§3, §7, Q3).
const Pressure := preload("res://field_camp_pressure.gd")
const Ground := preload("res://enemy_idle_ground.gd")
const Wolf := preload("res://field_enemy.gd")
const Tower := preload("res://field_defense_tower.gd")
const Raid := preload("res://field_raid_wave.gd")
const Guard := preload("res://tests/lifecycle_test_profile.gd")
const DT := 0.25
const TOLERANCE := 0.005
var failures: Array[String] = []
var passed := 0

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failures.append(label)
		push_error(label)

func _initialize() -> void:
	if not Guard.isolated(self, "res://tests/qa_camp_pressure_wiring.gd"):
		call_deferred("run")

func east_south() -> Array:
	return [
		{"id": "gate-east", "side": "east", "position": Vector3(5, 0, 0), "normal": Vector2.RIGHT},
		{"id": "gate-south", "side": "south", "position": Vector3(0, 0, 4), "normal": Vector2.DOWN},
	]

func tower_row() -> Array:
	return [{"position": Vector3(8.1, 0, -2.4), "radius": 13.0}]

func accept(_at: Vector3, _site: Dictionary) -> bool:
	return true

func run() -> void:
	check_weights()
	check_credit_cap()
	check_surge_and_calm()
	check_offline()
	check_gate_damage_and_sides()
	await check_tower()
	await check_idle()
	for _flush in 2:
		await physics_frame
	print("CAMP_PRESSURE_WIRING ", JSON.stringify({"passed": passed, "failed": failures.size(), "failures": failures}))
	quit(0 if failures.is_empty() else 1)

func check_weights() -> void:
	var types: Dictionary = Pressure.data.enemy_types
	check(Pressure.weight(types.wolf, 1) > 0.0 and Pressure.weight(types.alpha_wolf, 1) == 0.0, "L1 draws wolves only")
	check(Pressure.weight(types.alpha_wolf, 2) > 0.0 and Pressure.weight(types.raider, 2) == 0.0, "alpha unlocks at L2")
	check(Pressure.weight(types.raider, 3) == 0.0 and Pressure.weight(types.raider, 4) > 0.0, "raider unlocks at L4")
	check(Pressure.weight(types.polar_bear, 8) == 0.0 and Pressure.weight(types.pilferer, 8) == 0.0, "bear and pilferer stay locked through L8")
	check(Pressure.weight(types.polar_bear, 9) > 0.0 and Pressure.weight(types.pilferer, 9) > 0.0, "bear and pilferer unlock at L9")
	check(Pressure.weight(types.wolf, 2) > Pressure.weight(types.alpha_wolf, 2), "L2 wolf weight exceeds alpha")

func check_credit_cap() -> void:
	check(float(Pressure.data.credit_cap) == 400.0, "credit cap is 400")
	check(is_equal_approx(Pressure.alive_credit({"wolf": 400}), 400.0), "400 wolves are 400 credit")
	var pending := {"target": "gate-east", "surge": false, "budget": 5.0, "count": 0, "seen": {}, "delay": 0.0, "pending": "wolf", "since_spawn": 0.0}
	var blocked := Pressure.new()
	blocked.rng.seed = 7
	blocked.armed = true
	blocked.group_s = 0.0
	blocked.surge_s = 1000.0
	blocked.group = pending.duplicate()
	var step: Dictionary = blocked.advance(DT, 2, 1, east_south(), tower_row(), accept, {"wolf": 400, "total": 0})
	check(step.spawn.is_empty(), "credit cap 400 blocks another wolf")
	var open := Pressure.new()
	open.rng.seed = 7
	open.armed = true
	open.group_s = 0.0
	open.surge_s = 1000.0
	open.group = pending.duplicate()
	step = open.advance(DT, 2, 1, east_south(), tower_row(), accept, {"wolf": 399, "total": 0})
	check(step.spawn.get("type", "") == "wolf", "399 credit still accepts a 1-point wolf")

func _replay(seed: int, level: int, seconds: float) -> Dictionary:
	var schedule := Pressure.new()
	schedule.rng.seed = seed
	var warnings: Array = []
	var spawns: Array = []
	var elapsed := 0.0
	var hold_at_finish := -1.0
	while elapsed < seconds - 0.001:
		var before_hold := schedule.hold_s
		var step: Dictionary = schedule.advance(DT, level, 1, east_south(), tower_row(), accept, {})
		elapsed += DT
		if not String(step.warning).is_empty():
			warnings.append({"t": elapsed, "gate": step.warning})
		if not step.spawn.is_empty():
			spawns.append(step.spawn.type)
		if before_hold == 0.0 and schedule.hold_s > 0.0 and hold_at_finish < 0.0:
			hold_at_finish = schedule.hold_s
	return {"warnings": warnings, "spawns": spawns, "hold": hold_at_finish, "armed": schedule.armed}

func check_surge_and_calm() -> void:
	var quiet := _replay(4242, 4, 400.0)
	check(quiet.warnings.is_empty() and quiet.hold < 0.0, "no surge before L5")
	var first := _replay(4242, 5, 520.0)
	var again := _replay(4242, 5, 520.0)
	check(first.warnings == again.warnings and first.spawns == again.spawns, "seeded surge replay is deterministic")
	check(first.warnings.size() >= 1, "L5 raises a surge warning")
	if first.warnings.is_empty():
		return
	var warned: float = first.warnings[0].t
	var window := 300.0
	check(warned >= window * 0.85 - 20.0 - DT and warned <= window * 1.15 - 20.0 + DT, "first warning sits 20 s before a 300 s ±15% surge")
	check(first.warnings[0].gate == "gate-east", "surge hits the best-defended gate")
	var during := Pressure.new()
	during.rng.seed = 4242
	var elapsed := 0.0
	var last_surge := -1.0
	var calm_end := -1.0
	var calms := 0
	var hold_was := 0.0
	while elapsed < 520.0:
		var step: Dictionary = during.advance(DT, 5, 1, east_south(), tower_row(), accept, {})
		elapsed += DT
		if bool(step.spawn.get("surge", false)):
			last_surge = elapsed
		if hold_was == 0.0 and during.hold_s > 0.0:
			calms += 1
		if hold_was > 0.0 and during.hold_s == 0.0 and calm_end < 0.0:
			calm_end = elapsed
		hold_was = during.hold_s
	check(calms == 1 and last_surge > 0.0 and calm_end > last_surge, "exactly one calm follows the surge")
	check(absf((calm_end - last_surge) - 60.0) <= DT, "the calm lasts 60 s after the last surge unit")

func check_offline() -> void:
	var paused := Pressure.new()
	paused.rng.seed = 11
	paused.session_open = false
	var step: Dictionary = paused.advance(80.0, 6, 1, east_south(), tower_row(), accept, {})
	check(not paused.armed and step.spawn.is_empty() and step.warning == "", "offline pause does not arm or catch up")
	var live := Pressure.new()
	live.rng.seed = 11
	live.advance(80.0, 6, 1, east_south(), tower_row(), accept, {})
	check(live.armed and is_equal_approx(live.rhythm_s, DT), "a long resume frame only consumes one max tick")

func check_gate_damage_and_sides() -> void:
	var raid := Raid.new()
	var wolf := Wolf.new()
	var alpha := Wolf.new()
	check(wolf.set_pressure_type("wolf") and alpha.set_pressure_type("alpha_wolf"), "pressure types bind")
	check(wolf.site_damage() == 2 and alpha.site_damage() == 5, "catalog gate damage is wolf 2 and alpha 5")
	check(raid.gate_damage_for(wolf, 99) == 2 and raid.gate_damage_for(alpha, 99) == 5, "live gate hit ignores the bite and the old x2")
	wolf.free()
	alpha.free()
	var source := FileAccess.get_file_as_string("res://field_raid_wave.gd")
	check(not source.contains("amount * 2"), "legacy x2 gate-damage multiplier is gone")
	var openings: Array = [
		{"id": "gate-south", "side": "south", "active": true},
		{"id": "gate-east", "side": "east", "active": false},
		{"id": "fence-east-south", "side": "east", "active": true},
		{"id": "fence-north", "side": "north", "active": true},
	]
	var picked: Array = Pressure.openings_on_sides(["south", "east"], openings)
	var ids: Array = []
	for row: Dictionary in picked:
		ids.append(row.id)
	check(ids == ["gate-south", "fence-east-south"], "raid_sides keep the active south and east openings only")

func check_tower() -> void:
	var radii := {1: 13.0, 2: 14.5, 3: 16.0, 4: 17.5, 5: 19.0}
	for tier: int in radii:
		check(is_equal_approx(Pressure.tower_stats(tier, 1).radius_m, radii[tier]), "tier %d radius" % tier)
	check(is_equal_approx(Pressure.tower_stats(1, 9).radius_m, 13.0), "L9 tier-1 radius stays 13.0")
	check(is_equal_approx(Pressure.tower_stats(1, 10).radius_m, 13.5), "L10 tier-1 bonus is 13.5")
	check(Tower.tier_from(0) == 1 and Tower.tier_from(3) == 3 and Tower.tier_from(9) == 5, "recorded tower tier is clamped into 1..5")
	var source := FileAccess.get_file_as_string("res://field_defense_tower.gd")
	check(not source.contains("tower_stats(1,") and source.contains("tower_stats(tier()"), "live tower passes its tier into tower_stats")
	var world := Node3D.new()
	world.set_script(load("res://tests/support/pressure_host.gd"))
	root.add_child(world)
	var tower := Tower.new()
	tower.world = world
	world.add_child(tower)
	var near := _body("wolf", 1, Vector3(4, 0, 0))
	var far := _body("wolf", 2, Vector3(30, 0, 0))
	world.add_child(near)
	world.add_child(far)
	world.enemies = [far, near]
	check(tower.nearest(Pressure.tower_stats(1, 1)) == near, "tower targets the nearest enemy inside its radius")
	var border := _body("wolf", 3, Vector3(12.92, 0, 0))
	world.add_child(border)
	world.enemies = [border]
	check(tower.nearest(Pressure.tower_stats(1, 9)) == null, "13.2 m is outside the L9 13.0 m radius")
	check(tower.nearest(Pressure.tower_stats(1, 10)) == border, "13.2 m is inside the L10 13.5 m radius")
	# free() in the frame the body entered the tree leaves a GodotBody3D RID
	# with the physics server. queue_free and let a physics frame release it.
	near.queue_free()
	far.queue_free()
	border.queue_free()
	world.queue_free()
	for _flush in 2:
		await physics_frame

func _body(kind: String, id: int, at: Vector3) -> Wolf:
	var body := Wolf.new()
	body.spawn_id = id
	body.set_pressure_type(kind)
	body.position = at
	return body

func check_idle() -> void:
	Ground.applied = {}
	var kinds: Array = ["wolf", "alpha_wolf", "raider", "polar_bear", "pilferer"]
	for kind: String in kinds:
		var body := _body(kind, 1, Vector3.ZERO)
		root.add_child(body)
		check(int(Ground.applied.get(kind, 0)) >= 1, "correct_idle ran for %s" % kind)
		if Ground.MODELS.has(kind) and body.visual:
			var model: Node3D = body.visual
			var grounded := model.find_child("GroundedModel", true, false)
			if grounded and grounded.get_child_count() > 0:
				model = grounded.get_child(0)
			var low := INF
			for sample in 24:
				low = minf(low, _lowest(model, float(sample) / 24.0))
			check(low >= -TOLERANCE and low <= TOLERANCE, "%s idle feet sit on the ground (%.4f m)" % [kind, low])
		body.queue_free()
		await physics_frame

func _lowest(model: Node3D, where: float) -> float:
	var player := Ground.find_first(model, "AnimationPlayer") as AnimationPlayer
	var skeleton := Ground.find_first(model, "Skeleton3D") as Skeleton3D
	if player == null or skeleton == null or not player.has_animation("Idle"):
		return 0.0
	var meshes: Array[MeshInstance3D] = []
	for node in model.find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).skin:
			meshes.append(node)
	var clip := player.get_animation("Idle")
	player.play("Idle")
	player.seek(clip.length * where, true)
	skeleton.force_update_all_bone_transforms()
	var poses: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		poses.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone))
	var low := INF
	for mesh in meshes:
		var skin := mesh.skin
		var binds: Array[Transform3D] = []
		for bind in skin.get_bind_count():
			var bone := skin.get_bind_bone(bind)
			if bone < 0:
				bone = skeleton.find_bone(skin.get_bind_name(bind))
			binds.append(poses[bone] * skin.get_bind_pose(bind))
		for surface in mesh.mesh.get_surface_count():
			var arrays: Array = mesh.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if verts.is_empty() or bones.is_empty():
				continue
			var per := bones.size() / verts.size()
			for v in verts.size():
				var at := Vector3.ZERO
				for k in per:
					var w: float = weights[v * per + k]
					if w > 0.0:
						at += (binds[bones[v * per + k]] * verts[v]) * w
				low = minf(low, model.to_local(at).y)
	return low if low < INF else 0.0
