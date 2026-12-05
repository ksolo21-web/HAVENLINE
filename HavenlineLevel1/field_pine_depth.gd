extends RefCounted
## An opaque, position-only pass for the standing grove in Compatibility.
## One surface per variant saves material submissions. The lit source still
## supplies every visible pixel, all textures, and the original shadows.

const DEPTH_SHADER := preload("res://assets/field_world/pine_depth.gdshader")
const DEPTH_PRIORITY := -110
static var depth_material: ShaderMaterial
static var shadow_material: StandardMaterial3D


static func add_to(grove: MultiMeshInstance3D, depth_mesh: ArrayMesh,
		shadows_only := false) -> MultiMeshInstance3D:
	var pass_instance := MultiMeshInstance3D.new()
	pass_instance.name = "PineShadowPass" if shadows_only else "PineDepthPass"
	pass_instance.multimesh = grove.multimesh.duplicate() as MultiMesh
	pass_instance.multimesh.mesh = depth_mesh
	pass_instance.lod_bias = grove.lod_bias
	if shadows_only:
		if shadow_material == null:
			shadow_material = StandardMaterial3D.new()
		pass_instance.material_override = shadow_material
		pass_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	else:
		pass_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grove.add_child(pass_instance)
	return pass_instance


static func mesh_for(source: Mesh) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var position_index := {}
	var base_indices := PackedInt32Array()
	var surface_indices: Array[PackedInt32Array] = []
	var surface_lods: Array[Dictionary] = []
	var thresholds := {}
	for surface in source.get_surface_count():
		var material := source.surface_get_material(surface)
		var reuse := material != null and material.has_meta(&"grove_source")
		var arrays := source.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		# UV and normal seams have no inputs in either position-only pass.
		# Keep the original triangle order, including in every shadow LOD.
		var remap := PackedInt32Array()
		remap.resize(points.size())
		for i in points.size():
			var point := points[i]
			if not reuse:
				remap[i] = vertices.size()
				vertices.append(point)
				continue
			if not position_index.has(point):
				position_index[point] = vertices.size()
				vertices.append(point)
			remap[i] = position_index[point]
		for i in indices.size(): indices[i] = remap[indices[i]]
		base_indices.append_array(indices)
		surface_indices.append(indices)

		# The depth silhouette must select the same imported LOD on each
		# surface as the lit mesh, including its orthographic scale and bias.
		var levels := {}
		var info := RenderingServer.mesh_get_surface(source.get_rid(), surface)
		for lod: Dictionary in info.get("lods", []):
			var edge_length: float = lod.edge_length
			var bytes: PackedByteArray = lod.index_data
			var stride := 2 if points.size() <= 65536 else 4
			var lod_indices := PackedInt32Array()
			for offset in range(0, bytes.size(), stride):
				var index := bytes.decode_u16(offset) if stride == 2 else bytes.decode_u32(offset)
				lod_indices.append(remap[index])
			levels[edge_length] = lod_indices
			thresholds[edge_length] = true
		surface_lods.append(levels)

	var sorted_thresholds := thresholds.keys()
	sorted_thresholds.sort()
	var combined_lods := {}
	for threshold: float in sorted_thresholds:
		var combined := PackedInt32Array()
		for surface in surface_indices.size():
			var chosen := surface_indices[surface]
			var best := 0.0
			for edge: float in surface_lods[surface]:
				if edge > best and edge <= threshold:
					chosen = surface_lods[surface][edge]
					best = edge
			combined.append_array(chosen)
		combined_lods[threshold] = combined

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = base_indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], combined_lods)
	if depth_material == null:
		depth_material = ShaderMaterial.new()
		depth_material.shader = DEPTH_SHADER
		depth_material.render_priority = DEPTH_PRIORITY
	mesh.surface_set_material(0, depth_material)
	return mesh
