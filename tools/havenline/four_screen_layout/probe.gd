extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
class SimulatedDisplay extends "res://field_hud_display.gd":
	func read(_window: Window) -> void:
		pass

var field
var hud
var device: String
var specs: Dictionary
var output: String
var checks := {"safe_area":true,"hinge_cutout":true,"text_overflow":true,"touch_target":true,"continuity":true,"camp_fit":true}
var report := {"states":{}, "transitions":[], "failures":[]}

func _initialize() -> void:
	run.call_deferred()

func check(category: String, ok: bool, path: String) -> bool:
	if not ok:
		checks[category] = false
		report.failures.append([category,path])
	return ok

func box(r: Rect2) -> Array:
	return [r.position.x,r.position.y,r.size.x,r.size.y]

func window_rect(c: Control) -> Rect2:
	var ratio := Vector2(root.size) / root.get_visible_rect().size
	var r := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,c.size)
	return Rect2(r.position*ratio,r.size*ratio)

func settle() -> void:
	for i in 3: await RenderingServer.frame_post_draw

func inspect(state: String) -> void:
	var vp := Rect2(Vector2.ZERO,Vector2(root.size))
	var ratio := vp.size / root.get_visible_rect().size
	var logical: Rect2 = hud._safe_rect()
	var safe := Rect2(logical.position*ratio,logical.size*ratio)
	var native_area := Rect2(DisplayServer.get_display_safe_area())
	native_area.position -= Vector2(root.position)
	if native_area.has_area(): safe = safe.intersection(native_area)
	var spec: Dictionary = specs[device]
	var ppi := float(spec.ppi)
	var dp := maxf(ppi, spec.density) / 160.0
	var reserved: Array[Rect2] = []
	for cutout in DisplayServer.get_display_cutouts():
		reserved.append(Rect2(Vector2(cutout.position)-Vector2(root.position),Vector2(cutout.size)))
	for cutout in spec.get("cutouts", []):
		reserved.append(Rect2(cutout[0],cutout[1],cutout[2],cutout[3]))
	if spec.has("insets"):
		var bars: Array = spec.insets
		reserved.append(Rect2(0,0,vp.size.x,bars[1]))
		reserved.append(Rect2(0,vp.end.y-bars[3],vp.size.x,bars[3]))
	if spec.panel == "fold7_inner":
		var band := 8.0 * dp
		if vp.size.y >= vp.size.x:
			var center := vp.size.x / 2
			if spec.has("hinge"): center = spec.hinge[0] + spec.hinge[2] * 0.5
			reserved.append(Rect2(center-band/2,0,band,vp.size.y))
		else:
			reserved.append(Rect2(0,(vp.size.y-band)/2,vp.size.x,band))
	if spec.panel.ends_with("cover"): reserved.append(Rect2(0,0,vp.size.x,24.0*dp))
	if float(spec.get("font_scale", 1.0)) > 1.0:
		var plate := window_rect(hud.plate)
		var title := window_rect(hud.chapter)
		var detail := window_rect(hud.chapter_detail)
		check("text_overflow", plate.encloses(title) and plate.encloses(detail) and title.end.y <= detail.position.y, state+"/scaled portrait plate")
	var rows := []
	for node in field.find_children("*","Control",true,false):
		var c := node as Control
		if not c.is_visible_in_tree(): continue
		var button := c is BaseButton
		var label: bool = c is Label and not c.text.is_empty()
		var custom: bool = c == hud.ticket or (c.get_script() != null and c.get_script().get_script_method_list().any(func(m):return m.name == "_gui_input") and c.mouse_filter != Control.MOUSE_FILTER_IGNORE)
		if not (button or label or custom): continue
		var path := str(field.get_path_to(c))
		var rect := window_rect(c)
		var clip := safe
		var ancestor := c.get_parent()
		while ancestor != null:
			if ancestor is Control and ancestor.clip_contents: clip = clip.intersection(window_rect(ancestor))
			ancestor = ancestor.get_parent()
		var key := state+"/"+path
		var ok_safe := check("safe_area",clip.grow(0.01).encloses(rect),key)
		var clearance := INF
		var clear := true
		for r in reserved:
			var dx := maxf(0, maxf(rect.position.x-r.end.x, r.position.x-rect.end.x))
			var dy := maxf(0, maxf(rect.position.y-r.end.y, r.position.y-rect.end.y))
			clearance = minf(clearance, Vector2(dx,dy).length())
			if r.intersects(rect) or clearance < 2.0 * dp: clear = false
		var ok_reserved := check("hinge_cutout",clear,key)
		var primary: bool = button or (custom and c != hud.ticket)
		var ok_touch := true
		if primary:
			ok_touch = check("touch_target",minf(rect.size.x,rect.size.y)+0.001 >= 48.0*ppi/160.0 and minf(rect.size.x,rect.size.y)+0.001 >= 52.0*dp,key)
		var fits := true
		if label or c is Button:
			var text_value: String = c.text
			var font: Font = c.get_theme_font("font")
			var points: int = c.get_theme_font_size("font_size")
			var content := c.size
			if c is Button: content -= c.get_theme_stylebox("normal").get_minimum_size()
			if c is Label: content -= c.get_theme_stylebox("normal").get_minimum_size()
			var wrapped: bool = c is Label and c.autowrap_mode != TextServer.AUTOWRAP_OFF
			if wrapped:
				fits = c.get_line_count() <= c.get_visible_line_count()
			else:
				var dims := font.get_multiline_string_size(text_value,HORIZONTAL_ALIGNMENT_LEFT,-1,points)
				fits = text_value.is_empty() or (dims.x <= content.x+0.01 and dims.y <= content.y+0.01)
		if c == hud.ticket and not c.fallback:
			fits = c.text_width(c.heading,c.CAPTION_SIZE)+c.PAD+c.art_width() <= c.size.x and c.content_height(c.size.x) <= c.size.y
			var positions: Array = c.cost_positions(c.size.x)
			for i in positions.size():
				fits = fits and positions[i].x+33+c.text_width(c.costs[i].amount,c.COST_SIZE) <= c.size.x
		check("text_overflow",fits,key)
		rows.append({"path":path,"rect_px":box(rect),"text":str(c.text) if label or c is Button else "", "safe":ok_safe,"reserved_clear":ok_reserved,"target":ok_touch,"primary":primary,"action":c.accessibility_name,
			"slack_px":minf(rect.size.x,rect.size.y)-48*dp if primary else null,
			"clearance_px":clearance if is_finite(clearance) else null,"text_fits":fits})
	check("safe_area",not rows.is_empty() and hud.objective.is_visible_in_tree(),state+"/required HUD")
	report.states[state]={"viewport":box(vp),"ppi":ppi,"safe_rect_px":box(safe),"min_touch_px":48.0*ppi/160.0,
		"reserved_px":reserved.map(func(r):return box(r)), "controls":rows}

