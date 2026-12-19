extends "res://four_screen_probe/probe.gd"
## Adapters drive presentation only. Never submit an account or purchase command.
var dock
var pages := []
var mode := ""
var controls := []
var full := false

func measure(container:Node, prefix:String) -> void:
	var nodes := container.find_children("*","Control",true,false)
	if container is Control: nodes.push_front(container)
	for node:Control in nodes:
		if not node.is_visible_in_tree() or not (node is Label or node is BaseButton or node is ScrollContainer): continue
		var rect := window_rect(node)
		if not rect.has_area(): continue
		var path := prefix
		var parent:Node = node
		var indices := []
		var bg:Color = dock.colors.solid
		var painted := false
		var scrolled := false
		while parent and parent!=container.get_parent():
			indices.push_front(str(parent.get_index()))
			if parent is ScrollContainer and parent!=node: scrolled = true
			if not painted and parent is Control:
				var key := "normal" if parent is BaseButton else "panel"
				if parent.has_theme_stylebox_override(key):
					var skin = parent.get_theme_stylebox(key)
					if skin is StyleBoxFlat:
						bg = bg.blend(skin.bg_color)
						painted = true
			parent = parent.get_parent()
		path += "/"+"/".join(indices)
		var row := {"control":path,"rect":box(rect),"scroll":scrolled,"interactive":node is BaseButton and not node.disabled}
		if node is ScrollContainer:
			var bar:VScrollBar = node.get_v_scroll_bar()
			row.reach = bar.max_value-bar.page
			var previous:int = node.scroll_vertical
			node.scroll_vertical = ceili(bar.max_value)
			row.end = node.scroll_vertical
			node.scroll_vertical = previous
		else:
			var copy:String = node.text if node is Label or node is Button else ""
			var font:Font = node.get_theme_font("font")
			var points := node.get_theme_font_size("font_size")
			var space := node.size
			if node is Button: space -= node.get_theme_stylebox("normal").get_minimum_size()
			var wrap:bool = (node is Label or node is Button) and node.autowrap_mode!=TextServer.AUTOWRAP_OFF
			var flags := TextServer.BREAK_MANDATORY
			if wrap: flags |= TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
			var extent := font.get_multiline_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,space.x if wrap else -1,points,-1,flags)
			var color:Color = node.get_theme_color("font_color")
			row.merge({"text":copy,"need":[extent.x,extent.y],"space":[space.x,space.y],"fg":color.to_html(false),"bg":bg.to_html(false),"px":points*rect.size.y/node.size.y})
		controls.append(row)

func record(key:String,roots:Array) -> void:
	await settle()
	controls = []
	for i in roots.size(): measure(roots[i],str(i))
	var filename := key+"_"+device+"_"+mode+".png"
	var image := capture()
	if not full: image.resize(360,roundi(360.0*image.get_height()/image.get_width()),Image.INTERPOLATE_BILINEAR)
	if image.save_png(output.path_join(filename))!=OK: quit(2)
	pages.append({"screen":device,"mode":mode,"panel":key,"png":filename,"controls":controls})

func inspect_page(item:Dictionary) -> void:
	var key:String = item.name
	match item.kind:
		"dock":
			dock.workshop_kind = item.get("workshop","wood")
			var count:int = field.tutorial.PROMPTS.size() if item.tab=="Tutorial replay" else 1
			for i in count:
				dock.replay_tip = i
				dock.toggle(item.tab)
				var first := true
				while first or dock.list_page!=0:
					first = false
					await record(key+"-%02d-%02d"%[i,dock.list_page],[dock.sheet])
					if not dock.commands.any(func(pair): return pair[1]=="list_next"): break
					dock.choose("list_next")
				dock.dismiss(false)
		"missions":
			dock.choose("Missions")
			var panel = dock.get_child(-1)
			panel.show_page(int(item.page))
			# The first Chronicle frame has no prior visibility sample in a forced render.
			if int(item.page)==0: panel.preview.render_target_update_mode = SubViewport.UPDATE_ONCE
			await record(key,[panel.layer])
			panel.hide()
		"reward":
			var n := int(item.level)
			var text := ""
			if n>0:
				var grants = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/w1_level_complete_grants.json"))
				for reward in grants.levels[str(n)].grants:
					text += str(reward.get("label",reward.kind))+"\n"
			var title := "Camp complete · Level "+str(n)
			if n==0: title = "Rewards will sync when the server is connected."
			if n<0: title = "Couldn’t confirm the camp record."
			hud.present_level_complete(title,text.strip_edges(),"","Retry" if n<0 else "Continue",true,"",n<0)
			await record(key,[hud.level_complete_panel,hud.level_continue,hud.level_continue_offline])
			hud.present_level_complete("","","","",false)
		_: push_error("Missing panel adapter "+key)

func run() -> void:
	RenderingServer.render_loop_enabled = false
	root.gui_embed_subwindows = true
	specs = JSON.parse_string(FileAccess.get_file_as_string("res://four_screen_probe/screens.json"))
	var config:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audit_config.json"))
	output = config.output
	full = config.full
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	hud = field.opening_hud
	dock = hud.camp_dock
	hud.display_metrics = SimulatedDisplay.new()
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	field.persist_requested = false
	field.tutorial.set_process(false)
	if field.persist_blocked: push_error("Fixture rejected")
	# Freeze world rendering between panel captures. UI and menu subviews remain live.
	root.disable_3d = true
	for key in config.cells:
		device = key
		root.size = Vector2i(specs[key].size[0],specs[key].size[1])
		await process_frame
		apply_metrics(key)
		hud.reflow()
		await settle()
		for theme in ["Light","Dark"]:
			mode = theme
			hud.apply_aurora(theme)
			for item in config.panels:
				await inspect_page(item)
			print("Captured ",key," ",theme," ",pages.size())
		var data := FileAccess.open(output.path_join(key+".json"),FileAccess.WRITE)
		data.store_string(JSON.stringify(pages))
		data.close()
		pages.clear()
	field.queue_free()
	await process_frame
	quit()
