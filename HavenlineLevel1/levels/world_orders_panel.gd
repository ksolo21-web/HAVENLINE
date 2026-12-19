extends PopupPanel
## A single tender at a time, with no second inventory or out-of-band rewards.
const Aurora = preload("res://field_aurora.gd")
const Orders = preload("res://levels/world_orders.gd")
const TYPE = preload("res://assets/field_ui/type/BarlowSemiCondensed-SemiBold.ttf")
var dock
var world
var colors: Dictionary
var rows := VBoxContainer.new()
var scroll := ScrollContainer.new()
var touch: float
var point_size: int
var feedback := ""

func open(host) -> void:
	dock = host
	world = dock.world
	colors = dock.colors
	host.add_child(self)
	popup_hide.connect(queue_free)
	add_theme_stylebox_override("panel",Aurora.face(colors.solid,colors.edge))
	var margin := MarginContainer.new()
	for side in ["left","top","right","bottom"]:
		margin.add_theme_constant_override("margin_" + side,14)
	add_child(margin)
	margin.add_child(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(rows)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",10)
	popup(Rect2i(host.hud.dock_pane(host.hud._safe_rect())))
	host.hud.get_viewport().size_changed.connect(_resize,CONNECT_DEFERRED)
	_resize()

func _resize() -> void:
	if not visible: return
	var safe: Rect2 = dock.hud.dock_pane(dock.hud._safe_rect())
	size = Vector2i(safe.size)
	position = Vector2i(safe.position)
	touch = ceilf(dock.hud.min_touch_canvas())
	point_size = clampi(roundi(size.x / 23.0),17,24)
	_refresh()

func _text(copy: String, heading := false) -> void:
	var line := Label.new()
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_override("font",TYPE)
	line.add_theme_font_size_override("font_size",point_size + (4 if heading else 0))
	line.add_theme_color_override("font_color",colors.accent if heading else colors.ink)
	line.text = copy
	rows.add_child(line)

func _action(copy: String, run: Callable, primary := false) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = maxf(48.0,touch)
	button.text = copy
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_override("font",TYPE)
	button.add_theme_font_size_override("font_size",point_size)
	Aurora.button(button,colors,primary)
	button.pressed.connect(run)
	rows.add_child(button)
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
	var served := int(book.settlement.served) - int(book.settlement.campaign.start_served)
	_text("Level %d   ·   %s" % [level,Orders.Cards.goal(level)],true)
	_text("%d / %d orders served" % [definition.orders_filled(served),definition.customer_demands()])
	_action("Return to camp",hide)
	if not feedback.is_empty(): _text(feedback)
	var item := Orders.current(level,state)
	if not item.is_empty():
		_text(item.title,true)
		_text("Bundles left to pay   ·   Available in pack and storehouse")
		var remaining := Orders.due(level,state)
		var payable := false
		for kind in remaining:
			if remaining[kind] == 0: continue
			var available := Orders.stock(book,world.carry,kind)
			_text("%s    %d left   ·   %d available" % [String(kind).capitalize(),remaining[kind],available])
			payable = payable or available > 0
		var confirm := _action("Pay available bundles",_fund.bind(item.id),true)
		confirm.disabled = not payable or not world.settlement_loop.can_transact()
		_text("Each payment stays with this order. Finish the last step to unlock its benefits.")
	else:
		_text(Orders.objective(book),true)
	for id in Orders.NATIVE:
		if definition.offers().has(id) and not book.complete(id):
			_text("Also required at the camp pad · " + definition.titles()[id])
	if level >= 27:
		_text("Production",true)
		_text("Runs while you play. Rubber uses the fuel refinery. Switching resets the current cycle.")
		for kind in Orders.RECIPES:
			if not Orders._unlocked(level,state,kind): continue
			var inputs := PackedStringArray()
			var bill := Orders.ingredients(kind)
			for material in bill:
				inputs.append("%d %s" % [bill[material],String(material).replace("_"," ")])
			_text("%s   ·   %d in stock   ·   %s" % [kind.capitalize(),Orders.stock(book,world.carry,kind)," + ".join(inputs)])
			var active: bool = state.recipe == kind
			_action(("Stop " if active else "Make ") + kind,_select.bind("" if active else kind),active)
	_action("Refresh balances",_refresh)

func _fund(id: String) -> void:
	if world.settlement_loop.can_transact() and Orders.fund(world.inventory,world.carry,id):
		feedback = "Materials paid."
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
