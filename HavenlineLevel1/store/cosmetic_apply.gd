extends RefCounted
## ANVIL STORE. Runtime cosmetic overrides.
## Materials are duplicated in memory. The GLB and its .import file are never written.
## An empty slot does not touch the imported material, so the default look stays put.

const SHADER := preload("res://store/coat_tint.gdshader")
const COAT_MASK_PATH := "res://data/store/coat_mask.png"
const GROW_PX := 3
const STRONG_PX := 6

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
static var _derived_mask: ImageTexture
static var derive_count := 0
static var derived_on_physics_frame := false
static var last_build_us := 0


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


static func has_derived_mask() -> bool:
	return _derived_mask != null


static func apply_coat(root: Node, shell: Color, accent: Color, mask: Texture2D, value_scale: float = 1.0, value_min: float = 0.0, value_max: float = 1.0) -> bool:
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
	mat.set_shader_parameter("shell_color", Vector3(shell.r, shell.g, shell.b))
	mat.set_shader_parameter("accent_color", Vector3(accent.r, accent.g, accent.b))
	mat.set_shader_parameter("value_scale", value_scale)
	mat.set_shader_parameter("value_min", value_min)
	mat.set_shader_parameter("value_max", value_max)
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


## Same recolor as coat_tint.gdshader. mask < 0.5 leaves the albedo untouched.
## Accents keep their value. The shell scales it, then clamps to the catalog range.
static func shaded_albedo(base: Color, mask_value: float, shell: Color, accent: Color, value_scale: float = 1.0, value_min: float = 0.0, value_max: float = 1.0) -> Color:
	if mask_value < 0.5:
		return base
	if _is_accent_color(base):
		return _recolor_hsv(base, accent, 1.0, 0.0, 1.0)
	return _recolor_hsv(base, shell, value_scale, value_min, value_max)


static func prepare_coat_mask(art: Texture2D, albedo: Texture2D) -> Texture2D:
	if _derived_mask != null:
		return _derived_mask
	if art == null or albedo == null:
		return art
	if Engine.is_in_physics_frame():
		derived_on_physics_frame = true
	var started := Time.get_ticks_usec()
	var art_image := art.get_image()
	var albedo_image := albedo.get_image()
	if art_image == null or albedo_image == null or art_image.is_empty() or albedo_image.is_empty():
		return art
	var grown := _grow_coat_mask(art_image, albedo_image)
	_derived_mask = ImageTexture.create_from_image(grown)
	_derived_mask.resource_name = "derived coat mask"
	derive_count += 1
	last_build_us = Time.get_ticks_usec() - started
	print("COAT_MASK_BUILD us=", last_build_us, " builds=", derive_count, " physics=", derived_on_physics_frame)
	return _derived_mask


static func _grow_coat_mask(mask_image: Image, albedo_image: Image) -> Image:
	var width := mask_image.get_width()
	var height := mask_image.get_height()
	if width != albedo_image.get_width() or height != albedo_image.get_height():
		return mask_image
	var mask_bytes: PackedByteArray = mask_image.get_data()
	if mask_image.get_format() != Image.FORMAT_L8:
		var gray := mask_image.duplicate()
		gray.convert(Image.FORMAT_L8)
		mask_bytes = gray.get_data()
	var rgb := albedo_image
	if rgb.get_format() != Image.FORMAT_RGB8:
		rgb = albedo_image.duplicate()
		if rgb.is_compressed():
			rgb.decompress()
		rgb.convert(Image.FORMAT_RGB8)
	var alb: PackedByteArray = rgb.get_data()
	var count := width * height
	# The white islands cover the atlas, so one bounding box does not help.
	# A square grow separates into row-major passes.
	var hmark := PackedByteArray()
	hmark.resize(count)
	var grow := GROW_PX
	for y in height:
		var row := y * width
		var last := -grow - 1
		for x in width:
			var index := row + x
			if mask_bytes[index] >= 128:
				last = x
			if x - last <= grow:
				hmark[index] = 1
		last = width + grow
		for x in range(width - 1, -1, -1):
			var index := row + x
			if mask_bytes[index] >= 128:
				last = x
			if last - x <= grow:
				hmark[index] = 1
	var near := PackedByteArray()
	near.resize(count)
	var above := PackedInt32Array()
	above.resize(width)
	for x in width:
		above[x] = -grow - 1
	for y in height:
		var row := y * width
		for x in width:
			var index := row + x
			if hmark[index] != 0:
				above[x] = y
			if y - above[x] <= grow:
				near[index] = 1
	var below := PackedInt32Array()
	below.resize(width)
	for x in width:
		below[x] = height + grow
	for y in range(height - 1, -1, -1):
		var row := y * width
		for x in width:
			var index := row + x
			if hmark[index] != 0:
				below[x] = y
			if below[x] - y <= grow:
				near[index] = 1
	hmark = PackedByteArray()
	var out := mask_bytes.duplicate()
	var frontier := PackedInt32Array()
	var tail := 0
	for index in count:
		if mask_bytes[index] >= 128 or near[index] == 0:
			continue
		var rgb_index := index * 3
		var red := int(alb[rgb_index])
		var green := int(alb[rgb_index + 1])
		var blue := int(alb[rgb_index + 2])
		var orangeish := red > 145 and red > green + 40 and red > blue + 55 and blue < 100
		var navyish := blue > red + 15 and blue > green and blue > 125
		if not orangeish and not navyish:
			continue
		if not _is_grow_texel(red, green, blue):
			continue
		out[index] = 255
		if tail >= frontier.size():
			frontier.resize(maxi(4096, frontier.size() * 2))
		frontier[tail] = index
		tail += 1
	_grow_strong_orange(out, alb, width, height, frontier, tail)
	return Image.create_from_data(width, height, false, Image.FORMAT_L8, out)


