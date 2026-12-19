extends Node3D

const Market = preload("res://field_market.gd")
const Rules = preload("res://field_settlement.gd")
const Progress = preload("res://field_progression.gd")
const Shore = preload("res://field_lakeshore.gd")
const Counter = preload("res://field_counter.gd")
const Survivor = preload("res://field_survivor.gd")
const Completion = preload("res://field_level_complete.gd")
const Transfers = preload("res://field_production_transfer.gd")
const COOK_SECONDS: float = Rules.CYCLE_SECONDS.meat
var world
var station_seconds := 0.0
var second_survivor: Survivor
var works
var transfers
var conveyors
var exchange
var belt_audio_initialized := false
var belt_was_blocked := false
var cooking: float:
	get:
		return maxf(float(world.inventory.settlement.work_seconds.meat), world.shore_catch.cook_seconds) if world else 0.0
var hot := false
var announced_finish := false
var production_frames: Array[Dictionary] = []
const CONTINUE_DELAY := 0.35
const TAP_SLOP := 7.0 # Same canvas-space tolerance as the camp map.
const MOUSE_POINTER := -2
var finger := -1
var completion: Completion
var press_origin := Vector2.ZERO
var tap_eligible := false
var offline_press := false
var recruits: Array = []
var tracked_works: Dictionary
var unclaimed_goals := 0
var visible_since := INF

func install(host: Node3D) -> void:
	world = host
	if world.has_signal("pet_assist"):
		world.connect("pet_assist", _on_pet_assist)
	if world.inventory.settlement.level >= 11: _observe_goals()
	completion = Completion.new()
	add_child(completion)
	completion.install(self)
	world.opening_hud.level_continue.visibility_changed.connect(_track_continue_visibility)
	world.opening_hud.level_continue_offline.pressed.connect(func(): completion.press_offline())
	world.lakeshore = Shore.new()
	add_child(world.lakeshore)
	world.lakeshore.setup(world)
	world.processors = preload("res://field_processors.gd").new()
	add_child(world.processors)
	world.processors.setup(world)
	works = preload("res://field_worksites.gd").new()
	add_child(works)
	works.setup(world)
	world.owl = preload("res://field_owl.gd").new()
	add_child(world.owl)
	world.owl.setup(world)
	world.survivor = Survivor.new()
	add_child(world.survivor)
	world.survivor.setup(world)
	world.counter = Counter.new()
	add_child(world.counter)
	world.counter.setup(world,make_customer,serve,prepare_order)
	world.counter.served.connect(_meal_received)
	transfers = Transfers.new()
	add_child(transfers)
	transfers.setup(world)
	conveyors=preload("res://field_conveyors.gd").new()
	add_child(conveyors)
	conveyors.setup(world,self)
	exchange=preload("res://field_goods_exchange.gd").new()
	add_child(exchange)
	exchange.setup(world)
	world.counter.set_active(world.inventory.complete(Progress.SECOND), int(world.inventory.settlement.served))
	sync()
	_present_production(0.)

func make_customer(choice: String) -> Node3D:
	return world.survivor.make_customer(choice)

# Every committed order, defence, work payment and goal redemption passes
# through inventory_changed. Rebind on restore so old banked goals never replay.
func _observe_goals() -> void:
	var works_state = world.inventory.world_state.get("world_01_works")
	if not works_state is Dictionary: return
	var bank := int(works_state.get("earned_goals",0))
	if is_same(tracked_works,works_state):
		for i in maxi(0,bank-unclaimed_goals):
			load("res://campaign/milestones.gd").progress(world.inventory,"regular")
	tracked_works = works_state
	unclaimed_goals = bank

func sync_second_survivor() -> void:
	var level: int = world.inventory.settlement.level
	if level >= 11: _observe_goals()
	if level >= 12 or (world.processors and world.processors.mills): world.processors.sync_mills()
	if level >= 14 or not recruits.is_empty():
		var orders = load("res://levels/world_orders.gd")
		var count: int = orders.recruits(world.inventory.world_state.get(orders.KEY,{})) if level >= 14 else 0
		while recruits.size() > count: recruits.pop_back().queue_free()
		while recruits.size() < count:
			var worker = load("res://campaign/crew_shift.gd").new()
			add_child(worker)
			worker.assign(world,recruits.size())
			recruits.append(worker)
	var journal: Dictionary = world.inventory.settlement
	if not world.inventory.complete(Rules.Levels.SECOND_SURVIVOR_KEY) or not journal.has("campaign"): return
	if journal.campaign.crew2.is_empty(): journal.campaign.crew2 = Rules.SECOND_CREW.duplicate(true)
	if is_instance_valid(second_survivor): return
	second_survivor = Survivor.new()
	add_child(second_survivor)
	second_survivor.setup_hauler(world)

