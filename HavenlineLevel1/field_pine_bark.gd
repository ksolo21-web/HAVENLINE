extends RefCounted
## PBR bark for the reference-forest pine trunks.
##
## The Meshy pine atlas gives each trunk a narrow, smooth brown strip, so a
## close camera shows a flat dark-brown cylinder. This dresses the shared,
## imported "trunk" material once, in place, with object-space triplanar bark:
## vertically stretched plates and furrows in albedo, a matching normal map and
## a roughness map. It is procedural (no new binaries) and every pine instance,
## grove batch, live tree and sightline cutaway shares the result.
const SOURCES := [
	"res://assets/reference_forest/pine_1.glb",
	"res://assets/reference_forest/pine_2.glb",
	"res://assets/reference_forest/pine_3.glb",
	"res://assets/reference_forest/bank_pine_1.glb",
	"res://assets/reference_forest/bank_pine_2.glb",
	"res://assets/reference_forest/bank_pine_3.glb",
	"res://assets/reference_forest/forester_work_pine.glb",
]
const DRESSED := &"havenline_pbr_bark"
const SIZE := 256
# One tile spans 0.45 m around and 1.8 m up the trunk in object space.
const TRIPLANAR_SCALE := Vector3(2.2, 0.55, 2.2)
static var textures := {}

static func _noise() -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = 4127
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.032
	noise.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	noise.fractal_gain = 0.42
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 9.0
	noise.domain_warp_frequency = 0.02
	return noise

static func _texture(kind: String) -> NoiseTexture2D:
	if textures.has(kind): return textures[kind]
	var texture := NoiseTexture2D.new()
	texture.width = SIZE
	texture.height = SIZE
	texture.seamless = true
	texture.seamless_blend_skirt = 0.18
	texture.generate_mipmaps = true
	texture.noise = _noise()
	match kind:
		"albedo":
			# Deep furrows, weathered red-brown plates and grey lichen-dry edges.
			var ramp := Gradient.new()
			ramp.offsets = PackedFloat32Array([0.0, 0.22, 0.48, 0.78, 1.0])
			ramp.colors = PackedColorArray([Color("#21150f"), Color("#3d2a1d"), Color("#5b3f2b"), Color("#735a45"), Color("#8a7a6a")])
			texture.color_ramp = ramp
		"normal":
			texture.as_normal_map = true
			texture.bump_strength = 7.5
		"roughness":
			# Furrows stay matte (1.0), worn plate faces catch a little sheen.
			var ramp := Gradient.new()
			ramp.offsets = PackedFloat32Array([0.0, 1.0])
			ramp.colors = PackedColorArray([Color(1, 1, 1), Color(0.74, 0.74, 0.74)])
			texture.color_ramp = ramp
	textures[kind] = texture
	return texture

static func dress(material: Material) -> void:
	var bark := material as BaseMaterial3D
	if bark == null or bark.has_meta(DRESSED): return
	bark.albedo_texture = _texture("albedo")
	bark.albedo_color = Color.WHITE
	bark.normal_enabled = true
	bark.normal_texture = _texture("normal")
	bark.normal_scale = 0.85
	bark.roughness_texture = _texture("roughness")
	bark.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	bark.roughness = 1.0
	bark.metallic_texture = null
	bark.metallic = 0.0
	bark.metallic_specular = 0.32
	bark.uv1_triplanar = true
	bark.uv1_world_triplanar = false
	bark.uv1_triplanar_sharpness = 4.0
	bark.uv1_scale = TRIPLANAR_SCALE
	bark.uv1_offset = Vector3.ZERO
	bark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bark.set_meta(DRESSED, true)

## Dress the trunk surface of every reference-forest pine source once.
static func dress_reference_forest() -> int:
	var dressed := 0
	for path: String in SOURCES:
		if not ResourceLoader.exists(path): continue
		var scene := load(path) as PackedScene
		if scene == null: continue
		var probe := scene.instantiate()
		for part: MeshInstance3D in probe.find_children("*", "MeshInstance3D", true, false):
			if part.mesh == null: continue
			for i in part.mesh.get_surface_count():
				var material := part.mesh.surface_get_material(i)
				if material and material.resource_name.to_lower() == "trunk" and not material.has_meta(DRESSED):
					dress(material)
					dressed += 1
		probe.free()
	return dressed
