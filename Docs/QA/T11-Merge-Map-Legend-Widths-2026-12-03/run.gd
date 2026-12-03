extends SceneTree
const FULL_LEGEND: = "◆ Camp   ■ Build   ▲ Resources   ● Crew   ◇ Prey   ! Danger   + Cargo"
const COMPACT_LEGEND: = "◆ Camp   ■ Build   ▲ Resources   ● Crew\n◇ Prey   ! Danger   + Cargo"
var legend := Label.new()
var expanded := false
func _initialize() -> void:
	call_deferred("run")
func layout(w: float) -> float:
	var margin := 10.0
	var legend_y := 85.0
	var compact_legend: = w < 760.0
	var legend_height: = 54.0 if compact_legend else 28.0
	# 0.10.10: the legend's marker glyphs are not in TYPE, so every reshape asks
	# the system for fallback fonts (~16-25 ms on desktop, not cached). Sizing the
	# label forces that reshape, and a collapsed map reflowed with the HUD (for
	# example the first "Wolves nearby" chip after the player can move). Only lay
	# the legend out while the map is open; open_map() reflows first.
	if expanded:
		# 0.10.11: a legend first laid out on open still carried the minimum
		# height it wrapped to at its unplaced width (~1331 px), so _place was
		# clamped to that and the centred text drew over the map. Set the width,
		# drop the cached minimum, then size it so the wrap is measured at w.
		legend.size = Vector2(maxf(1.0, w), legend.size.y)
		legend.update_minimum_size()
		legend.text = COMPACT_LEGEND if compact_legend else FULL_LEGEND
		legend.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if compact_legend else TextServer.OVERRUN_TRIM_ELLIPSIS
		_place(legend, margin, legend_y, w, legend_height)
	var top: = legend_y + legend_height + 3.0
	return top
func _place(control: Control, x: float, y: float, w: float, h: float) -> void :
	control.position = Vector2(x, y)
	control.size = Vector2(maxf(1.0, w), maxf(1.0, h))

func run() -> void:
	var font := FontFile.new()
	if font.load_dynamic_font(ProjectSettings.globalize_path("res://type.ttf")) != OK:
		quit(2)
		return
	root.add_child(legend)
	legend.add_theme_font_override("font",font)
	legend.add_theme_font_size_override("font_size",21)
	legend.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	legend.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	legend.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for w in [260.0, 280.0, 300.0, 320.0, 340.0, 360.0, 400.0, 440.0, 739.0, 760.0, 1080.0, 1968.0]:
		expanded=false
		legend.size=Vector2(3,28)
		legend.text=FULL_LEGEND
		await process_frame
		await process_frame
		var old := legend.size
		layout(w)
		var unchanged := legend.size==old
		expanded=true
		var top := layout(w)
		await process_frame
		await process_frame
		print(JSON.stringify({"width":w,"closed_unchanged":unchanged,"height":legend.size.y,"minimum_height":legend.get_combined_minimum_size().y,"lines":legend.get_line_count(),"gap":top-legend.get_rect().end.y}))
	quit()