## Strong orange only, stepping out from the 3 px ring. Six steps, and no farther.
static func _grow_strong_orange(out: PackedByteArray, alb: PackedByteArray, width: int, height: int, frontier: PackedInt32Array, tail: int) -> void:
	var next := PackedInt32Array()
	for _step in STRONG_PX:
		var next_tail := 0
		for cursor in tail:
			var index := frontier[cursor]
			var x := index % width
			var y := int(index / width)
			var y0 := maxi(0, y - 1)
			var y1 := mini(height - 1, y + 1)
			var x0 := maxi(0, x - 1)
			var x1 := mini(width - 1, x + 1)
			for ny in range(y0, y1 + 1):
				var row := ny * width
				for nx in range(x0, x1 + 1):
					var neighbor := row + nx
					if out[neighbor] >= 128:
						continue
					var rgb_index := neighbor * 3
					var red := int(alb[rgb_index])
					var green := int(alb[rgb_index + 1])
					var blue := int(alb[rgb_index + 2])
					if not _is_strong_orange(red, green, blue):
						continue
					out[neighbor] = 255
					if next_tail >= next.size():
						next.resize(maxi(1024, next.size() * 2))
					next[next_tail] = neighbor
					next_tail += 1
		if next_tail == 0:
			return
		var swap := frontier
		frontier = next
		next = swap
		tail = next_tail


static func _is_grow_texel(red: int, green: int, blue: int) -> bool:
	if _is_skin(red, green, blue) or _is_fur(red, green, blue) or _is_leather(red, green, blue) or _is_scarf(red, green, blue):
		return false
	return _is_orange(red, green, blue) or _is_navy(red, green, blue)


static func _is_fur(red: int, green: int, blue: int) -> bool:
	return mini(red, mini(green, blue)) > 165 and _sat(red, green, blue) < 50


static func _is_skin(red: int, green: int, blue: int) -> bool:
	if _is_fur(red, green, blue):
		return false
	if red <= green or red <= blue or red <= 80:
		return false
	return green > int(red * 0.42) and blue > 30 and blue > int(red * 0.16)


static func _is_leather(red: int, green: int, blue: int) -> bool:
	if _is_fur(red, green, blue) or _is_skin(red, green, blue):
		return false
	var span := _sat(red, green, blue)
	return red > green and green > blue and red > 35 and red < 200 and green < 145 and blue < 95 and span > 20 and span < 150


static func _is_scarf(red: int, green: int, blue: int) -> bool:
	var peak := maxi(red, maxi(green, blue))
	return peak < 120 and blue + 10 >= peak and _sat(red, green, blue) > 8 and blue < 130


static func _is_orange(red: int, green: int, blue: int) -> bool:
	return red > 145 and red > green + 40 and red > blue + 55 and blue < 100 and _sat(red, green, blue) > 95


static func _is_strong_orange(red: int, green: int, blue: int) -> bool:
	if _is_skin(red, green, blue) or _is_fur(red, green, blue) or _is_leather(red, green, blue) or _is_scarf(red, green, blue):
		return false
	return red > 170 and red > green + 50 and red > blue + 80 and blue < 80 and _sat(red, green, blue) > 140


static func _is_navy(red: int, green: int, blue: int) -> bool:
	return blue > red + 15 and blue > green and blue > 125 and _sat(red, green, blue) > 70


static func _sat(red: int, green: int, blue: int) -> int:
	return maxi(red, maxi(green, blue)) - mini(red, mini(green, blue))


static func _is_accent_color(base: Color) -> bool:
	return base.r > 0.57 and base.r > base.g + 0.15 and base.r > base.b + 0.20 and base.b < 0.40


static func _recolor_hsv(base: Color, target: Color, value_scale: float, value_min: float, value_max: float) -> Color:
	var hsv := _rgb_to_hsv(base)
	var goal := _rgb_to_hsv(target)
	hsv.x = goal.x
	hsv.y = goal.y
	hsv.z = clampf(hsv.z * value_scale, value_min, value_max)
	return _hsv_to_rgb(hsv, base.a)


static func _rgb_to_hsv(c: Color) -> Vector3:
	var k := Vector4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0)
	var p4 := Vector4(c.b, c.g, k.w, k.z)
	if c.g >= c.b:
		p4 = Vector4(c.g, c.b, k.x, k.y)
	var q4 := Vector4(p4.x, p4.y, p4.w, c.r)
	if c.r >= p4.x:
		q4 = Vector4(c.r, p4.y, p4.z, p4.x)
	var d := q4.x - minf(q4.w, q4.y)
	var e := 1.0e-10
	return Vector3(absf(q4.z + (q4.w - q4.y) / (6.0 * d + e)), d / (q4.x + e), q4.x)


static func _hsv_to_rgb(hsv: Vector3, alpha: float) -> Color:
	var kx := 1.0
	var ky := 2.0 / 3.0
	var kz := 1.0 / 3.0
	var kw := 3.0
	var px := absf(fmod(hsv.x + kx, 1.0) * 6.0 - kw)
	var py := absf(fmod(hsv.x + ky, 1.0) * 6.0 - kw)
	var pz := absf(fmod(hsv.x + kz, 1.0) * 6.0 - kw)
	var rx := hsv.z * lerpf(kx, clampf(px - kx, 0.0, 1.0), hsv.y)
	var gy := hsv.z * lerpf(kx, clampf(py - kx, 0.0, 1.0), hsv.y)
	var bz := hsv.z * lerpf(kx, clampf(pz - kx, 0.0, 1.0), hsv.y)
	return Color(rx, gy, bz, alpha)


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
