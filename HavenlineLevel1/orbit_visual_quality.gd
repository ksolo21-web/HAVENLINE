extends Node
## Render policy scoped to the orbit trial. The window keeps its native size.
var ultra := true
enum Preset { ULTRA, HIGH, LOW }
const PRESET_NAMES := ["Ultra", "High", "Low"]
var field_presets := false
var preset := Preset.ULTRA
var last_window_size := Vector2i.ZERO
var quality_button := Button.new()
var lights: Array[Node] = []
var material_copies := {}
var originals := {}
var scene: Node3D
var original_canvas := Vector2i.ZERO
var original_aspect := Window.CONTENT_SCALE_ASPECT_KEEP
var original_orientation := DisplayServer.SCREEN_LANDSCAPE
var shadow_modes := {}
## Warden issue 1 (0.10.8): preset names and the first-launch default stay
## Ultra / High / Low, with Ultra still the default. The field camera is
## orthographic at about 17 m, so everything on screen lies in the last two of
## the four default PSSM slices. Field Ultra/High use two slices whose
## boundary sits where the visible boundary was (split_1 .5 of the unchanged
## max distance). Kaleb 30 Nov 2026: field Ultra uses 2x MSAA and a 2048
## directional shadow atlas. 0.10.9 (Alfred): no field preset may exceed the
## one above it, so High (2x) and Low (off) also use the 2048 atlas instead of
## 4096. Non-field Ultra remains 4x MSAA / 4096.
# P0-3 & P1-4: orthographic field camera fits cleanly inside one 2048 orthogonal shadow map
# (eliminates PSSM split seam / diagonal banding and halves shadow-pass draw calls & primitives).
const FIELD_SHADOW_MODE := DirectionalLight3D.SHADOW_ORTHOGONAL
const FIELD_SHADOW_SPLIT_1 := .5
## Directional shadow max distance per preset (Ultra, High, Low), field and orbit trial.
const SHADOW_MAX_DISTANCE := [36., 30., 22.]
# At the field's orthographic distance, allow the imported index LODs to
# replace subpixel detail sooner on Low while preserving the native render.
const FIELD_LOW_LOD_THRESHOLD := 2.5

func install(world: Node3D, hud: Control) -> void:
	scene = world
	original_canvas = get_window().content_scale_size
	original_aspect = get_window().content_scale_aspect
	if OS.has_feature("mobile"):
		original_orientation = DisplayServer.screen_get_orientation()
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
	lights = scene.find_children("*", "DirectionalLight3D", true, false)
	for light: DirectionalLight3D in lights:
		shadow_modes[light] = light.directional_shadow_mode
	for geometry: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		configure_mesh(geometry)
	get_tree().node_added.connect(on_node_added)
	# The other touchscreen action controls receive presses through Opening._input.
	quality_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quality_button.focus_mode = Control.FOCUS_NONE
	quality_button.name = "TrialGraphicsQuality"
	quality_button.add_theme_font_size_override("font_size", 18)
	hud.add_child(quality_button)
	get_viewport().size_changed.connect(refresh_window)
	set_preset(Preset.ULTRA)

func on_node_added(node: Node) -> void:
	# Boot warm specks already carry the exact High/Low material variants.
	if node is MeshInstance3D and scene.is_ancestor_of(node) \
			and not node.has_meta(&"warm_variant") and not node.has_meta(&"orbit_contact_bounds"):
		_configure_added_mesh.call_deferred(node.get_instance_id())

func _configure_added_mesh(id: int) -> void:
	if not is_instance_id_valid(id): return
	var mesh := instance_from_id(id) as MeshInstance3D
	if mesh and mesh.is_inside_tree() and scene.is_ancestor_of(mesh):
		configure_mesh(mesh)

func filtered(source: Material) -> Material:
	if not source is BaseMaterial3D or (source.albedo_texture == null and source.normal_texture == null):
		return source
	if originals.has(source):
		return source
	if material_copies.has(source):
		return material_copies[source]
	var copy: BaseMaterial3D = source.duplicate()
	material_copies[source] = copy
	originals[copy] = source.texture_filter
	copy.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if ultra else source.texture_filter
	return copy

func configure_mesh(geometry: MeshInstance3D) -> void:
	if not is_instance_valid(geometry) or geometry.mesh == null or geometry.has_meta(&"orbit_contact_bounds"):
		return
	if geometry.material_override:
		geometry.material_override = filtered(geometry.material_override)
		return
	for i in geometry.mesh.get_surface_count():
		var source := geometry.get_active_material(i)
		var material := filtered(source)
		if material != source:
			geometry.set_surface_override_material(i, material)

