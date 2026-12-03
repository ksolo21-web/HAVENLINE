extends SceneTree
## 0.10.10 product test for e7b128cd (Warden 0.10.9 open item): the world map
## legend is laid out only while the map is open. Its marker glyphs are not in
## the game font, so each legend reshape costs a system fallback-font lookup
## (16-52 ms on desktop). Closed: HUD reflows (including the "Wolves nearby"
## threat chip) must not touch the legend's text, overrun or rect. Open: the
## legend is placed for the current width. Closed again: layout is skipped.
const Map = preload("res://field_world_map.gd")
var failures: Array[String] = []
var rect_changes := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

func _initialize() -> void:
	if not preload("res://opening_save.gd").new().configure(OS.get_cmdline_user_args()):
		quit(4)
		return
	run.call_deferred()

func snapshot(legend: Label) -> Array:
	return [legend.text, legend.text_overrun_behavior, legend.position, legend.size]

func run() -> void:
	var field: Node3D = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	for i in 8: await physics_frame
	var wm = field.world_map
	check(wm != null and not wm.expanded, "field boots with the map closed")
	var legend: Label = wm.legend
	legend.item_rect_changed.connect(func(): rect_changes += 1)
	var w0: float = maxf(1., wm.hud._safe_rect().size.x - 20.)
	check(not is_equal_approx(legend.size.x, w0), "boot with the map closed never laid the legend out")
	# Mark the legend so any closed-map layout (text, overrun or rect) shows.
	legend.text = "closed-sentinel"
	legend.position += Vector2(3., 0.)
	rect_changes = 0
	var closed := snapshot(legend)
	var texts_before := legend.text
	# Closed: repeated map reflows and HUD reflows from the threat chip.
	var t0 := Time.get_ticks_usec()
	for i in 4:
		wm.hud.set_threat(i % 2 == 0)
		wm.reflow()
		wm.hud.reflow()
		await process_frame
	var closed_us := Time.get_ticks_usec() - t0
	wm.hud.set_threat(false)
	check(rect_changes == 0, "closed map: no legend rect change across reflows (%d)" % rect_changes)
	check(snapshot(legend) == closed and legend.text == texts_before, "closed map: legend text, overrun and rect untouched")
	# Open: the legend is laid out for the current width.
	for i in 4: await physics_frame
	check(wm.mini.visible, "map button available")
	wm.open_map()
	check(wm.expanded, "map opens")
	var w: float = maxf(1., wm.hud._safe_rect().size.x - 20.)
	var compact := w < 760.
	check(legend.text == (Map.COMPACT_LEGEND if compact else Map.FULL_LEGEND), "open map: legend text matches the width (compact=%s)" % compact)
	check(is_equal_approx(legend.size.x, w) and is_equal_approx(legend.position.x, 10.), "open map: legend placed across the map width")
	var band := 54. if compact else 28.
	check(legend.size.y >= band - .5 and legend.size.y <= band + 4., "open map: legend keeps its %d px band on the first open (got %.0f)" % [band, legend.size.y])
	check(legend.is_visible_in_tree(), "open map: legend is shown")
	var opened := snapshot(legend)
	var open_changes := rect_changes
	check(open_changes > 0, "open map: layout happened on open")
	# Closed again: reflows are skipped; the legend is hidden with the modal.
	wm.close_map()
	check(not wm.expanded and not legend.is_visible_in_tree(), "map closes and hides the legend")
	# Unchanged text this time, but squeezed to an unplaced-like 3 px width so
	# its cached minimum height is the tall narrow wrap (as on a first open on a
	# wide screen, where the text does not change).
	legend.size = Vector2(3., legend.size.y)
	for i in 2: await process_frame
	legend.position += Vector2(3., 0.)
	var moved := snapshot(legend)
	var moved_changes := rect_changes
	for i in 4:
		wm.hud.set_threat(i % 2 == 0)
		wm.reflow()
		wm.hud.reflow()
		await process_frame
	wm.hud.set_threat(false)
	check(rect_changes == moved_changes and snapshot(legend) == moved, "closed again: reflow skips the legend (no re-layout)")
	# Re-open lays it out again from scratch.
	for i in 4: await physics_frame
	wm.open_map()
	check(snapshot(legend) == opened, "re-open lays the legend out again")
	wm.close_map()
	print("MAP_LEGEND closed_reflow_us=%d" % closed_us)
	field.queue_free()
	for i in 3: await process_frame
	quit(0 if failures.is_empty() else 1)
