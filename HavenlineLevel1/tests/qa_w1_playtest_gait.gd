extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
const DT := 1.0/60.0

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_w1_playtest_gait.gd"): run.call_deferred()

func planted_speed(previous: PackedVector3Array, current: PackedVector3Array) -> float:
	var lowest := 0
	for i in previous.size():
		if previous[i].y < previous[lowest].y: lowest = i
	return (current[lowest]-previous[lowest]).slide(Vector3.UP).length()/DT

func run() -> void:
	var field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	field.set_physics_process(false)
	var motor = field.gait_motor
	var ok := true
	for moving in [false,true]:
		field.actor.global_position = Vector3(32,0,24)
		var axis: Vector3 = field.camera.global_basis.x
		field.actor.rotation.y = atan2(axis.x,axis.z)
		var sagittal := Vector2(INF,-INF)
		var frontal := Vector2(INF,-INF)
		for tick in 120:
			motor.step(field,Vector2.RIGHT if moving else Vector2.ZERO,DT)
			field._step_character(DT, motor.last_travel_speed)
			await physics_frame
			if moving and tick >= 60:
				var upper: Vector3 = motor.skeleton.get_bone_global_pose(motor.upper_arms[0]).origin
				var elbow: Vector3 = motor.skeleton.get_bone_global_pose(motor.forearms[0]).origin
				var arm: Vector3 = field.actor.global_basis.inverse() * motor.skeleton.global_basis * (elbow-upper)
				var flex := atan2(arm.z,-arm.y)
				var abduct := atan2(arm.x,-arm.y)
				sagittal = Vector2(minf(sagittal.x,flex),maxf(sagittal.y,flex))
				frontal = Vector2(minf(frontal.x,abduct),maxf(frontal.y,abduct))
		var start: float = field.actor.rotation.y
		var prior := start
		var first := 0.0
		var peak := 0.0
		var duration := 0.0
		for tick in 120:
			motor.step(field,Vector2.LEFT,DT)
			field._step_character(DT,motor.last_travel_speed)
			var angle := absf(angle_difference(prior,field.actor.rotation.y))
			if first == 0.0 and angle > 0.00001: first = angle
			peak = maxf(peak,angle)
			prior = field.actor.rotation.y
			if absf(angle_difference(start,prior)) > PI-0.01:
				duration = (tick+1)*DT
				break
		var stop_tick := -1
		var stop_speed := INF
		var slip := INF
		var tread: PackedVector3Array = motor._contacts()
		for tick in 120:
			motor.step(field,Vector2.ZERO,DT)
			field._step_character(DT,motor.last_travel_speed)
			var next: PackedVector3Array = motor._contacts()
			if stop_tick < 0 and field.actor.velocity.length_squared() < .000001:
				stop_tick = tick
				stop_speed = planted_speed(tread,next)
			if stop_tick >= 0 and tick >= stop_tick+8 and motor.special.is_empty() and not motor.bridge:
				slip = planted_speed(tread,next)
				break
			tread = next
		print("running=",moving," reversal_s=",duration," initial_deg=",rad_to_deg(first)," max_deg=",rad_to_deg(peak)," capsule_stop_tick=",stop_tick," stop_sole_m_s=",stop_speed," settled_sole_m_s=",slip)
		if moving:
			print("upper-arm ranges in degrees: sagittal=",rad_to_deg(sagittal.y-sagittal.x)," frontal=",rad_to_deg(frontal.y-frontal.x))
			ok = ok and sagittal.y-sagittal.x > frontal.y-frontal.x
		ok = ok and slip < 0.01
		ok = ok and first < peak*.75 and duration >= (.5 if moving else .35)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(not ok))
