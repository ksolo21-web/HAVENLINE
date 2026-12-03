extends RefCounted
## Live harvest meshes retain their original material overrides whenever they
## leave the character's sightline. Distant grove MultiMeshes stay batched.
const CUTAWAY := preload("res://assets/field_world/resource_sightline.gdshader")
var material_variants := {false:{}, true:{}}
const SIGHTLINE := 1
const FALLING_CROWN := 2
const WORKING_TRUNK := 4
var opened := {}
var override_modes := {}
var two_sided := {}
var last_feet := Vector3.INF
var last_eye := Vector3.INF
var last_ultra := true
var worker_feet := Vector3.INF

func _cutaway(source: BaseMaterial3D, keep_working_trunk: bool) -> ShaderMaterial:
	var materials: Dictionary = material_variants[keep_working_trunk]
	if not materials.has(source):
		var paint := ShaderMaterial.new()
		paint.shader = CUTAWAY
		paint.set_shader_parameter("paint", source.albedo_texture)
		paint.set_shader_parameter("paint_ultra", source.albedo_texture)
		paint.set_shader_parameter("tint", source.albedo_color)
		paint.set_shader_parameter("ultra_filter", source.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC)
		paint.set_shader_parameter("vertex_paint", source.vertex_color_use_as_albedo)
		paint.set_shader_parameter("roughness", source.roughness)
		paint.set_shader_parameter("metalness", source.metallic)
		paint.set_shader_parameter("specular", source.metallic_specular)
		paint.set_shader_parameter("has_relief", source.normal_enabled)
		paint.set_shader_parameter("relief", source.normal_texture)
		paint.set_shader_parameter("relief_ultra", source.normal_texture)
		paint.set_shader_parameter("relief_depth", source.normal_scale)
		paint.set_shader_parameter("emission", source.emission)
		paint.set_shader_parameter("emission_energy", source.emission_energy_multiplier if source.emission_enabled else 0.0)
		var emission_map: Texture2D = source.emission_texture if source.emission_enabled else null
		paint.set_shader_parameter("has_emission_map", emission_map != null)
		if emission_map != null:
			paint.set_shader_parameter("emission_map", emission_map)
			paint.set_shader_parameter("multiply_emission", source.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY)
		var surface_name := source.resource_name.to_lower()
		paint.set_shader_parameter("canopy",surface_name in ["crown","lip"])
		paint.set_shader_parameter("pine_bark",surface_name == "trunk")
		paint.set_shader_parameter("keep_working_trunk",keep_working_trunk)
		paint.set_shader_parameter("show_back_faces",source.cull_mode == BaseMaterial3D.CULL_DISABLED)
		_apply_worker(paint)
		materials[source] = paint
	return materials[source]

func _apply_worker(paint: ShaderMaterial) -> void:
	paint.set_shader_parameter("worker_in_view",worker_feet.is_finite())
	if worker_feet.is_finite(): paint.set_shader_parameter("worker_origin",worker_feet)

func _near_sightline(part: MeshInstance3D, feet: Vector3, eye: Vector3) -> bool:
	if not part.is_visible_in_tree() or part.global_position.distance_squared_to(feet) > 42.25:
		return false
	var bounds := (part.global_transform * part.get_aabb()).grow(.62)
	for height: float in [0.16, 0.90, 1.64]:
		var from := feet + Vector3.UP * height
		if bounds.intersects_segment(from, from + eye * 8.0) != null:
			return true
	return false

func _restore(part: MeshInstance3D, overrides: Array) -> void:
	for i in overrides.size():
		part.set_surface_override_material(i, overrides[i])

func update(world: Node3D) -> void:
	var feet: Vector3 = world.actor.global_position
	var eye: Vector3 = world.camera.global_basis.z.normalized()
	if feet != last_feet:
		RenderingServer.global_shader_parameter_set("field_player_feet", feet)
		last_feet = feet
	if eye != last_eye:
		RenderingServer.global_shader_parameter_set("field_player_eye", eye)
		last_eye = eye
	var visible_worker := Vector3.INF
	var worksite: Node3D
	var worker: Node3D = world.survivor
	if is_instance_valid(worker) and worker.can_defend():
		var at: Vector3 = worker.actor.global_position
		if world.camera.is_position_in_frustum(at + Vector3.UP * .9):
			visible_worker = at
			worksite = worker.active_worksite()
	if visible_worker!=worker_feet:
		worker_feet=visible_worker
		for materials: Dictionary in material_variants.values():
			for paint: ShaderMaterial in materials.values(): _apply_worker(paint)

	if world.graphics.ultra != last_ultra:
		last_ultra = world.graphics.ultra
		for materials: Dictionary in material_variants.values():
			for source: BaseMaterial3D in materials:
				materials[source].set_shader_parameter("ultra_filter", source.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC)
	for source in world.surfaces:
		if not source.has_meta("field_source_id"):
			continue
		var part: MeshInstance3D = world.surfaces[source][0]
		var is_pine: bool = source.get_meta("resource_kind", "") == "wood"
		var clear_worker := is_pine and worker_feet.is_finite() and _near_sightline(part, worker_feet, eye)
		var need_sightline := clear_worker or _near_sightline(part, feet, eye)
		var falling: bool = is_pine and source.phase in ["falling", "ready_to_credit"] and part.is_visible_in_tree()
		var show_working_trunk: bool = is_pine and need_sightline and source == worksite
		var mode := (SIGHTLINE if need_sightline else 0) | (FALLING_CROWN if falling else 0) | (WORKING_TRUNK if show_working_trunk else 0)
		if mode == override_modes.get(part, 0):
			continue
		if opened.has(part):
			_restore(part, opened[part])
			opened.erase(part)
			override_modes.erase(part)
		if mode == 0:
			continue

		world.graphics.configure_mesh(part)
		var originals := []
		for i in part.mesh.get_surface_count():
			originals.append(part.get_surface_override_material(i))
			var material := part.get_active_material(i) as BaseMaterial3D
			if not material:
				continue
			if falling and material.resource_name.to_lower() in ["crown", "lip"]:
				if not two_sided.has(material):
					var underside := material.duplicate() as BaseMaterial3D
					underside.texture_filter = world.graphics.originals.get(material, material.texture_filter)
					underside.cull_mode = BaseMaterial3D.CULL_DISABLED
					two_sided[material] = world.graphics.filtered(underside)
				material = two_sided[material]
			var keep_bark: bool = show_working_trunk and material.resource_name.to_lower() == "trunk"
			part.set_surface_override_material(i, _cutaway(material,keep_bark) if need_sightline else material)
		opened[part] = originals
		override_modes[part] = mode
	# Streamed-out sources can disappear between two render frames.
	for part in opened.keys():
		if not is_instance_valid(part):
			opened.erase(part)
			override_modes.erase(part)