func ready() -> bool:
	return Rules.current_exit_met(world.inventory.settlement, world.inventory.build_order, world.inventory.world_state)

func can_transact() -> bool:
	return _simulation_active() and world.reset_time <= 0 and completion.save_level == 0

func _simulation_active() -> bool:
	return world.field_ready and not world.persist_blocked and not world.closing

func sync() -> void:
	var journal: Dictionary = world.inventory.settlement
	world.opening_hud.settlement_status(journal,0)
	world.opening_hud.reflow()

func advance(dt: float, present_on_display := false) -> void:
	exchange.advance(dt)
	world.context.tick(world,dt)
	var selected: String = world.context.selected()
	world.context.dispatching = true
	world.survivor.advance(dt)
	if is_instance_valid(second_survivor): second_survivor.advance_hauler(dt)
	world.context.dispatching = false
	if not recruits.is_empty() and can_transact():
		for worker in recruits: worker.work(dt)
	world.owl.advance(dt)
	# Existing jobs advance even when nobody is on an apron. A new handoff enters
	# the hopper after this step, so a late delivery cannot earn a head start.
	_advance_production(dt)
	world._step_receivers(selected)
	# A carrier at the station can take a finished lot before the unattended
	# outfeed reserves it; both draw from the same available output.
	if can_transact() and selected.begins_with("work:"): exchange.at_station(selected.trim_prefix("work:"))
	if _simulation_active(): conveyors.advance(dt)
	world.shore_catch.advance(dt)
	_update_belt_mix()
	works.advance(dt,selected)
	if can_transact(): exchange.visit(dt,selected)
	if selected.begins_with("repair:"):
		world.encounters.raids.sites.repair(selected.trim_prefix("repair:"))
	var progress := _present_production(dt, present_on_display)
	world.counter.set_active(world.inventory.complete(Progress.SECOND),int(world.inventory.settlement.served))
	if can_transact():
		advance_campaign_demand(dt)
		world.counter.advance(dt)
	world.counter.show_cash(world.inventory.till_balance())
	world.counter.show_goods(world.inventory.settlement)
	check_completion()
	if not works.active.is_empty():
		for flight in world.carry.flights:
			if flight.to == "work:"+works.active: progress = maxf(progress,flight.t)
	world.opening_hud.settlement_status(world.inventory.settlement,progress)

func check_completion() -> void:
	if not announced_finish and _simulation_active() and ready():
		announced_finish = true
		completion.begin()

func _on_pet_assist(_pet_id: String, action: String) -> void:
	if action == "fight" and world.encounters.raids.clock.phase == "attack":
		load("res://campaign/records.gd").add(world.inventory,"assists",_pet_id.trim_prefix("pet_"))
	if action in ["fight","work"]: world.inventory.mission_event("pet_assist")

func mission_conditions() -> Dictionary:
	var broken := []
	for site in ["tower","furnace"]:
		if world.encounters.raids.clock.is_down(site): broken.append(site)
	return {"broken":broken}

func commit_receipt(cue: String, at: Vector3, audio_id := "") -> bool:
	if world.inventory.has_method("mission_event"):
		match cue:
			"conveyor_delivery","worker_delivery":
				if world.inventory.settlement.level >= 7: load("res://campaign/milestones.gd").progress(world.inventory,"hands_and_belts")
			"meal_served": world.inventory.mission_event("order", mission_conditions())
			"survivor_rescued": world.inventory.mission_event("crew")
			"meal_ready","process_done":
				world.inventory.mission_event("craft", mission_conditions())
				world.inventory.mission_event("meal" if cue == "meal_ready" else "planks" if audio_id == "plank_out" else "blocks")
	world._inventory_changed()
	# A belt receipt can land alongside several other receipts in one tick.
	# The HUD already reflows on changed balances; avoid a second unconditional
	# layout and avoid clearing the running workshop indicator mid-tick.
	if not Engine.is_in_physics_frame():
		world.opening_hud.settlement_status(world.inventory.settlement, 0)
	if world.persist_blocked:
		exchange.cancel_visuals()
		return false
	world.carry.sync(true)
	if audio_id.is_empty():
		world._event(cue,at)
	else:
		world._event(cue,at,audio_id)
	return true

func rescue() -> bool:
	if not world.survivor.at_rescue(world.actor.global_position): return false
	return recruit_paid_survivor()

