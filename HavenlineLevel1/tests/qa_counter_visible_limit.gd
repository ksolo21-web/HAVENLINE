extends SceneTree

const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	run.call_deferred()

func run() -> void:
	var world = Scene.instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	var counter = world.counter
	counter.set_active(true, 0)
	var entrance: Vector3 = counter.to_local(counter.civilian_gate_position() + Vector3.LEFT * counter.CIVILIAN_GATE_LANDING)
	for rank in 6:
		counter._admit()
		counter.queue[-1].body.position = entrance + Vector3.RIGHT * (rank + 1) * counter.SPACING * 1.1
	counter.leaving.append(counter.queue.pop_front())
	counter._admit()
	var total: int = counter.queue.size() + counter.leaving.size()
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	print("COUNTER_VISIBLE_LIMIT ", total)
	quit(int(total != 6))
