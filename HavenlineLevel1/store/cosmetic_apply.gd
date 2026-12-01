extends RefCounted
## ANVIL STORE. Runtime cosmetic overrides.
## Materials are duplicated in memory. The GLB and its .import file are never written.
## An empty slot does not touch the imported material, so the default look stays put.

const SHADER := preload("res://store/coat_tint.gdshader")
const PLACEHOLDER_MASK_NAME := "PLACEHOLDER coat mask"
const MASK_PATH_HOOK := "res://data/store/placeholder_coat_mask.png"

const TRUCK_TEXTURED: PackedStringArray = ["Material_0"]
const TRUCK_ENAMEL: PackedStringArray = [
	"Warm orange enamel", "Orange enamel edge", "Navy cargo bed", "Cargo rib edge", "Recessed navy",
]
const GARAGE_TEXTURED: PackedStringArray = ["Fitted Meshy garage · etched cobalt panels"]
const GARAGE_ENAMEL: PackedStringArray = [
	"Cobalt enamel.001", "Raised cobalt enamel.001", "Orange enamel recess.001", "Recessed navy.001",
]

static var placeholder_mask_basis := ""
static var _mask: ImageTexture
static var _mask_albedo_id := 0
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
		mask = placeholder_coat_mask(source.albedo_texture)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.resource_name = "AnvilCoatOverride"
	mat.set_shader_parameter("albedo_tex", source.albedo_texture)
	mat.set_shader_parameter("normal_tex", source.normal_texture if source.normal_texture != null else _flat(true))
	var orm: Texture2D = source.metallic_texture if source.metallic_texture != null else source.roughness_texture
	mat.set_shader_parameter("orm_tex", orm if orm != null else _flat(false))
	mat.set_shader_parameter("coat_mask", mask)
	mat.set_shader_parameter("coat_tint", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("coat_strength", 0.85)
	mesh_node.set_surface_override_material(0, mat)
	return true


static func clear_coat(root: Node) -> void:
	var mesh_node := coat_mesh(root)
	if mesh_node != null:
		mesh_node.set_surface_override_material(0, null)


static func resolve_coat_mask(item: Dictionary, albedo: Texture2D) -> Texture2D:
	# The catalog path is the art hook. A placeholder flag keeps the generated
	# stand-in until a real mask is marked ready.
	if item.get("coat_mask_placeholder", true) != true:
		var path := String(item.get("coat_mask", ""))
		if path.begins_with("res://") and not path.ends_with(".glb") and ResourceLoader.exists(path):
			var loaded: Variant = load(path)
			if loaded is Texture2D:
				return loaded
	return placeholder_coat_mask(albedo)


static func placeholder_coat_mask(albedo: Texture2D) -> ImageTexture:
	var albedo_id := albedo.get_instance_id() if albedo != null else 0
	if _mask != null and _mask_albedo_id == albedo_id:
		return _mask
	var image := _mask_from_albedo(albedo)
	if image == null:
		image = _band_mask()
		placeholder_mask_basis = "band"
	else:
		placeholder_mask_basis = "albedo"
	var tex := ImageTexture.create_from_image(image)
	tex.resource_name = PLACEHOLDER_MASK_NAME
	_mask = tex
	_mask_albedo_id = albedo_id
	return tex


static func is_coat_texel(color: Color) -> bool:
	# PLACEHOLDER clothing key until art fills MASK_PATH_HOOK.
	# Navy cloth and saturated orange cloth are in. Skin, fur and hair stay out.
	var maxc := maxf(color.r, maxf(color.g, color.b))
	var minc := minf(color.r, minf(color.g, color.b))
	var sat := maxc - minc
	if color.b >= color.r and color.b >= color.g and sat > 0.06 and maxc > 0.10:
		return true
	if color.r > color.g and color.r > color.b and sat > 0.45 and color.b < 0.28 and color.r > 0.30:
		return true
	return false


static func _mask_from_albedo(albedo: Texture2D) -> Image:
	if albedo == null:
		return null
	var src := albedo.get_image()
	if src == null or src.is_empty() or src.get_width() < 8:
		return null
	var side := 128
	var step_x := maxi(1, int(src.get_width() / float(side)))
	var step_y := maxi(1, int(src.get_height() / float(side)))
	var image := Image.create(side, side, false, Image.FORMAT_RGB8)
	for y in side:
		var sy := mini(src.get_height() - 1, y * step_y)
		for x in side:
			var sx := mini(src.get_width() - 1, x * step_x)
			var on := is_coat_texel(src.get_pixel(sx, sy))
			image.set_pixel(x, y, Color.WHITE if on else Color.BLACK)
	return image


static func _band_mask() -> Image:
	var image := Image.create(32, 32, false, Image.FORMAT_RGB8)
	image.fill(Color.BLACK)
	for y in 32:
		for x in 32:
			var border := x < 2 or y < 2 or x > 29 or y > 29
			var band := y >= 10 and y <= 22 and x >= 4 and x <= 27
			if band and not border and (x / 4 + y / 4) % 5 != 0:
				image.set_pixel(x, y, Color.WHITE)
	return image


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
