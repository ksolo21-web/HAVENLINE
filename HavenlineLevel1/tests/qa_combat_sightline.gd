extends SceneTree

const Session := preload("res://tests/lifecycle_test_profile.gd")

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	run.call_deferred()

func run() -> void:
	var world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.field_env.set_process(false)
	await process_frame
	await process_frame
	var forest = world.forest
	var sight = world.field_env.resource_sightline
	var row: Dictionary = {}
	for candidate: Dictionary in forest.records:
		if candidate.get("occupied", false) or not world.is_source_available(candidate.id): continue
		if row.is_empty() or candidate.bounds_extent.y > row.bounds_extent.y: row = candidate
	var center: Vector3 = row.transform.origin
	var wolf = world.encounters._add(center, false, 9000, center)
	var alpha = world.encounters._add(center, true, 9001, center)
	var failures := PackedStringArray()
	for angle: float in [-0.38, 0.0, 0.38]:
		var eye: Vector3 = world.camera_follow_offset.normalized().rotated(Vector3.UP, angle)
		var right := Vector3(eye.z, 0.0, -eye.x).normalized()
		var behind := center - eye.slide(Vector3.UP).normalized() * 1.9
		world.actor.global_position = behind + right * 1.48
		wolf.global_position = behind
		alpha.global_position = behind + right * 0.40
		for zoom: float in [1.0, world.trial_camera.MAX_ZOOM]:
			world.set_zoom_ratio(zoom)
			world.camera.global_position = behind + eye * world.camera_follow_offset.length()
			world.camera.look_at(behind)
			var observers: PackedVector3Array = sight.observers(world)
			if not observers.has(sight.combat_sample(wolf)) or not observers.has(sight.combat_sample(alpha)):
				failures.append("Both live canines require cutaways at angle %.2f, zoom %.1f" % [angle, zoom])
			forest._scan_sources()
			sight.update(world)
			if not is_instance_valid(row.live) or row.proxy_visible or not row.live.visual_parts.any(func(part): return sight.override_modes.get(part, 0) > 0):
				failures.append("Promote and cut away a real foreground pine at angle %.2f, zoom %.1f" % [angle, zoom])
	wolf.global_position = world.actor.global_position + Vector3.RIGHT * 8
	if sight.observers(world).has(sight.combat_sample(wolf)): failures.append("Far wolves do not open extra apertures")
	print("COMBAT_SIGHTLINE ", JSON.stringify(failures))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