func recruit_paid_survivor() -> bool:
	if not can_transact() or not world.inventory.settlement.survivor_paid or world.inventory.settlement.rescued: return false
	world.inventory.settlement.rescued = true
	return commit_receipt("survivor_rescued",world.survivor.actor.global_position)

func claim_worker_wood(token: String) -> bool:
	if not can_transact() or not world.inventory.settlement.rescued or not world.inventory.storage_open("wood"): return false
	if not world.inventory.settlement.worker_carry_token.is_empty() or not world.inventory.settlement.worker_supply.is_empty() or world.inventory.collected.has(token): return false
	if not world.drops.has(token) or world.drops[token].kind != "wood" or not world.survivor.can_claim(token): return false
	var position_: Vector3 = world.drops[token].mesh.global_position
	world.inventory.settlement.worker_carry_token = token
	if not commit_receipt("worker_pickup",position_): return false
	world._remove_drop(token)
	exchange.draw_worker_transfer("wood",1,position_,true)
	return true

func deliver_worker_wood() -> bool:
	if not can_transact() or not world.inventory.storage_open("wood") or not world.survivor.at_wood_receiver(): return false
	var journal: Dictionary = world.inventory.settlement
	var token: String = journal.worker_carry_token
	if token.is_empty() or world.inventory.collected.has(token):
		return false
	world.inventory.collected[token] = "wood"
	world.inventory.stored.wood += 1
	journal.worker_carry_token = ""
	journal.worker_receipts.append(token)
	journal.worker_deliveries += 1
	return commit_receipt("worker_delivery",world.depot.bins.wood.global_position)

func _meal_received(_order: int) -> void:
	world._event("meal_handoff", world.counter.customer_point.global_position)

func _update_belt_mix() -> void:
	var gain := 0.0
	var journal: Dictionary = world.inventory.settlement
	var blocked: bool = not conveyors.blocked_lane.is_empty() or journal.counter_stock >= conveyors.buffer_capacity()
	if _simulation_active():
		for lane: String in conveyors.goods:
			if journal.line_load[lane] == 0: continue
			var cargo: Node3D = conveyors.goods[lane]
			if not cargo.visible: continue
			if float(journal.line_progress[lane]) >= 1.0:
				blocked = true
				continue
			var distance := cargo.global_position.distance_to(world.actor.global_position)
			gain = maxf(gain, clampf(1.0-distance/14.0, 0.0, 1.0))
	if belt_audio_initialized and blocked != belt_was_blocked and _simulation_active():
		world._event("conveyor_hold" if blocked else "conveyor_restart",world.depot.house.global_position)
	belt_audio_initialized = true
	belt_was_blocked = blocked
	world.sound.set_conveyor_proximity(gain)

func available_to_feeder(kind: String) -> bool:
	return _simulation_active() and kind in Rules.KINDS and _producer_usable(kind) and int(world.inventory.settlement.hoppers[kind])+int(world.inventory.settlement.line_load[kind])+world.carry.incoming(kind,kind) < Rules.HOPPER_CAPACITY

func _running(kind: String) -> bool:
	var journal: Dictionary = world.inventory.settlement
	if not _simulation_active() or not _producer_usable(kind) or journal.hoppers[kind] <= 0: return false
	return Rules.Logistics.rack(journal,kind)<Rules.Logistics.WORK_RACK

func advance_unattended(dt: float, present_on_display := false) -> void:
	exchange.advance(dt)
	if not _simulation_active(): return
	_advance_production(dt)
	conveyors.advance(dt)
	world.opening_hud.settlement_status(world.inventory.settlement, _present_production(dt, present_on_display))

func _can_cook() -> bool:
	return _running("meat") or world.shore_catch.recipe_can_run()

func _advance_production(dt: float) -> void:
	if world.inventory.settlement.level >= 11 and world.inventory.world_state.has("world_01_works") and can_transact():
		station_seconds += dt
		if station_seconds >= 5.0:
			if load("res://levels/world_orders.gd").station_output(world.inventory,station_seconds,false,world.encounters):
				world._checkpoint_lifecycle()
				world.carry.sync()
			station_seconds = 0.0
	for kind: String in Rules.KINDS:
		if kind == "meat":
			if world.shore_catch.recipe_can_run():
				if not world.shore_catch.advance_recipe(dt): return
				continue
			if world.shore_catch.cook_seconds > 0.0: continue
		if not _running(kind): continue
		var seconds: float = Rules.CYCLE_SECONDS[kind]
		var elapsed: Dictionary = world.inventory.settlement.work_seconds
		if elapsed[kind] == 0:
			var cue := "cooker_start" if kind == "meat" else "process_"+kind
			var at: Vector3 = world.lakeshore.cooker_input.global_position if kind == "meat" else world.processors.input_position(kind)
			world._event(cue,at)
		elapsed[kind] = minf(seconds, float(elapsed[kind]) + dt)
		if elapsed[kind] >= seconds and not _finish_cycle(kind):
			return

