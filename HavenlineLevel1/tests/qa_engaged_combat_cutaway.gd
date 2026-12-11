extends SceneTree

const Session := preload("res://tests/lifecycle_test_profile.gd")
const TEST := "res://tests/qa_engaged_combat_cutaway.gd"
const DT := 1.0 / 60.0

var failures := PackedStringArray()

func _initialize() -> void:
	if not Session.isolated(self, TEST): run.call_deferred()

func _check(condition: bool, label: String) -> void:
	if not condition: failures.append(label)

func run() -> void:
	var world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	world.field_env.set_process(false)
	while not world.get_node("BootWarmup").finished: await process_frame
	for ordinary in world.enemies.duplicate():
		world.encounters._remove(ordinary)
	var actor: Node3D = world.actor
	actor.global_position = Vector3(32.0, 0.0, 30.0)
	var start := Vector3(18.0, 0.0, 25.0)
	var enemy = world.encounters._add(start, true, 9000, start)
	var sight = world.field_env.resource_sightline
	var worker: Node3D = world.survivor.actor
	worker.global_position = start + Vector3.RIGHT * 1.0
	enemy.retarget(worker, "survivor")
	_check(sight.combat_observers(world).has(sight.combat_sample(enemy)), "A wolf in reach of the worker opens an aperture")
	var gate: Node3D = world.gates[0]
	enemy.global_position = gate.global_position + Vector3.BACK * 1.0
	enemy.retarget(gate, gate.gate_id)
	_check(sight.combat_observers(world).has(sight.combat_sample(enemy)), "A gate engagement opens an aperture")
	enemy.retarget(actor, "player")
	enemy.global_position = start
	world.defense_tower.flights.append({"target": weakref(enemy)})
	_check(sight.combat_observers(world).has(sight.combat_sample(enemy)), "An in-flight tower bolt opens an aperture at its target")
	world.defense_tower.flights.clear()
	world.snow_truck.mounted = true
	world.snow_truck.blade_hits[enemy.get_instance_id()] = 1.0
	_check(sight.combat_observers(world).has(sight.combat_sample(enemy)), "An active truck-blade contact opens an aperture")
	var opened := PackedFloat32Array()
	for tick in 18:
		sight.update(world, DT)
		opened.append(sight.combat_slots[0].w)
	world.snow_truck.mounted = false
	world.snow_truck.blade_hits.clear()
	var closed := PackedFloat32Array()
	for tick in 18:
		sight.update(world, DT)
		closed.append(sight.combat_slots[0].w)
	_check(opened[0] > 0.0 and opened[0] < 0.15 and opened[-1] == 1.0, "The aperture opens gradually within 0.30 s")
	_check(closed[0] < 1.0 and closed[0] > 0.85 and closed[-1] == 0.0, "The aperture closes gradually within 0.30 s")
	for i in range(1, opened.size()):
		_check(opened[i] >= opened[i - 1] and closed[i] <= closed[i - 1], "The fade is monotonic")
	print("ENGAGED_COMBAT_CUTAWAY ", JSON.stringify({"open": Array(opened), "close": Array(closed), "failures": Array(failures)}))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
