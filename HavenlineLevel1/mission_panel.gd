extends PopupPanel
## The menu owns its cameras and never changes the field camera or the reward ledger.
const Book = preload("res://mission_book.gd")
const Objective = preload("res://mission_objective.gd")
const Preview = preload("res://mission_preview.gd")
const Aurora = preload("res://field_aurora.gd")
const TYPE = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
const TABS := ["Chronicle","Works Sets","Renown","Achievements","Weekly Challenges"]
const CAMP := 5
const CACHE := 6
const CHAPTERS := 7
var book: Book
var body: VBoxContainer
var scroll: ScrollContainer
var buttons: Array[Button] = []
var owned: Array
var inventory
var dock
var colors: Dictionary
var touch: float
var font: int
var gap: int
var selected: int
var works_level := 0

func late_sets(level: int) -> void:
	works_level = clampi(level,11,50)
	show_page(1)

var page := 0
var preview := Preview.new()
var map := SubViewport.new()
var map_camera := Camera3D.new()
var layer := Control.new()
var safe := Rect2()
var compact := false
var unit := 1.0
var objective: Dictionary

func open(host: Node, source) -> void:
	dock = host
	colors = host.colors
	inventory = source
	selected = clampi(int(source.settlement.level),1,int(Book.catalog.chapters[0].end))
	host.add_child(self)
	popup_hide.connect(queue_free)
	var paper := Aurora.face(colors.solid,colors.solid,0)
	paper.set_content_margin_all(0)
	paper.set_border_width_all(0)
	add_theme_stylebox_override("panel",paper)
	layer.theme = Theme.new()
	layer.theme.default_font = TYPE
	add_child(layer)
	layer.add_child(preview)
	preview.install(host.world)
	map.render_target_update_mode = SubViewport.UPDATE_DISABLED
	map.gui_disable_input = true
	map.world_3d = host.world.get_world_3d()
	layer.add_child(map)
	map.add_child(map_camera)
	popup(Rect2i(host.hud.get_viewport_rect()))
	host.hud.get_viewport().size_changed.connect(_resize,CONNECT_DEFERRED)
	_resize()

func _resize() -> void:
	if not visible: return
	var bounds: Rect2 = dock.hud.get_viewport_rect()
	# Match the Camp overview backing surface under fractional canvas stretch.
	size = Vector2i(bounds.size.ceil()) + Vector2i.ONE
	position = Vector2i.ZERO
	safe = dock.hud.dock_pane(dock.hud._safe_rect())
	touch = ceilf(dock.hud.min_touch_canvas())
	compact = safe.size.aspect() < 1.46
	unit = minf(safe.size.x/440.0,safe.size.y/460.0) if compact else minf(safe.size.x/900.0,safe.size.y/425.0)
	font = roundi(17*unit)
	gap = roundi(9*unit)
	layer.theme.default_font_size = font
	show_page(page)

func show_page(index: int) -> void:
	page = index
	# Read-only projection: do not initialize empty save keys just by opening a preview.
	var accounts: Dictionary = inventory.world_state.get("missions",{}).duplicate()
	book = Book.new({"missions":accounts,"pending_level_rewards":inventory.world_state.get("pending_level_rewards",{})},"local",int(inventory.settlement.level))
	owned = inventory.build_order
	objective = Objective.current(inventory)
	for child in layer.get_children():
		if child is Control:
			layer.remove_child(child)
			child.queue_free()
	preview.render_target_update_mode = SubViewport.UPDATE_DISABLED
	map.render_target_update_mode = SubViewport.UPDATE_DISABLED
	buttons.clear()
	if index >= 8:
		load("res://field_guide/field_guide_panel.gd").new().render(self,index-8)
		return
	if index == CAMP:
		_camp()
	elif index == CACHE or index == 0:
		_story(index == CACHE)
	else:
		_journal(index)

func _place(control: Control, rect: Rect2) -> void:
	layer.add_child(control)
	control.position = rect.position.round()
	control.size = rect.size.round()

func _picture(view: SubViewport, area: Rect2) -> void:
	var picture := TextureRect.new()
	picture.texture = view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(picture,area)

func _veil(area: Rect2, shades: PackedColorArray, stops: PackedFloat32Array, vertical := false) -> void:
	var fill := GradientTexture2D.new()
	fill.gradient = Gradient.new()
	fill.gradient.colors = shades
	fill.gradient.offsets = stops
	fill.width = 1 if vertical else 256
	fill.height = 256 if vertical else 1
	fill.fill_to = Vector2.DOWN if vertical else Vector2.RIGHT
	var veil := TextureRect.new()
	veil.texture = fill
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(veil,area)

