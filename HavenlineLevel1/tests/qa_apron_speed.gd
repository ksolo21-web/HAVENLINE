extends "res://tests/field_route.gd"

const Scene = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
var checks := {}

func verify(id: String, correct: bool) -> void:
	checks[id] = correct
	if not correct:
		push_error(id)

func _pace(at: Vector3) -> float:
	field.actor.global_position = at
	field.actor.velocity = Vector3.ZERO
	var samples: Array[float] = []
	for _frame in 30:
		samples.append(field.move_actor(Vector2(0, -1), 1.0 / 60.0))
	var cruise := 0.0
	for sample in samples.slice(10):
		cruise += sample
	return cruise / 20.0

func run() -> void:
	field = Scene.instantiate()
	root.add_child(field)
	await physics_frame
	field.set_physics_process(false)
	var house: Node3D = field.depot.house
	house.tier = 1
	house.visible = true
	var apron: Vector3 = house.to_global(Vector3(0, 0, 2.0))
	var open_ground: Vector3 = apron + Vector3(40, 0, 40)
	var free_speed := _pace(open_ground)
	var apron_speed := _pace(apron)
	verify("open ground has a walking pace", free_speed > 0.2)
	verify("the storehouse apron stays at full walking speed", apron_speed >= free_speed * 0.85)
	await Session.drain_field_audio(self, field)
	field.queue_free()
	for _frame in 4:
		await process_frame
	print("APRON_SPEED ", JSON.stringify({"checks": checks, "free": free_speed, "apron": apron_speed}))
	quit(1 if checks.values().has(false) else 0)
