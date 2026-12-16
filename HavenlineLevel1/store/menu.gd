extends CanvasLayer
## Mounted only while browsing, or for one optional card on cold launch.
const Service = preload("res://store/store_service.gd")
const Catalog = Service.Catalog
const Jobs = preload("res://store/field_jobs.gd")
const FACE = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
const INK := Color("102333")
const ICE := Color("f3f8f6")
const MIST := Color("b7cfd7")
const GOLD := Color("ffd287")
const SEA := Color("93e0ce")
var shop := Service.new()
var world
var section := 0
var page: VBoxContainer
var scroll: ScrollContainer
var list: VBoxContainer
var buttons: Array[Button] = []
var pressed: Button
var origin: Vector2
var start_y := 0
var finger := -1
var promo := false
var paused_here := false
var notice := ""
var pending := {}
var request := ""
var token := "skip_5"

static func open_store(game) -> void:
	if game.persist_blocked or game.get_tree().paused or game.settlement_loop.completion.active(): return
	game._release_field_gestures()
	var menu = new()
	game.add_child(menu)
	menu.start(game)

static func at_open(game) -> void:
	if Service.opening_checked: return
	var service := Service.new()
	service.level = game.inventory.settlement.level
	if not service.restore(game.inventory.world_state.get(Service.KEY,{})): return
	var unsafe: bool = game.persist_blocked or game.settlement_loop.completion.active() or game.encounters.raids.clock.phase != "quiet"
	if service.offer_at_open(true,not game.tutorial.finished(),unsafe,game.showing_plot or game.pending_plot_extent > 0):
		var card = new()
		game.add_child(card)
		card.promo = true
		card.start(game)
		card.get_tree().create_timer(6).timeout.connect(card.close)

func start(game) -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = game
	if world:
		shop.level = world.inventory.settlement.level
		if not shop.restore(world.inventory.world_state.get(Service.KEY,{})):
			queue_free()
			return
		if not promo:
			paused_here = true
			get_tree().paused = true
	if not promo:
		var bg := ColorRect.new()
		bg.color = INK
		add_child(bg)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(draw_page)
	draw_page()

func close() -> void:
	if paused_here:
		get_tree().paused = false
		paused_here = false
	queue_free()

func _exit_tree() -> void:
	if paused_here: get_tree().paused = false

func _input(event: InputEvent) -> void:
	if is_queued_for_deletion(): return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventScreenTouch:
		if event.pressed and finger == -1:
			finger = event.index
			origin = event.position
			start_y = scroll.scroll_vertical if scroll else 0
			for b in buttons:
				if b.get_global_rect().has_point(origin) and (not scroll or not scroll.is_ancestor_of(b) or scroll.get_global_rect().has_point(origin)):
					pressed = b
					break
			if promo and not pressed:
				close()
				return
		elif not event.pressed and event.index == finger:
			var target := pressed
			finger = -1
			pressed = null
			if target and not event.canceled and event.position.distance_to(origin) < 14:
				target.pressed.emit()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == finger:
		if scroll: scroll.scroll_vertical = start_y + roundi(origin.y-event.position.y)
		if origin.distance_to(event.position) >= 14: pressed = null
		get_viewport().set_input_as_handled()
	elif promo and event is InputEventMouseButton and event.pressed and not page.get_global_rect().has_point(event.position):
		close()