func check_camp_fit(level: int) -> void:
	var layout = field.camp_layout
	var previous_level: int = field.field_env.camp_layout_level
	field.field_env.camp_layout_level = level
	layout.active = true
	layout._fit_map()
	var view: Camera3D = layout.map_camera
	var catalog = layout.Catalog
	var bounds: Rect2 = catalog.overview_bounds(layout.plan()).grow(1.0)
	var viewport := root.get_visible_rect()
	var safe: Rect2 = hud._safe_rect().intersection(viewport)
	var span_px := absf(view.unproject_position(Vector3.UP * 1.9).y - view.unproject_position(Vector3.ZERO).y)
	var ppi := float(specs[device].ppi)
	var minimum := 48.0 * ppi / 160.0 * viewport.size.y / root.size.y
	var fits := true
	for corner: Vector2 in layout.corners(bounds):
		for height: float in [0.0, 3.1]:
			var at := Vector3(corner.x, height, corner.y)
			fits = fits and safe.grow(1.0).has_point(view.unproject_position(at))
	var can_pan: bool = layout.overview_pan_limit.length_squared() > 0.0
	var flip_cover: bool = specs[device].panel == "flip7_cover"
	var passes := (fits or (flip_cover and can_pan)) and (not flip_cover or span_px + 1.0 >= minimum)
	check("camp_fit", passes, "L%d camp-fit envelope and actor scale" % level)
	if not report.has("camp_fit"): report.camp_fit = {}
	report.camp_fit[str(level)] = {"fits": fits, "can_pan": can_pan, "actor_px": span_px, "min_px": minimum}
	layout.active = false
	field.field_env.camp_layout_level = previous_level

func plot_costs() -> void:
	var costs := []
	for label in field.find_children("*","Label3D",true,false):
		if not label.is_visible_in_tree() or label.text.is_empty(): continue
		var icon := label.get_parent().get_node_or_null(str(label.name)+"_icon") as Sprite3D
		if not icon: continue
		const Plot = preload("res://plot_cost_label.gd")
		var left: float = label.position.x - Plot.text_width(label)/2
		var right: float = icon.position.x + Plot.icon_width(icon)/2
		var fits: bool = left + 0.0001 >= right + Plot.GAP
		check("text_overflow",fits,str(label.get_path()))
		costs.append({"path":str(field.get_path_to(label)), "text":label.text, "gap_m":left-right,"fits":fits})
	report["plot_costs"]=costs
	check("text_overflow",not costs.is_empty(),"plot cost coverage")

