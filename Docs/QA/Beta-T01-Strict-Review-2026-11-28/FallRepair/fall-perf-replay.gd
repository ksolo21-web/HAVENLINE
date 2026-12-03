extends "forest-route-support.gd"

const SAMPLES := [116, 121, 126]
var frame_index := 0
var measuring := false
var measurements := []

func _step() -> void:
	await super._step()
	if not measuring:
		return
	await process_frame
	if frame_index in SAMPLES:
		var direct_falls := 0
		var enabled_backfaces := 0
		for tree: Node3D in field.trees:
			if tree.phase not in ["falling", "ready_to_credit"]:
				continue
			direct_falls += 1
			var mesh: MeshInstance3D = field.surfaces[tree][0]
			for surface in mesh.mesh.get_surface_count():
				var finish := mesh.get_active_material(surface)
				if finish is BaseMaterial3D and finish.cull_mode == BaseMaterial3D.CULL_DISABLED:
					enabled_backfaces += 1
				elif finish is ShaderMaterial and finish.get_shader_parameter("show_back_faces") == true:
					enabled_backfaces += 1
		var begin := Time.get_ticks_usec()
		RenderingServer.force_draw(false, 1.0 / 60.0)
		measurements.append({"tick":frame_index, "falling_trees":direct_falls,"two_sided_surfaces":enabled_backfaces,
			"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"submitted_primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"renderer_texture_mib":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.0,
			"software_submission_ms":(Time.get_ticks_usec()-begin)/1000.0})
		_check(direct_falls >= 1 and enabled_backfaces >= 2, "Live fall with the repaired material at " + str(frame_index))
	frame_index += 1

func run() -> void:
	root.size = Vector2i(3840,2160)
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene = field
	camera = field.camera
	field.graphics.set_preset(int(OS.get_environment("T01_PRESET")))
	origin = Vector2(root.get_visible_rect().size) * Vector2(.22, .77)
	await _coast(18)
	for route_point: Array in CASES.west.slice(0, 4):
		_check(await _walk(Vector3(route_point[0],0,route_point[1])), "West bank approach")
	await _coast(8)
	RenderingServer.force_draw(false,1.0 / 60.0)
	measuring = true
	_check(await _walk(Vector3(-12.6,0,12.0)), "Enter the live canopy area")
	await _coast(26)
	_check(await _walk(Vector3(-13.8,0,13.55)), "Exit the live canopy area")
	while frame_index < 132:
		await _step()
	measuring = false
	print("T01_FALL_PERF ", JSON.stringify({"profile":field.graphics.preset_name(),
		"raster":[root.size.x,root.size.y],"scale":root.scaling_3d_scale,"msaa_enum":root.msaa_3d,
		"renderer":RenderingServer.get_video_adapter_name(),"measurements":measurements,"failures":failures,
		"shader":FileAccess.get_sha256("res://assets/field_world/resource_sightline.gdshader"),
		"sightline":FileAccess.get_sha256("res://field_resource_sightline.gd")}))
	await SessionProof.drain_field_audio(self,field)
	field.queue_free()
	for i in 8:
		await process_frame
	quit(int(not failures.is_empty()))