func _finish_cycle(kind: String) -> bool:
	var journal: Dictionary = world.inventory.settlement
	if not _running(kind) or journal.work_seconds[kind] < Rules.CYCLE_SECONDS[kind]: return false
	journal.work_seconds[kind] = 0.0
	journal.hoppers[kind] -= 1
	if kind == "meat":
		journal.cooked += 1
		return commit_receipt("meal_ready",world.lakeshore.cooker_output.global_position)
	journal["processed_"+kind] += 1
	return commit_receipt("process_done",world.processors.output_position(kind), "plank_out" if kind == "wood" else "block_out")

func _present_production(dt: float, present_on_display := false) -> float:
	var progress := 0.0
	var fractions := {}
	for kind: String in Rules.KINDS:
		var fraction := -1.0
		if kind == "meat" and world.shore_catch.cook_seconds > 0.0:
			fraction = world.shore_catch.cook_seconds / COOK_SECONDS if world.shore_catch.recipe_can_run() else -1.0
		elif _running(kind):
			fraction = float(world.inventory.settlement.work_seconds[kind]) / float(Rules.CYCLE_SECONDS[kind])
		if fraction >= 0.0:
			progress = maxf(progress, fraction)
		fractions[kind] = fraction
	hot = fractions.meat >= 0.0
	var fish_recipe: bool = hot and world.shore_catch.cook_seconds > 0.0
	# The river clock is saved with the field, so it still advances in the
	# simulation. Workshop transforms and stock meshes are presentation.
	if present_on_display:
		production_frames.append({"dt": dt, "fractions": fractions, "fish_recipe": fish_recipe})
	else:
		_draw_production(dt, fractions, fish_recipe)
	world.river.tick(dt)
	return progress

func _process(_dt: float) -> void:
	for sample in production_frames:
		_draw_production(sample.dt, sample.fractions, sample.fish_recipe)
	production_frames.clear()

func _draw_production(dt: float, fractions: Dictionary, fish_recipe: bool) -> void:
	exchange.present_cash()
	transfers.set_meal_stock(Rules.waiting_meals(world.inventory.settlement))
	for kind: String in Rules.KINDS:
		var fraction: float = fractions[kind]
		transfers.show_cycle(kind, fraction, fish_recipe)
		if kind == "meat":
			world.lakeshore.update_activity(fraction >= 0.0)
		else:
			world.processors.set_running(kind, fraction >= 0.0)
	world.processors.tick(dt)
	world.lakeshore.tick(dt)

func cook() -> bool:
	return _finish_cycle("meat")

func withdraw_goods(kind: String) -> bool:
	return exchange.withdraw(kind)

func collect_meal() -> bool:
	if not can_transact() or not world.lakeshore.at_output(world.actor.global_position): return false
	return exchange.at_station()

func advance_campaign_demand(dt: float) -> void:
	var journal: Dictionary = world.inventory.settlement
	if journal.level < 2 or not can_transact() or not world.counter.active or dt <= 0.0: return
	var definition := Rules.Levels.current(journal)
	if definition == null:
		world.counter.arrival_clock = INF
		return
	if not journal.has("campaign"):
		# Pre-campaign saves retain every existing customer and sale.
		journal.campaign = Rules.CAMPAIGN.duplicate(true)
		journal.campaign.start_served = int(journal.served)
	var campaign: Dictionary = journal.campaign
	campaign.next_order_in = maxf(0.0, float(campaign.next_order_in) - dt)
	# The visitor queue owns movement, approach and payment. Admit the next
	# guest only when the campaign's demand is due and the prior guest left.
	var index := int(journal.served) - int(campaign.start_served)
	if journal.level >= 11: index = load("res://levels/world_orders.gd").deliveries(journal,world.inventory.world_state)
	if (index >= definition.delivery_count() and not world.inventory.works_finished()) or campaign.next_order_in > 0 or not world.counter.queue.is_empty():
		world.counter.arrival_clock = INF
	else:
		world.counter.arrival_clock = 0.0