func _text(copy: String, points: float, ink: Color = colors.ink) -> Label:
	var label := Label.new()
	label.text = copy
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",roundi(points*unit))
	label.add_theme_color_override("font_color",ink)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func action(title: String, callback: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2.ONE*touch
	button.pressed.connect(callback)
	Aurora.button(button, colors, primary)
	return button

func _nav(labels: Array, pages: Array, active: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",gap)
	if not compact:
		var heading := _text("Missions   ",24)
		heading.autowrap_mode = TextServer.AUTOWRAP_OFF
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(heading)
	for i in labels.size():
		var target := int(pages[i])
		var button := action(labels[i],show_page.bind(target),target == active)
		button.add_theme_font_size_override("font_size",roundi((15 if compact else 18)*unit))
		if compact: button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	if not compact: row.add_spacer(false)
	row.add_child(action("Close",hide))
	_place(row,Rect2(safe.position+Vector2(gap,gap),Vector2(safe.size.x-2*gap,touch)))

func _select_level(level: int) -> void:
	selected = clampi(level,1,int(Book.catalog.chapters[0].end))
	show_page(0)

func _status() -> String:
	var id := str(selected)
	if "level/"+id in book.state.claims: return "Claimed"
	if id in book.pending: return "Pending sync"
	if selected < book.current_level: return "Completed"
	return "Preview" if selected > book.current_level else "In progress"

func _story(cache: bool) -> void:
	var area := Rect2(Vector2.ZERO,Vector2(size))
	var frame := area
	if compact:
		var top := safe.position.y+touch+gap
		frame = Rect2(0,top,size.x,minf(size.x*0.49,safe.size.y*(0.44 if cache else 0.365)))
	preview.present(selected,cache,frame.size.aspect())
	_picture(preview,frame)
	if compact:
		_veil(frame,[colors.solid,Color(colors.solid,0),Color(colors.solid,0),colors.solid],[0,0.12,0.78,1],true)
	else:
		_veil(area,[Color(colors.solid,0.99),Color(colors.solid,0.91),Color(colors.solid,0.79),Color(colors.solid,0)],[0,0.25,0.48,0.64])
		_veil(area,[Color(colors.solid,0.69),Color(colors.solid,0),Color(colors.solid,0),Color(colors.solid,0.99)],[0,0.22,0.73,1],true)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",roundi(6*unit))
	var row: Dictionary = Book.catalog.levels[str(selected)]
	var title: String = row.goal
	var state := _status()
	var current := selected == book.current_level
	var chest := book.chapter_end(selected)
	var section := "Chapter Chest" if chest else "Level Cache"
	var cue := "FIRST HEARTH" if not cache else section.to_upper()
	box.add_child(_text("%s    /    LEVEL %d    ·    %s" % [cue,selected,state],15,colors.accent))
	var detail := ""
	if cache:
		var prizes := PackedStringArray()
		match selected:
			3: title = "Guardian dog"
			7: title = "Owl"
			_: title = section
		for r in book.level_rewards(selected):
			if r.kind == "pet": continue
			var prefix := "Title · " if r.kind == "title" else ""
			if r.kind == "renown": prefix = "+"
			prizes.append(prefix+("%d\u00a0" % r.qty if r.qty>1 else "")+r.label)
		detail = "   ·   ".join(prizes)
		if selected in [3,7] and state in ["In progress","Preview"]:
			detail = "Complete “%s” to welcome your companion.\n" % row.goal + detail
	else:
		if current: detail = ("Finish the " + objective.title.to_lower() + ".") if objective.last else objective.title
		if selected == 3 and state in ["In progress","Preview"]:
			detail += ("\n" if current else "")+"A guardian dog will join your camp."
		elif not current: detail = "Chapter Chest" if chest else "Level Cache"
	var title_size := 51 if title.length() < 23 else 33
	box.add_child(_text(title,mini(32,title_size) if compact else title_size))
	box.add_child(_text(detail,16 if compact else 20,colors.muted))
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation",gap)
	if current:
		controls.add_child(action("View remaining work" if cache else "Find the work",show_page.bind(CAMP),true))
	elif cache:
		controls.add_child(action("Current level",_select_level.bind(book.current_level),true))
	if not cache:
		controls.add_child(action("Preview chest" if chest else "Preview cache",show_page.bind(CACHE),not current))
	else:
		controls.add_child(action("Chronicle",show_page.bind(0)))
	box.add_child(controls)
	var bottom := safe.end.y-gap if cache else safe.end.y-touch-2*gap
	var y := safe.position.y+touch+2*gap
	if compact: y = maxf(y,minf(frame.end.y,bottom-touch-118*unit))
	var width := safe.size.x-4*gap if compact else safe.size.x*0.475
	# Compact and large-text windows can scroll the copy without losing navigation.
	var pane := ScrollContainer.new()
	pane.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pane.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.add_child(box)
	_place(pane,Rect2(safe.position.x+2*gap,y,width,bottom-y))
	if not cache: _rail()
	_nav(["Chronicle","Camp","Cache" if compact else section,"More"],[0,CAMP,CACHE,1],page)

func _rail() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",roundi(5*unit))
	var offset := 0.0
	if not compact and safe.size.x > 11*touch + 145*unit:
		offset = 132*unit
		var chapter := action("CHAPTER  01\nFirst Hearth",show_page.bind(CHAPTERS))
		chapter.add_theme_font_size_override("font_size",roundi(16*unit))
		_place(chapter,Rect2(safe.position.x+gap,safe.end.y-gap-touch,offset-gap,touch))
	var line := ColorRect.new()
	line.color = colors.track
	_place(line,Rect2(safe.position.x+2*gap+offset,safe.end.y-gap-touch*0.5,safe.size.x-4*gap-offset,3*unit))
	var rail := ScrollContainer.new()
	rail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail.add_child(row)
	var chosen: Button
	for i in range(1,int(Book.catalog.chapters[0].end)+1):
		var active := selected == i
		var past := i < book.current_level
		var button := action(str(i),_select_level.bind(i),active)
		button.accessibility_name = "Level %d · %s" % [i,Book.catalog.levels[str(i)].goal]
		var circle := Aurora.face(Aurora.BUILD if active else (colors.track if past else colors.surface),
			Aurora.BUILD if active else (colors.accent if past else colors.edge),ceili(touch/2))
		circle.set_content_margin_all(0)
		circle.set_border_width_all(roundi(2*unit))
		button.add_theme_stylebox_override("normal",circle)
		if active: chosen = button
		if i>1: row.add_spacer(false)
		row.add_child(button)
	_place(rail,Rect2(safe.position.x+gap+offset,safe.end.y-gap-touch,safe.size.x-gap*2-offset,touch))
	rail.ensure_control_visible.call_deferred(chosen)

func _guide() -> void:
	# Recheck on tap. A crew delivery can have completed the selected order.
	var latest := Objective.current(inventory)
	if latest.id != objective.id:
		show_page(CAMP)
		return
	hide()
	if not latest.id.is_empty():
		dock.choose(latest.id)
		dock.tracking_name = latest.title

func _camp() -> void:
	# Snapshot the real field, including moved stations. This camera belongs only
	# to the map viewport and is never made current in the gameplay viewport.
	selected = clampi(book.current_level,1,int(Book.catalog.chapters[0].end))
	var field = dock.world
	var pad: Node3D = field.carry.receivers.get(objective.id)
	var site := pad.global_position if is_instance_valid(pad) else Vector3.ZERO
	var area := Rect2(Vector2.ZERO,Vector2(size))
	map.size = Vector2i(roundi(600*area.size.aspect()),600)
	map_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	map_camera.size = 12 if not compact else 17
	map_camera.position = site+Vector3(3,21,18)
	map_camera.look_at(site)
	map.render_target_update_mode = SubViewport.UPDATE_ONCE
	_picture(map,area)
	_veil(area,[Color(colors.solid,0.86),Color(colors.solid,0.29),Color(colors.solid,0.41)],[0,0.34,1],true)
	var at := map_camera.unproject_position(site)*area.size/Vector2(map.size)
	var pin := action(("Last work\n" if objective.last else "") + objective.title,_guide,true)
	pin.add_theme_font_size_override("font_size",roundi(16*unit))
	var pin_width := minf(175*unit,safe.size.x-4*gap)
	pin.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var stem := ColorRect.new()
	stem.color = colors.accent
	_place(stem,Rect2(at.x-unit,at.y-20*unit,2*unit,20*unit))
	_place(pin,Rect2(at.x-pin_width*0.5,at.y-20*unit-touch,pin_width,touch))
	var id := str(selected)
	var label := "Works Sets"
	if id in Book.catalog.sets:
		var group: Dictionary = Book.catalog.sets[id]
		label = "%s\n%d / %d" % [group.name,Objective.segments(group,inventory,book),group.pads.size()+int(Book.catalog.initial_segments)]
	var shortcut_width := safe.size.x*(0.38 if compact else 0.19)
	var side_y := at.y+gap
	var works := action(label,show_page.bind(1))
	works.add_theme_font_size_override("font_size",roundi(15*unit))
	works.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(works,Rect2(safe.position.x+gap,side_y,shortcut_width,touch))
	var caption := "Preview chest" if book.chapter_end(selected) else "Preview cache"
	if selected == 3: caption += "\nGuardian dog"
	if selected == 7: caption += "\nOwl"
	var prize := action(caption,show_page.bind(CACHE))
	prize.add_theme_font_size_override("font_size",roundi(15*unit))
	_place(prize,Rect2(safe.end.x-gap-shortcut_width,side_y,shortcut_width,touch))
	var sheet := Panel.new()
	var skin := Aurora.face(colors.surface,colors.edge,roundi(19*unit))
	skin.set_content_margin_all(gap)
	sheet.add_theme_stylebox_override("panel",skin)
	var height := touch+4*gap
	var rect := Rect2(safe.position.x+gap,safe.end.y-height-gap,safe.size.x-gap*2,height)
	_place(sheet,rect)
	var bill := Objective.bill_text(objective.bill)
	var guide := action("Guide me" if not objective.id.is_empty() else "Return",_guide,true)
	var guide_width := maxf(touch,104*unit)
	_place(guide,Rect2(rect.end.x-guide_width-2*gap,rect.position.y+2*gap,guide_width,touch))
	var copy := VBoxContainer.new()
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_child(_text("LEVEL %d    /    %s" % [book.current_level,objective.title],16,colors.accent))
	if not bill.is_empty():
		copy.add_child(_text("Still needed   ·   "+bill,15 if compact else 19,colors.ink))
	var info := ScrollContainer.new()
	info.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(copy)
	_place(info,Rect2(rect.position+Vector2(2*gap,gap),Vector2(rect.size.x-guide_width-6*gap,height-2*gap)))
	_nav(["Chronicle","Camp","Cache","More"],[0,CAMP,CACHE,1],page)

func _journal(index: int) -> void:
	# Keep the illustration inside the solid Aurora frame. A translucent
	# preview at the physical edge used to expose the world on cover screens.
	var area := Rect2(Vector2.ZERO, Vector2(size)).grow(-gap)
	preview.present(selected,false,area.size.aspect())
	preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	_picture(preview,area)
	_veil(area,[Color(colors.solid,0.91),Color(colors.solid,0.67),Color(colors.solid,0.96)],[0,0.42,1],true)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",gap)
	_place(box,safe.grow(-gap))
	var header := HBoxContainer.new()
	box.add_child(header)
	var totals := PackedStringArray()
	for minutes in Book.catalog.token_minutes:
		totals.append("%dm × %d" % [minutes,book.skip_token_balance(minutes)])
	var summary := _text("%d Renown   ·   %d Gems\nTokens   %s" % [
		book.balance("renown"),book.gem_balance(),"  ·  ".join(totals)],14 if compact else 17)
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(summary)
	header.add_child(action("Close",hide))
	var tabs := HBoxContainer.new()
	box.add_child(tabs)
	var names := ["Chronicle","Works","Renown","Awards","Weekly"] if compact else TABS
	for i in TABS.size():
		var button := action(names[i],show_page.bind(i),i==index)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.accessibility_name = TABS[i]
		if compact: button.add_theme_font_size_override("font_size",roundi(14*unit))
		tabs.add_child(button)
		buttons.append(button)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	box.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",gap)
	scroll.add_child(body)
	var d := Book.catalog
	match index:
		CHAPTERS:
			line("World 1",true)
			var start := 1
			for chapter in d.chapters:
				line("%s   ·   Levels %d–%d" % [chapter.name,start,chapter.end],true)
				start = int(chapter.end)+1
		1:
			line("Works Sets",true)
			line("Start with one segment. Finish a work to add a segment and earn %d Renown." % d.renown.pad)
			if works_level == 0: works_level = clampi(book.current_level,11,50)
			if book.current_level >= 11: load("res://campaign/milestones.gd").sets_page(self,works_level)
			line("First Hearth",true)
			for id in d.sets:
				var group: Dictionary = d.sets[id]
				var filled := Objective.segments(group,inventory,book)
				entry("set/"+id,"L"+id+"   "+group.name,group.rewards,filled,group.pads.size()+int(d.initial_segments))
			body.add_child(action("World 1 chapters",show_page.bind(CHAPTERS)))
		2:
			line("Renown   ·   +%d per work   ·   +%d per level   ·   +%d per chapter" % [
				d.renown.pad,d.renown.level,d.renown.chapter])
			for i in d.nodes.size():
				var node: Dictionary = d.nodes[i]
				entry("node/"+str(i+1),"Node "+str(i+1),node.rewards,book.balance("renown"),node.at)
		3:
			body.add_child(action("Field Guide",show_page.bind(8),true))
			line("Achievements   ·   Firsts", true)
			for event in d.firsts:
				var first: Dictionary = d.firsts[event]
				entry("first/"+event,first.name,first.rewards)
			if book.current_level >= 2:
				var late = load("res://campaign/milestones.gd")
				for key in late.data.firsts:
					var row: Dictionary = late.data.firsts[key]
					entry("first/"+key,"L%d   %s" % [row.min_level,row.name],late.first_rewards(key))
			for event in d.ladders:
				var ladder: Dictionary = d.ladders[event]
				line("%s   ·   From L%d" % [ladder.objective,ladder.min_level],true)
				for i in ladder.steps.size():
					entry(event+"/"+str(i+1),ladder.name+" "+str(i+1),Book.tier_rows(ladder,i),book.count(event),ladder.steps[i])
		4:
			if not book.unlocked():
				line("Opens after Level %d is confirmed." % d.weekly.unlock)
				return
			var cards := book.weekly_cards(owned)
			if cards.is_empty():
				line("Complete the camp works to unlock available cards.")
				return
			line("Weekly Challenges   ·   %d / %d Gem caches earned" % [mini(book.state.weeks,d.weekly.weeks),d.weekly.weeks],true)
			entry(book.week()+"cache","Weekly Cache   ·   Complete all three",book.weekly_cache())
			for card in cards: entry(book.week()+card.event,card.label,d.weekly.rewards)

func label_for(copy: String, heading := false) -> Label:
	var label := Label.new()
	label.text = copy
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",roundi(font * 1.18) if heading else font)
	label.add_theme_color_override("font_color",colors.ink if heading else colors.muted)
	return label

func line(copy: String, heading := false) -> void:
	body.add_child(label_for(copy, heading))

func entry(key: String, title: String, rows: Array, value := -1, total := 0) -> void:
	var status := "Claimed" if key in book.state.claims else "Open"
	if key.begins_with("set/") and value == total and status == "Open":
		status = "Previously completed"
	var ladder: Dictionary = Book.catalog.ladders.get(key.get_slice("/",0), {})
	if not ladder.is_empty() and ladder.name in Book.catalog.reserved_ladders:
		if key.ends_with("/5"): status = "Reserved"
	var card := PanelContainer.new()
	var frame := Aurora.face(colors.panel,colors.edge,roundi(14*unit))
	frame.set_content_margin_all(gap * 1.3)
	card.add_theme_stylebox_override("panel", frame)
	body.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", gap / 2)
	card.add_child(content)
	var row := HBoxContainer.new()
	content.add_child(row)
	var name_label := label_for(title, true)
	name_label.add_theme_color_override("font_color",colors.accent)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var badge := label_for(status)
	badge.autowrap_mode = TextServer.AUTOWRAP_OFF
	badge.add_theme_color_override("font_color",colors.accent)
	row.add_child(badge)
	if value >= 0:
		var bar := ProgressBar.new()
		bar.max_value = total
		bar.value = value
		bar.custom_minimum_size.y = 10
		bar.show_percentage = false
		bar.add_theme_stylebox_override("background", Aurora.face(colors.track,colors.track,5))
		bar.add_theme_stylebox_override("fill", Aurora.face(colors.health,colors.health,5))
		content.add_child(bar)
		badge.text = "%d / %d   ·   %s" % [mini(value,total),total,status]
	var labels := PackedStringArray()
	for r in rows:
		var prefix: String = {"journal":"Journal page · ", "title":"Title · ",
			"profile_badge":"Badge · ", "pet":"Pet · ", "decor":"Decor · ",
			"cosmetic":"Cosmetic · "}.get(r.kind,"")
		if key.begins_with("node/") and r.kind in ["decor","cosmetic"]: prefix = ""
		labels.append(prefix + ("%d\u00a0" % r.qty if r.qty > 1 else "") + r.label)
	content.add_child(label_for("   ·   ".join(labels)))
	if key in book.state.claims:
		for r in rows:
			if r.has("detail"): content.add_child(label_for(r.detail))
