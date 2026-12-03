extends SceneTree
## 0.10.8 regression for item 4 (spec U1, b, c): truck blades, pass-through,
## park assist, tree-to-bed wiring, guard tower kill counts and the standing
## rule BLADE_DAMAGE > every character hit.
const Truck = preload("res://field_snow_truck.gd")
const Tower = preload("res://field_defense_tower.gd")
const Enemy = preload("res://field_enemy.gd")
const Tuning = preload("res://field_progression.gd")
var failures: Array[String] = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

class FakeRock extends Node3D:
	var phase := "seated"
	var bank_body: StaticBody3D
class FakeInv:
	func complete(_id) -> bool: return true
class FakeEnv:
	func is_inside_camp(_p: Vector3) -> bool: return false
class FakeWorld extends Node3D:
	var rocks: Array = []
	var camera: Camera3D
	var inventory := FakeInv.new()
	var field_env := FakeEnv.new()
class Target:
	var is_boss := false
	var hp := 3

func _initialize() -> void:
	_run.call_deferred()

func _source(path: String) -> String:
	return FileAccess.get_file_as_string(path)

func _run() -> void:
	# Values (Compass final spec / Kaleb 08:50 ET).
	check(Truck.BLADE_DAMAGE == 6 and Truck.BLADE_HALF_SPAN == Truck.HALF_WIDTH and is_equal_approx(Truck.BLADE_HALF_SPAN, 1.18), "blade damage 6, half span 1.18 = chassis half width")
	check(is_equal_approx(Truck.BLADE_HIT_INTERVAL, .28) and is_equal_approx(Truck.BLADE_BOSS_HIT_INTERVAL, .9), "re-hit .28 s, bosses .90 s")
	check(Tuning.TRUCK_RESOURCE_STRENGTH == 3, "TRUCK_RESOURCE_STRENGTH 3 (one contact fells/breaks)")
	check(_source("res://field_opening.gd").contains("_verified_resource_contact(body, origin, hit, Tuning.TRUCK_RESOURCE_STRENGTH, true)"), "truck_contact uses the named strength, not a literal 3")

	# Standing rule: BLADE_DAMAGE above the highest character hit found in any shipped source.
	var highest := Tuning.CHARACTER_HIT_DAMAGE
	var hit := RegEx.create_from_string("receive_hit\\((\\d+)")
	for file in DirAccess.get_files_at("res://"):
		if not file.ends_with(".gd") or file in ["field_snow_truck.gd", "field_defense_tower.gd"]: continue
		for m in hit.search_all(_source("res://" + file)):
			highest = maxi(highest, int(m.get_string(1)))
	print("highest character hit in sources: %d" % highest)
	# Roster lead (real 0.10.7 source, 78bf4c57): one receive_hit(1) per contact;
	# KISS/RETREAT add field_enemy poison, 3 ticks of receive_hit() (1) every .42 s.
	var roster := _source("res://field_roster_action.gd")
	check(roster.contains("target.receive_hit(1, world.actor.global_position") and roster.count("receive_hit(") == 1, "roster lead deals exactly 1 per contact (field_roster_action.gd)")
	var enemy_src := _source("res://field_enemy.gd")
	check(enemy_src.contains("poison_ticks = 3") and enemy_src.contains("			receive_hit()"), "roster poison is 3 ticks of 1")
	var roster_action_max := 1 + 3
	check(Truck.BLADE_DAMAGE > roster_action_max, "BLADE_DAMAGE %d > roster lead's whole action incl. poison (%d)" % [Truck.BLADE_DAMAGE, roster_action_max])
	check(Truck.BLADE_DAMAGE > highest, "standing rule: BLADE_DAMAGE %d > highest character hit %d" % [Truck.BLADE_DAMAGE, highest])
	check(Truck.BLADE_DAMAGE > Tuning.CHARACTER_HIT_DAMAGE * 3, "truck is clearly stronger (> 3x a character hit)")

	# Kill counts with the re-hit gate: wolf on first contact, boss 8 -> 2 -> 0 at >= .90 s.
	var wolf := Target.new()
	wolf.hp = Enemy.MAX_HEALTH
	wolf.hp = maxi(0, wolf.hp - Truck.BLADE_DAMAGE)
	check(wolf.hp == 0, "wolf dies on first blade contact")
	var boss := Target.new()
	boss.is_boss = true
	boss.hp = Enemy.BOSS_HEALTH
	var ready_at := 0.0
	var hits: Array = []
	var seq: Array = [boss.hp]
	for tick in 180:
		var t := tick / 60.0
		if boss.hp <= 0 or t < ready_at: continue
		boss.hp = maxi(0, boss.hp - Truck.BLADE_DAMAGE)
		hits.append(t)
		seq.append(boss.hp)
		ready_at = t + Truck.blade_hit_interval(boss)
	print("boss hit times %s hp %s" % [hits, seq])
	check(seq == [8, 2, 0] and hits[1] - hits[0] >= .9 - 1e-4, "boss survives first contact with 2/8 and dies on a contact >= .90 s later")
	check(is_equal_approx(Truck.blade_hit_interval(wolf), .28), "ordinary wolves keep .28 s re-hit")

	# Guard tower: 3 damage every 1.65 s.
	check(Tower.BOLT_DAMAGE == 3 and is_equal_approx(Tower.RELOAD, 1.65), "tower bolt 3 every 1.65 s")
	var wolf_bolts := ceili(float(Enemy.MAX_HEALTH) / Tower.BOLT_DAMAGE)
	var boss_bolts := ceili(float(Enemy.BOSS_HEALTH) / Tower.BOLT_DAMAGE)
	check(wolf_bolts == 1, "lone wolf dies to one bolt")
	check(boss_bolts == 3 and absf((boss_bolts - 1) * Tower.RELOAD - 3.30) <= .05, "boss takes exactly 3 bolts, dead 3.30 s after the first")

	# Rock pass-through exceptions and their removal.
	var world := FakeWorld.new()
	root.add_child(world)
	var truck := Truck.new()
	truck.world = world
	truck.body = CharacterBody3D.new()
	world.add_child(truck)
	truck.add_child(truck.body)
	var seated := FakeRock.new()
	seated.bank_body = StaticBody3D.new()
	seated.add_child(seated.bank_body)
	var mined := FakeRock.new()
	mined.phase = "mined"
	mined.bank_body = StaticBody3D.new()
	mined.add_child(mined.bank_body)
	world.add_child(seated)
	world.add_child(mined)
	world.rocks = [seated, mined]
	truck._pass_through_rocks()
	var exceptions := truck.body.get_collision_exceptions()
	check(seated.bank_body in exceptions and not mined.bank_body in exceptions, "mounted truck ignores seated rock banks only")
	truck._restore_rock_collisions()
	check(truck.body.get_collision_exceptions().is_empty(), "rock exceptions removed on dismount")
	var truck_src := _source("res://field_snow_truck.gd")
	var dismount := truck_src.substr(truck_src.find("func _dismount"), 200)
	check(dismount.contains("_restore_rock_collisions()"), "_dismount restores rock collisions")
	var drive := truck_src.substr(truck_src.find("func drive("))
	drive = drive.substr(0, drive.find("\nfunc "))
	check(drive.find("_sweep_blades(") >= 0 and drive.find("_sweep_blades(") < drive.find("move_and_slide()"), "_sweep_blades runs before move_and_slide")
	check(drive.contains("if not _touches_camp():"), "blades stay off inside camp")

	# Park assist: the synthetic stick maps back to 'into the bay'.
	world.camera = Camera3D.new()
	world.add_child(world.camera)
	world.camera.rotation = Vector3(-.9, .7, 0)
	truck.garage = Node3D.new()
	world.add_child(truck.garage)
	truck.garage.rotation.y = 1.1
	var stick := truck.park_input()
	var right: Vector3 = world.camera.global_basis.x
	var wish := (right * stick.x + right.cross(Vector3.UP) * stick.y).normalized()
	check(wish.dot(truck.garage.global_basis.z) > .99, "Park stick points into the bay (%.3f)" % wish.dot(truck.garage.global_basis.z))
	# Warden holds steer-toward-garage AND Park; only a stick away from the
	# bay may cancel the assist.
	truck.body.position = truck.garage_return_park() + Vector3(5, 0, 0)
	var to_park := (truck.garage_return_park() - truck.body.position).slide(Vector3.UP).normalized()
	var cam_right: Vector3 = world.camera.global_basis.x
	var cam_depth := cam_right.cross(Vector3.UP)
	var toward := Vector2(to_park.dot(cam_right), to_park.dot(cam_depth))
	var away := -toward
	truck.auto_park = true
	truck._auto_park_input(toward)
	check(truck.auto_park, "stick toward the bay keeps auto-park")
	truck.auto_park = true
	check(truck._auto_park_input(away) == away and not truck.auto_park, "stick away from the bay cancels auto-park")

	# Felled tree -> truck bed (field_opening cannot load on the box: wiring check).
	var opening := _source("res://field_opening.gd")
	var credit := opening.substr(opening.find("func _credit_tree"), 520)
	check(opening.contains("body.set_meta(TRUCK_FELLED_META, true)") and credit.contains("finish_harvest(tree, Vector3.INF, true)") and credit.contains("if truck_felled and snow_truck.mounted"), "truck-felled tree credits into the bed; dismounted/wrecked drops on the ground")
	print("TRUCK ", "OK" if failures.is_empty() else "FAILED %s" % [failures])
	quit(0 if failures.is_empty() else 1)