func prepare_order(id: int) -> Dictionary:
	if not can_transact() or not world.counter.active: return {}
	var journal: Dictionary = world.inventory.settlement
	if id != int(journal.served) + 1: return {}
	var existing: Dictionary = journal.market.order
	if journal.level > 1:
		var level := Rules.Levels.current(journal)
		if level == null or not journal.has("campaign"): return {}
		var index := int(journal.served) - int(journal.campaign.start_served)
		if journal.level >= 11:
			if not existing.is_empty(): return existing
			index = load("res://levels/world_orders.gd").deliveries(journal,world.inventory.world_state)
		if index < 0 or (index >= level.delivery_count() and not world.inventory.works_finished()): return {}
		var portions := level.portions(index)
		if Market.is_meal_order(existing): return existing
		if journal.campaign.next_order_in > 0.0: return {}
		if journal.level >= 11:
			journal.market.order = load("res://levels/world_orders.gd").prepare_trade(world.inventory,world.carry,exchange,index,_meals_attainable(portions))
			if journal.market.order.is_empty(): return {}
		else:
			if not _meals_attainable(portions): return {}
			journal.market.order = Market.new_order(id, portions)
		world._inventory_changed()
		return {} if world.persist_blocked else journal.market.order
	if Market.is_meal_order(existing) and _meals_attainable(int(existing.goods.meal)): return existing
	var orders_growing: bool = int(journal.served) >= 8 or int(journal.level) > 1 and int(journal.served) >= 2
	var meals_needed := 2 if orders_growing and id % 3 == 0 else 1
	if meals_needed == 2 and not _meals_attainable(2): meals_needed = 1
	var order := Market.new_order(id,meals_needed) if _meals_attainable(meals_needed) else {}
	if order == existing: return order
	journal.market.order = order
	# The active order is saved before its request appears above the guest.
	world._inventory_changed()
	return {} if world.persist_blocked else order

func _producer_usable(raw: String) -> bool:
	if not world.inventory.is_machine_owned(raw) or world.encounters.is_machine_down(raw): return false
	return raw != "meat" or not world.encounters.is_structure_down("furnace")

func _meals_attainable(amount := 1) -> bool:
	if _producer_usable("meat"): return true
	var journal: Dictionary = world.inventory.settlement
	var stock: int = int(journal.counter_stock) + int(journal.held_meal)
	if journal.survivor_hp > 0: stock += int(journal.worker_meal)
	if world.inventory.complete("storage_wood"): stock += int(journal.product_store.meal)
	if world.inventory.is_machine_owned("meat") and not world.encounters.is_machine_down("meat"):
		stock += Rules.waiting_meals(journal)
	return stock >= amount

func counter_accepts(kind: String) -> bool:
	return kind == "meal" and _meals_attainable()

func worker_market_needs(kind: String) -> int:
	if kind != "meal": return 0
	var journal: Dictionary = world.inventory.settlement
	var wanted := int(journal.market.order.get("goods", {}).get("meal", 0))
	var en_route := int(journal.line_load.meal) + int(journal.line_load.stored_meal)
	return maxi(0, wanted - int(journal.counter_stock) - int(journal.worker_meal) - en_route)

func market_worker_product_source() -> Vector3:
	var journal: Dictionary = world.inventory.settlement
	if not world.counter.active or worker_market_needs("meal") <= 0: return Vector3.INF
	if exchange._shelf_amount("meal") > 0 and not conveyors.line_live("stored_meal"):
		return world.depot.apron.global_position
	if not conveyors.line_live("meal_to_store") and not conveyors.line_live("meal") and Rules.waiting_roasts(journal) > 0:
		return world.lakeshore.cooker_output.global_position
	return Vector3.INF

func collect_worker_meal() -> bool:
	if not _worker_can_trade() or worker_market_needs("meal") <= 0: return false
	var journal: Dictionary = world.inventory.settlement
	var at: Vector3 = world.survivor.actor.global_position
	var available_meals: int = exchange._shelf_amount("meal")
	var from_store: bool = available_meals > 0 and world.depot.at_loading_area(at) and not conveyors.line_live("stored_meal")
	var at_cooker: bool = world.lakeshore.at_output(at) and not conveyors.line_live("meal_to_store") and not conveyors.line_live("meal")
	if not from_store and not at_cooker: return false
	var supply: int = available_meals if from_store else Rules.waiting_roasts(journal)
	if supply <= 0: return false
	var source: Vector3 = exchange._shelf("meal") if from_store else world.lakeshore.cooker_output.global_position
	if from_store: journal.product_store.meal -= supply
	journal.worker_meal += supply
	if not commit_receipt("pickup_partial",source): return false
	exchange.draw_worker_transfer("meal",supply,source,true)
	return true

