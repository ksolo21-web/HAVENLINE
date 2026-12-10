extends SceneTree

const Session := preload("res://tests/lifecycle_test_profile.gd")
const DT := 1.0 / 60.0
var field

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	run.call_deferred()

func pitch() -> float:
	var rig: Skeleton3D = field.gait_motor.skeleton
	var low := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Pelvis")).origin)
	var high := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Chest")).origin)
	var torso := high - low
	return absf(rad_to_deg(atan2(torso.dot(field.actor.global_basis.z.normalized()), torso.y)))

func peak(direction: Vector2, carry: float, frames: int) -> float:
	var result := 0.0
	for frame in frames:
		field.gait_motor.step(field, direction, DT, carry)
		field._step_character(DT, field.gait_motor.last_travel_speed)
		await physics_frame
		result = maxf(result, pitch())
	return result

func run() -> void:
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	field.actor.global_position = Vector3(30, 0, 24)
	var axis: Vector3 = field.camera.global_basis.x
	field.actor.rotation.y = atan2(axis.x, axis.z)
	var idle := await peak(Vector2.ZERO, 1.0, 60)
	var walk := await peak(Vector2.RIGHT * 0.35, 1.0, 60)
	var run_loaded := await peak(Vector2.RIGHT, 1.0, 90)
	var brake := await peak(Vector2.ZERO, 1.0, 60)
	field.actor.global_position = Vector3(30, 0, 24)
	var run_empty := await peak(Vector2.RIGHT, 0.0, 90)
	print("TRAVEL_PITCH ", JSON.stringify({"idle": idle, "walk": walk, "loaded_run": run_loaded, "brake": brake, "empty_run": run_empty}))
	await Session.drain_field_audio(self, field)
	field.queue_free()
	await process_frame
	quit(int(idle > 6.01 or walk > 10.01 or run_loaded > 10.01 or brake > 10.01 or run_empty > 10.01))
