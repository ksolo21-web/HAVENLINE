extends PopupPanel
const Book = preload("res://mission_book.gd")
const TABS := ["Chronicle","Works Sets","Renown","Achievements","Weekly Challenges"]
var book: Book
var body := VBoxContainer.new()
var scroll := ScrollContainer.new()
var select := OptionButton.new()

func open(host: Node, ledger: Book) -> void:
	book = ledger
	host.add_child(self)
	popup_hide.connect(queue_free)
	var box := VBoxContainer.new()
	add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	for tab in TABS: select.add_item(tab)
	select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	select.item_selected.connect(show_page)
	header.add_child(select)
	var close := Button.new()
	close.text = " Close "
	close.pressed.connect(hide)
	header.add_child(close)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	popup_centered_ratio(0.88)
	show_page(0)

func line(copy: String, heading := false) -> void:
	var label := Label.new()
	label.text = copy
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",21 if heading else 17)
	label.add_theme_color_override("font_color",Color("#ffd58a") if heading else Color("#f2f4fa"))
	body.add_child(label)

func entry(key: String, title: String, rows: Array, value := -1, total := 0) -> void:
	var status := "Claimed" if key in book.state.claims else "Open"
	if book.state.claims.get(key) == "legacy": status = "Previously completed"
	line(title+"   ·   "+status,true)
	if value >= 0:
		var bar := ProgressBar.new()
		bar.max_value = total
		bar.value = value
		bar.custom_minimum_size.y = 10
		bar.show_percentage = false
		body.add_child(bar)
		line("%d / %d" % [value,total])
	var labels := PackedStringArray()
	for r in rows: labels.append(("%d × " % r.qty if r.qty > 1 else "") + r.label)
	line("   ·   ".join(labels))
	body.add_child(HSeparator.new())

func show_page(index: int) -> void:
	select.select(index)
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0
	var d := Book.catalog
	match index:
		0:
			var start := 1
			for chapter in d.chapters:
				line(chapter.name,true)
				for i in range(start,int(chapter.end)+1):
					var row: Dictionary = d.levels[str(i)]
					if row.status != "approved":
						line("L%d   %s   ·   Pending review" % [i,row.goal])
						continue
					var chest: bool = i == chapter.end
					var rows: Array = row.grants.duplicate()
					rows.append(book.renown(d.renown.level+(d.renown.chapter if chest else 0)))
					entry("level/"+str(i),"L%d   %s\n%s" % [i,row.goal,"Chapter Chest" if chest else "Level Cache"],rows)
				start = int(chapter.end)+1
		1:
			for id in d.sets:
				var group: Dictionary = d.sets[id]
				var filled := int(d.initial_segments)
				for pad in group.pads: filled += int(pad in book.state.pads)
				entry("set/"+id,"L"+id+"   "+group.name,group.rewards,filled,group.pads.size()+int(d.initial_segments))
		2:
			line("%d Renown" % book.balance("renown"),true)
			for i in d.nodes.size():
				var node: Dictionary = d.nodes[i]
				entry("node/"+str(i+1),"Node "+str(i+1),node.rewards,book.balance("renown"),node.at)
		3:
			for event in d.firsts:
				var first: Dictionary = d.firsts[event]
				entry("first/"+event,first.name,first.rewards)
			for event in d.ladders:
				var ladder: Dictionary = d.ladders[event]
				for i in ladder.steps.size():
					entry(event+"/"+str(i+1),ladder.name+" "+str(i+1),Book.tier_rows(ladder.name,i),book.count(event),ladder.steps[i])
		4:
			if not book.unlocked():
				line("Opens after Level %d is confirmed." % d.weekly.unlock)
				return
			if book.state.weeks >= d.weekly.weeks:
				line("All weekly caches claimed.")
				return
			for card in d.weekly.cards: entry(book.week()+card.event,card.label,d.weekly.rewards)
			entry(book.week()+"cache","Weekly Cache",d.weekly.cache)
