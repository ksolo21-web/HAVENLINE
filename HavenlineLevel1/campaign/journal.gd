extends RefCounted
const Records = preload("res://campaign/records.gd")
const Siege = preload("res://campaign/siege.gd")
const Looks = preload("res://campaign/wardrobe.gd")
const Orders = preload("res://levels/world_orders.gd")

var page := "Journal"
var siege := Siege.new()
var beat := 0
var notice := ""
var opponents
var inspected := ""

func go(p, target: String) -> void:
	page = target
	inspected = ""
	notice = ""
	beat = 0
	draw(p)

func draw(p) -> void:
	for group in [p.body,p.summary_area] if p.body != p.summary_area else [p.body]:
		for child in group.get_children():
			group.remove_child(child)
			child.queue_free()
	p.scroll.set_deferred("scroll_vertical",0)
	var inventory = p.dock.world.inventory
	var journal := Records.view(inventory)
	if page not in ["Journal","Guard","The Signal"]:
		p.button(p.body,"Back to Journal",go.bind(p,"Journal"))
	if not notice.is_empty(): p.label(p.body,notice,p.colors.accent)
	match page:
		"Journal":
			var outfit := PackedStringArray()
			for item in Looks.items(inventory):
				if item.worn: outfit.append(item.name)
			p.summary("Build storehouse","Camp journal","Equip your rewards in Wardrobe." if outfit.is_empty() else outfit[0])
			if outfit.size()>1: p.label(p.body,"  ·  ".join(outfit.slice(1)),p.colors.muted)
			if finished(inventory): p.button(p.body,"The Signal   ·   Read the reply",go.bind(p,"The Signal"))
			for pair in [["Raid reports","Wardrobe"],["Siege Night","Workshops"]]:
				var line = p.row(p.body)
				for tab in pair:
					var button = p.button(line,tab,go.bind(p,tab))
					button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		"Raid reports": raids(p,journal)
		"Wardrobe": wardrobe(p,inventory)
		"Siege Night": encounters(p,inventory,journal)
		"Guard": fight(p)
		"Workshops": workshops(p,inventory)
		"The Signal": signal_reply(p,inventory)

func list_text(values, empty: String) -> String:
	var parts := PackedStringArray()
	if values is Dictionary:
		for key in values: parts.append("%s × %s" % [str(key).capitalize(),values[key]])
	return empty if parts.is_empty() else "   ·   ".join(parts)

func inspect(p, key: String) -> void:
	var offset: int = p.scroll.scroll_vertical
	inspected = "" if inspected == key else key
	draw(p)
	p.scroll.set_deferred("scroll_vertical",offset)

func _reveal(scroll: ScrollContainer, preview: Control) -> void:
	# The new card's minimum height propagates through two nested containers.
	# Revealing before layout can leave the whole animal below a cover screen.
	var tree := scroll.get_tree()
	if not preview: return
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(scroll) and is_instance_valid(preview) and scroll.is_ancestor_of(preview):
		scroll.ensure_control_visible(preview)

func raids(p, journal: Dictionary) -> void:
	p.summary("Build watchtower",page,"Your last five raids   ·   Repairs at the end of each fight")
	var history = journal.get("raids",[])
	if not history is Array or history.is_empty():
		p.label(p.body,"Your first report will appear when a raid ends.",p.colors.muted)
		return
	if not opponents: opponents = load("res://campaign/opponents.gd").new()
	for raid in history:
		if not raid is Dictionary or not raid.has_all(["gate","level","outcome","serial"]): continue
		var card = p.card()
		p.label(card,"L%d   /   Raid %d   ·   %s" % [raid.level,raid.serial,raid.outcome],p.colors.ink,1.12)
		p.label(card,str(raid.gate).capitalize(),p.colors.accent)
		var headings := {"defeated":"Defeated","assists":"Pet assists","crew":"Crew HP lost","damage":"Damage","cost":"Repairs"}
		for key in headings:
			if key == "defeated" and raid.get(key) is Dictionary and not raid[key].is_empty():
				p.label(card,"Defeated",p.colors.muted)
				for kind in raid[key]:
					var label := "%s × %d" % [str(kind).capitalize(),int(raid[key][kind])]
					if not opponents.entries.has(kind):
						p.label(card,label,p.colors.muted)
						continue
					var target := "%s/%s" % [raid.serial,kind]
					p.button(card,label+("   ·   Hide" if target == inspected else "   ·   View"),inspect.bind(p,target))
					if target == inspected:
						opponents.show(p,card,kind,"strike",2.2)
						_reveal(p.scroll,card.get_child(-1) as SubViewportContainer)
				continue
			var heading: String = headings[key]
			p.label(card,heading+"   ·   "+list_text(raid.get(key,{}),"None"),p.colors.muted)

