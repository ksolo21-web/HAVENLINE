extends SceneTree
const EnvironmentScript = preload("res://field_environment.gd")

func _initialize() -> void:
	run.call_deferred()

func surfaces() -> Array:
	var rows := []
	var environment := EnvironmentScript.new()
	for family in ["pine", "bank_pine"]:
		for i in range(1, 4):
			var prototype := "%s_%d" % [family, i]
			var root_node: Node = load("res://assets/reference_forest/%s.glb" % prototype).instantiate()
			var parts := root_node.find_children("*", "MeshInstance3D", true, false)
			if root_node is MeshInstance3D: parts.append(root_node)
			for part: MeshInstance3D in parts:
				for index in part.mesh.get_surface_count():
					var source: BaseMaterial3D = environment.canopy_ink(part.get_active_material(index))
					var image := source.normal_texture.get_image()
					var eligible := environment._grove_paint(source) != source
					var uniform_mips := true
					for mip in range(1 + image.get_mipmap_count()):
						var expected := Image.create_empty(maxi(1, image.get_width() >> mip), maxi(1, image.get_height() >> mip), false, image.get_format())
						expected.fill(image.get_pixel(0, 0))
						uniform_mips = uniform_mips and image.get_data().slice(image.get_mipmap_offset(mip), image.get_mipmap_offset(mip) + expected.get_data_size()) == expected.get_data()
					rows.append({"prototype": prototype, "material": source.resource_name, "index": index,
						"uv_identity": source.uv1_scale == Vector3.ONE and source.uv1_offset == Vector3.ZERO and source.uv2_scale == Vector3.ONE and source.uv2_offset == Vector3.ZERO,
						"back_cull": source.cull_mode == BaseMaterial3D.CULL_BACK,
						"opaque": source.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED,
						"format": ClassDB.class_get_enum_constants("Image", "Format")[image.get_format()], "mip_levels": 1 + image.get_mipmap_count(),
						"all_levels_constant": uniform_mips, "normal_swap_and_depth_reuse": eligible})
			root_node.free()
	for node in [environment.buy_anchor, environment.upgrade_anchor, environment.hearth_fire]: node.free()
	environment.free()
	return rows

func run() -> void:
	var rows := surfaces()
	print("PINE_AUDIT ", JSON.stringify(rows))
	for i in 4: await process_frame
	quit()
