extends RefCounted
## ANVIL STORE. Runtime cosmetic overrides.
## Materials are duplicated in memory. The GLB and its .import file are never written.
## An empty slot does not touch the imported material, so the default look stays put.

const SHADER := preload("res://store/coat_tint.gdshader")
const COAT_STRENGTH := 0.85

const TRUCK_TEXTURED: PackedStringArray = ["Material_0"]
const TRUCK_ENAMEL: PackedStringArray = [
	"Warm orange enamel", "Orange enamel edge", "Navy cargo bed", "Cargo rib edge", "Recessed navy",
]
const GARAGE_TEXTURED: PackedStringArray = ["Fitted Meshy garage · etched cobalt panels"]
const GARAGE_ENAMEL: PackedStringArray = [
	"Cobalt enamel.001", "Raised cobalt enamel.001", "Orange enamel recess.001", "Recessed navy.001",
]

static var _flat_normal: ImageTexture
static var _flat_orm: ImageTexture


static func apply_paint(model: Node, variant: String, tint: Color) -> int:
	var textured: PackedStringArray = PackedStringArray()
	var enamel: PackedStringArray = PackedStringArray()
	if variant == "truck" or variant == "cos_truck_paint_aurora":
		textured = TRUCK_TEXTURED
		enamel = TRUCK_ENAMEL
	elif variant == "garage" or variant == "cos_garage_paint_aurora":
		textured = GARAGE_TEXTURED
		enamel = GARAGE_ENAMEL
	else:
		return 0
	var count := _paint(model, textured, true, tint)
	count += _paint(model, enamel, false, tint)
	return count


static func clear_paint(model: Node, variant: String) -> int:
	var names: PackedStringArray = PackedStringArray()
	if variant == "truck" or variant == "cos_truck_paint_aurora":
		names = _join(TRUCK_TEXTURED, TRUCK_ENAMEL)
	elif variant == "garage" or variant == "cos_garage_paint_aurora":
		names = _join(GARAGE_TEXTURED, GARAGE_ENAMEL)
	else:
		return 0
	return _each(model, names, func(mesh_node: MeshInstance3D, surface: int, _base: Material) -> bool:
		mesh_node.set_surface_override_material(surface, null)
		return true
	)


static func coat_mesh(root: Node) -> MeshInstance3D:
	# Importer path: Character1_Armature/Skeleton3D/Character1_Meshy.
	if root == null:
		return null
	var found := root.find_child("Character1_Meshy", true, false)
	if not found is MeshInstance3D:
		return null
	var cursor := (found as Node).get_parent()
	while cursor != null:
		if String(cursor.name) == "Character1_Armature":
			return found as MeshInstance3D
		if cursor == root:
			break
		cursor = cursor.get_parent()
	return null


static func apply_coat(root: Node, tint: Color, mask: Texture2D) -> bool:
	var mesh_node := coat_mesh(root)
	if mesh_node == null or mesh_node.mesh == null or mesh_node.mesh.get_surface_count() < 1:
		return false
	var base := mesh_node.mesh.surface_get_material(0)
	if not base is StandardMaterial3D:
		return false
	var source := base as StandardMaterial3D
	if mask == null:
		return false
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.resource_name = "AnvilCoatOverride"
	mat.set_shader_parameter("albedo_tex", source.albedo_texture)
	mat.set_shader_parameter("normal_tex", source.normal_texture if source.normal_texture != null else _flat(true))
	var orm: Texture2D = source.metallic_texture if source.metallic_texture != null else source.roughness_texture
	mat.set_shader_parameter("orm_tex", orm if orm != null else _flat(false))
	mat.set_shader_parameter("coat_mask", mask)
	mat.set_shader_parameter("coat_tint", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("coat_strength", COAT_STRENGTH)
	mesh_node.set_surface_override_material(0, mat)
	return true


static func clear_coat(root: Node) -> void:
	var mesh_node := coat_mesh(root)
	if mesh_node != null:
		mesh_node.set_surface_override_material(0, null)


static func resolve_coat_mask(item: Dictionary) -> Texture2D:
	var path := String(item.get("coat_mask", ""))
	if not path.begins_with("res://") or path.ends_with(".glb") or not ResourceLoader.exists(path):
		return null
	var loaded: Variant = load(path)
	return loaded if loaded is Texture2D else null


## Same mix as coat_tint.gdshader. mask >= 0.5 is cloth. Otherwise the albedo is unchanged.
static func shaded_albedo(base: Color, mask_value: float, tint: Color) -> Color:
	var coat := 1.0 if mask_value >= 0.5 else 0.0
	var tinted := Color(
		lerpf(base.r, base.r * tint.r, COAT_STRENGTH),
		lerpf(base.g, base.g * tint.g, COAT_STRENGTH),
		lerpf(base.b, base.b * tint.b, COAT_STRENGTH),
		base.a
	)
	return Color(
		lerpf(base.r, tinted.r, coat),
		lerpf(base.g, tinted.g, coat),
		lerpf(base.b, tinted.b, coat),
		base.a
	)


static func _flat(normal_map: bool) -> ImageTexture:
	if normal_map:
		if _flat_normal == null:
			var image := Image.create(1, 1, false, Image.FORMAT_RGB8)
			image.set_pixel(0, 0, Color(0.5, 0.5, 1.0))
			_flat_normal = ImageTexture.create_from_image(image)
		return _flat_normal
	if _flat_orm == null:
		var image := Image.create(1, 1, false, Image.FORMAT_RGB8)
		image.set_pixel(0, 0, Color(1.0, 1.0, 0.0))
		_flat_orm = ImageTexture.create_from_image(image)
	return _flat_orm


static func _paint(model: Node, names: PackedStringArray, textured: bool, tint: Color) -> int:
	var shared := {}
	return _each(model, names, func(mesh_node: MeshInstance3D, surface: int, base: Material) -> bool:
		var key := _mat_name(base)
		var dup: Material = shared.get(key)
		if dup == null:
			dup = _recolor(base, textured, tint)
			if dup == null:
				return false
			shared[key] = dup
		mesh_node.set_surface_override_material(surface, dup)
		return true
	)


static func _recolor(base: Material, textured: bool, tint: Color) -> Material:
	if not base is StandardMaterial3D:
		return null
	var dup := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
	dup.resource_name = _mat_name(base)
	dup.resource_path = ""
	dup.albedo_color = tint
	if not textured:
		dup.vertex_color_use_as_albedo = false
	return dup


static func _each(model: Node, names: PackedStringArray, step: Callable) -> int:
	if model == null or names.is_empty():
		return 0
	var wanted := {}
	for entry in names:
		wanted[String(entry)] = true
	var count := 0
	for node in _mesh_nodes(model):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		for surface in mesh_node.mesh.get_surface_count():
			var base := mesh_node.mesh.surface_get_material(surface)
			if not wanted.has(_mat_name(base)):
				continue
			if step.call(mesh_node, surface, base):
				count += 1
	return count


static func _mesh_nodes(root: Node) -> Array:
	var nodes: Array = []
	if root is MeshInstance3D:
		nodes.append(root)
	for child in root.find_children("*", "MeshInstance3D", true, false):
		nodes.append(child)
	return nodes


static func _mat_name(mat: Material) -> String:
	if mat == null:
		return ""
	return String(mat.resource_name)


static func _join(a: PackedStringArray, b: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	out.append_array(a)
	out.append_array(b)
	return out