func worker_finished_output(raw: String) -> int:
	if raw not in ["wood","stone"] or not world.inventory.complete("storage_wood"): return 0
	if not _producer_usable(raw): return 0
	var product: String = Rules.Logistics.PRODUCT[raw]
	if conveyors.line_live(product): return 0
	return Rules.Logistics.rack(world.inventory.settlement,raw)

func collect_worker_output(raw: String) -> bool:
	if not _worker_can_trade(): return false
	var quantity := worker_finished_output(raw)
	if quantity <= 0: return false
	var at: Vector3 = world.survivor.actor.global_position
	if world.processors.at_station(at) != raw: return false
	var product: String = Rules.Logistics.PRODUCT[raw]
	var outlet: Vector3 = world.processors.output_position(raw)
	Market.add_to_worker(world.inventory.settlement,product,quantity)
	if not commit_receipt("product_pickup",outlet,"pickup_full"): return false
	exchange.draw_worker_transfer(product,quantity,outlet,true)
	return true

func worker_stock_counter() -> bool:
	if not _worker_can_trade(): return false
	var at: Vector3 = world.survivor.actor.global_position
	if not world.counter.at_service(at): return false
	return exchange.visit_counter(true, at)

func worker_bank_cash() -> bool:
	if not _worker_can_trade(): return false
	var at: Vector3 = world.survivor.actor.global_position
	if not world.depot.at_loading_area(at): return false
	var journal: Dictionary = world.inventory.settlement
	var amount := int(journal.market.worker_cash)
	if amount == 0: return false
	journal.market.worker_cash = 0
	journal.house_cash += amount
	if not commit_receipt("goods_stored",world.depot.apron.global_position,"deposit_wood"): return false
	exchange.draw_worker_transfer("money",amount,exchange._shelf("money"),false,"shelf")
	return true

func worker_bank_unrequested_goods() -> bool:
	if not _worker_can_trade() or not world.inventory.complete("storage_wood"): return false
	var at: Vector3 = world.survivor.actor.global_position
	if not world.depot.at_loading_area(at): return false
	var journal: Dictionary = world.inventory.settlement
	var moved := {}
	for kind: String in Market.PRODUCTS:
		var amount := Market.worker_stock(journal,kind)
		if amount == 0 or counter_accepts(kind): continue
		Market.add_to_worker(journal,kind,-amount)
		journal.product_store[kind] += amount
		moved[kind] = amount
	if moved.is_empty() or not commit_receipt("goods_stored",at,"deposit_wood"): return false
	for kind: String in moved:
		exchange.draw_worker_transfer(kind,moved[kind],exchange._shelf(kind),false,"shelf")
	return true

func _worker_can_trade() -> bool:
	var journal: Dictionary = world.inventory.settlement
	return can_transact() and journal.rescued and journal.survivor_hp > 0

func serve(order: int) -> bool:
	if not can_transact() or not world.counter.awaiting_payment(order): return false
	var journal: Dictionary = world.inventory.settlement
	if not Market.sell(journal, order): return false
	Rules.sell_fish_meals(journal)
	if journal.level > 1 and journal.has("campaign"):
		var definition := Rules.Levels.current(journal)
		if definition != null:
			if journal.level >= 11:
				var orders = load("res://levels/world_orders.gd")
				var state: Dictionary = orders.ledger(world.inventory)
				var trade: String = state.trade
				orders.finish_trade(world.inventory)
				if state.trade.is_empty() and trade in ["jerky","contract","caravan"]:
					var late = load("res://campaign/milestones.gd")
					late.first(world.inventory.mission_book(),trade)
					if trade != "jerky": late.progress(world.inventory,"open_road")
			else:
				journal.campaign.next_order_in = definition.demand_arrival_s()
	return commit_receipt("meal_served",world.counter.payment_rest.global_position)

func enter_next_level() -> bool:
	if not _simulation_active() or not ready(): return false
	check_completion()
	return completion.press()

func next_journal(ordinal: int) -> Dictionary:
	var journal: Dictionary = world.inventory.settlement.duplicate(true)
	if ordinal == 50 and journal.level == 50: return journal
	journal.level = ordinal
	if not journal.has("campaign"): journal.campaign = Rules.CAMPAIGN.duplicate(true)
	journal.campaign.start_served = int(journal.served)
	var level := Rules.Levels.current(journal)
	journal.campaign.next_order_in = level.demand_arrival_s() if level != null else 0.0
	journal.market.order = {}
	return journal