func cycle_preset() -> void:
	set_preset((preset + 1) % (PRESET_NAMES.size() if field_presets else 2))

func preset_name() -> String:
	return "Standard" if not field_presets and not ultra else PRESET_NAMES[preset]

func set_preset(next: Preset) -> void:
	preset = next
	ultra = preset == Preset.ULTRA
	get_viewport().mesh_lod_threshold = FIELD_LOW_LOD_THRESHOLD if field_presets and preset == Preset.LOW else [.5, 1.0, 1.5][preset]
	for light: DirectionalLight3D in lights:
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if preset == Preset.LOW else (FIELD_SHADOW_MODE if field_presets else shadow_modes[light])
		if field_presets and preset != Preset.LOW: light.directional_shadow_split_1 = FIELD_SHADOW_SPLIT_1
		# 0.10.10 (Alfred): the ladder holds outside the field too. The orbit
		# trial's High ("Standard") was 64 m, above its Ultra 36 m; it now uses the
		# field's 30 m / 22 m steps, so no preset reaches farther than the one above.
		light.directional_shadow_max_distance = SHADOW_MAX_DISTANCE[preset]
		# Snow receives scattered light even under the boots and weapon.
		light.shadow_opacity = .74 if field_presets or ultra else 1.0
		if field_presets:
			light.shadow_bias = 0.035
			light.shadow_normal_bias = 0.85
			light.shadow_blur = 1.15
	for material: BaseMaterial3D in originals:
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if ultra else originals[material]
	quality_button.text = "Graphics · " + preset_name()
	refresh_window()

## Native 3D render scale for every preset and window size (never below 1.0).
const NATIVE_RENDER_SCALE := 1.0
static func scale_for(_preset: int, _window: Vector2i) -> float:
	return NATIVE_RENDER_SCALE

func refresh_window() -> void:
	var viewport := get_viewport()
	var window := get_window()
	var window_px := Vector2(window.size)
	# Touch coordinates from the old display surface cannot be reused after
	# unfolding or rotating. A new gesture can start in the resized canvas.
	if last_window_size != window.size:
		last_window_size = window.size
		scene.clear_touch()
	var portrait := window_px.y > window_px.x
	# Expand a square logical base. The short screen edge stays 720 canvas
	# units across a fold or rotation, including nearly square inner displays.
	var canvas_base := Vector2i(720,720)
	if window.content_scale_size != canvas_base:
		window.content_scale_size = canvas_base
	if window.content_scale_aspect != Window.CONTENT_SCALE_ASPECT_EXPAND:
		window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	scene.camera.keep_aspect = Camera3D.KEEP_WIDTH if portrait else Camera3D.KEEP_HEIGHT
	scene.fit_camera_depth(window_px)
	# T68/T69 (Kaleb 30 Nov 2026): every preset draws 3D at the device's full
	# native resolution. Low previously drew at 0.75 and windows above 3840x2160
	# were capped; both are gone. Frame rate, never resolution, is the fallback.
	viewport.scaling_3d_scale = scale_for(preset, window.size)
	var ultra_sampling := Viewport.MSAA_2X if field_presets else Viewport.MSAA_4X
	var high_sampling := Viewport.MSAA_2X if field_presets else Viewport.MSAA_DISABLED
	viewport.msaa_3d = [ultra_sampling, high_sampling, Viewport.MSAA_DISABLED][preset]
	# Field presets: 2048 directional atlas on Ultra, High and Low (never above
	# Ultra). Non-field keeps the 4096 project size.
	var atlas := 2048 if field_presets else 4096
	var sixteen := bool(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/16_bits", true))
	RenderingServer.directional_shadow_atlas_set_size(atlas, sixteen)
	var canvas := viewport.get_visible_rect()
	quality_button.size = Vector2(180, 48)
	quality_button.position = canvas.end - quality_button.size - Vector2(16,16)
	var hud := quality_button.get_parent()
	if hud and hud.has_method("position_quality_button"):
		hud.position_quality_button(quality_button,ultra,preset_name())


func _exit_tree() -> void:
	if original_canvas != Vector2i.ZERO:
		get_viewport().size_changed.disconnect(refresh_window)
		get_window().content_scale_aspect = original_aspect
		get_window().content_scale_size = original_canvas
		if OS.has_feature("mobile"):
			DisplayServer.screen_set_orientation(original_orientation)
