extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
var field

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_w1_playtest_bone_scale.gd"): run.call_deferred()

func run() -> void:
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	var skeleton: Skeleton3D = field.character_motion.rig
	field.encounters.remaining = 600.0
	var ticks := 300 * Engine.physics_ticks_per_second
	var smallest := INF
	var worst := 0.0
	var shear := 0.0
	var max_det := 0.0
	var rest: Array[Basis] = []
	for bone in skeleton.get_bone_count():
		rest.append(skeleton.get_bone_global_rest(bone).basis)
	var fail := ""

	for tick in ticks:
		var phase := tick % 300
		if phase == 0:
			field.clear_touch()
			field.actor.global_position = Vector3(28,0,24)
			field.previous_dry_position = field.actor.global_position
		if phase in [1,85,165,245]:
			field.touch_id = 5
			field.touch_origin = Vector2(180,500)
			var offset := Vector2(-82,0) if phase in [85,245] else Vector2(82,0)
			field.touch_now = field.touch_origin + offset
		if phase == 280: field.clear_touch()
		await physics_frame
		for bone in rest.size():
			var pose := skeleton.get_bone_global_pose(bone)
			var basis := pose.basis
			var ratio := Vector3(basis.x.length(), basis.y.length(), basis.z.length()) / rest[bone].get_scale().abs()
			smallest = minf(smallest, minf(ratio.x,minf(ratio.y,ratio.z)))
			worst = maxf(worst, maxf(ratio.x,maxf(ratio.y,ratio.z)))
			max_det = maxf(max_det,absf(basis.determinant()/rest[bone].determinant()))
			var axes := Basis(basis.x.normalized(),basis.y.normalized(),basis.z.normalized())
			shear = maxf(shear,maxf(absf(axes.x.dot(axes.y)),maxf(absf(axes.y.dot(axes.z)),absf(axes.z.dot(axes.x)))))
			if not pose.is_finite() or worst > 1.02 or smallest < 0.98:
				fail = "bone=%s tick=%d action=%s phase=%d" % [skeleton.get_bone_name(bone),tick,field.character_motion.action,phase]
				break
		if not fail.is_empty(): break
	var guarding: bool = field.gait_motor.scale_recoveries == 0
	for bone_name in ["Spine", "Chest", "Neck", "Head"]:
		var bone := skeleton.find_bone(bone_name)
		guarding = guarding and bone >= 0
		if bone < 0: continue
		var authored := skeleton.get_bone_rest(bone).basis.get_scale()
		skeleton.set_bone_pose_scale(bone, authored * Vector3(.9, 1.1, 1.0))
		field.gait_motor._settle_support()
		guarding = guarding and skeleton.get_bone_pose_scale(bone).is_equal_approx(authored)
	guarding = guarding and field.gait_motor.scale_recoveries == 4
	print("C1 bones=",rest.size()," requested ticks=",ticks," min scale=",smallest," max scale=",worst," max shear cosine=",shear," max relative determinant=",max_det," guard recovered=",guarding," failure=",fail)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(not fail.is_empty() or not guarding))