func picture(p, card, sku: String) -> void:
	if sku.is_empty(): return
	var path := "res://store/renders/"+sku+".png"
	if not ResourceLoader.exists(path): return
	var texture := TextureRect.new()
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture.texture = load(path)
	texture.custom_minimum_size.y = p.touch * 1.55
	card.add_child(texture)

func wardrobe(p, inventory) -> void:
	p.summary("Build storehouse",page,"Equip earned items on your camp profile.")
	var choices := Looks.items(inventory)
	if choices.is_empty(): p.label(p.body,"Finish Level 1 to earn Hearthkeeper.",p.colors.muted)
	for choice in choices:
		var card = p.card()
		var line = p.row(card)
		if not choice.art.is_empty():
			var icon = p.stack(line)
			picture(p,icon,choice.art)
		var title = p.stack(line)
		title.size_flags_stretch_ratio = 2
		p.label(title,choice.slot.capitalize(),p.colors.accent,0.84)
		p.label(title,choice.name,p.colors.ink,1.1)
		var button = p.button(line,"Unequip" if choice.worn else "Equip",wear.bind(p,choice.id))
		button.custom_minimum_size.x = p.touch * 1.8
		p.Aurora.button(button,p.colors,choice.worn)

func save(world) -> void:
	world._persist_world()
	world.flush_saves()
	if world.persist_blocked: notice = "Could not save. Return to camp and retry."

func wear(p, id: String) -> void:
	var world = p.dock.world
	var offset: int = p.scroll.scroll_vertical
	if not world.persist_blocked and Looks.toggle(world.inventory,id):
		save(world)
	else: notice = "Unavailable"
	draw(p)
	p.scroll.set_deferred("scroll_vertical",offset)

func encounters(p, inventory, journal: Dictionary) -> void:
	p.summary("Build watchtower",page,"Optional defence drills   ·   Win a chapter fight to earn the Mark of Honor frame once.")
	var wins = journal.get("victories",{})
	for i in Siege.rules.encounters.size():
		var encounter: Array = Siege.rules.encounters[i]
		var level := int(encounter[0])
		if level > inventory.settlement.level:
			p.label(p.body,"Next   ·   L%d   %s" % [level,encounter[1]],p.colors.muted)
			break
		var status := "   ·   Won" if wins is Dictionary and encounter[1] in wins else ""
		p.button(p.body,"L%d    %s%s" % [level,encounter[1],status],start.bind(p,i))

func start(p, index: int) -> void:
	if siege.begin(p.dock.world.inventory.settlement.level,index): go(p,"Guard")

func respond(p, action: String) -> void:
	var world = p.dock.world
	if world.persist_blocked: return
	if siege.counter(world.inventory,action) and siege.won(): save(world)
	draw(p)

func fight(p) -> void:
	var row: Array = Siege.rules.encounters[siege.index]
	var header = p.row(p.card(true))
	if not opponents: opponents = load("res://campaign/opponents.gd").new()
	opponents.show(p,header,row[1],siege.response,1.42)
	var stats = p.stack(header)
	p.label(stats,row[1],p.colors.ink,1.12)
	p.label(stats,"Guard %d   ·   Stopped %d of %d" % [siege.guard,siege.step,row[2].size()],p.colors.muted,0.93)
	var card = p.card()
	if siege.won() or siege.guard == 0:
		p.label(card,"Held the line" if siege.won() else "Guard broken",p.colors.ink,1.2)
		if siege.won() and siege.boss(): p.label(card,"Mark of Honor   ·   See Wardrobe",p.colors.accent)
		p.button(card,"Try again",start.bind(p,siege.index))
		p.button(p.body,"Back to Siege Night",go.bind(p,"Siege Night"))
		return
	var move := siege.move()
	p.label(card,move[0],p.colors.ink,1.22)
	p.label(card,move[2],p.colors.muted)
	if siege.note: p.label(card,siege.note,p.colors.accent)
	var buttons = p.row(p.body)
	for action in Siege.ACTIONS:
		var button = p.button(buttons,action,respond.bind(p,action))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.label(p.body,"Brace for a rush or shot. Dodge heavy strikes. Intercept flanks, fuses and signals.",p.colors.muted,0.9)
	p.button(p.body,"Back to Siege Night",go.bind(p,"Siege Night"))

