extends RefCounted
## All rectangles are window-relative pixels. The Android renderer can occupy
## only part of a display in multi-window mode.
var density := 1.0
var physical_density := 1.0
var font_scale := 1.0
var safe := Rect2()
var cutouts: Array[Rect2] = []
var fold := Rect2()
var mobile := false
var foldable := false
var _foldable_checked := false
var bridge
var activity

func read(window: Window) -> void:
	mobile = OS.has_feature("mobile")
	if not mobile: return
	if not _foldable_checked:
		foldable = OS.get_model_name().to_upper().begins_with("SM-F9")
		_foldable_checked = true
	density = maxf(0.1, DisplayServer.screen_get_dpi(window.current_screen) / 160.0)
	physical_density = density
	var origin := Vector2(window.position)
	safe = Rect2(DisplayServer.get_display_safe_area())
	safe.position -= origin
	cutouts.clear()
	if safe.has_area():
		for cutout in DisplayServer.get_display_cutouts():
			cutouts.append(Rect2(Vector2(cutout.position) - origin, cutout.size))
	if OS.has_feature("havenline_window_metrics"):
		if bridge == null:
			bridge = Engine.get_singleton("JavaClassWrapper").wrap("com.godot.game.HavenlineWindow")
		if activity == null:
			activity = Engine.get_singleton("AndroidRuntime").getActivity()
		if bridge == null or activity == null: return
		var metrics: PackedFloat32Array = bridge.metrics(activity)
		if metrics.size() < 6: return
		physical_density = maxf(density, metrics[0])
		font_scale = metrics[5]
		fold = Rect2(metrics[1], metrics[2], metrics[3], metrics[4])

func px_per_dp() -> float:
	return maxf(density, physical_density)

func fold_band(extent: Vector2) -> Rect2:
	if not mobile: return Rect2()
	var dp := px_per_dp()
	var feature := fold
	if feature.size == Vector2.ZERO:
		if not foldable or minf(extent.x, extent.y) <= 0: return Rect2()
		var short_dp := minf(extent.x, extent.y) / dp
		var aspect := maxf(extent.x, extent.y) / minf(extent.x, extent.y)
		if short_dp < 600.0 or short_dp > 1100.0 or aspect > 1.35: return Rect2()
		if extent.x <= extent.y:
			feature = Rect2(extent.x / 2, 0, 0, extent.y)
		else:
			feature = Rect2(0, extent.y / 2, extent.x, 0)
	if feature.size.y > feature.size.x:
		var half := maxf(4.0 * dp, feature.size.x / 2) + 3.0 * dp
		return Rect2(feature.get_center().x - half, 0, half * 2, extent.y)
	var half := maxf(4.0 * dp, feature.size.y / 2) + 3.0 * dp
	return Rect2(0, feature.get_center().y - half, extent.x, half * 2)

func usable_pixels(extent: Vector2) -> Rect2:
	var area := Rect2(Vector2.ZERO, extent)
	if not mobile: return area
	var dp := px_per_dp()
	var inset := ceilf(3.0 * dp)
	if safe.has_area():
		area = area.intersection(safe)
	var left := area.position.x
	var right := area.end.x
	var top := area.position.y
	var bottom := area.end.y
	# A compact phone window can be a cover display. Allow its status/camera
	# strip even in immersive mode when Android returns the full window.
	if minf(extent.x, extent.y) / dp < 600.0:
		top = maxf(top, 24.0 * dp)
	for cut in cutouts:
		if not cut.intersects(area): continue
		var distances := [cut.position.y, extent.y-cut.end.y, cut.position.x, extent.x-cut.end.x]
		match distances.find(distances.min()):
			0: top = maxf(top, cut.end.y)
			1: bottom = minf(bottom, cut.position.y)
			2: left = maxf(left, cut.end.x)
			3: right = minf(right, cut.position.x)
	return Rect2(left, top, right-left, bottom-top).grow(-inset)