func down(id: int, pos: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.pressed=true
	field._input(e)

func transition(mode: String, destination: String) -> void:
	var dock = hud.camp_dock
	if mode == "modal": dock.toggle("Accessibility")
	var panel: String = dock.tab
	var point := root.get_visible_rect().get_center()
	if mode == "modal": down(3,dock.title.get_global_rect().get_center())
	else: down(3,point)
	if mode == "pinch": down(4,point+Vector2(100,0))
	var held: bool = field.touch_id == 3
	if mode == "pinch": held = field.trial_camera.pinching
	if mode == "modal": held = dock.finger == 3
	var before: Dictionary = field.inventory.snapshot().duplicate(true)
	var zoom: float = field.get_zoom_ratio()
	apply_metrics(destination)
	root.size=Vector2i(specs[destination].size[0],specs[destination].size[1])
	await settle()
	var released: bool = field.touch_id == -1 and field.trial_camera.fingers.is_empty() and field.hud_fingers.is_empty() and field.settlement_loop.finger == -1 and not field.trial_camera.pinching and dock.finger < 0
	var preserved: bool = panel == dock.tab and before == field.inventory.snapshot() and is_equal_approx(zoom,field.get_zoom_ratio())
	if not dock.tab.is_empty(): dock.dismiss(false)
	down(3,root.get_visible_rect().get_center())
	var fresh: bool = field.touch_id == 3
	field.clear_touch()
	var resized := root.size == Vector2i(specs[destination].size[0],specs[destination].size[1])
	report.transitions.append({"mode":mode,"to":destination,"held":held,"released":released,"state_preserved":preserved,"fresh_touch":fresh,"resized":resized})
	check("continuity",held and released and preserved and fresh and resized,mode+" to "+destination)

func apply_metrics(key: String) -> void:
	var spec: Dictionary = specs[key]
	var metrics = hud.display_metrics
	metrics.font_scale = spec.get("font_scale", 1.0)
	if not is_equal_approx(hud.applied_font_scale, metrics.font_scale): hud.apply_display_fonts()
	metrics.mobile = true
	metrics.foldable = spec.panel.begins_with("fold7_")
	metrics.density = spec.density / 160.0
	metrics.physical_density = spec.ppi / 160.0
	var edges: Array = spec.get("insets", [0,0,0,0])
	metrics.safe = Rect2(edges[0],edges[1],spec.size[0]-edges[0]-edges[2],spec.size[1]-edges[1]-edges[3])
	metrics.cutouts.clear()
	for r in spec.get("cutouts", []): metrics.cutouts.append(Rect2(r[0],r[1],r[2],r[3]))
	var hinge: Array = spec.get("hinge", [0,0,0,0])
	metrics.fold = Rect2(hinge[0],hinge[1],hinge[2],hinge[3])

func completion_layout() -> void:
	const NOTICE := "TEST GRANT — not a live server record."
	const ITEMS := "30-min token\n3 Gems\nHearthkeeper II\nCamp banner\nFirst Hearth furnishings set"
	hud.hide_event_caption()
	hud.present_level_complete("Camp complete · Fuel depot and Storehouse Tier 2", ITEMS, NOTICE, "Continue to Level 11", true, "Next: the fishing dock and the smokehouse")
	await settle()
	inspect("level-complete")
	var vessel := window_rect(hud.level_complete_panel)
	var button := window_rect(hud.level_continue)
	check("safe_area",not vessel.intersects(window_rect(hud.plate)), "level-complete/vessel clears health")
	check("safe_area",not vessel.intersects(window_rect(hud.camp_dock.nav)), "level-complete/vessel clears dock")
	check("safe_area",not vessel.intersects(button), "level-complete/vessel clears Continue")
	check("safe_area",hud.complete_test_label.visible, "level-complete/test grant notice")
	var canvas := root.get_visible_rect()
	var camera_panels := preload("res://field_camera.gd")._panel_rects(hud,canvas,canvas.size)
	check("safe_area",camera_panels.has(preload("res://field_camera.gd")._screen_rect(hud.level_complete_panel.get_global_rect().grow(7.0),canvas,canvas.size)), "level-complete/camera avoids vessel")
	hud.present_level_complete("Couldn’t confirm the camp record.", "", NOTICE, "Retry", true)
	await settle()
	inspect("level-complete-retry")
	hud.present_level_complete("", "", "", "", false)

func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screen="):device=a.trim_prefix("--screen=")
		if a.begins_with("--output="):output=a.trim_prefix("--output=")
	specs = JSON.parse_string(FileAccess.get_file_as_string("res://four_screen_probe/screens.json"))
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	hud=field.opening_hud
	hud.display_metrics = SimulatedDisplay.new()
	apply_metrics(device)
	hud.reflow()
	await settle()
	check("safe_area",root.size==Vector2i(specs[device].size[0],specs[device].size[1]),"official viewport")
	if specs[device].has("font_scale"):
		check("text_overflow", hud.tutorial_skip.get_theme_font_size("font_size") == roundi(22 * specs[device].font_scale), "scaled SkipTutorial font")
	inspect("opening")
	for level in [1, 10]: check_camp_fit(level)
	plot_costs()
	var image := root.get_texture().get_image()
	check("safe_area",image.get_size()==root.size and image.save_png(output+"/opening.png")==OK,"native capture")
	hud.show_event_caption("Purchase complete", "", false, false)
	await settle()
	check("text_overflow",hud.event_caption.is_visible_in_tree(),"purchase confirmation caption present")
	inspect("purchase-caption")
	for tab in ["Accessibility","Build","Tutorial skip"]:
		hud.camp_dock.toggle(tab)
		await settle()
		check("text_overflow",hud.camp_dock.sheet.is_visible_in_tree() and hud.camp_dock.tab==tab,tab)
		inspect(tab)
		if tab == "Accessibility":
			check("text_overflow",hud.camp_dock.subtitle.text == "build dev","unstamped build")
			ProjectSettings.set_setting("havenline/build/commit", "9edf6b5")
			ProjectSettings.set_setting("havenline/build/date", "2026-12-08")
			hud.camp_dock.refresh()
			await settle()
			check("text_overflow",hud.camp_dock.subtitle.text == "build 9edf6b5 · 2026-12-08","stamped build")
			inspect("stamped-build")
			ProjectSettings.clear("havenline/build/commit")
			ProjectSettings.clear("havenline/build/date")
		hud.camp_dock.dismiss(false)
	await completion_layout()
	# Isolate input/resize from unrelated simulation clocks while rendering stays live.
	field.set_physics_process(false)
	hud.display_metrics.font_scale = 1.3
	hud.apply_display_fonts()
	hud.level_continue.show()
	var original_stick: bool = field.access.values.right_stick
	for right_stick in [false,true]:
		field.access.values.right_stick = right_stick
		hud.show_event_caption("Purchase complete", "", false, false)
		hud.reflow()
		await settle()
		var state := "level-complete-" + ("right" if right_stick else "left")
		inspect(state)
		var complete_view := root.get_texture().get_image()
		check("safe_area", complete_view.save_png(output+"/"+state+".png") == OK, state+"/capture")
		var button: Rect2 = hud.level_continue.get_global_rect()
		check("safe_area",hud.event_caption.is_visible_in_tree() and not button.intersects(hud.event_caption.get_global_rect()),state+"/caption clearance")
		hud.hide_event_caption()
		await settle()
		inspect(state+"-caption-cleared")
		check("safe_area", root.get_texture().get_image().save_png(output+"/"+state+"-caption-cleared.png") == OK,state+"/clear capture")
		var stick = hud.thumbstick
		var radius: float = stick.EDGE_MARGIN * stick.scale.x
		var stick_rect := Rect2(stick.global_position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
		check("safe_area", stick.is_visible_in_tree() and not button.intersects(stick_rect), state+"/movement")
		for control: Control in hud.camp_dock.tabs.values() + [hud.camp_dock.build]:
			check("safe_area", not button.intersects(control.get_global_rect()), state+"/"+control.name)
	field.access.values.right_stick = original_stick
	hud.level_continue.hide()
	apply_metrics(device)
	hud.reflow()
	for mode in ["movement","modal","pinch"]:
		await transition(mode,specs[device].to)
		await transition(mode,device)
	report["metrics"]=specs[device]
	report["checks"]=checks
	report["device"]=device
	report["renderer"]=RenderingServer.get_video_adapter_name()
	var f:=FileAccess.open(output+"/layout.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"  "))
	f.close()
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	quit(1 if checks.values().has(false) else 0)
