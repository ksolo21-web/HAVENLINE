extends SceneTree

func _initialize() -> void:
	var texture_path := "res://assets/fuel_salvage/field_canister_0.jpg"
	var registered_path := ResourceUID.get_id_path(ResourceUID.text_to_id("uid://qamr52v6xeqj"))
	var canister: Node = load("res://assets/fuel_salvage/field_canister.glb").instantiate()
	var meshes := canister.find_children("*", "MeshInstance3D", true, false)
	var textures: Array[String] = []
	for node: MeshInstance3D in meshes:
		for index in node.mesh.get_surface_count():
			var mat := node.get_active_material(index) as BaseMaterial3D
			if mat and mat.albedo_texture:
				textures.append(mat.albedo_texture.resource_path)
	var result := {"registered_texture": registered_path, "meshes": meshes.size(), "albedo_textures": textures}
	print("T09_FRESH_IMPORT ",JSON.stringify(result))
	canister.free()
	quit(0 if registered_path == texture_path and textures.has(texture_path) else 1)
