extends RefCounted

const ICON = preload("res://assets/field_ui/aurora_icon.gdshader")
const MODES: = ["System", "Light", "Dark"]
const LIGHT: = {
	"panel": Color("#edf4fcf7"), "solid": Color("#edf4fc"), "surface": Color("#f8fbff"), 
	"edge": Color("#8fa9c0"), "ink": Color("#14263d"), "muted": Color("#3c5367"), 
	"accent": Color("#007484"), "health": Color("#007c8b"), "track": Color("#a2b6cb"), 
	"grove": Color("#9cbfb5"), "land": Color("#dce9f4"), "grid": Color("#b5c8d8"), "water": Color("#6c9ebc"), "trail": Color("#295c73")
}
const DARK: = {
	"panel": Color("#172637f8"), "solid": Color("#172637"), "surface": Color("#21354a"), 
	"edge": Color("#809bb2"), "ink": Color("#edf4fa"), "muted": Color("#c0d0df"), 
	"accent": Color("#67ecf4"), "health": Color("#59e2ec"), "track": Color("#567088"), 
	"grove": Color("#487268"), "land": Color("#233a50"), "grid": Color("#385267"), "water": Color("#4e88aa"), "trail": Color("#b1e6f3")
}
const BUILD: = Color("#f4b478")
const BUILD_INK: = Color("#182639")

static func palette(mode: String) -> Dictionary:
	return preload("res://settings/field_settings.gd").palette(DARK if mode == "Dark" or (mode == "System" and DisplayServer.is_dark_mode_supported() and DisplayServer.is_dark_mode()) else LIGHT)

static func face(fill: Color, edge: Color, radius: = 14) -> StyleBoxFlat:
	var skin: = StyleBoxFlat.new()
	skin.bg_color = fill
	skin.border_color = edge
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(radius)
	skin.content_margin_left = 10
	skin.content_margin_right = 10
	return skin

static func button(control: Button, colors: Dictionary, prominent: = false) -> void :
	var fill: Color = BUILD if prominent else colors.surface
	var ink: Color = BUILD_INK if prominent else colors.ink
	control.add_theme_stylebox_override("normal", face(fill, colors.edge, 11))
	control.add_theme_stylebox_override("hover", face(fill.lerp(colors.accent, 0.12), colors.accent, 11))
	control.add_theme_stylebox_override("pressed", face(fill.lerp(colors.accent, 0.22), colors.accent, 11))
	control.add_theme_stylebox_override("disabled", face(colors.panel, colors.edge, 11))
	var focus: = face(Color.TRANSPARENT, colors.accent, 11)
	focus.set_border_width_all(3)
	control.add_theme_stylebox_override("focus", focus)
	control.add_theme_color_override("font_disabled_color", colors.muted)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		control.add_theme_color_override(state, ink)

static func tint_icon(control: CanvasItem, ink: Color) -> void :
	var brush: = control.material as ShaderMaterial
	if not brush:
		brush = ShaderMaterial.new()
		brush.shader = ICON
		control.material = brush
	brush.set_shader_parameter("ink", ink)
