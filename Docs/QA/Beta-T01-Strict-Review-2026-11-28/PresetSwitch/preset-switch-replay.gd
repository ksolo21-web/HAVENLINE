extends "../FallRepair/forest-route-support.gd"

var frame_index := 0
var following := false
var receipts := []

func _step() -> void:
	await super._step()
	if following:
		await process_frame
		frame_index += 1

func observe_sampling(label: String, expect_ultra: bool) -> void:
	var result := []
	for source: Node3D in field.trees:
		if source.phase not in ["falling", "ready_to_credit"]:
			continue
		var part: MeshInstance3D = field.surfaces[source][0]
		for surface in part.mesh.get_surface_count():
			var material := part.get_active_material(surface)
			if material is BaseMaterial3D and material.cull_mode == BaseMaterial3D.CULL_DISABLED:
				var anisotropic: bool = material.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				_check(anisotropic == expect_ultra, label + " two-sided direct foliage follows the selected texture filter")
				result.append([source.get_meta("field_source_id"), surface, "direct", anisotropic])
			if material is ShaderMaterial and material.get_shader_parameter("show_back_faces") == true:
				var anisotropic: bool = material.get_shader_parameter("ultra_filter")
				_check(anisotropic == expect_ultra, label + " two-sided fade foliage follows the selected texture filter")
				result.append([source.get_meta("field_source_id"), surface, "fade", anisotropic])
	_check(result.size() >= 2,label + " samples live two-sided foliage")
	receipts.append({"preset":label,"tree_surfaces":result,"source_time":field.simulation_time})

func run() -> void:
	root.size = Vector2i(1280,720)
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene = field
	camera = field.camera
	origin = Vector2(root.get_visible_rect().size)*Vector2(.22,.77)
	await _coast(18)
	for route_point: Array in CASES.west.slice(0,4):
		_check(await _walk(Vector3(route_point[0],0,route_point[1])),"Reach west approach by touch")
	await _coast(8)
	following = true
	_check(await _walk(Vector3(-12.6,0,12.0)), "Enter the live canopy area")
	await _coast(26)
	_check(await _walk(Vector3(-13.8,0,13.55)), "Exit the live canopy area")
	while frame_index < 114:
		await _step()
	observe_sampling("Ultra", true)
	field.graphics.set_preset(1)
	await _step()
	await _step()
	observe_sampling("High", false)
	field.graphics.set_preset(2)
	await _step()
	await _step()
	observe_sampling("Low", false)
	field.graphics.set_preset(0)
	await _step()
	await _step()
	observe_sampling("Ultra again", true)
	print("T01_PRESET_SWITCH ",JSON.stringify({"shader":FileAccess.get_sha256("res://assets/field_world/resource_sightline.gdshader"),
		"sightline":FileAccess.get_sha256("res://field_resource_sightline.gd"),"results":receipts,"failures":failures}))
	await SessionProof.drain_field_audio(self,field)
	field.queue_free()
	for i in 8:
		await process_frame
	quit(int(not failures.is_empty()))
