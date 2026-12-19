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
	var title:Label = panel.label_for("Field Guide  ·  %d / %d"%[known.size(),rows.size()],true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(panel.action("Back",panel.show_page.bind(3 if item.is_empty() else 8+category)))
	head.add_child(panel.action("Close",panel.hide))
	var tabs := HBoxContainer.new()
	box.add_child(tabs)
	var scale := 1.15 if panel.dock.world.access.values.large_ui else 1.0
	for i in CATEGORIES.size():
		var tab:Button = panel.action(CATEGORIES[i],panel.show_page.bind(8+i),category==i)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_theme_font_size_override("font_size",roundi(panel.font*scale*0.91))
		tabs.add_child(tab)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	box.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",panel.gap)
	scroll.add_child(body)
	if not item.is_empty() and known.has(item.key):
		var caption:Label = panel.label_for(item.name+"   ·   From L"+str(int(item.first_level)),true)
		caption.add_theme_font_size_override("font_size",roundi(panel.font*scale*1.2))
		body.add_child(caption)
		if item.model and ResourceLoader.exists(item.model):
			_preview(panel,body,item.model)
		var copy:Label = panel.label_for(item.description)
		copy.add_theme_font_size_override("font_size",roundi(panel.font*scale))
		body.add_child(copy)
		return
	var hint:Label = panel.label_for("Defeat creatures, collect resources and build stations from Level 2.")
	body.add_child(hint)
	for i in rows.size():
		var row:Dictionary = rows[i]
		if row.category!=CATEGORIES[category]: continue
		var found := known.has(row.key)
		var button:Button = panel.action(("   "+row.name if found else "   ???     ·     From L"+str(int(row.first_level))),panel.show_page.bind(11+i))
		button.disabled = not found
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size",roundi(panel.font*scale))
		body.add_child(button)

func _preview(panel,body:Control,path:String) -> void:
	# A still composition keeps reduced motion enabled even during page turns.
	var picture := SubViewportContainer.new()
	picture.stretch = true
	picture.custom_minimum_size.y = panel.touch*2.4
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
	var radius := 0.5
	for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var bounds:AABB = mesh.global_transform * mesh.get_aabb()
		for i in 8: radius = maxf(radius,bounds.get_endpoint(i).distance_to(Vector3.UP*0.5))
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = radius*2.15
	view.add_child(camera)
	camera.look_at_from_position(Vector3(3,2,4)*radius+Vector3.UP*0.5,Vector3.UP*0.5)
	var light := DirectionalLight3D.new()
	view.add_child(light)
	light.rotation_degrees = Vector3(-50,30,0)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	picture.resized.connect(func(): view.render_target_update_mode = SubViewport.UPDATE_ONCE)
