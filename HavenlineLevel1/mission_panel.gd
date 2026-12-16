extends PopupPanel
const Book = preload("res://mission_book.gd")
const TABS := ["Chronicle","Works Sets","Renown","Achievements","Weekly Challenges"]
var book: Book
var body := VBoxContainer.new()
var scroll := ScrollContainer.new()
var buttons: Array[Button] = []
var owned: Array
var inventory
var summary := Label.new()
const TYPE = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")

func open(host: Node, source) -> void:
	inventory = source
	host.add_child(self)
	popup_hide.connect(queue_free)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("#122839")
	paper.set_content_margin_all(20)
	paper.set_corner_radius_all(16)
	add_theme_stylebox_override("panel",paper)
	var box := VBoxContainer.new()
	box.theme = Theme.new()
	box.theme.default_font = TYPE
	box.theme.default_font_size = 24
	box.add_theme_constant_override("separation",12)
	add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(summary)
	var close := Button.new()
	close.text = "  Close  "
	close.custom_minimum_size.y = 60
	close.pressed.connect(hide)
	header.add_child(close)
	var tabs := HFlowContainer.new()
	box.add_child(tabs)
	for i in TABS.size():
		var button := Button.new()
		button.text = "  " + TABS[i] + "  "
		button.custom_minimum_size.y = 60
		button.pressed.connect(show_page.bind(i))
		tabs.add_child(button)
		buttons.append(button)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",9)
	scroll.add_child(body)
	popup_centered_ratio(0.9)
	show_page(0)

func line(copy: String, heading := false) -> void:
	var label := Label.new()
	label.text = copy
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",30 if heading else 24)
	label.add_theme_color_override("font_color",Color("#ffd58a") if heading else Color("#f2f4fa"))
	body.add_child(label)

func entry(key: String, title: String, rows: Array, value := -1, total := 0) -> void:
	var status := "Claimed" if key in book.state.claims else "Open"
	if key.begins_with("level/") and key not in book.state.claims:
		var id := key.get_slice("/",1)
		if book.historical(int(id)): status = "Previously completed"
		elif id in book.pending: status = "Pending sync"
	line(title+"   ·   "+status,true)
	if value >= 0:
		var bar := ProgressBar.new()
		bar.max_value = total
		bar.value = value
		bar.custom_minimum_size.y = 10
		bar.show_percentage = false
		body.add_child(bar)
		line("%d / %d" % [mini(value,total),total])
	var labels := PackedStringArray()
	for r in rows:
		var prefix: String = {"journal":"Journal page · ", "title":"Title · ",
			"profile_badge":"Badge · ", "pet":"Pet · ", "decor":"Decor · ",
			"cosmetic":"Cosmetic · "}.get(r.kind,"")
		labels.append(prefix + ("%d " % r.qty if r.qty > 1 else "") + r.label)
	line("   ·   ".join(labels))
	if key in book.state.claims:
		for r in rows:
			if r.has("detail"): line(r.detail)
	body.add_child(HSeparator.new())

func show_page(index: int) -> void:
	book = inventory.mission_book()
	owned = inventory.build_order
	summary.text = "WORLD 1    /    %d Renown    ·    %d Gems" % [book.balance("renown"),book.gem_balance()]
	for i in buttons.size():
		buttons[i].modulate = Color("#ffca76") if i == index else Color.WHITE
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0
	var d := Book.catalog
	match index:
		0:
			var start := 1
			for chapter in d.chapters:
				line(chapter.name.to_upper(),true)
				for i in range(start,int(chapter.end)+1):
					var row: Dictionary = d.levels[str(i)]
					if row.status != "approved":
						line("L%d   %s   ·   Pending review" % [i,row.goal])
						continue
					var chest := book.chapter_end(i)
					var rows := book.level_rewards(i)
					entry("level/"+str(i),"L%d   %s\n%s" % [i,row.goal,"Chapter Chest" if chest else "Level Cache"],rows)
				start = int(chapter.end)+1
		1:
			line("Start with one segment. Finish a work to add a segment and earn %d Renown." % d.renown.pad)
			for id in d.sets:
				var group: Dictionary = d.sets[id]
				var filled := int(d.initial_segments)
				for pad in group.pads: filled += int(pad in book.state.pads)
				entry("set/"+id,"L"+id+"   "+group.name,group.rewards,filled,group.pads.size()+int(d.initial_segments))
		2:
			line("%d Renown   ·   %d per work   ·   %d per level   ·   %d per chapter" % [
				book.balance("renown"),d.renown.pad,d.renown.level,d.renown.chapter],true)
			for i in d.nodes.size():
				var node: Dictionary = d.nodes[i]
				entry("node/"+str(i+1),"Node "+str(i+1),node.rewards,book.balance("renown"),node.at)
		3:
			for event in d.firsts:
				var first: Dictionary = d.firsts[event]
				entry("first/"+event,first.name,first.rewards)
			for event in d.ladders:
				var ladder: Dictionary = d.ladders[event]
				line(ladder.objective,true)
				for i in ladder.steps.size():
					entry(event+"/"+str(i+1),ladder.name+" "+str(i+1),Book.tier_rows(ladder.name,i),book.count(event),ladder.steps[i])
		4:
			if not book.unlocked():
				line("Opens after Level %d is confirmed." % d.weekly.unlock)
				return
			if book.state.weeks >= d.weekly.weeks:
				line("All weekly caches claimed.")
				return
			var cards := book.weekly_cards(owned)
			if cards.is_empty():
				line("Complete the camp works to unlock available cards.")
				return
			line("Complete all three this week   ·   %d / %d caches earned" % [book.state.weeks,d.weekly.weeks])
			for card in cards: entry(book.week()+card.event,card.label,d.weekly.rewards)
			entry(book.week()+"cache","Weekly Cache",d.weekly.cache)
