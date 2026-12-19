extends PopupPanel
## A single tender at a time, with no second inventory or out-of-band rewards.
const Aurora = preload("res://field_aurora.gd")
const Orders = preload("res://levels/world_orders.gd")
const TYPE = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
var gestures := preload("res://camp_overview/panel_touch.gd").new()
var dock
var world
var colors: Dictionary
var rows := VBoxContainer.new()
var header := HBoxContainer.new()
var scroll := ScrollContainer.new()
var touch: float
var point_size: int
var feedback := ""
var page := Orders.KEY
var last_bank: Array = []
const GOALS := {
	"work":["Build", "Finish a work order."],
	"order":["Serve", "Fill a complete customer order."],
	"raid":["Defend", "Repel a raid without a breach."],
}

func open(host) -> void:
	dock = host
	world = dock.world
	colors = dock.colors
	host.add_child(self)
	add_child(gestures)
	gestures.bind(scroll)
	popup_hide.connect(queue_free)
	add_theme_stylebox_override("panel",Aurora.face(colors.solid,colors.edge))
	var margin := MarginContainer.new()
	for side in ["left","top","right","bottom"]:
		margin.add_theme_constant_override("margin_" + side,14)
	add_child(margin)
	var body := VBoxContainer.new()
	margin.add_child(body)
	body.add_child(header)
	body.add_child(scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(rows)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",10)
	popup(Rect2i(host.hud.dock_pane(host.hud._safe_rect())))
	host.hud.get_viewport().size_changed.connect(layout,CONNECT_DEFERRED)
	# A delivery, a defence or UTC rollover can happen with the page open.
	var clock := Timer.new()
	add_child(clock)
	clock.timeout.connect(_update_bank)
	clock.start(1.0)
	layout()

func layout() -> void:
	if not visible: return
	gestures.bind(scroll)
	var safe: Rect2 = dock.hud.dock_pane(dock.hud.hud_pane(dock.hud._safe_rect(), false))
	size = Vector2i(safe.size)
	position = Vector2i(safe.position)
	touch = ceilf(dock.hud.min_touch_canvas())
	var scale := maxf(dock.hud.applied_font_scale, 1.15 if world.access.values.large_ui else 1.0)
	point_size = roundi(clampi(roundi(minf(size.x/25.0,size.y/34.0)),18,42)*scale)
	rows.add_theme_constant_override("separation",roundi(point_size*0.45))
	_refresh()

func _text(copy: String, heading := false, parent: Control = rows) -> Label:
	var line := Label.new()
	line.set_meta(&"owns_font_scale", true)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_override("font",TYPE)
	line.add_theme_font_size_override("font_size",roundi(point_size * (1.2 if heading else 1.0)))
	line.add_theme_color_override("font_color",colors.accent if heading else colors.ink)
	line.text = copy
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(line)
	return line

func _columns(parent: Control, kind: String, due: String, stock: String, heading := false) -> void:
	# Measure numeric columns across the whole table, leaving spare width
	# for material names. Neither a number nor its unit should split.
	var values := [kind, due, stock]
	for column in values.size():
		# Column labels follow the player's text scale. Reserve the extra
		# section-title emphasis for the headings above each table.
		var line := _text(values[column],false,parent)
		if heading: line.add_theme_color_override("font_color", colors.accent)
		if column == 0: continue
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.size_flags_horizontal = Control.SIZE_FILL
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _table() -> GridContainer:
	var card := PanelContainer.new()
	var face := Aurora.face(colors.surface,colors.edge)
	face.set_content_margin_all(point_size*0.5)
	card.add_theme_stylebox_override("panel",face)
	rows.add_child(card)
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation",roundi(point_size*0.45))
	table.add_theme_constant_override("v_separation",roundi(point_size*0.32))
	card.add_child(table)
	return table

func _action(copy: String, run: Callable, primary := false, parent: Control = rows) -> Button:
	var button := Button.new()
	button.set_meta(&"owns_font_scale", true)
	button.custom_minimum_size.y = maxf(48.0,touch)
	button.text = copy
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_override("font",TYPE)
	button.add_theme_font_size_override("font_size",point_size)
	Aurora.button(button,colors,primary)
	button.pressed.connect(run)
	parent.add_child(button)
	return button

func _refresh() -> void:
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	var book = world.inventory
	var level := int(book.settlement.level)
	if level < 11:
		hide()
		return
	var state := Orders.ledger(book)
	var definition := Orders.definition(level)
	var served := Orders.deliveries(book.settlement,book.world_state)
	for child in header.get_children():
		header.remove_child(child)
		child.queue_free()
	var title := Orders.Cards.goal(level)
	if title.is_empty(): title = definition.goal().replace("_"," ")
	var heading: String = {"daily_goals":"Daily goals", "away_report":"While you were away"}.get(page,"Level %d   ·   %s" % [level,title])
	_text(heading,true,header)
	_action("Camp",hide,false,header).custom_minimum_size.x = maxf(touch*1.5,point_size*4.0)
	if Orders.roll_day(state): world._checkpoint_lifecycle()
	if page == "daily_goals":
		_daily(state)
		_fit_report.call_deferred()
		return
	var away: Dictionary = world.get_meta("away_report",{})
	if page == "away_report" and not away.is_empty():
		_return_report(away)
		_fit_report.call_deferred()
		return
	_text("%d / %d orders served" % [definition.orders_filled(served),definition.customer_demands()])
	if not feedback.is_empty(): _text(feedback)
	_action("Daily goals   ·   %d ready" % state.earned_goals,_switch.bind("daily_goals"))
	if not away.is_empty(): _action("While you were away",_switch.bind("away_report"))
	var item := Orders.current(level,state)
	if not item.is_empty():
		_text(item.title,true)
		if item.id.begins_with("tower_tier_2_fittings"):
			_text("Brace the watchtowers, then fit the armor. Tower level 2 has its own order.")
		if item.id.begins_with("customer_lane_2"):
			_text("Open a second line at the west counter. Two more customers can wait and arrivals take 40% less time.")
		if item.id.begins_with("fence_segment_1"):
			_text("Reinforce the east wall north of the gate. Each stage raises one section.")
		_text("Pay in bundles from your pack and storehouse.")
		var table := _table()
		_columns(table,"Material","Due","Have",true)
		var remaining := Orders.due(level,state)
		var payable := false
		for kind in remaining:
			if remaining[kind] == 0: continue
			var available := Orders.stock(book,world.carry,kind)
			_columns(table,String(kind).capitalize(),str(remaining[kind]),str(available))
			payable = payable or available > 0
		var confirm := _action("Pay available bundles",_fund.bind(item.id),true)
		confirm.disabled = not payable or not world.settlement_loop.can_transact()
		if not payable:
			_text("Gather one of the materials above to pay this order.")
		else:
			_text("Pay only what is still due. Partial payments stay with this order.")
	else:
		_text(Orders.objective(book),true)
	for id in Orders.NATIVE:
		if definition.offers().has(id) and not book.complete(id):
			_text("Also required at the camp pad · " + definition.titles()[id])
	if level >= 27:
		_text("Workshop recipes",true)
		_text("Fuel refinery · " + ("Paused for rubber" if state.recipe == "rubber" else "Automatic"))
		_text("Runs while you play. Rubber uses the fuel refinery. Switching resets the current cycle.")
		for kind in Orders.RECIPES:
			if not Orders.unlocked(level,state,kind): continue
			var inputs := PackedStringArray()
			var bill := Orders.ingredients(kind)
			for material in bill:
				var name_text := String(material).replace("_"," ")
				if bill[material] == 1: name_text = name_text.trim_suffix("s")
				inputs.append("%d %s" % [bill[material],name_text])
			_text("%s   ·   %d in stock   ·   %s" % [kind.capitalize(),Orders.stock(book,world.carry,kind)," + ".join(inputs)])
			var active: bool = state.recipe == kind
			_action(("Stop " if active else "Make ") + kind,_select.bind("" if active else kind),active)
	if book.work_owned("smokehouse"):
		_text("Smokehouse   ·   Jerky",true)
		_text("Beyond the east gate. Cooked meat becomes jerky for customers who order it.")
	elif level == 11:
		_text("Pay here for all three stages. The smokehouse beyond the east gate prepares jerky.")
	_text("Storehouse income",true)
	var crew := Orders.recruits(state)
	if crew > 0: _text("Gathering crew   ·   %d recruits delivering wood, stone and meat" % crew if crew > 1 else "One recruit delivering wood, stone and meat")
	var rates := Orders.rates(book,world.encounters)
	var income := _table()
	_columns(income,"Material","Stored","Per min",true)
	for kind in rates:
		_columns(income,String(kind).capitalize(),str(book.stored[kind]),"%.2f" % rates[kind])
	_text("Half rate while away · %d hours maximum" % Orders.offline_hours(book))
	_action("Refresh balances",_refresh)

func _fit_report() -> void:
	if not visible or page == Orders.KEY: return
	var safe: Rect2 = dock.hud.dock_pane(dock.hud.hud_pane(dock.hud._safe_rect(), false))
	var content := header.get_combined_minimum_size().y + rows.get_combined_minimum_size().y
	size.y = mini(int(safe.size.y),ceili(content+48))
	position.y = roundi(safe.get_center().y - size.y*0.5)

func _switch(next: String) -> void:
	page = next
	feedback = ""
	scroll.scroll_vertical = 0
	layout()

func _card() -> VBoxContainer:
	var frame := PanelContainer.new()
	var face := Aurora.face(colors.surface, colors.edge)
	face.set_content_margin_all(point_size * 0.55)
	frame.add_theme_stylebox_override("panel",face)
	rows.add_child(frame)
	var body := VBoxContainer.new()
	frame.add_child(body)
	return body

func _bank_view(state: Dictionary) -> Array:
	return [state.day, state.earned_goals, state.goals.work, state.goals.order, state.goals.raid, state.done, state.trade]

func _update_bank() -> void:
	if page != "daily_goals" or not visible or gestures.pointer >= 0: return
	var state := Orders.inspect(world.inventory)
	if _bank_view(state) == last_bank and floori(Time.get_unix_time_from_system()/86400.0) <= state.day: return
	var offset := scroll.scroll_vertical
	_refresh()
	scroll.set_deferred("scroll_vertical",offset)

func _daily(state: Dictionary) -> void:
	last_bank = _bank_view(state)
	var work := Orders.current(world.inventory.settlement.level,state)
	var total := int(state.earned_goals)
	for kind in GOALS: total += int(state.goals[kind])
	_text("3-day bank   ·   %d / 9 goals" % total,true)
	_text("One of each goal arrives daily at midnight UTC. Completed goals stay banked until claimed.")
	for kind in GOALS:
		var card := _card()
		var available := int(state.goals[kind])
		if not available:
			_text(GOALS[kind][0] + "   ·   No open goal", true, card)
			continue
		_text("%s   ·   %d available" % [GOALS[kind][0], available], true, card)
		var line: String = GOALS[kind][1]
		if kind == "work" and not work.is_empty():
			line = "Complete " + work.title + "."
		if kind == "order" and state.trade == "jerky":
			line = "Serve the full jerky order at the counter."
		_text(line, false, card)
	_text("%d rewards ready" % state.earned_goals if state.earned_goals != 1 else "1 reward ready",true)
	_text("Each reward covers up to 5 minutes of gathering wood and stone for the current work order.")
	if not feedback.is_empty(): _text(feedback)
	if state.earned_goals > 0:
		_action("Claim one reward",_claim,true).disabled = not world.settlement_loop.can_transact()
	_action("Work orders",_switch.bind(Orders.KEY))

static func _duration(seconds: int) -> String:
	if seconds >= 86400 and seconds % 86400 == 0: return "%d days" % (seconds / 86400) if seconds > 86400 else "1 day"
	if seconds >= 86400: return "%d d %d h" % [seconds / 86400, (seconds / 3600) % 24]
	if seconds < 60: return "%d s" % seconds
	if seconds % 3600 == 0: return "%d h" % (seconds / 3600)
	if seconds < 3600: return "%d min" % (seconds / 60)
	return "%d h %02d min" % [seconds / 3600, (seconds / 60) % 60]

func _return_report(report: Dictionary) -> void:
	_text("Away for " + _duration(report.elapsed),true)
	_text("Stations worked at half speed for %s." % _duration(report.credited))
	if report.elapsed >= report.limit:
		_text("Reached the %d-hour production cap." % (report.limit / 3600))
	var card := _card()
	_text("Added to your storehouse",true,card)
	for kind in report.delivery:
		var row := HBoxContainer.new()
		card.add_child(row)
		_text(String(kind).capitalize(),false,row)
		_text("+%d" % report.delivery[kind],true,row).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_text("Raids and construction paused while you were away.")
	_action("Daily goals",_switch.bind("daily_goals"),true)
	_action("Work orders",_switch.bind(Orders.KEY))

func _claim() -> void:
	if not world.settlement_loop.can_transact(): return
	var before: Dictionary = world.inventory.stored.duplicate()
	if Orders.claim_goal(world.inventory, world.carry):
		var added := PackedStringArray()
		for kind in ["wood","stone"]:
			var amount := int(world.inventory.stored[kind]) - int(before[kind])
			if amount > 0: added.append("%d %s" % [amount, kind])
		feedback = "Stored " + " and ".join(added) + "."
		_commit()
	else:
		feedback = "Your current timber and stone needs are covered."
		_refresh()

func _fund(id: String) -> void:
	if world.settlement_loop.can_transact() and Orders.fund(world.inventory,world.carry,id):
		var item := Orders.current(int(world.inventory.settlement.level),Orders.ledger(world.inventory))
		feedback = "Partial payment saved." if item.get("id") == id else "Work order complete."
		if item.get("id") != id and id.begins_with("smokehouse"):
			feedback = "Smokehouse ready." if id == "smokehouse" else "Smokehouse stage %s of 3 paid." % id.right(1)
		if item.get("id") != id and id.begins_with("fence_segment_1"):
			feedback = "East fence run complete." if id == "fence_segment_1" else "First east wall section reinforced."
		if item.get("id") != id and id.begins_with("customer_lane_2"):
			feedback = "Both customer lanes are open." if id == "customer_lane_2" else "Lane boards installed."
		if item.get("id") != id and id.begins_with("tower_tier_2_fittings"):
			feedback = "Tower armor fitted." if id == "tower_tier_2_fittings" else "Tower braces fitted."
		scroll.scroll_vertical = 0
		_commit()
	else:
		feedback = "No available materials for this order."
		_refresh()

func _select(recipe: String) -> void:
	if world.settlement_loop.can_transact() and Orders.select(world.inventory,recipe):
		feedback = "Production stopped." if recipe.is_empty() else "Making " + recipe + "."
		_commit()

func _commit() -> void:
	world.carry.sync()
	world._inventory_changed()
	if world.persist_blocked: feedback = "Could not save. Return to camp and retry."
	_refresh()