func publish_next_level(ordinal: int, prepared) -> void:
	var journal: Dictionary = world.last_good.settlement.duplicate(true) if world.persist_requested else next_journal(ordinal)
	world.inventory.settlement = journal
	if ordinal >= 11: _observe_goals()
	world.counter.set_active(false, int(journal.served))
	world.counter.set_active(true, int(journal.served))
	announced_finish = false
	prepared.publish()
	if ordinal == 3: world.tutorial.complete_at_level_three()
	world._refresh_field()
	sync()
	world.carry.sync(true)
	world._event("next_level", world.actor.global_position)

func _track_continue_visibility() -> void:
	if world.opening_hud.level_continue.is_visible_in_tree():
		visible_since = world.simulation_time
	else:
		visible_since = INF
		tap_eligible = false

func handle_input(event: InputEvent) -> bool:
	if conveyors and conveyors.menu.handle(event): return true
	if can_transact(): exchange.observe_stock_pointer(event)
	var button: Button = world.opening_hud.level_continue
	var armed: bool = button.is_visible_in_tree() and not button.disabled and world.simulation_time - visible_since >= CONTINUE_DELAY
	if event is InputEventKey:
		if armed and event.pressed and not event.echo and event.physical_keycode == KEY_ENTER:
			if world.opening_hud.level_continue_offline.visible: completion.press_offline()
			else: enter_next_level()
			return true
		return false
	if event.device == InputEvent.DEVICE_ID_EMULATION: return false
	var pointer := MOUSE_POINTER
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		pointer = event.index
	elif event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT: return false
	elif not event is InputEventMouseMotion:
		return false
	var offline: Button = world.opening_hud.level_continue_offline
	var offline_armed := offline.visible and armed
	if finger == -1:
		offline_press = offline_armed and offline.get_global_rect().has_point(event.position)
	var rect := offline.get_global_rect() if offline_press else button.get_global_rect()
	if finger != -1:
		if pointer != finger: return false
		if event.position.distance_to(press_origin) > TAP_SLOP or not rect.has_point(event.position):
			tap_eligible = false
		if (event is InputEventScreenTouch or event is InputEventMouseButton) and not event.pressed:
			finger = -1
			var confirm: bool = armed and tap_eligible and not event.canceled
			tap_eligible = false
			if confirm:
				if offline_press and offline_armed: completion.press_offline()
				elif not offline_press: enter_next_level()
		return true
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed and not event.canceled:
		if button.is_visible_in_tree() and rect.has_point(event.position) and pointer != world.touch_id:
			finger = pointer
			press_origin = event.position
			tap_eligible = armed
			return true
	return false

const BLOCKED_BELT := {
	"wood":"Move the saw or storehouse to reconnect the wood belt.",
	"planks":"Move the saw or storehouse to reconnect the plank belt.",
	"stone":"Move the drill or storehouse to reconnect the stone belt.",
	"blocks":"Move the drill or storehouse to reconnect the block belt.",
	"meat":"Move the cooker or storehouse to reconnect the meat belt.",
	"meal_to_store":"Move the cooker or storehouse to reconnect the roast belt.",
	"meal":"Move the cooker or counter to reconnect meal service.",
	"stored_meal":"Move the storehouse or counter to reconnect meal service."
}

func _wolves_remain() -> bool:
	return world.enemies.any(func(wolf): return is_instance_valid(wolf) and wolf.hp > 0)

static func level_exit_hint(level: int, wolves: bool, can_continue: bool) -> String:
	if can_continue:
		return "Level %d complete · Continue to Level %d." % [level, level + 1]
	if wolves:
		return "Level %d complete. Defeat the wolves, then continue." % level
	return "Level %d complete." % level

