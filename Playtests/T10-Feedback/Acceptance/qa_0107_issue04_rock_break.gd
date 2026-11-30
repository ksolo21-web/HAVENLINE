extends SceneTree
## Audit issue 4: rocks must visibly break into stones (shards + ground stone drops).

const Harness = preload("res://tests/qa_0107_harness.gd")
var checks := {}
var field: Node3D

func _assert(key: String, ok: bool) -> void:
	checks[key] = ok
	if not ok:
		printerr("FAILED ", key)

func _initialize() -> void:
	if not Harness.configure_profile(self):
		return
	run.call_deferred()

func _visible_shards(rock: Node) -> int:
	if rock == null or not ("fracture" in rock) or rock.fracture == null:
		return 0
	var fracture = rock.fracture
	if "shards" in fracture and fracture.shards is Array:
		var live := 0
		for row in fracture.shards:
			var piece = row.piece if row is Dictionary and row.has("piece") else null
			if piece and is_instance_valid(piece) and piece.visible:
				live += 1
		return live
	return 0

func _ground_stone_meshes() -> int:
	var count := 0
	if "drops" in field and field.drops:
		for token in field.drops:
			var drop = field.drops[token]
			var kind := ""
			if drop is Dictionary:
				kind = String(drop.get("kind", ""))
				var mesh = drop.get("mesh", null)
				if kind == "stone" and mesh and is_instance_valid(mesh) and mesh.visible:
					count += 1
			elif drop is Node and "kind" in drop:
				kind = String(drop.kind)
				var vis := true
				if drop is Node3D:
					vis = drop.visible
				if kind == "stone" and vis:
					count += 1
	return count

func run() -> void:
	field = Harness.open_field(self)
	if field == null:
		return
	await Harness.wait_physics(self, 6)
	_assert("fresh camp boots", not field.persist_blocked)
	# Prefer a dedicated seated bank so the starter rock's orbit/pickup path cannot hide the burst.
	var at := Vector2(8.5, 10.5)
	var rock: Node3D = field.add_resource_source("qa0107-stone-bank", "stone", at)
	_assert("a seated stone bank can be spawned", rock != null and is_instance_valid(rock) and String(rock.phase) == "seated")
	Harness.aim(field, Vector3(at.x, 0, at.y - 1.2), 0.0)
	await Harness.wait_physics(self, 2)
	var feet: Vector3 = field.actor.global_position
	var facing: Vector3 = -field.actor.global_basis.z
	var hit := false
	for swing in 3:
		hit = rock.strike("player", swing + 1, feet, facing, true, 1) or hit
		await Harness.wait_physics(self, 1)
	print("ROCK after strikes phase=", rock.phase, " shards=", _visible_shards(rock), " drops=", _ground_stone_meshes())
	_assert("three strikes mine the bank", String(rock.phase) == "mined")

	# Observe several frames: shards and/or stone meshes must remain visible, not vanish on the mine frame.
	var shard_frames := 0
	var drop_frames := 0
	var max_shards := 0
	var max_drops := 0
	for _i in 30:
		var shards := _visible_shards(rock)
		var drops := _ground_stone_meshes()
		max_shards = maxi(max_shards, shards)
		max_drops = maxi(max_drops, drops)
		if shards > 0:
			shard_frames += 1
		if drops > 0:
			drop_frames += 1
		await Harness.wait_physics(self, 1)
	print("ROCK visibility shard_frames=", shard_frames, " max_shards=", max_shards, " drop_frames=", drop_frames, " max_drops=", max_drops)
	_assert("fracture shards are visible after the bank breaks", max_shards >= 1 and shard_frames >= 3)
	_assert("stone bundles are visible on the ground after the break", max_drops >= 1 and drop_frames >= 3)
	# Yield is six stone; they may later be collected, but they must have existed as visible drops.
	var stored_or_carried := int(field.inventory.carried.get("stone", 0)) + int(field.inventory.stored.get("stone", 0))
	print("STONE ledgers carried+stored=", stored_or_carried, " drops_now=", _ground_stone_meshes())
	_assert("the break credits or leaves a stone yield (six bundles)", max_drops >= 6 or stored_or_carried >= 6 or field.drops.size() >= 6)

	# Fracture asset presence (desktop project). APK membership is a device check.
	_assert("mining_break.gd is loadable in the overlaid project", ResourceLoader.exists("res://mining_break.gd"))

	await Harness.close_field(self, field)
	Harness.finish(self, "issue04_rock_break", checks, [
		"fresh camp boots",
		"a seated stone bank can be spawned",
		"three strikes mine the bank",
		"fracture shards are visible after the bank breaks",
		"stone bundles are visible on the ground after the break",
		"the break credits or leaves a stone yield (six bundles)",
	])
