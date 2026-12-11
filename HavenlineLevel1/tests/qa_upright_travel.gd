extends "res://tests/qa_travel_pitch.gd"

const TEST := "res://tests/qa_upright_travel.gd"
const Human := preload("res://field_human.gd")
const MAX_TILT := 2.0
const GaitMotor := preload("res://gait_motor.gd")
const Motion := preload("res://field_character_motion.gd")
# Chest bone attitude (pitch, yaw, roll in degrees) against its rest, in the
# actor frame. Travel and queue poses stay upright with a light yaw counter-
# sway; work and handoff poses keep a bounded lean and never stoop or twist.
const TRAVEL_CHEST := Vector3(3.6, 8.1, 3.6)
# Running keeps a subtle forward lean into the run (qa_field_run_input needs
# the Neck-Pelvis line ahead of the hips), capped well below the old 14-22 deg
# hunch. Stored as the most backward (min) and most forward (max) pitch.
const TRAVEL_FORWARD_CHEST := 8.6
const QUEUE_CHEST := Vector3(3.6, 10.0, 3.6)
const WORK_CHEST := Vector3(12.1, 14.1, 4.1)

var measurements := {}
var chest_measurements := {}
var failures := PackedStringArray()

func _initialize() -> void:
	if not Session.isolated(self, TEST): run.call_deferred()

func _axis(rig: Skeleton3D, actor: Node3D) -> Vector2:
	var hips := rig.find_bone("Pelvis")
	var chest := rig.find_bone("Chest")
	rig.force_update_all_bone_transforms()
	var torso := rig.to_global(rig.get_bone_global_pose(chest).origin) - rig.to_global(rig.get_bone_global_pose(hips).origin)
	var forward := actor.global_basis.z.slide(Vector3.UP).normalized()
	var right := Vector3.UP.cross(forward)
	return Vector2(atan2(torso.dot(forward), torso.y), atan2(torso.dot(right), torso.y)).abs() * (180.0 / PI)

func _chest(rig: Skeleton3D, actor: Node3D) -> Vector3:
	rig.force_update_all_bone_transforms()
	return GaitMotor.chest_attitude(rig, actor, rig.find_bone("Chest")).abs()

func _signed_chest(rig: Skeleton3D, actor: Node3D) -> Vector3:
	rig.force_update_all_bone_transforms()
	return GaitMotor.chest_attitude(rig, actor, rig.find_bone("Chest"))

func _record_travel_chest(label: String) -> void:
	chest_measurements[label] = [snappedf(chest_peak.x, .01), snappedf(chest_peak.y, .01), snappedf(chest_peak.z, .01)]
	chest_measurements[label + " (backward, forward pitch)"] = [snappedf(chest_back_peak, .01), snappedf(chest_signed_peak.x, .01)]
	if chest_back_peak > TRAVEL_CHEST.x or chest_signed_peak.x > TRAVEL_FORWARD_CHEST or chest_peak.y > TRAVEL_CHEST.y or chest_peak.z > TRAVEL_CHEST.z:
		failures.append(label + " chest attitude")

func _record_chest(label: String, value: Vector3, limits: Vector3) -> void:
	chest_measurements[label] = [snappedf(value.x, .01), snappedf(value.y, .01), snappedf(value.z, .01)]
	if value.x > limits.x or value.y > limits.y or value.z > limits.z:
		failures.append(label + " chest attitude")

func _record(label: String, value: Vector2) -> void:
	measurements[label] = [value.x, value.y]
	if value.x > MAX_TILT or value.y > MAX_TILT:
		failures.append(label)

var chest_peak := Vector3.ZERO
var chest_signed_peak := Vector3.ZERO
var chest_back_peak := 0.0

