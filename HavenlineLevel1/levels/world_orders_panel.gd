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
	_text("Level %d   ·   %s" % [level,title],true,header)
	_action("Camp",hide,false,header).custom_minimum_size.x = maxf(touch*1.5,point_size*4.0)
	_text("%d / %d orders served" % [definition.orders_filled(served),definition.customer_demands()])
	if not feedback.is_empty(): _text(feedback)
	var away: Dictionary = world.get_meta("work_order_output",{})
	if not away.is_empty():
		var supplies := PackedStringArray()
		for kind in away: supplies.append("%d %s" % [away[kind],String(kind).replace("_"," ")])
		_text("Last time away · " + ", ".join(supplies))
	var item := Orders.current(level,state)
	if not item.is_empty():
		_text(item.title,true)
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
	Orders.roll_day(state)
	_text("Daily goals",true)
	_text("Finish a work order, serve a full order or repel a raid without a breach. Up to three days carry over.")
	_text("Work orders  %d     Sales  %d     Defences  %d" % [state.goals.work,state.goals.order,state.goals.raid])
	if state.earned_goals > 0:
		_text("Each claim supplies up to five minutes of timber and stone toward an open bill.")
		_action("Claim materials  ·  %d" % state.earned_goals, _claim,true)
	_text("Storehouse income",true)
	var crew := Orders.recruits(state)
	if crew > 0: _text("Gathering crew   ·   %d recruits delivering wood, stone and meat" % crew if crew > 1 else "One recruit delivering wood, stone and meat")
	var rates := Orders.rates(book,world.encounters)
	var income := _table()
	_columns(income,"Material","Stored","Per min",true)
	for kind in rates:
		_columns(income,String(kind).capitalize(),str(book.stored[kind]),"%.2f" % rates[kind])
	_text("Half rate while away · %d hours maximum" % (12 if book.work_owned("storehouse_upgrade") else 8))
	_action("Refresh balances",_refresh)

func _claim() -> void:
	if not world.settlement_loop.can_transact(): return
	if Orders.claim_goal(world.inventory, world.carry):
		feedback = "Materials added to the storehouse."
		_commit()
	else:
		feedback = "Your current timber and stone needs are covered."
		_refresh()

func _fund(id: String) -> void:
	if world.settlement_loop.can_transact() and Orders.fund(world.inventory,world.carry,id):
		var item := Orders.current(int(world.inventory.settlement.level),Orders.ledger(world.inventory))
		feedback = "Partial payment saved." if item.get("id") == id else "Work order complete."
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
