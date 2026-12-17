extends PopupPanel
const Book = preload("res://mission_book.gd")
const TABS := ["Chronicle","Works Sets","Renown","Achievements","Weekly Challenges"]
var book: Book
var body := VBoxContainer.new()
var scroll := ScrollContainer.new()
var buttons: Array[Button] = []
var owned: Array
var inventory
var summary: Label
const TYPE = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")

const Aurora = preload("res://field_aurora.gd")
var colors: Dictionary
var touch: float
var font: int
var gap: int

func action(title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(touch, touch)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	Aurora.button(button, colors)
	return button

func open(host: Node, source) -> void:
	inventory = source
	host.add_child(self)
	popup_hide.connect(queue_free)
	colors = host.colors
	var safe: Rect2 = host.hud._safe_rect()
	touch = host.hud.min_touch_canvas()
	font = maxi(22, roundi(touch * 0.30))
	gap = roundi(font * 0.42)
	var paper := Aurora.face(colors.solid, colors.edge)
	paper.set_content_margin_all(gap * 1.5)
	add_theme_stylebox_override("panel",paper)
	var box := VBoxContainer.new()
	box.theme = Theme.new()
	box.theme.default_font = TYPE
	box.theme.default_font_size = font
	box.add_theme_constant_override("separation",gap)
	add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var title := label_for("World 1   /   Missions", true)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.add_child(title)
	summary = label_for("")
	summary.autowrap_mode = TextServer.AUTOWRAP_OFF
	summary.add_theme_font_size_override("font_size", mini(font, floori(safe.size.x / 29.0)))
	heading.add_child(summary)
	var close := action("Close", hide)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	header.add_child(close)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation",gap)
	box.add_child(tabs)
	var compact := safe.size.x < font * 46
	var names := ["Chronicle","Works","Renown","Awards","Weekly"] if compact else TABS
	for i in TABS.size():
		var button := action(names[i], show_page.bind(i))
		if compact: button.add_theme_font_size_override("font_size", mini(font, floori(safe.size.x / 27.0)))
		button.accessibility_name = TABS[i]
		tabs.add_child(button)
		buttons.append(button)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	box.add_child(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",gap)
	scroll.add_child(body)
	show_page(0)
	popup(Rect2i(safe.grow(-gap)))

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
	var ladder: Dictionary = Book.catalog.ladders.get(key.get_slice("/",0), {})
	if not ladder.is_empty() and ladder.name in Book.catalog.reserved_ladders:
		status = "Later"
	if key.begins_with("level/") and key not in book.state.claims:
		var id := key.get_slice("/",1)
		if book.historical(int(id)): status = "Previously completed"
		elif id in book.pending: status = "Pending sync"
	var card := PanelContainer.new()
	var frame := Aurora.face(colors.surface, colors.edge)
	frame.set_content_margin_all(gap * 1.3)
	card.add_theme_stylebox_override("panel", frame)
	body.add_child(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", gap / 2)
	card.add_child(content)
	var row := HBoxContainer.new()
	content.add_child(row)
	var name_label := label_for(title, true)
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


func show_page(index: int) -> void:
	book = inventory.mission_book()
	owned = inventory.build_order
	var totals := PackedStringArray()
	for minutes in Book.catalog.token_minutes:
		totals.append("%dm × %d" % [minutes,book.skip_token_balance(minutes)])
	summary.text = "%d Renown   ·   %d Gems\nTokens   %s" % [
		book.balance("renown"),book.gem_balance(),"  ·  ".join(totals)]
	for i in buttons.size():
		Aurora.button(buttons[i], colors, i == index)
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0
	var d := Book.catalog
	match index:
		0:
			var start := 1
			for chapter in d.chapters:
				if d.levels[str(start)].status != "approved":
					line("%s   ·   Levels %d–%d" % [chapter.name,start,chapter.end],true)
					start = int(chapter.end)+1
					continue
				line(chapter.name.to_upper(),true)
				for i in range(start,int(chapter.end)+1):
					var row: Dictionary = d.levels[str(i)]
					if row.status != "approved":
						continue
					var chest := book.chapter_end(i)
					var rows := book.level_rewards(i)
					entry("level/"+str(i),"L%d   %s\n%s" % [i,row.goal,"Chapter Chest" if chest else "Level Cache"],rows)
				start = int(chapter.end)+1
		1:
			line("Works Sets",true)
			line("Start with one segment. Finish a work to add a segment and earn %d Renown." % d.renown.pad)
			for id in d.sets:
				var group: Dictionary = d.sets[id]
				var filled := int(d.initial_segments)
				for pad in group.pads: filled += int(pad in book.state.pads)
				entry("set/"+id,"L"+id+"   "+group.name,group.rewards,filled,group.pads.size()+int(d.initial_segments))
		2:
			line("Renown   ·   +%d per work   ·   +%d per level   ·   +%d per chapter" % [
				d.renown.pad,d.renown.level,d.renown.chapter])
			for i in d.nodes.size():
				var node: Dictionary = d.nodes[i]
				entry("node/"+str(i+1),"Node "+str(i+1),node.rewards,book.balance("renown"),node.at)
		3:
			line("Achievements   ·   Firsts", true)
			for event in d.firsts:
				var first: Dictionary = d.firsts[event]
				entry("first/"+event,first.name,first.rewards)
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
			line("Weekly Challenges   ·   %d / %d Gem caches earned" % [book.state.weeks,d.weekly.weeks],true)
			entry(book.week()+"cache","Weekly Cache   ·   Complete all three",book.weekly_cache())
			for card in cards: entry(book.week()+card.event,card.label,d.weekly.rewards)