func _drive(n: int, effort: float, load: float) -> Vector2:
	var value := Vector2.ZERO
	chest_peak = Vector3.ZERO
	chest_signed_peak = Vector3(-INF, 0.0, 0.0)
	chest_back_peak = 0.0
	var directions := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
	for tick in n:
		var steer: Vector2 = directions[floori(float(tick) / 150.0) % directions.size()] * effort
		field.gait_motor.step(field, steer, DT, load)
		field._step_character(DT, field.gait_motor.last_travel_speed)
		await physics_frame
		value = value.max(_axis(field.gait_motor.skeleton, field.actor))
		var signed := _signed_chest(field.gait_motor.skeleton, field.actor)
		chest_peak = chest_peak.max(signed.abs())
		chest_signed_peak.x = maxf(chest_signed_peak.x, signed.x)
		chest_back_peak = maxf(chest_back_peak, -signed.x)
	return value

func run() -> void:
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	while not field.get_node("BootWarmup").finished:
		await process_frame
	field.persist_requested = false
	for kind: String in ["wood", "stone", "meat"]:
		for i in 6:
			field.inventory.collect("upright-%s-%d" % [kind, i], kind)
	field.carry.sync(true)
	field.actor.global_position = Vector3(30, 0, 24)
	var axis: Vector3 = field.camera.global_basis.x
	field.actor.rotation.y = atan2(axis.x, axis.z)
	_record("idle with cargo", await _drive(60, 0.0, 1.0))
	_record_travel_chest("idle with cargo")
	_record("ten second walk with cargo", await _drive(600, 0.35, 1.0))
	_record_travel_chest("ten second walk with cargo")
	_record("ten second run and turns with cargo", await _drive(600, 1.0, 1.0))
	_record_travel_chest("ten second run and turns with cargo")
	_record("braking with cargo", await _drive(90, 0.0, 1.0))
	_record_travel_chest("braking with cargo")
	# Character 1 work and handoff poses, sampled across every authored clip.
	var motion: RefCounted = field.character_motion
	for key: StringName in Motion.CLIPS:
		motion.cancel()
		var target: Vector3 = field.actor.global_position + field.actor.global_basis.z * .8 + Vector3.UP * .9
		motion.contact(key, target)
		var work := Vector3.ZERO
		for tick in 90:
			motion.clear_pose()
			motion.advance(DT, 0.0, false)
			work = work.max(_chest(motion.rig, field.actor))
		motion.clear_pose()
		motion.cancel()
		_record_chest("Character 1 " + String(key), work, WORK_CHEST)
	var worker: Node3D = field.survivor.actor
	field.survivor.set_core_appearance(false)
	var forester := Vector2.ZERO
	for tick in 600:
		worker.travel_pose(float(tick % 60) / 60.0, 1.25 if tick < 300 else 5.8, true)
		forester = forester.max(_axis(worker.skeleton, worker))
	_record("forester walking and running with cargo", forester)
	if field.survivor.set_core_appearance(true):
		var companion = field.survivor.core_motion
		var tilt := Vector2.ZERO
		for tick in 240:
			var pace := 0.0 if tick < 40 else (1.25 if tick < 120 else 4.0)
			worker.global_position += Vector3.BACK * DT * pace
			companion.start_frame()
			companion.advance(DT, "idle" if pace == 0.0 else "walking", false)
			await physics_frame
			tilt = tilt.max(_axis(companion.motion.rig, worker))
		_record("Character 1 companion travel", tilt)
	else:
		failures.append("Character 1 companion could not bind")
	for id: String in ["cust_bald_m", "cust_brown_f", "cust_bun_f"]:
		var customer := Human.new()
		customer.configure(id)
		field.add_child(customer)
		var tilt := Vector2.ZERO
		var attitude := Vector3.ZERO
		for action: String in ["idle", "walk", "receive"]:
			for tick in 60:
				customer.pose(action, float(tick) / 60.0)
				tilt = tilt.max(_axis(customer.skeleton, customer))
				attitude = attitude.max(_chest(customer.skeleton, customer))
		_record(id, tilt)
		_record_chest(id + " queue and handoff", attitude, QUEUE_CHEST)
		customer.queue_free()
	print("UPRIGHT_TRAVEL ", JSON.stringify({"max_pitch_roll_deg": measurements, "chest_pitch_yaw_roll_deg": chest_measurements, "failures": Array(failures)}))
	await Session.drain_field_audio(self, field)
	field.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
