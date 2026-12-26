extends SceneTree

const Session := preload("res://tests/lifecycle_test_profile.gd")
const DT := 1.0 / 60.0

var world

func _initialize() -> void:
	if not Session.isolated(self, "res://tests/qa_c1_locomotion_stop.gd"):
		call_deferred("run")

func drive(direction: Vector2) -> void:
	var motor = world.gait_motor
	motor.step(world, direction, DT)
	world._step_character(DT, motor.last_travel_speed)
	await physics_frame

func snap_bones(sk: Skeleton3D) -> Array:
	var out := []
	for i in sk.get_bone_count():
		out.append([sk.get_bone_name(i), sk.get_bone_pose_rotation(i), sk.get_bone_pose_position(i)])
	return out

func max_bone_delta(a: Array, b: Array) -> Dictionary:
	var worst_deg := 0.0
	var worst_bone := ""
	var worst_mm := 0.0
	var leaked := []
	for i in a.size():
		var d := rad_to_deg((a[i][1] as Quaternion).angle_to(b[i][1] as Quaternion))
		var dp: float = (a[i][2] - b[i][2]).length() * 1000.0
		if d > worst_deg:
			worst_deg = d
			worst_bone = a[i][0]
		if dp > worst_mm:
			worst_mm = dp
		if d > 0.05:
			leaked.append("%s:%.3fdeg" % [a[i][0], d])
	return {"worst_deg": worst_deg, "worst_bone": worst_bone, "worst_mm": worst_mm, "leaked_count": leaked.size(), "leaked": leaked}

