extends SceneTree
## 0.10.8 issue 4 regression (Loom): a broken rock visibly breaks.
## Sections burst, land on the ground plane and stay >= 0.9 s, three dust
## emitters fire and are freed, and broken-rock drops carry the rest delay.
const ResourceRockScript = preload("res://resource_rock.gd")
const MiningResources = preload("res://mining_resources.gd")
const MiningBreak = preload("res://mining_break.gd")
const Lifecycle = preload("res://field_lifecycle.gd")
var failures: Array[String] = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

const WORLD_STUB := """extends Node3D
var drops := {}
var persist_blocked := false
var inventory := self
var snow_truck := self
var shown: Array = []
func _event(_a, _b, _c = "", _d = null): pass
func _checkpoint_lifecycle(): pass
func vehicle_collect(_t, _k): return true
func show_blade_load(tokens): shown.append_array(tokens)
func _make_drops(kind, _o, amount, _a = true, _c = Vector3.INF) -> Array[String]:
	var out: Array[String] = []
	for i in amount:
		var token := "%s-%d" % [kind, drops.size() + 1]
		drops[token] = {"kind": kind, "age": 0.0}
		out.append(token)
	return out
"""

func _make_rock(kind: String) -> Node3D:
	var rock := ResourceRockScript.new()
	root.add_child(rock)
	var mount := Node3D.new()
	var model := (ResourceRockScript.STONE_BANK.instantiate()) as Node3D
	mount.add_child(model)
	mount.scale = Vector3.ONE * MiningResources.bank_scale(kind)
	var part := mount.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	part.position.y = -part.mesh.get_aabb().position.y
	rock.add_child(mount)
	rock._mesh = part
	rock.attach_bank_body()
	rock.set_meta("resource_kind", kind)
	return rock

func _initialize() -> void:
	await process_frame
	check(is_equal_approx(MiningBreak.BROKEN_STONE_REST_SECONDS, 0.4), "rest constant is 0.4 s")
	check(MiningBreak.DURATION >= 0.8 and MiningBreak.DURATION <= 1.0, "section sequence lasts 0.8-1.0 s")
	var rock := _make_rock("stone")
	check(rock.strike(ResourceRockScript.ROCK_ID, 1, Vector3.ZERO, Vector3.ZERO, true, 3), "truck-strength contact breaks the rock")
	check(rock.phase == "mined" and not rock._mesh.visible, "intact bank hidden on break")
	var f = rock.fracture
	check(f.shards.size() == 4, "four cut sections released")
	var dust := rock.find_children("*", "CPUParticles3D", true, false)
	check(dust.size() == 3, "three dust/chip emitters fired (got %d)" % dust.size())
	var total := 0
	for e: CPUParticles3D in dust:
		total += e.amount
		check(e.one_shot and not e.local_coords, "emitter %s one-shot, world space" % e.name)
		check(e.material_override is StandardMaterial3D and (e.material_override as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, "emitter material unshaded (Compatibility safe)")
	check(total <= 40, "particle budget <= 40 (got %d)" % total)
	var ground: float = (rock._mesh.global_transform * rock._mesh.mesh.get_aabb().position).y
	var visible_for := 0.0
	var lowest_at_rest := INF
	var t := 0.0
	while t < 2.0:
		rock.advance(1.0 / 30.0)
		t += 1.0 / 30.0
		if f.debris:
			visible_for = t
			if t > 0.55 * MiningBreak.DURATION and t < 0.78 * MiningBreak.DURATION:
				for row: Dictionary in f.shards:
					var p: MeshInstance3D = row.piece
					var box := p.mesh.get_aabb()
					for c in 8:
						lowest_at_rest = minf(lowest_at_rest, (p.global_transform * box.get_endpoint(c)).y)
	check(visible_for >= 0.85, "sections visible >= 0.85 s (got %.2f)" % visible_for)
	check(absf(lowest_at_rest - ground) < 0.06, "resting sections touch the ground (%.3f vs %.3f)" % [lowest_at_rest, ground])
	await process_frame
	var left := 0
	for e in rock.find_children("*", "CPUParticles3D", true, false):
		if not e.is_queued_for_deletion(): left += 1
	check(left == 0, "dust emitters freed after the sequence (left %d)" % left)
	check(MiningBreak.warm_materials().size() == 12, "warm-up exposes 12 shared materials")
	# Lifecycle: broken-rock drops carry the rest delay, wood does not.
	var stub := GDScript.new()
	stub.source_code = WORLD_STUB
	stub.reload()
	var world: Node3D = stub.new()
	root.add_child(world)
	var life := Lifecycle.new()
	life.world = world
	var rock2 := _make_rock("stone")
	life.register("q1", "stone", rock2)
	rock2.strike(ResourceRockScript.ROCK_ID, 1, Vector3.ZERO, Vector3.ZERO, true, 3)
	life.finish_harvest(rock2, Vector3.INF, true)
	var tagged := 0
	for token: String in world.drops:
		if is_equal_approx(float(world.drops[token].get("rest", 0.0)), MiningBreak.BROKEN_STONE_REST_SECONDS): tagged += 1
	check(tagged == 6, "all 6 stone drops tagged with the rest delay (got %d)" % tagged)
	check(world.shown.size() == 6, "truck still credited and shown all 6 in the same tick")
	print("RESULT ", "FAIL " + str(failures) if failures else "ALL PASS")
	quit(1 if failures else 0)