func workshops(p, inventory) -> void:
	if inventory.settlement.level < Orders.FIRST:
		p.summary("Build saw bench",page,"Later work orders open at Level 11.")
		return
	var state := Orders.inspect(inventory)
	p.summary("Build saw bench",page,"%d recruits   ·   %s" % [Orders.recruits(state),state.recipe.capitalize() if state.recipe else "No recipe running"])
	p.work_orders_link()
	if Orders.recruits(state):
		var crew = p.card()
		p.label(crew,"Workshop crew",p.colors.ink,1.1)
		p.label(crew,"Recruits collect finished goods. Supply also lets them use stored wood, stone and meat to feed the machines.",p.colors.muted)
		var enabled: bool = Records.view(inventory).get("supply",false) == true
		p.button(crew,"Supply   ·   On" if enabled else "Supply   ·   Off",supply.bind(p,not enabled))
	for kind in Orders.RECIPES:
		if not Orders.unlocked(inventory.settlement.level,state,kind): continue
		var card = p.card()
		var running: bool = state.recipe == kind
		p.label(card,kind.capitalize()+"   ·   %d made" % state.made[kind],p.colors.ink,1.1)
		p.label(card,list_text(Orders.ingredients(kind),""),p.colors.muted)
		p.button(card,"Stop" if running else "Make "+kind,select_recipe.bind(p,"" if running else kind))
	for id in Orders._stations:
		if not Orders.owns(state,id): continue
		var card = p.card()
		var title: String = {"woodshed":"Feed Mill","woodshed_2":"Parallel Sawmill","expansion_zone":"Metal Yard","expansion_zone_2":"Sort Yard"}.get(id,id.capitalize())
		p.label(card,title,p.colors.ink,1.1)
		p.label(card,list_text(Orders._stations[id],"")+" / min before modifiers",p.colors.muted)

func supply(p, enabled: bool) -> void:
	var world = p.dock.world
	if not world.settlement_loop.can_transact(): return
	Records.edit(world.inventory).supply = enabled
	save(world)
	draw(p)

func select_recipe(p, kind: String) -> void:
	var world = p.dock.world
	if world.settlement_loop.can_transact() and Orders.select(world.inventory,kind):
		world.carry.sync()
		world._inventory_changed()
		if world.persist_blocked: notice = "Save unavailable."
	draw(p)

func finished(inventory) -> bool:
	return inventory.settlement.level == 50 and inventory.world_state.get(Orders.KEY,{}).get("finished",false)

func signal_reply(p, inventory) -> void:
	if not finished(inventory): return
	var state := Orders.inspect(inventory)
	var sequence := [
		["The Signal","The radio mast clears the ridge. You press the key and send the camp’s call."],
		["On the air","%d works receipts. %d recruits. The crew gathers around the receiver." % [state.done,Orders.recruits(state)]],
		["A reply","Through the static, a voice answers. “We hear you.”"],
		["World 1 complete","The fire stays lit. Return to camp or read the reply again."]]
	var card = p.card(true)
	var line = p.row(card)
	var icon = p.stack(line)
	picture(p,icon,"w1-l50-4")
	var title = p.stack(line)
	title.size_flags_stretch_ratio = 2
	p.label(title,"Chapter 5    /    %d of %d" % [beat+1,sequence.size()],p.colors.accent,0.86)
	p.label(title,sequence[beat][0],p.colors.ink,1.23)
	p.label(p.body,sequence[beat][1],p.colors.ink)
	if beat+1 < sequence.size(): p.button(p.body,"Continue",advance.bind(p))
	else: p.button(p.body,"Return to camp",p.hide)
	p.button(p.body,"Back to Journal",go.bind(p,"Journal"))

func advance(p) -> void:
	beat += 1
	draw(p)
