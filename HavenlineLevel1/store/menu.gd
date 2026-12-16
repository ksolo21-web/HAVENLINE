extends CanvasLayer
## Mounted only while browsing, or for one optional card on cold launch.
const Service = preload("res://store/store_service.gd")
const Catalog = Service.Catalog
const Jobs = preload("res://store/field_jobs.gd")
const FACE = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
const INK := Color("102333")
const ICE := Color("f4f9ff")
const MIST := Color("385572")
const GOLD := Color("ffb535")
const SEA := Color("007b83")
# Load large textures only when a player browses. Cold boot and promos
# never allocate the storefront's art.
var scenes: Texture2D
var items_sheet: Texture2D
var hearth: Texture2D
var wide := false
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

static func open_store(game, verified_authority: RefCounted = null) -> void:
	if game.persist_blocked or game.get_tree().paused or game.settlement_loop.completion.active(): return
	game._release_field_gestures()
	var menu = new()
	menu.shop.authority = verified_authority
	game.add_child(menu)
	menu.start(game)

static func at_open(game) -> void:
	if Service.opening_checked: return
	var service := Service.new()
	service.level = game.inventory.settlement.level
	if not service.restore(game.inventory.world_state.get(Service.KEY,{})): return
	var unsafe: bool = game.persist_blocked or game.settlement_loop.completion.active() or game.encounters.raids.clock.phase != "quiet"
	for enemy in game.enemies:
		if enemy.active and enemy.hp > 0: unsafe = true
	if service.offer_at_open(true,not game.tutorial.finished(),unsafe,game.showing_plot or game.pending_plot_extent > 0 or not game.carry.flights.is_empty()):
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
		scenes = load("res://store/scenes.webp")
		items_sheet = load("res://store/items.webp")
		hearth = load("res://store/hearth.webp")
		var bg := ColorRect.new()
		bg.color = Color("d5e6f7")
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
		if scroll: scroll.scroll_vertical = start_y + roundi((origin.y-event.position.y)/page.scale.y)
		if origin.distance_to(event.position) >= 14: pressed = null
		get_viewport().set_input_as_handled()
	elif promo and event is InputEventKey and event.pressed:
		close()
	elif promo and event is InputEventMouseButton and event.pressed and not page.get_global_rect().has_point(event.position):
		close()

