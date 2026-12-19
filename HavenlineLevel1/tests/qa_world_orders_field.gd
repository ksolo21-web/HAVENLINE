extends "res://tests/qa_world_orders.gd"
## Keep the same game instance for all transitions. The ledger suite separately
## validates cold snapshots. Here the live UI and default offline adapter own Continue.
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Scene = preload("res://field_opening.tscn")
const OrdersPanel = preload("res://levels/world_orders_panel.gd")
const Report = preload("res://camp_overview/report.gd")
const Grants = preload("res://field_level_complete_grants.gd")

class Display extends "res://field_hud_display.gd":
	func read(_window: Window) -> void: pass

func reload_book() -> void:
	check(book.restore(book.snapshot()),"restore in place")

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	play.call_deferred()

func chapter_end():
	root.gui_embed_subwindows = true
	root.size = Vector2i(948,1048)
	var world = Scene.instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	book = world.inventory
	check(book.restore(JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l10_start_v18.json"))),"L10 stage")
	# The live lifecycle writes repair spending from the raid clock. Seed it
	# alongside the inventory, exactly as a field restore does.
	check(world.encounters.raids.clock.restore(book.world_state.pack.raid),"L10 raid receipts")
	for id in Levels.by_ordinal(10).exit_conditions().paid:
		if not book.complete(id): native(id)
	# The inventory-only fixture above is restored after _ready. Publish
	# the hearth and depot just as the live startup path does.
	world._apply_hearth(book.complete(world.HEARTH_OFFER), false)
	world.depot.refresh(world.camp_active)
	check(world.camp_active and world.depot.house.tier > 0, "live storehouse restored")
	var journal := book.settlement
	for portions in Levels.by_ordinal(10).order_sizes_frozen():
		supply("meat",portions)
		book.carried.meat -= portions
		journal.cooked += portions
		journal.counter_stock += portions
		var order := int(journal.served)+1
		journal.market.order = Market.new_order(order,portions)
		check(Market.sell(journal,order),"L10 sale")
	return world

func play() -> void:
	var world = chapter_end()
	var sequence = world.settlement_loop.completion
	check(sequence.backend.get_script() == Grants,"real offline adapter")
	for level in range(10,51):
		if failed: break
		if level >= 11:
			check(book.settlement.level == level,"admitted")
			verify_report(world, level)
			if level in [11,27,41,50]: await open_report(world, level)
			if level in [11,27,41]:
				var dock = world.opening_hud.camp_dock
				dock.choose(Orders.KEY)
				await process_frame
				var panel = dock.get_child(-1)
				check(panel is OrdersPanel and panel.visible and panel.rows.get_child_count() > 5,"open work orders from dock")
				if panel is OrdersPanel:
					if level == 11:
						supply("wood",1)
						var before := int(book.stored.wood + book.carried.wood)
						panel._refresh()
						for frame in 4: await process_frame
						var pay: Button
						for child in panel.rows.get_children():
							if child is Button and child.text == "Pay available bundles": pay = child
						check(pay != null, "payment button exists")
						if pay:
							panel.scroll.ensure_control_visible(pay)
							await process_frame
							tap(panel, pay)
						var paid := int(Orders.ledger(book).partial.get("wood",0))
						check(paid > 0 and before-paid == int(book.stored.wood+book.carried.wood),"live Build payment debits stock")
						var first := Report.work_project(world)
						check(first.id == "smokehouse_step1" and first.paid > 0.0 and first.paid < 1.0, "partial work shown once")
						check(first.due.get("wood",0) + paid == Orders.current(level,Orders.inspect(book)).bill.wood, "remaining wood after partial")
						check(read(world._capture_save().state) != null,"field snapshot with partial order")
					panel.hide()
				await process_frame
			if level in [15,25,35,45]:
				check(world.defense_tower.tier() == floori(level / 10.0),"tower tier needs payment")
			run_level(level)
			var completed := Report.planner(world)
			check(completed.campaign.served == completed.campaign.goal, "all orders served")
			check(completed.campaign.objective == "All orders served", "overview moves past the paid build")
			check(Report.work_project(world).is_empty(), "paid order disappears")
			if level in [15,25,35,45]:
				check(world.defense_tower.tier() == 1 + floori(level / 10.0),"paid tower tier active")
		if failed: break
		check(world.settlement_loop.ready(),"eligible for offline Continue")
		world.settlement_loop.check_completion()
		for i in 400:
			sequence.advance(1.0/60.0)
			if sequence.can_admit(): break
			if i%60==0: await process_frame
		check(sequence.can_admit() and sequence.grants.is_empty(),"admission without unconfirmed rewards")
		if level == 10:
			var intro: String = world.opening_hud.complete_reward_copy
			check(intro.contains("daily goals") and intro.contains("half speed"), "offline L10 read beat explains goals and away time")
		check(world.enter_next_level(),"Continue")
		check(book.settlement.level == mini(level+1,50),"destination")
		check(book.world_state.get(sequence.PENDING_REWARDS,{}).has(str(level)),"pending offline reward")
		await process_frame
	if not failed:
		check(book.works_finished() and not world.settlement_loop.ready(),"final receipt suppresses repeat completion")
		check(Report.planner(world).campaign.finished, "overview reflects final signal")
		var saved: Dictionary = world._capture_save().state
		check(read(saved) != null,"reload the final field snapshot")
		check(saved.settlement.level == 50 and saved.world[Orders.KEY].finished,"final snapshot")
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	print("WORLD_ORDERS_FIELD checks=",checks," failed=",failed)
	quit(int(failed))

func tap(panel, button: Button) -> void:
	check(button != null and not button.disabled, "enabled panel action")
	if button == null or button.disabled: return
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 4
		event.pressed = pressed
		event.position = button.get_global_rect().get_center()
		panel.push_input(event, true)

func verify_report(world, level: int) -> void:
	if level == 11:
		var saved: Dictionary = book.world_state.get(Orders.KEY, {})
		book.world_state.erase(Orders.KEY)
		Report.planner(world)
		Report.production(world.opening_hud.camp_dock)
		check(not book.world_state.has(Orders.KEY), "preview never inserts a work ledger")
		if not saved.is_empty(): book.world_state[Orders.KEY] = saved
	var state := Orders.inspect(book)
	var before := state.duplicate(true)
	var plan := Report.planner(world)
	check(plan.campaign.served == 0 and plan.campaign.goal == Orders.definition(level).customer_demands(), "new demand count")
	var work: Array = plan.projects.filter(func(p): return p.get("work_order", false))
	check(work.size() == 1 and work[0].id == Orders.current(level, state).id, "only current work order")
	if work.is_empty(): return
	var row: Dictionary = work[0]
	for kind in Orders.due(level, state):
		var due := int(Orders.due(level, state)[kind])
		check(row.due.get(kind,0) == due, "published bill " + kind)
		check(row.missing.get(kind,0) == maxi(0,due - Orders.stock(book,world.carry,kind)), "available " + kind)
	for id in Orders.NATIVE:
		var matches: Array = plan.projects.filter(func(p): return p.id == id)
		check(matches.size() == int(book.offer_open(id)), "native offer eligibility " + id)
	var production := Report.production(world.opening_hud.camp_dock)
	check(production.income == Orders.rates(book, world.encounters), "production reflects roster and damage")
	for kind in Orders.RECIPES:
		var matches: Array = production.recipes.filter(func(r): return r.kind == kind)
		check(matches.size() == int(Orders.unlocked(level, state, kind)), "recipe unlock " + kind)
		if not matches.is_empty():
			check(matches[0].stock == Orders.stock(book,world.carry,kind) and matches[0].bill == Orders.ingredients(kind), "recipe and stock " + kind)
	check(state == before, "reports leave payments and production untouched")

func open_report(world, level: int) -> void:
	var dock = world.opening_hud.camp_dock
	var hud = world.opening_hud
	var metrics := Display.new()
	hud.display_metrics = metrics
	metrics.mobile = true
	# Exercise each late milestone with a different phone pane.
	var spec: Array = {11:[948,1048,342], 27:[1080,2520,422], 41:[1968,2184,368], 50:[1080,2520,400]}[level]
	root.size = Vector2i(spec[0], spec[1])
	metrics.font_scale = 1.30 if level == 41 else 1.0
	metrics.safe = Rect2(Vector2.ZERO, Vector2(root.size))
	metrics.density = float(spec[2]) / 160.0
	metrics.physical_density = metrics.density
	metrics.foldable = level in [27,41]
	await process_frame
	hud._refresh_display()
	hud.reflow()
	var before := book.snapshot().duplicate(true)
	dock.choose("overview")
	var view = dock.planning_panel
	for i in 4: await process_frame
	check(view.visible and view.current.has("income"),"production available")
	if level == 11:
		check(view.bundles({"planks":1,"blocks":1,"frame":2}) == "1 plank · 1 block · 2 frames", "remaining bundle labels")
	if level == 27:
		var state := Orders.inspect(book)
		var need := {"fuel":3, "rubber":2}
		check(view.source_hint("rubber", need, false).begins_with("After making fuel"), "use automatic fuel first")
		var previous: String = state.recipe
		check(Orders.select(book,"rubber"), "start rubber")
		view.refresh()
		check(view.current.refinery.has("hint") and view.current.recipes[0].selected, "rubber pauses fuel")
		check(Report.planner(world).campaign.fuel_paused, "fuel shortage guidance respects rubber selection")
		check(view.source_hint("fuel", need, true).begins_with("After making rubber"), "finish selected rubber first")
		check(view.source_hint("rubber", need, true).begins_with("Keep Rubber"), "do not restart rubber")
		Orders.select(book,previous)
		view.refresh()
		check(not view.current.refinery.has("hint"), "fuel resumes when rubber stops")
		check(not Report.planner(world).campaign.fuel_paused, "automatic fuel guidance restored")
	tap(view,view.tabs[2])
	for i in 4: await process_frame
	check(view.selected == 2 and view.current.campaign.has("goal"), "touch selects Build")
	check(before == book.snapshot(), "review preserves the campaign snapshot")
	var order: Dictionary = view.current.projects[0]
	check(order.work_order and order.paid == 0.0, "current order starts unpaid")
	for kind in order.due:
		check(view.bundles(order.due).contains("%d %s" % [order.due[kind],kind]), "whole bundle units " + kind)
	var link: Button = view.summary_area.get_node("OpenWorkOrders")
	if view.scroll.is_ancestor_of(link):
		view.scroll.ensure_control_visible(link)
		await process_frame
	tap(view, link)
	for i in 3: await process_frame
	check(dock.planning_panel is OrdersPanel and dock.planning_panel.visible and not is_instance_valid(view), "overview opens real Work orders")
	var columns := 0
	var area: Rect2 = dock.planning_panel.scroll.get_global_rect()
	check(area.size.x >= dock.planning_panel.rows.size.x, "table fits work order pane")
	for label: Label in dock.planning_panel.rows.find_children("*", "Label", true, false):
		if label.text in ["Material","Due","Have","Stored","Per min"]:
			columns += 1
			var cell := label.get_global_rect()
			check(cell.position.x >= area.position.x and cell.end.x <= area.end.x, "column within pane " + label.text)
			check(label.get_line_count() == 1, "order column fits " + label.text)
	check(columns == 6, "payment and income columns present")
	dock.planning_panel.hide()
	await process_frame
