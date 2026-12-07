extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
const ACTIONS := [&"chop",&"mine",&"deposit",&"build",&"attack_contact"]
var field

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_w1_playtest_bone_scale.gd"): run.call_deferred()

func run() -> void:
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	var skeleton: Skeleton3D = field.character_motion.rig
	var ticks := 36000 if OS.get_environment("HAVENLINE_BONE_SOAK") == "1" else 3600
	var worst := 0.0
	var shear := 0.0
	var max_det := 0.0
	var rest: Array[Basis] = []
	for bone in skeleton.get_bone_count():
		rest.append(skeleton.get_bone_global_rest(bone).basis)
	var fail := ""
	for tick in ticks:
		var phase := tick % 600
		if phase == 0 or phase == 300:
			field.clear_touch()
			field.actor.global_position = Vector3(32,0,24) if phase == 0 else Vector3.ZERO
			field.previous_dry_position = field.actor.global_position
		if phase in [1,80,200,301]:
			field.touch_id = 5
			field.touch_origin = Vector2(180,500)
			var offset := Vector2(26,0) if phase == 1 else Vector2(-82,0) if phase == 200 else Vector2(82,0)
			field.touch_now = field.touch_origin + offset
		if phase in [242,380]: field.clear_touch()
		if phase >= 380 and phase % 36 == 20:
			field.present_character_contact(ACTIONS[(tick / 36) % ACTIONS.size()], field.actor.global_position + field.actor.global_basis.z)
		if phase == 540: field.hurt_time = 0.15
		await physics_frame
		for bone in rest.size():
			var pose := skeleton.get_bone_global_pose(bone)
			var basis := pose.basis
			var ratio := basis.get_scale().abs() / rest[bone].get_scale().abs()
			worst = maxf(worst, maxf(ratio.x,maxf(ratio.y,ratio.z)))
			max_det = maxf(max_det,absf(basis.determinant()/rest[bone].determinant()))
			var axes := Basis(basis.x.normalized(),basis.y.normalized(),basis.z.normalized())
			shear = maxf(shear,maxf(absf(axes.x.dot(axes.y)),maxf(absf(axes.y.dot(axes.z)),absf(axes.z.dot(axes.x)))))
			if not pose.is_finite() or worst > 1.05:
				fail = "bone=%s tick=%d action=%s phase=%d" % [skeleton.get_bone_name(bone),tick,field.character_motion.action,phase]
				break
		if not fail.is_empty(): break
	print("C1 bones=",rest.size()," requested ticks=",ticks," max scale=",worst," max shear cosine=",shear," max relative determinant=",max_det," failure=",fail)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(not fail.is_empty()))
