extends RefCounted
const Records = preload("res://campaign/records.gd")
const Siege = preload("res://campaign/siege.gd")
const Looks = preload("res://campaign/wardrobe.gd")
const Orders = preload("res://levels/world_orders.gd")

var page := "Journal"
var siege := Siege.new()
var beat := 0
var notice := ""

func go(p, target: String) -> void:
	page = target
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
	if page != "Journal":
		var target := "Siege Night" if page == "Guard" else "Journal"
		p.button(p.body,"Back to "+target,go.bind(p,target))
	if not notice.is_empty(): p.label(p.body,notice,p.colors.accent)
	match page:
		"Journal":
			var outfit := PackedStringArray()
			for item in Looks.items(inventory):
				if item.worn: outfit.append(item.name)
			p.summary("Build storehouse","Camp journal","Choose a title in Wardrobe." if outfit.is_empty() else "  ·  ".join(outfit))
			if finished(inventory): p.button(p.body,"The Signal   ·   Read the reply",go.bind(p,"The Signal"))
			for tab in ["Raid reports","Wardrobe","Siege Night","Workshops"]:
				p.button(p.body,tab,go.bind(p,tab))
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

func raids(p, journal: Dictionary) -> void:
	p.summary("Build watchtower",page,"Your last five raids   ·   Repairs at the end of each fight")
	var history = journal.get("raids",[])
	if not history is Array or history.is_empty():
		p.label(p.body,"Your first report will appear when a raid ends.",p.colors.muted)
		return
	for raid in history:
		if not raid is Dictionary or not raid.has_all(["gate","level","outcome","serial"]): continue
		var card = p.card()
		p.label(card,"L%d   /   Raid %d   ·   %s" % [raid.level,raid.serial,raid.outcome],p.colors.ink,1.12)
		p.label(card,str(raid.gate).capitalize(),p.colors.accent)
		for key in {"defeated":"Defeated","assists":"Pet assists","crew":"Crew HP lost","damage":"Damage","cost":"Repairs"}:
			var heading: String = {"defeated":"Defeated","assists":"Pet assists","crew":"Crew HP lost","damage":"Damage","cost":"Repairs"}[key]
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
		picture(p,card,choice.art)
		p.label(card,choice.slot.capitalize(),p.colors.accent,0.84)
		p.label(card,choice.name,p.colors.ink,1.1)
		p.button(card,"Unequip" if choice.worn else "Equip",wear.bind(p,choice.id))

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
	p.summary("Build watchtower",row[1],"Guard %d   ·   Stopped %d of %d" % [siege.guard,siege.step,row[2].size()])
	var card = p.card()
	if siege.won() or siege.guard == 0:
		p.label(card,"Held the line" if siege.won() else "Guard broken",p.colors.ink,1.2)
		if siege.won() and siege.boss(): p.label(card,"Mark of Honor   ·   See Wardrobe",p.colors.accent)
		p.button(card,"Try again",start.bind(p,siege.index))
		return
	var move := siege.move()
	p.label(card,move[0],p.colors.ink,1.22)
	p.label(card,move[2],p.colors.muted)
	if siege.note: p.label(card,siege.note,p.colors.accent)
	for action in Siege.ACTIONS: p.button(p.body,action,respond.bind(p,action))
	p.label(p.body,"Brace for a rush or a shot. Dodge heavy strikes. Intercept flanks, fuses and signals.",p.colors.muted,0.9)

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
	p.summary("Build watchtower","The Signal","Chapter 5    /    %d of %d" % [beat+1,sequence.size()])
	var card = p.card()
	picture(p,card,"w1-l50-4")
	p.label(card,sequence[beat][0],p.colors.ink,1.3)
	p.label(card,sequence[beat][1],p.colors.muted)
	if beat+1 < sequence.size(): p.button(p.body,"Continue",advance.bind(p))
	else: p.button(p.body,"Return to camp",p.hide)

func advance(p) -> void:
	beat += 1
	draw(p)
