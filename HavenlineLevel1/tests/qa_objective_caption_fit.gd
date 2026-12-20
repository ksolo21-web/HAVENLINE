extends SceneTree

const HUD := preload("res://field_hud.gd")
const Profile := preload("res://tests/lifecycle_test_profile.gd")
const TEST := "res://tests/qa_objective_caption_fit.gd"
const MATRIX := "res://../tools/havenline/four_screen_layout/screens.json"

class Display extends "res://field_hud_display.gd":
	func read(_window: Window) -> void: pass

func _initialize() -> void:
	if not Profile.isolated(self, TEST): run.call_deferred()

func run() -> void:
	var screens = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path(MATRIX)))
	if not screens is Dictionary or not screens.has("fold7_inner_reported"):
		push_error("Could not load the production four-screen matrix")
		quit(1)
		return
	var world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	while not world.get_node("BootWarmup").finished: await process_frame
	var hud: HUD = world.opening_hud
	var display := Display.new()
	hud.display_metrics = display
	hud.field_status({}, "Gather firewood")
	hud.set_tutorial_prompt("Move toward a pine, then use your axe to gather firewood.", false)
	var failures := PackedStringArray()
	var checked := 0
	for name: String in screens:
		var spec: Dictionary = screens[name]
		var extent := Vector2i(spec.size[0], spec.size[1])
		root.size = extent
		world.graphics.refresh_window()
		display.mobile = true
		display.foldable = spec.panel.begins_with("fold7_")
		display.density = spec.density / 160.0
		display.physical_density = spec.ppi / 160.0
		var inset: Array = spec.get("insets", [0, 0, 0, 0])
		display.safe = Rect2(inset[0], inset[1], extent.x - inset[0] - inset[2], extent.y - inset[1] - inset[3])
		var hinge: Array = spec.get("hinge", [0, 0, 0, 0])
		display.fold = Rect2(hinge[0], hinge[1], hinge[2], hinge[3])
		display.cutouts.clear()
		for cutout: Array in spec.get("cutouts", []):
			display.cutouts.append(Rect2(cutout[0], cutout[1], cutout[2], cutout[3]))
		for font_scale: float in [1.0, 1.3]:
			display.font_scale = font_scale
			hud.apply_display_fonts()
			hud.level_continue.visible = font_scale > 1.0
			for i in 2: await process_frame
			hud.reflow()
			var caption := hud.objective_caption
			var points := caption.get_theme_font_size("font_size")
			var font := caption.get_theme_font("font")
			var text_width := font.get_multiline_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x
			var needed := maxf(caption.get_minimum_size().x, text_width + caption.get_theme_stylebox("normal").get_minimum_size().x)
			var skip := hud.tutorial_skip
			var card := hud.objective.get_global_rect()
			var caption_rect := caption.get_global_rect()
			var skip_rect := skip.get_global_rect()
			var fits := caption.size.x + 0.01 >= needed and card.encloses(caption_rect)
			var skip_fits := skip.is_visible_in_tree() and skip.text == "Skip tutorial" \
				and skip.get_theme_font_size("font_size") == roundi(22.0 * font_scale) \
				and minf(skip.size.x, skip.size.y) >= hud.min_touch_canvas() \
				and card.encloses(skip_rect) and not caption_rect.intersects(skip_rect)
			if not fits or not skip_fits:
				failures.append("%s %.1f caption %.2f / %.2f skip %s" % [name, font_scale, caption.size.x, needed, skip_fits])
			checked += 1
	print("OBJECTIVE_CAPTION ", JSON.stringify({"checked": checked, "failures": Array(failures)}))
	await Profile.drain_field_audio(self, world)
	world.free()
	quit(int(not failures.is_empty()))
