extends RefCounted
## Page state is carried by Missions, including across resizes.
const CATEGORIES := ["Creatures","Resources","Stations"]
const FILE := "res://data/field_guide/w1_field_guide.json"

func render(panel, page:int) -> void:
	var rows:Array = JSON.parse_string(FileAccess.get_file_as_string(FILE)).entries
	var known:Dictionary = panel.inventory.world_state.get("missions",{}).get("local",{}).get("discoveries",{})
	var item:Dictionary = rows[page-3] if page>=3 else {}
	var category := page if item.is_empty() else CATEGORIES.find(item.category)
	var box := VBoxContainer.new()
	box.name = "FieldGuide"
	box.add_theme_constant_override("separation",panel.gap)
	panel._place(box,panel.safe.grow(-panel.gap))
	var head := HBoxContainer.new()
	box.add_child(head)
	# Future discovery keys must not inflate the count in this edition.
	var count := rows.filter(func(row): return known.has(row.key)).size()
	var title:Label = panel.label_for("Field Guide  ·  %d / %d"%[count,rows.size()],true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(panel.action("Back",panel.show_page.bind(3 if item.is_empty() else 8+category)))
	head.add_child(panel.action("Close",panel.hide))
	var tabs := HBoxContainer.new()
	box.add_child(tabs)
	var scale := maxf(panel.dock.hud.applied_font_scale, 1.15 if panel.dock.world.access.values.large_ui else 1.0)
	for i in CATEGORIES.size():
		var tab:Button = panel.action(CATEGORIES[i],panel.show_page.bind(8+i),category==i)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tab.set_meta(&"owns_font_scale", true)
		tab.add_theme_font_size_override("font_size",roundi(panel.font*scale*0.91))
		tabs.add_child(tab)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	box.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",panel.gap)
	scroll.add_child(body)
	if not item.is_empty() and known.has(item.key):
		var caption:Label = panel.label_for(item.name+"   ·   From L"+str(int(item.first_level)),true)
		caption.set_meta(&"owns_font_scale", true)
		caption.add_theme_font_size_override("font_size",roundi(panel.font*scale*1.2))
		body.add_child(caption)
		if item.model and ResourceLoader.exists(item.model):
			_preview(panel,body,item.model)
		var copy:Label = panel.label_for(item.description)
		copy.set_meta(&"owns_font_scale", true)
		copy.add_theme_font_size_override("font_size",roundi(panel.font*scale))
		body.add_child(copy)
		return
	var hint:Label = panel.label_for("The Guide records discoveries starting at Level 2. Each entry shows when it first appears.")
	body.add_child(hint)
	for i in rows.size():
		var row:Dictionary = rows[i]
		if row.category!=CATEGORIES[category]: continue
		var found := known.has(row.key)
		var button:Button = panel.action(("   "+row.name if found else "   ???     ·     From L"+str(int(row.first_level))),panel.show_page.bind(11+i))
		button.disabled = not found
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.set_meta(&"owns_font_scale", true)
		button.add_theme_font_size_override("font_size",roundi(panel.font*scale))
		body.add_child(button)

func _preview(panel,body:Control,path:String) -> void:
	# A still composition keeps reduced motion enabled even during page turns.
	var picture := SubViewportContainer.new()
	picture.stretch = true
	picture.custom_minimum_size.y = panel.touch*3.1
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(picture)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.gui_disable_input = true
	picture.add_child(view)
	var pivot := Node3D.new()
	view.add_child(pivot)
	var model:Node3D = panel.dock.world.model(load(path),pivot,1.0)
	model.name = "GuideSpecimen"
	for animation in model.find_children("*","AnimationPlayer",true,false): animation.stop()
	# Frame the specimen in the guide's own viewport. Project each mesh
	# into the viewing basis so even a long wolf or conveyor fits in portrait.
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	camera.look_at_from_position(Vector3(3,2,4),Vector3.ZERO)
	var inverse := camera.basis.inverse()
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh or not mesh.is_visible_in_tree(): continue
		var local := Transform3D(inverse,Vector3.ZERO) * mesh.global_transform * mesh.get_aabb()
		bounds = local if first else bounds.merge(local)
		first = false
	camera.position = camera.basis * (bounds.get_center() + Vector3.BACK * (bounds.size.z + 2.0))
	var light := DirectionalLight3D.new()
	view.add_child(light)
	light.rotation_degrees = Vector3(-50,30,0)
	var frame := func():
		var aspect := picture.size.aspect() if picture.size.y > 0 and picture.size.x > 0 else 1.0
		camera.size = maxf(0.1,maxf(bounds.size.y,bounds.size.x / aspect) * 1.15)
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
	picture.resized.connect(frame)
	frame.call()