func style(color: Color, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = Color("a2bdd5") if color==ICE else color.darkened(.15)
	s.set_border_width_all(1)
	s.border_width_bottom = 3
	s.shadow_size = 3
	s.shadow_color = Color("18355420")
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
	panel.add_theme_stylebox_override("panel",style(ICE,16))
	parent.add_child(panel)
	return box(panel)

func label(parent, value: String, px := 22, color := INK) -> Label:
	var text := Label.new()
	text.text = value
	text.add_theme_font_override("font",FACE)
	text.add_theme_font_size_override("font_size",px)
	text.add_theme_color_override("font_color",color)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(text)
	return text

func action(parent, title: String, callback: Callable, tint := ICE) -> Button:
	var button := Button.new()
	button.text = title
	button.accessibility_name = title
	button.custom_minimum_size.y = 74
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font",FACE)
	button.add_theme_font_size_override("font_size",23)
	for mode in ["normal","pressed","hover"]:
		button.add_theme_stylebox_override(mode,style(tint if mode == "normal" else tint.lightened(.12),9))
		button.add_theme_color_override("font_"+("color" if mode == "normal" else mode+"_color"),ICE if tint==SEA else INK)
	parent.add_child(button)
	button.pressed.connect(callback,CONNECT_ONE_SHOT)
	buttons.append(button)
	return button

func go(index: int) -> void:
	section = index
	notice = ""
	pending = {}
	draw_page()

func region(sheet: Texture2D, rect: Rect2) -> AtlasTexture:
	var result := AtlasTexture.new()
	result.atlas = sheet
	result.region = rect
	result.filter_clip = true
	return result

func icon(id: int) -> Texture2D:
	var cell := items_sheet.get_width()/4.0
	return region(items_sheet,Rect2(floori(id%4*cell),floori(id/4.0)*cell,cell,cell))

func strip(index: int) -> Texture2D:
	# The tent and portrait share a strip boundary. Trim the overlap.
	var edges := [0,314,628,941,1254]
	var end: int = 596 if index==1 else edges[index+1]-3
	return region(scenes,Rect2(0,edges[index],scenes.get_width(),end-edges[index]))

func picture(parent, image: Texture2D, height: float, square := false) -> TextureRect:
	var view := TextureRect.new()
	view.texture = image
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if square else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.custom_minimum_size = Vector2(height if square else 0.0,height)
	parent.add_child(view)
	return view

func banner(parent, image: Texture2D, height: float, title := "") -> void:
	var view := picture(parent,image,height)
	if title:
		var heading := label(view,title,45,Color.WHITE)
		heading.position = Vector2(20,12)
		heading.name = "FirstHearthTitle"
		heading.autowrap_mode = TextServer.AUTOWRAP_OFF
		heading.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		heading.set_deferred("size",Vector2(210,119))
		heading.add_theme_constant_override("outline_size",5)
		heading.add_theme_color_override("font_outline_color",Color("102644"))

func masthead() -> void:
	var mountain := picture(page,strip(0),96)
	var header = box(mountain,true)
	header.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	header.offset_left = 18
	header.offset_right = -14
	header.offset_top = 11
	header.offset_bottom = -11
	var brand = box(header)
	brand.add_theme_constant_override("separation",-7)
	for line in ["HAVENLINE","STORE"]:
		var stamp := label(brand,line,21 if line=="HAVENLINE" else 46,Color.WHITE)
		stamp.add_theme_constant_override("outline_size",5)
		stamp.add_theme_color_override("font_outline_color",INK)
	var wallet := PanelContainer.new()
	wallet.add_theme_stylebox_override("panel",style(INK,8))
	header.add_child(wallet)
	var balance = box(wallet,true)
	picture(balance,icon(1),44,true)
	var value := label(balance,str(shop.state.gems),29,Color.WHITE)
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	value.accessibility_name = gem_text(shop.state.gems)
	var exit := action(header,"Close",close)
	exit.size_flags_horizontal = Control.SIZE_SHRINK_END
	exit.custom_minimum_size.x = 83

func categories(parent, compact := false) -> void:
	for i in Catalog.SECTIONS.size():
		var title: String = Catalog.SECTIONS[i]
		if i == 0: title = "Featured"
		if i == 9: title = "Daily Rewards   ·   %d / 30"%shop.state.day
		var b := action(parent,title,go.bind(i),SEA if section==i else ICE)
		b.name = "Category%d"%i
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = icon(i)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width",85)
		b.add_theme_constant_override("h_separation",16)
		b.add_theme_font_size_override("font_size",30)
		if not compact: b.size_flags_vertical = Control.SIZE_EXPAND_FILL

func draw_page() -> void:
	if not is_inside_tree() or is_queued_for_deletion(): return
	if page:
		remove_child(page)
		page.queue_free()
	pressed = null
	buttons.clear()
	var safe := get_viewport().get_visible_rect()
	var band := Rect2()
	if world:
		var hud = world.opening_hud
		safe = hud.dock_pane(hud._safe_rect())
		band = hud._fold_band()
	if safe.size.x <= 0 or safe.size.y <= 0: return
	var split := band.intersects(safe) and band.size.y > band.size.x
	wide = not promo and safe.size.x >= safe.size.y*.78 and get_window().size.x >= 1400
	if split and not wide: safe = world.opening_hud.hud_pane(safe,true)
	if wide and section<0: section = 0
	var gutter := 22.0
	if split and wide:
		var wing := minf(band.position.x-safe.position.x,safe.end.x-band.end.x)
		safe.position.x = band.position.x-wing
		safe.size.x = wing*2+band.size.x
	var factor := minf(safe.size.x/(1060 if wide else 540),safe.size.y/(960 if wide else 600))
	if factor <= 0: return
	if split and wide: gutter += band.size.x/factor
	var width := 500.0
	if wide: width = minf(safe.size.x/factor-24,1120+gutter)
	page = box(self)
	page.scale = Vector2.ONE*factor
	page.position = safe.position + Vector2((safe.size.x-width*factor)/2,12*factor)
	page.size = Vector2(width,safe.size.y/factor-24)
	if promo:
		page.size.y = 0
		page.position.y += 100*factor
		var deal = card(page)
		label(deal,"First Hearth   ·   $1.99   ·   $0 test charge",24,INK)
		var row = box(deal,true)
		action(row,"Dismiss",close)
		action(row,"View deal",func(): close(); open_store(world),SEA)
		return
	masthead()
	var body = box(page,true)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",ceili(gutter))
	if wide:
		var sidebar = box(body)
		sidebar.name = "Categories"
		categories(sidebar)
	var content = box(body)
	content.name = "ShopContent"
	if not wide:
		var tabs = box(content,true)
		tabs.add_theme_constant_override("separation",5)
		for i in 4:
			action(tabs,["Featured","Gems","Skips","More"][i],go.bind(-1 if i==3 else i),SEA if section==i or (i==3 and (section<0 or section>2)) else ICE)
	if shop.member():
		var badge := "Game Master" if shop.owner() else shop.items[shop.state.plan].name as String
		var ribbon = box(content,true)
		picture(ribbon,icon(3),52,true)
		label(ribbon,badge+("   /   VIP %d"%shop.vip() if shop.vip() else ""),21,SEA)
	if notice: label(content,notice,22,SEA)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	list = box(scroll)
	if section == 2 and pending.is_empty(): action(content,"Keep waiting",close,SEA)
	var disclosure := label(content,"Test store   ·   $0 charged",21,INK)
	disclosure.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if section < 0:
		categories(list,true)
		return
	if not pending.is_empty():
		var confirm = card(list)
		label(confirm,"Review purchase",31)
		if pending.sku==Catalog.FIRST: banner(confirm,hearth,200)
		label(confirm,shop.items[pending.sku].name,28)
		var cents: int = shop.items[pending.sku].usd
		if cents: label(confirm,"List price    $%.2f"%(cents/100.0),24,MIST)
		label(confirm,"Spend "+gem_text(pending.spent)+"   ·   $0 charged",24,INK)
		action(confirm,"Confirm",buy,GOLD)
		action(confirm,"Cancel",go.bind(section))
		return
	if section != 0: label(list,Catalog.SECTIONS[section],34)
	if section == 0 and shop.level <= 5 and not shop.owner():
		banner(list,strip(1),154)
		label(list,"Deals open after Level 5.",25)
		action(list,"Next",go.bind(1),SEA)
	if section in [5,6,7,8]:
		label(list,"Collection preview   ·   No combat or production bonuses.",21,MIST)
	if section == 5: banner(list,strip(2),155)
	if section == 2: draw_jobs()
	if section == 3:
		banner(list,strip(1),160)
		draw_club()
	if section == 9:
		banner(list,strip(3),162)
		draw_calendar()
	for id in shop.items:
		var item: Dictionary = shop.items[id]
		if item.section != section or (id == Catalog.FIRST and shop.level <= 5 and not shop.owner()): continue
		if id == Catalog.FIRST: draw_hearth()
		else: draw_item(id,item)
	if section == 0:
		if not wide:
			var links = box(list,true)
			for i in [9,3]:
				var b := action(links,"Daily Rewards" if i==9 else "Camp Club",go.bind(i))
				b.icon = icon(i)
				b.expand_icon = true
				b.add_theme_constant_override("icon_max_width",58)
		action(list,"Opening deals   ·   "+("Off" if shop.state.opt_out else "On"),toggle)
		action(list,"Restore saved purchases",reload_saved)
	if section in [3,6]:
		label(list,"Loadouts",26)
		label(list,"Equipped   ·   "+outfit(shop.state.equipped),22,SEA)
		for i in mini(shop.slots(),maxi(8,shop.state.loadouts.size()+1)):
			if shop.state.loadouts.has(str(i)): label(list,outfit(shop.state.loadouts[str(i)]),22,MIST)
			var row = box(list,true)
			action(row,"Save %d"%(i+1),load_slot.bind(i,true))
			if shop.state.loadouts.has(str(i)): action(row,"Wear %d"%(i+1),load_slot.bind(i,false))

func outfit(slots: Dictionary) -> String:
	var names := PackedStringArray()
	for id in slots.values(): names.append(shop.items[id].name)
	return " / ".join(names) if not names.is_empty() else "Default"

func draw_hearth() -> void:
	banner(list,hearth,268,"First\nHearth")
	var panel = card(list)
	var owned: bool = shop.state.owned.has(Catalog.FIRST)
	label(panel,"OWNED" if owned else "ONE TIME",20,SEA)
	var names := [shop.items.pennant.name,shop.items.frame.name,shop.items.wave.name,"16 Gems","3 × 30-min tokens"]
	for i in names.size():
		var reward = box(panel,true)
		picture(reward,icon([10,11,12,13,2][i]),55,true)
		label(reward,names[i],27)
	if not owned:
		var offer := shop.quote(Catalog.FIRST)
		var price = box(panel,true)
		label(price,"List price    $%.2f"%(shop.items[Catalog.FIRST].usd/100.0),24)
		var claim := action(price,"Claim free",review.bind(offer),GOLD)
		claim.add_theme_font_size_override("font_size",31)
		claim.custom_minimum_size.y = 76

func gem_text(amount: int) -> String:
	return "1 Gem" if amount==1 else "%d Gems"%amount

func draw_item(id: String, item: Dictionary) -> void:
	var panel = card(list)
	var owned: bool = shop.state.owned.has(id)
	var equipped: bool = shop.state.equipped.get(item.type) == id
	var info := "%s   /   %s"%[item.rarity.to_upper(),"REPEATABLE" if item.repeatable else "ONE TIME"]
	if owned: info = "EQUIPPED" if equipped else "OWNED"
	if item.type == "token": info += "   /   %d HELD"%shop.state.tokens.get(id,0)
	var heading = box(panel,true)
	var art: int = {"gems_16":13,"gems_40":14,"gems_80":0,"pet_dog":5,"character_1":4,"w1-l5-2":15,"pennant":10,"frame":11,"wave":12,"snow_truck":9}.get(id,section if section in [2,3] else -1)
	if art >= 0: picture(heading,icon(art),84,true)
	var titles = box(heading)
	label(titles,info,19,SEA)
	label(titles,item.name,29)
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
	label(panel,"VIP %d   /   %d loadout%s"%[shop.vip(),shop.slots(),"" if shop.slots()==1 else "s"],28,INK)
	label(panel,"Daily Gems and a 30-min token, milestone bonuses, 20% off cosmetic Gem prices and extra loadouts. Each VIP month adds a level and a free minute, up to level 5.",22,MIST)
	label(panel,"Member bonus   ·   %d Gems and a 30-min token"%(2+shop.vip()))
	label(panel,"30-day test terms. No automatic charges.")
	if shop.vip(): label(panel,"Free finish up to %d min"%(shop.vip()+1),22,SEA)
	if shop.member() and not shop.owner():
		label(panel,shop.items[shop.state.plan].name+"   ·   Ends "+Time.get_date_string_from_unix_time(shop.state.until),23,SEA)
		if not shop.state.cancelled: action(panel,"Cancel membership",func(): finish(shop.cancel()))
		else: label(panel,"Cancelled. Benefits stay until expiry.")
	action(panel,"Login calendar",go.bind(9))

func draw_calendar() -> void:
	var panel = card(list)
	label(panel,"%d of 30 days claimed"%shop.state.day,30,INK)
	var progress := ProgressBar.new()
	progress.max_value = 30
	progress.value = shop.state.day
	progress.show_percentage = false
	progress.custom_minimum_size.y = 14
	progress.add_theme_stylebox_override("background",style(Color("ccdeef"),0))
	progress.add_theme_stylebox_override("fill",style(SEA,0))
	panel.add_child(progress)
	label(panel,"Each login day earns a 5-min token and Gems. Missed days keep your progress. Claims refresh at midnight UTC.",22,MIST)
	label(panel,"Day 30 covers the unpaid Snow truck bill from Level 27 with a built garage.",22,MIST)
	action(panel,"Claim today",func(): finish(shop.claim(),"Claimed","Already claimed today"),SEA)
	var milestones = box(list,true)
	for day in [7,14,21,30]:
		var tile = card(milestones)
		tile.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picture(tile,icon(9 if day==30 else 13),66)
		var caption := label(tile,"Day %d"%day,21,SEA)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel = card(list)
	for day in range(1,31):
		var line := "Day %02d     ·     "%day+gem_text(Catalog.MILESTONES.get(day,1))
		if day == 30: line += "  +  Snow truck"
		label(panel,line,23,SEA if day in Catalog.MILESTONES else INK)
		if day in Catalog.MILESTONES: label(panel,"Club bonus   ·   1 hr token",21,SEA)

func draw_jobs() -> void:
	var panel = card(list)
	label(panel,"Under a minute is free. Only running jobs can be shortened. No fights or rewards are skipped.",22,MIST)
	if not world: return
	var work := Jobs.production(world)
	var wait := Jobs.raid_wait(world)
	var customer := Jobs.customer_wait(world)
	if work.is_empty() and wait == 0 and customer == 0: label(panel,"No active timers.")
	for id in Catalog.TOKEN_SECONDS:
		if shop.state.tokens.get(id,0)>0: action(panel,("Selected   ·   " if token==id else "Use   ·   ")+shop.items[id].name,select_token.bind(id))
	for kind in work:
		action(panel,"Finish %s   ·   %.1f s"%[kind,work[kind]],skip.bind(kind))
	if work.size()>1: action(panel,"Finish all",skip.bind("all"))
	if wait > 0: action(panel,"Next raid   ·   %.1f s   /   %s"%[wait,"Free" if shop.free_wait(wait) else shop.items[token].name],skip.bind("raid"))
	if customer > 0: action(panel,"Next customer   ·   %.1f s   /   %s"%[customer,"Free" if shop.free_wait(customer) else shop.items[token].name],skip.bind("customer"))
	if Jobs.ready_order(world.counter): action(panel,"Deliver order",skip.bind("delivery"))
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
		"customer": done = Jobs.shorten_customer_wait(world,shop,token)
		"delivery": done = Jobs.deliver(world.counter)
		"offline": done = Jobs.claim_offline(world)
		_: done = Jobs.skip_work(world,shop,kind,token)
	finish(done)

func toggle() -> void:
	shop.state.opt_out = not shop.state.opt_out
	finish(true)

func reload_saved() -> void:
	if not world: return
	var next = world.inventory.get_script().new()
	world.flush_saves()
	var ok: bool = not world.persist_blocked and next.configure(world.inventory.configured_costs)
	if ok:
		ok = world.field_save.load_into(next) == OK and shop.restore(next.world_state.get(Service.KEY,{}))
	# A read must never overwrite a newer cloud or disk snapshot.
	notice = "Restored local inventory" if ok else "Save unavailable"
	draw_page()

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
		world.inventory.redeem_calendar_truck()
		world._persist_world()
		world.flush_saves()
		if world.persist_blocked:
			shop.restore(world.inventory.world_state.get(Service.KEY,{}))
			notice = "Save unavailable. Reopen the store."
			draw_page()
			return
	notice = yes if success else no
	draw_page()
