extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
var field
var hud
var device: String
var specs: Dictionary
var output: String
var checks := {"safe_area":true,"hinge_cutout":true,"text_overflow":true,"touch_target":true,"continuity":true}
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
	var ppi := float(specs[device][2])
	var reserved: Array[Rect2] = []
	for cutout in DisplayServer.get_display_cutouts():
		reserved.append(Rect2(Vector2(cutout.position)-Vector2(root.position),Vector2(cutout.size)))
	if device == "fold7_inner":
		var band := 8.0*ppi/160.0
		reserved.append(Rect2((vp.size.x-band)/2,0,band,vp.size.y))
	if device.ends_with("cover"): reserved.append(Rect2(0,0,vp.size.x,24.0*ppi/160.0))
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
		var clear := true
		for r in reserved:
			if r.intersects(rect): clear = false
		var ok_reserved := check("hinge_cutout",clear,key)
		var ok_touch := true
		if button or (custom and c != hud.ticket):
			ok_touch = check("touch_target",minf(rect.size.x,rect.size.y)+0.001 >= 48.0*ppi/160.0,key)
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
		rows.append({"path":path,"rect_px":box(rect),"text":str(c.text) if label or c is Button else "", "safe":ok_safe,"reserved_clear":ok_reserved,"target":ok_touch,"text_fits":fits})
	check("safe_area",not rows.is_empty() and hud.objective.is_visible_in_tree(),state+"/required HUD")
	report.states[state]={"viewport":box(vp),"ppi":ppi,"safe_rect_px":box(safe),"min_touch_px":48.0*ppi/160.0,
		"reserved_px":reserved.map(func(r):return box(r)), "controls":rows}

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
	root.size=Vector2i(specs[destination][0],specs[destination][1])
	await settle()
	var released: bool = field.touch_id == -1 and field.trial_camera.fingers.is_empty() and field.hud_fingers.is_empty() and field.settlement_loop.finger == -1 and not field.trial_camera.pinching and dock.finger < 0
	var preserved: bool = panel == dock.tab and before == field.inventory.snapshot() and is_equal_approx(zoom,field.get_zoom_ratio())
	if not dock.tab.is_empty(): dock.dismiss(false)
	down(3,root.get_visible_rect().get_center())
	var fresh: bool = field.touch_id == 3
	field.clear_touch()
	var resized := root.size == Vector2i(specs[destination][0],specs[destination][1])
	report.transitions.append({"mode":mode,"to":destination,"held":held,"released":released,"state_preserved":preserved,"fresh_touch":fresh,"resized":resized})
	check("continuity",held and released and preserved and fresh and resized,mode+" to "+destination)

func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screen="):device=a.trim_prefix("--screen=")
		if a.begins_with("--output="):output=a.trim_prefix("--output=")
	specs = JSON.parse_string(FileAccess.get_file_as_string("res://four_screen_probe/screens.json"))
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	hud=field.opening_hud
	await settle()
	check("safe_area",root.size==Vector2i(specs[device][0],specs[device][1]),"official viewport")
	inspect("opening")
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
		hud.camp_dock.dismiss(false)
	# Isolate input/resize from unrelated simulation clocks while rendering stays live.
	field.set_physics_process(false)
	for mode in ["movement","modal","pinch"]:
		await transition(mode,specs[device][3])
		await transition(mode,device)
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