func style(color: Color, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(13)
	s.set_content_margin_all(pad)
	return s

func box(parent, horizontal := false):
	var node = HBoxContainer.new() if horizontal else VBoxContainer.new()
	node.add_theme_constant_override("separation",10)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(node)
	return node

func card(parent):
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",style(Color("1d3749"),18))
	parent.add_child(panel)
	return box(panel)

func label(parent, value: String, px := 22, color := ICE) -> void:
	var text := Label.new()
	text.text = value
	text.add_theme_font_override("font",FACE)
	text.add_theme_font_size_override("font_size",px)
	text.add_theme_color_override("font_color",color)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(text)

func action(parent, title: String, callback: Callable, tint := Color("32556a")) -> void:
	var button := Button.new()
	button.text = title
	button.accessibility_name = title
	button.custom_minimum_size.y = 64
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font",FACE)
	button.add_theme_font_size_override("font_size",23)
	for mode in ["normal","pressed","hover"]:
		button.add_theme_stylebox_override(mode,style(tint if mode == "normal" else tint.lightened(.12),9))
		button.add_theme_color_override("font_"+("color" if mode == "normal" else mode+"_color"),INK if tint in [SEA,GOLD] else ICE)
	parent.add_child(button)
	button.pressed.connect(callback,CONNECT_ONE_SHOT)
	buttons.append(button)

func go(index: int) -> void:
	section = index
	notice = ""
	pending = {}
	draw_page()

func draw_page() -> void:
	if not is_inside_tree() or is_queued_for_deletion(): return
	if page:
		remove_child(page)
		page.queue_free()
	pressed = null
	buttons.clear()
	var safe := get_viewport().get_visible_rect()
	if world:
		var hud = world.opening_hud
		safe = hud.dock_pane(hud.hud_pane(hud._safe_rect(),true))
	if safe.size.x <= 0 or safe.size.y <= 0: return
	page = box(self)
	var factor := minf(safe.size.x/540.0,safe.size.y/720.0)
	page.scale = Vector2.ONE*factor
	page.position = safe.position + Vector2((safe.size.x-500*factor)/2,20*factor)
	page.size = Vector2(500,safe.size.y/factor-40)
	if promo:
		page.size.y = 0
		page.position.y += 100*factor
		var deal = card(page)
		label(deal,"First Hearth   ·   $1.99   ·   $0 test charge",24,GOLD)
		var row = box(deal,true)
		action(row,"Dismiss",close)
		action(row,"View deal",func(): close(); open_store(world),SEA)
		return
	var header = box(page,true)
	label(header,"HAVENLINE     /     STORE",22,SEA)
	action(header,"Close",close)
	label(page,gem_text(shop.state.gems)+"     ·     Test store   /   $0 charged",25,GOLD)
	if section >= 0:
		var navigation = box(page,true)
		action(navigation,"Sections",go.bind(-1))
		action(navigation,"Next",go.bind((section+1)%Catalog.SECTIONS.size()))
	if shop.member():
		var badge := "Game Master" if shop.owner() else shop.items[shop.state.plan].name as String
		label(page,badge+("   /   VIP %d"%shop.vip() if shop.vip() else ""),21,SEA)
	label(page,"Sections" if section < 0 else Catalog.SECTIONS[section],36)
	if notice: label(page,notice,22,SEA)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	list = box(scroll)
	if section < 0:
		for i in Catalog.SECTIONS.size(): action(list,Catalog.SECTIONS[i],go.bind(i))
		return
	if not pending.is_empty():
		var confirm = card(list)
		label(confirm,shop.items[pending.sku].name,30)
		label(confirm,"Spend "+gem_text(pending.spent)+"   ·   $0 charged",24,GOLD)
		action(confirm,"Confirm",buy,SEA)
		action(confirm,"Cancel",go.bind(section))
		return
	if section == 0 and shop.level <= 5 and not shop.owner(): label(list,"Deals open after Level 5.")
	if section in [5,6,7,8]:
		label(list,"Text preview   ·   No combat or production bonuses.",21,MIST)
	if section == 2: draw_jobs()
	if section == 3: draw_club()
	if section == 9: draw_calendar()
	for id in shop.items:
		var item: Dictionary = shop.items[id]
		if item.section != section or (id == Catalog.FIRST and shop.level <= 5 and not shop.owner()): continue
		draw_item(id,item)
	if section == 0:
		action(list,"Daily rewards",go.bind(9),SEA)
		action(list,"Opening deals   ·   "+("Off" if shop.state.opt_out else "On"),toggle)
		action(list,"Restore saved purchases",reload_saved)
	if section in [3,6]:
		label(list,"Loadouts",26)
		for i in mini(shop.slots(),maxi(8,shop.state.loadouts.size()+1)):
			var row = box(list,true)
			action(row,"Save %d"%(i+1),load_slot.bind(i,true))
			if shop.state.loadouts.has(str(i)): action(row,"Wear %d"%(i+1),load_slot.bind(i,false))

func gem_text(amount: int) -> String:
	return "1 Gem" if amount==1 else "%d Gems"%amount

func draw_item(id: String, item: Dictionary) -> void:
	var panel = card(list)
	var owned: bool = shop.state.owned.has(id)
	var equipped: bool = shop.state.equipped.get(item.type) == id
	var info := "%s   /   %s"%[item.rarity.to_upper(),"REPEATABLE" if item.repeatable else "ONE TIME"]
	if owned: info = "EQUIPPED" if equipped else "OWNED"
	if item.type == "token": info += "   /   %d HELD"%shop.state.tokens.get(id,0)
	label(panel,info,19,SEA)
	label(panel,item.name,29)
	if id == Catalog.FIRST:
		label(panel,"Emberline Camp Pennant, First Hearth Profile Frame, Warm Welcome Wave, 16 Gems and three 30-min tokens.")
	label(panel,item.earn,22,MIST)
	if owned:
		if item.type not in ["bundle","vehicle"]: action(panel,"Unequip" if equipped else "Equip",wear.bind(id))
		return
	var row = box(panel,true)
	var direct := shop.quote(id)
	if not direct.is_empty():
		var price := "$%.2f%s   ·   Free"%[item.usd/100.0,"/mo" if item.type=="membership" else ""] if item.usd else "Claim free"
		action(row,price,review.bind(direct),GOLD)
	var offer := shop.quote(id,"gems")
	if not offer.is_empty() and not shop.owner(): action(row,gem_text(offer.spent),review.bind(offer),SEA)

func draw_club() -> void:
	var panel = card(list)
	label(panel,"VIP %d   /   %d loadout%s"%[shop.vip(),shop.slots(),"" if shop.slots()==1 else "s"],28,GOLD)
	label(panel,"Daily Gems and a 30-min token, milestone bonuses, 20% off cosmetic Gem prices and extra loadouts. Each VIP month adds a level and a free minute, up to level 5.",22,MIST)
	label(panel,"Daily bonus   ·   %d Gems and a 30-min token"%(2+shop.vip()))
	label(panel,"30-day test terms. No automatic charges.")
	if shop.member() and not shop.owner():
		label(panel,shop.items[shop.state.plan].name+"   ·   Ends "+Time.get_date_string_from_unix_time(shop.state.until),23,SEA)
		if not shop.state.cancelled: action(panel,"Cancel membership",func(): finish(shop.cancel()))
		else: label(panel,"Cancelled. Benefits stay until expiry.")
	action(panel,"Login calendar",go.bind(9))

func draw_calendar() -> void:
	var panel = card(list)
	label(panel,"%d of 30 days claimed"%shop.state.day,30,GOLD)
	label(panel,"Each login day earns a 5-min token and Gems. Missed days keep your progress. Next claim at midnight UTC.",22,MIST)
	action(panel,"Claim today",func(): finish(shop.claim(),"Claimed","Already claimed today"),SEA)
	for day in range(1,31):
		var line := "Day %02d     ·     "%day+gem_text(Catalog.MILESTONES.get(day,1))
		if day == 30: line += "  +  Snow truck"
		label(panel,line,23,GOLD if day in Catalog.MILESTONES else ICE)
		if day in Catalog.MILESTONES: label(panel,"Club bonus   ·   1 hr token",21,SEA)

func draw_jobs() -> void:
	var panel = card(list)
	action(panel,"Keep waiting",close,SEA)
	label(panel,"Under a minute is free. Only running jobs can be shortened. No fights or rewards are skipped.",22,MIST)
	if not world: return
	var work := Jobs.production(world)
	var wait := Jobs.raid_wait(world)
	if work.is_empty() and wait == 0: label(panel,"No active timers.")
	for id in Catalog.TOKEN_SECONDS:
		if shop.state.tokens.get(id,0)>0: action(panel,("Selected   ·   " if token==id else "Use   ·   ")+shop.items[id].name,select_token.bind(id))
	for kind in work:
		action(panel,"Finish %s   ·   %.1f s"%[kind,work[kind]],skip.bind(kind))
	if work.size()>1: action(panel,"Finish all",skip.bind("all"))
	if wait > 0: action(panel,"Next raid   ·   %.1f s   /   %s"%[wait,"Free" if shop.free_wait(wait) else shop.items[token].name],skip.bind("raid"))
	if world.counter.sale_order and not world.counter.sale_committed: action(panel,"Deliver order",skip.bind("delivery"))
	if world.has_meta("offline_work"): action(panel,"Claim offline work",skip.bind("offline"))

func select_token(id: String) -> void:
	token = id
	draw_page()

func skip(kind: String) -> void:
	var done := false
	match kind:
		"all":
			for job in Jobs.production(world): done = Jobs.skip_work(world,shop,job,token) or done
		"raid": done = Jobs.shorten_raid_wait(world,shop,token)
		"delivery": done = Jobs.deliver(world.counter)
		"offline": done = Jobs.claim_offline(world)
		_: done = Jobs.skip_work(world,shop,kind,token)
	finish(done)

func toggle() -> void:
	shop.state.opt_out = not shop.state.opt_out
	finish(true)

func reload_saved() -> void:
	var ok: bool = world != null and shop.restore(world.inventory.world_state.get(Service.KEY,{}))
	finish(ok,"Restored local inventory")

func review(offer: Dictionary) -> void:
	pending = offer
	request = Crypto.new().generate_random_bytes(16).hex_encode()
	notice = ""
	draw_page()

func buy() -> void:
	var success := shop.purchase(request,pending)
	pending = {}
	finish(success,"Purchase saved","Check your Gems or refresh the offer")

func wear(id: String) -> void:
	var before: Dictionary = shop.state.equipped.duplicate()
	finish(shop.equip(id) and apply_look(before))

func load_slot(index: int, save: bool) -> void:
	var before: Dictionary = shop.state.equipped.duplicate()
	finish(shop.loadout(index,save) and (save or apply_look(before)))

func apply_look(before: Dictionary) -> bool:
	var selected = shop.state.equipped.get("character")
	if world and before.get("character") != selected and not world.set_player_character(Catalog.CHARACTER.get(selected,1)):
		shop.state.equipped = before
		return false
	return true

func finish(success: bool, yes := "Saved", no := "Unavailable") -> void:
	if world and world.persist_blocked:
		close()
		return
	if success and world:
		world.inventory.world_state[Service.KEY] = shop.state.duplicate(true)
		world._persist_world()
		world.flush_saves()
		if world.persist_blocked:
			shop.restore(world.inventory.world_state.get(Service.KEY,{}))
			notice = "Save unavailable. Reopen the store."
			draw_page()
			return
	notice = yes if success else no
	draw_page()
