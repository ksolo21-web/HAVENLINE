extends SceneTree
## Guardian dog v4f import: the real GLB loads at the project path, the
## missing-file stand-in is not used, all four clips import with their loop
## flags and lengths, and the gait keeps planted paws at the ground speed.
const Effects := preload("res://field_level_complete_effects.gd")
const Motion := preload("res://guardian_dog_motion.gd")
const GLB_SHA256 := "0e1733d5a35597e407782317fdee68835523350e46224304e720b3b3f706ed07"
const PAWS := ["Fingers.L", "Fingers.R", "Toes.L", "Toes.R"]
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", description)

func run() -> void:
	var effects = Effects.new()
	root.add_child(effects)
	effects.warm_guardian()
	check(effects.guardian_path == Effects.PROJECT_GUARDIAN, "the real Guardian GLB resolves at res://assets/pets/guardian_dog.glb (repo HavenlineLevel1/assets/pets/guardian_dog.glb)")
	check(FileAccess.get_sha256(Effects.PROJECT_GUARDIAN) == GLB_SHA256 and FileAccess.get_file_as_bytes(Effects.PROJECT_GUARDIAN).size() == 4764736, "the GLB is Loom's approved v4f 1K-texture file")
	var started := Time.get_ticks_msec()
	while not effects.loading.is_empty() and Time.get_ticks_msec() - started < 60000:
		await process_frame
	check(effects.models.has(effects.guardian_path), "threaded load of the Guardian finishes")
	if not effects.models.has(effects.guardian_path):
		_finish()
		return
	effects.vessel = Node3D.new()
	effects.add_child(effects.vessel)
	effects._show_guardian()
	var dog: Node3D = effects.vessel.get_node_or_null("ConfirmedGuardianDog")
	check(dog != null and effects.vessel.get_node_or_null("GuardianDogStandIn") == null, "the confirmed dog is shown, not the stand-in")
	if dog == null:
		_finish()
		return
	check(dog.find_children("*", "Label3D", true, false).is_empty(), "no placeholder label on the real dog")
	var motion = dog.get_node_or_null("GuardianDogMotion")
	check(motion != null, "the real dog gets the gait driver")
	if motion == null:
		_finish()
		return
	var player: AnimationPlayer = motion.player
	for state: String in Motion.CLIPS:
		var name: StringName = Motion.clip_name(player, state)
		check(not name.is_empty(), "clip %s exists" % state)
		if name.is_empty(): continue
		var clip := player.get_animation(name)
		var want: Array = Motion.CLIPS[state]
		check(absf(clip.length - want[0]) <= 0.01, "clip %s length %.3f s ~ %.3f s" % [state, clip.length, want[0]])
		check((clip.loop_mode != Animation.LOOP_NONE) == want[1], "clip %s loop=%s" % [state, want[1]])
	check(player.get_animation_library(&"").get_animation_list().size() == 4, "exactly four clips import")
	check(Motion.RUN_SPEED == 5.0 and Motion.WALK_SPEED == 0.75, "run 5.0 m/s and walk 0.75 m/s are configured")
	# The reveal walk-in still settles at its rest point, then idles.
	await create_timer(1.0).timeout
	check(dog.position.is_equal_approx(Vector3(0.85, -0.35, 0.0)), "walk-in settles at rest")
	check(motion.current() == "idle", "dog idles after the walk-in")
	# Planted paws travel at the ground speed in walk, the blend and run.
	motion.set_process(false)
	for speed in [Motion.WALK_SPEED, 2.5, Motion.RUN_SPEED]:
		var slip := _paw_speed(motion, speed)
		print("PAW ground=%.2f planted=%.3f" % [speed, slip])
		check(absf(slip - speed) <= 0.12 * speed, "planted paws %.2f m/s at %.2f m/s ground speed" % [slip, speed])
	motion.observe(Motion.WALK_SPEED, 0.0)
	check(is_equal_approx(motion.tree.get("parameters/walk_rate/scale"), 1.0), "walk clip plays at its native rate at 0.75 m/s")
	motion.observe(Motion.RUN_SPEED, 0.0)
	check(is_equal_approx(motion.tree.get("parameters/run_rate/scale"), 1.0) and motion.current() == "run", "run clip plays at its native rate at 5.0 m/s")
	motion.bite()
	motion.observe(0.0, 0.3)
	check(motion.biting() and motion.current() == "bite_lunge", "bite_lunge plays as a one-shot")
	for i in 20: motion.observe(0.0, 0.1)
	check(not motion.biting() and motion.current() == "idle", "bite_lunge ends and the dog returns to idle")
	# Missing-file fallback still shows the labelled stand-in.
	var missing = Effects.new()
	root.add_child(missing)
	missing.models[Effects.CRATE] = load(Effects.CRATE)
	missing.vessel = Node3D.new()
	missing.add_child(missing.vessel)
	missing.reduced_motion = true
	missing._show_guardian()
	var stand_in: Node3D = missing.vessel.get_node_or_null("GuardianDogStandIn")
	check(stand_in != null and stand_in.get_node_or_null("GuardianDogMotion") == null and stand_in.find_children("*", "Label3D", true, false)[0].text.contains("placeholder"), "missing-file fallback still works")
	_finish()

func _paw_speed(motion, speed: float) -> float:
	var skeleton: Skeleton3D = motion.player.get_parent().find_children("*", "Skeleton3D", true, false)[0]
	var dt := 1.0 / 240.0
	var bones := PAWS.map(func(paw): return skeleton.find_bone(paw))
	var tracks := []
	for b in bones: tracks.append([])
	for i in 480:
		motion.observe(speed, dt)
		for k in bones.size():
			tracks[k].append(skeleton.get_bone_global_pose(bones[k]).origin * skeleton.global_basis.get_scale())
	var speeds := []
	for track: Array in tracks:
		var low := INF
		var high := -INF
		for p: Vector3 in track:
			low = minf(low, p.y)
			high = maxf(high, p.y)
		for i in track.size() - 1:
			if track[i].y <= low + 0.03 * (high - low) and track[i + 1].y <= low + 0.03 * (high - low):
				speeds.append(-(track[i + 1].z - track[i].z) / dt)
	speeds.sort()
	return speeds[speeds.size() / 2] if not speeds.is_empty() else -1.0

func _finish() -> void:
	print("Guardian dog import checks: ", checks, ", failures: ", failures)
	quit(0 if failures == 0 else 1)
