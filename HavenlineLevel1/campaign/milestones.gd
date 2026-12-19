extends RefCounted
## Extra chapters use the ordinary account claim ledger and the original pad ids.
static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign/works.json"))

static func groups(level: int) -> Array:
	var result := []
	var row: Dictionary = data.sets.get(str(level), {})
	if row.is_empty(): return result
	var width := int(data.width)
	for index in row.names.size():
		var pads := []
		for offset in width:
			pads.append("L%d_project_%d" % [level, index*width+offset+1])
		var key := "set/%d/%d" % [level,index+1]
		var title: String = row.names[index]
		var rewards := [{"kind":"renown","qty":int(data.renown),"label":"Renown"},
			{"kind":"journal","qty":1,"label":title,"detail":row.note}]
		# Number early sets continuously. Levels 11–20 contribute 20 sets.
		var sequence := (level-11)*2 if level <= 20 else 20+(level-21)*3
		if level >= data.every_set_from or (sequence+index+1)%2 == 0:
			rewards.append({"kind":"skip_token","minutes":int(data.token_minutes),
				"qty":1,"label":"%d-min token" % data.token_minutes})
		result.append({"key":key, "name":title, "pads":pads, "rewards":rewards})
	return result

static func first_rewards(event: String) -> Array:
	return [{"kind":"journal","qty":1,"label":data.firsts[event].name},
		{"kind":"renown","qty":int(data.renown),"label":"Renown"}]

static func first(book, event: String) -> void:
	var row: Dictionary = data.firsts.get(event,{})
	if not row.is_empty() and book.current_level >= row.min_level:
		book._award("first/"+event, first_rewards(event))

static func pad(book, id: String) -> void:
	first(book, id)
	if not "_project_" in id: return
	for group in groups(book.current_level):
		if id in group.pads and book.state.pads.has_all(group.pads):
			book._award(group.key,group.rewards)

## Only completed handoffs, claimed territory and genuine daily goals enter here.
## The four signature tiers still have their eight Gems held in reserve.
static func progress(inventory, event: String) -> void:
	if not inventory.campaign: return
	var book = inventory.mission_book()
	var ladder: Dictionary = book.catalog.ladders[event]
	if book.current_level < ladder.min_level: return
	var total: int = book.count(event)+1
	book.state.counts[event] = total
	for index in ladder.steps.size()-1:
		if total == int(ladder.steps[index]):
			book._award(event+"/"+str(index+1),book.tier_rows(ladder,index))

static func sets_page(panel, level: int) -> void:
	var bar := HBoxContainer.new()
	var left: Button = panel.action("Previous", panel.late_sets.bind(level-1))
	var right: Button = panel.action("Next", panel.late_sets.bind(level+1))
	left.disabled = level == 11
	right.disabled = level == 50
	for control in [left,right]:
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(control)
	panel.body.add_child(bar)
	panel.line("Level %d" % level, true)
	for group in groups(level):
		var total := int(panel.book.catalog.initial_segments)
		var done := total
		for id in group.pads:
			if id in panel.book.state.pads: done += 1
		panel.entry(group.key,group.name,group.rewards,done,total+group.pads.size())