func hint(previous: String, danger: bool) -> String:
	if conveyors and not conveyors.menu.selected.is_empty() and world.inventory.offer_open(conveyors.menu.selected):return world.build_hint(conveyors.menu.selected)
	if conveyors and not conveyors.blocked_lane.is_empty() and world.field_env.is_inside_camp(world.actor.global_position):
		return BLOCKED_BELT[conveyors.blocked_lane]
	var journal: Dictionary = world.inventory.settlement
	if journal.level > Progress.WORLD_ONE_PLAYABLE_LEVELS:
		return "Level %d pending · The camp is open." % int(journal.level)
	if ready():
		return level_exit_hint(int(journal.level), _wolves_remain(), completion.active() and completion._ready_to_accept())
	if journal.level >= 11 and world.inventory.campaign:
		return load("res://levels/world_orders.gd").objective(world.inventory)
	if works.plot.visible and world.actor.position.distance_to(works.PLOT_AT) < 2.0:
		return "Rescue survivor  ·  %d wood left" % Progress.units(world.inventory.survivor_cost - int(journal.survivor_wood))
	if world.depot.apron.visible and (world.depot.at_apron(world.actor.position) or world.depot.at_loading_area(world.actor.position) or (world.depot.upgrade_mark.visible and world.depot.on_upgrade_side(world.actor.position))): return previous
	if works.active in Rules.KINDS:
		return {"wood":"Loading saw…","stone":"Loading drill…","meat":"Loading cooker…"}[works.active]
	if journal.survivor_paid and not journal.rescued: return "Survivor hired."
	if not world.next_project.is_empty(): return previous
	if not world.inventory.complete(Progress.SECOND): return previous
	var hint_: String
	var target := Vector3.INF
	if journal.held_meal > 0:
		hint_ = "Stock the north counter from the camp side."
		target = world.counter.service_point.global_position
	elif journal.worker_meal > 0 or journal.market.worker_products.values().any(func(n):return n>0):
		hint_ = "Survivor restocking the north counter."
		target = world.counter.service_point.global_position
	elif conveyors.line_live("stored_meal") and (hot or conveyors.unclaimed_orders()>0 or journal.counter_stock>0 or Rules.waiting_meals(journal)>0):
		hint_ = "Cooker feeds the counter automatically." if world.carry.available_on_shelf("meat")>0 or hot or journal.counter_stock>0 or journal.line_load.values().has(1) or journal.product_store.meal>0 else "Bring meat to the storehouse to supply the cooker."
		if world.inventory.carried.meat>0:target=world.depot.apron.global_position
	elif conveyors.line_live("meal_to_store") and journal.product_store.meal>0 and conveyors.unclaimed_orders()>0:
		hint_ = "Collect a roast at the storehouse for the north counter."
		target = world.depot.apron.global_position
	elif not conveyors.line_live("meal_to_store") and Rules.waiting_roasts(journal) > 0:
		hint_ = "Collect a roast from the cooker outfeed."
		target = world.lakeshore.output_apron_position()
	elif hot:
		hint_ = "Cooking  ·  Sending roast to storage." if conveyors.line_live("meal_to_store") else "Cooking  ·  The roast will wait at the outfeed."
	elif not journal.survivor_paid:
		hint_ = "Rescue survivor · %d wood at the southwest plot" % Progress.units(world.inventory.survivor_cost-int(journal.survivor_wood))
		target = works.PLOT_AT
	elif journal.served == 0:
		if conveyors.line_live("meat"):
			hint_ = "Deliver meat to the storehouse for the cooker."
			if world.inventory.carried.meat>0:target=world.depot.apron.global_position
		else:
			hint_ = "Take meat to the camp cooker inlet." if world.inventory.carried.meat > 0 else "Hunt for meat to load the camp cooker."
			if world.inventory.carried.meat > 0: target = world.lakeshore.apron_position()
	elif not world.inventory.complete(Progress.TOWER) or not world.inventory.complete(Progress.AXES):
		return previous
	elif journal.processed_wood == 0:
		var automatic:bool = conveyors.line_live("wood")
		hint_ = "Deliver wood to the storehouse for the saw." if automatic else "Take wood to the saw inside the north fence."
		if world.inventory.carried.wood > 0: target = world.depot.apron.global_position if automatic else world.processors.APRONS.wood
	elif journal.processed_stone == 0:
		var automatic:bool = conveyors.line_live("stone")
		hint_ = "Deliver stone to the storehouse for the drill." if automatic else "Take stone to the drill inside the north fence."
		if world.inventory.carried.stone > 0: target = world.depot.apron.global_position if automatic else world.processors.APRONS.stone
	elif journal.worker_deliveries == 0:
		hint_ = "Let the survivor deliver wood to the storehouse."
	else:
		return previous
	if target.is_finite() and world.actor.global_position.distance_to(target) > 2.5:
		var heading: Vector2 = world.camera.unproject_position(target) - world.camera.unproject_position(world.actor.global_position)
		var octant := posmod(roundi(heading.angle()/(PI/4.0)),8)
		var arrows := ["→","↘","↓","↙","←","↖","↑","↗"]
		hint_ += "  %s %d m" % [arrows[octant],roundi(world.actor.global_position.distance_to(target))]
	return ("Wolves nearby  ·  " if danger else "") + hint_


func cancel_cooking() -> void:
	# A fallen carrier drops the in-flight presentation. Paid hopper stock and
	# machine work remain in the settlement ledger for the next simulation tick.
	works.cancel()
