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
	world.persist_requested = false
	await process_frame
	await process_frame
	var forest = world.forest
	var sight = world.field_env.resource_sightline
	var maximum_delta := 0.0
	var failures: Array[String] = []
	var checked_materials := {}
	var rows := 0
	for row: Dictionary in forest.records:
		if row.get("occupied", false) or not world.is_source_available(row.id): continue
		var created := not is_instance_valid(row.live)
		if created: forest._open_pine(row, true)
		if not is_instance_valid(row.live):
			failures.append("Missing live " + row.id)
			continue
		var batch: MultiMeshInstance3D = row.source
		var expected: AABB = (batch.global_transform * row.render_pose) * batch.multimesh.mesh.get_aabb()
		var bounds := AABB()
		for part: MeshInstance3D in row.live.visual_parts:
			var extent: AABB = part.global_transform * part.get_aabb()
			bounds = bounds.merge(extent) if bounds.has_volume() else extent
			if not is_equal_approx(part.lod_bias, batch.lod_bias): failures.append("Live LOD differs for " + row.id)
			for index in part.mesh.get_surface_count():
				var paint := part.get_active_material(index) as BaseMaterial3D
				if not paint or paint.albedo_texture == null or not paint.normal_enabled or paint.normal_texture == null:
					failures.append("PBR paint missing for " + row.id)
					continue
				if checked_materials.has(paint): continue
				checked_materials[paint] = true
				var cutaway: ShaderMaterial = sight._cutaway(paint)
				if paint.metallic_texture != null and cutaway.get_shader_parameter("metalness_map") != paint.metallic_texture:
					failures.append("Cutaway loses metalness map from " + paint.resource_name)
				if paint.roughness_texture != null and cutaway.get_shader_parameter("roughness_map") != paint.roughness_texture:
					failures.append("Cutaway loses roughness map from " + paint.resource_name)
		maximum_delta = maxf(maximum_delta, maxf(expected.position.distance_to(bounds.position), expected.size.distance_to(bounds.size)))
		rows += 1
		if created:
			world.unload_resource_source(row.id)
			row.live = null
			forest._show_pine(row, true)
		if rows % 15 == 0: await process_frame
	print("PINE_LIVE_PRESENTATION ", JSON.stringify({"rows": rows, "maximum_delta_m": maximum_delta, "failures": failures.slice(0, 20)}))
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(rows == 0 or maximum_delta > 0.0001 or not failures.is_empty()))