func run() -> void:
	world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	await physics_frame
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.actor.global_position = Vector3(30.0, 0.0, 24.0)
	var axis: Vector3 = world.camera.global_basis.x
	world.actor.rotation.y = atan2(axis.x, axis.z)
	world.character_kit.rest()
	world.character_motion.cancel()
	for i in 30: await drive(Vector2.ZERO)

	var sk: Skeleton3D = world.gait_motor.skeleton
	var motor = world.gait_motor
	var loco = world.character_kit.locomotion
	var checks := {}
	var metrics := {}

	checks["loco_bind_active"] = loco.tree != null and loco.tree.is_active() and sk.get_bone_count() == 64 and world.hero_model.scene_file_path == "res://assets/characters/Character1CoatA190.glb"

	var pure_pelvis_y: float = sk.to_global(sk.get_bone_global_pose(sk.find_bone("Pelvis")).origin).y

	# Full-speed FieldRun (6.25 m/s) for 75 ticks
	var lean_sum := 0.0
	var lean_count := 0
	var min_sole_y := INF
	var peak_speed := 0.0
	var run_stride_hz := 0.0
	for i in 75:
		await drive(Vector2.RIGHT)
		if i >= 35:
			var spd: float = world.actor.velocity.length()
			peak_speed = maxf(peak_speed, spd)
			run_stride_hz = loco.stride_hz
			var pel: Vector3 = world.actor.to_local(sk.to_global(sk.get_bone_global_pose(sk.find_bone("Pelvis")).origin))
			var neck: Vector3 = world.actor.to_local(sk.to_global(sk.get_bone_global_pose(sk.find_bone("Neck")).origin))
			var tv := neck - pel
			lean_sum += rad_to_deg(atan2(tv.z, tv.y))
			lean_count += 1
			var h: Vector2 = motor._heights()
			min_sole_y = minf(min_sole_y, minf(h.x, h.y) - world.actor.global_position.y)

	var avg_run_lean := lean_sum / maxf(1.0, float(lean_count))
	metrics["peak_run_speed_m_s"] = peak_speed
	metrics["avg_run_torso_lean_deg"] = avg_run_lean
	metrics["run_stride_hz"] = run_stride_hz
	metrics["run_min_sole_y_m"] = min_sole_y
	checks["p1_3_athletic_forward_lean"] = avg_run_lean >= 6.5 and avg_run_lean <= 12.0
	checks["p1_3_grounded_stride"] = min_sole_y >= -0.0025 and absf(run_stride_hz * 120.0 - 240.43) < 1.5

	# Release mid-run and monitor brake/bridge frames (0..0.60s) + settle (1.5s, 2.0s, 4.0s)
	var max_arm_abduction_deg := 0.0
	var max_wrist_x_m := 0.0
	var min_stop_pelvis_y := INF
	var settle_results := {}

	for tick in range(1, 241):
		await drive(Vector2.ZERO)
		if tick <= 36:
			var pel_y: float = sk.to_global(sk.get_bone_global_pose(sk.find_bone("Pelvis")).origin).y
			min_stop_pelvis_y = minf(min_stop_pelvis_y, pel_y)
			for side in [".L", ".R"]:
				var ua: Vector3 = world.actor.to_local(sk.to_global(sk.get_bone_global_pose(sk.find_bone("UpperArm" + side)).origin))
				var fa: Vector3 = world.actor.to_local(sk.to_global(sk.get_bone_global_pose(sk.find_bone("Forearm" + side)).origin))
				var ha: Vector3 = world.actor.to_local(sk.to_global(sk.get_bone_global_pose(sk.find_bone("Hand" + side)).origin))
				var dir: Vector3 = (fa - ua).normalized()
				var abd := rad_to_deg(asin(clampf(absf(dir.x), 0.0, 1.0)))
				max_arm_abduction_deg = maxf(max_arm_abduction_deg, abd)
				max_wrist_x_m = maxf(max_wrist_x_m, absf(ha.x))
		if tick in [90, 120, 240]:
			var tag := "%.2fs" % (tick / 60.0)
			var cur := snap_bones(sk)
			var saved_speed: float = motor.last_travel_speed
			var saved_arm: float = motor.field_arm_weight
			var saved_pitch: float = motor.field_pitch
			var saved_lean: float = motor.field_turn_lean
			var saved_special: String = motor.special
			var saved_bridge: bool = motor.bridge
			motor.last_travel_speed = 0.0
			motor.travel_speed = 0.0
			motor.field_arm_weight = 0.0
			motor.field_pitch = 0.0
			motor.field_turn_lean = 0.0
			motor.special = ""
			motor.bridge = false
			motor._clear_brake_stance()
			loco.moving_weight = 0.0
			loco.observe(0.0, true, 0.0)
			var exact_pure := snap_bones(sk)
			settle_results[tag] = max_bone_delta(cur, exact_pure)
			motor.last_travel_speed = saved_speed
			motor.field_arm_weight = saved_arm
			motor.field_pitch = saved_pitch
			motor.field_turn_lean = saved_lean
			motor.special = saved_special
			motor.bridge = saved_bridge

	metrics["stop_max_arm_abduction_deg"] = max_arm_abduction_deg
	metrics["stop_max_wrist_x_m"] = max_wrist_x_m
	metrics["stop_min_pelvis_y_m"] = min_stop_pelvis_y
	metrics["pure_idle_pelvis_y_m"] = pure_pelvis_y
	metrics["stop_pelvis_drop_m"] = pure_pelvis_y - min_stop_pelvis_y
	metrics["settle"] = settle_results

	checks["p1_1_no_apose_arm_flare"] = max_arm_abduction_deg <= 25.0 and max_wrist_x_m <= 0.32
	checks["p1_1_no_buckled_crouch"] = (pure_pelvis_y - min_stop_pelvis_y) <= 0.12
	checks["p1_2_zero_leak_1.50s"] = float(settle_results["1.50s"].worst_deg) <= 0.05
	checks["p1_2_zero_leak_2.00s"] = float(settle_results["2.00s"].worst_deg) <= 0.05
	checks["p1_2_zero_leak_4.00s"] = float(settle_results["4.00s"].worst_deg) <= 0.05

	var all_ok := true
	for k in checks:
		if not checks[k]:
			all_ok = false
	print("QA_C1_LOCOMOTION_STOP ", JSON.stringify({"ok": all_ok, "checks": checks, "metrics": metrics}))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(0 if all_ok else 1)
