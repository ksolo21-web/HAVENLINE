extends RefCounted
## Only enumerate on request. Never advance the entire game, synthesize an
## order, material, level receipt or raid outcome, or bank unused skip time.
const Rules = preload("res://field_settlement.gd")
const Service = preload("res://store/store_service.gd")
const STATIONS := {"wood":"saw_bench", "stone":"quarry_drill", "meat":"camp_cooker"}

static func away_cap(book) -> int:
	if book.settlement.level < 11: return 0
	return 3600 * load("res://levels/world_orders.gd").offline_hours(book)

static func depart(world) -> void:
	if not world.field_ready or world.persist_blocked or away_cap(world.inventory) == 0: return
	var data: Dictionary = world.inventory.world_state.get(Service.KEY,Service.empty())
	if data.away_since == 0: data.away_since = int(Time.get_unix_time_from_system())
	world.inventory.world_state[Service.KEY] = data

# Settle the interval once, before presenting the receipt. Closing a report
# or reopening Build never issues stock. A non-positive interval is consumed too.
static func arrive(world, now := int(Time.get_unix_time_from_system())) -> void:
	if world.inventory.settlement.level < 11 or world.persist_blocked: return
	var works = load("res://levels/world_orders.gd")
	var data: Dictionary = world.inventory.world_state.get(Service.KEY,{})
	var departed := int(data.get("away_since",0))
	# New L11 admissions already have a goal bank. Parked preview saves do
	# not. Opening one must not commit it to a new work-order sequence.
	if departed <= 0:
		if world.inventory.world_state.has(works.KEY) and works.roll_day(works.ledger(world.inventory), now):
			world._checkpoint_lifecycle()
		return
	var elapsed := now - departed
	var limit := away_cap(world.inventory)
	var seconds := clampi(elapsed,0,limit)
	data.away_since = 0
	world.set_meta("away_report",{})
	world.set_meta("offline_work",{})
	if seconds > 0:
		works.roll_day(works.ledger(world.inventory), now)
		var pending := {}
		for kind in STATIONS:
			var book = world.inventory
			if book.settlement.hoppers[kind] > 0 and world.settlement_loop._running(kind):
				pending[kind] = {"seconds":seconds, "funded":book.settlement.hoppers[kind], "output":output(book.settlement,kind)}
		world.set_meta("offline_work",pending)
		var before: Dictionary = world.inventory.stored.duplicate()
		works.station_output(world.inventory,seconds,true,world.encounters)
		var delivery := {}
		for kind in before:
			var increase := int(world.inventory.stored[kind]) - int(before[kind])
			if increase > 0: delivery[kind] = increase
		if not delivery.is_empty():
			var report := {"elapsed":elapsed,"credited":seconds,"limit":limit,"delivery":delivery}
			world.set_meta("away_report",report)
			world.carry.sync()
			world.opening_hud.camp_dock.show_return.call_deferred(report)
	world._checkpoint_lifecycle()

static func output(journal: Dictionary, kind: String) -> int:
	return int(journal.cooked if kind == "meat" else journal["processed_"+kind])

static func production(world) -> Dictionary:
	var jobs := {}
	if not world.settlement_loop.can_transact(): return jobs
	if world.shore_catch.recipe_can_run():
		jobs.fish = Rules.CYCLE_SECONDS.meat-world.shore_catch.cook_seconds
	if world.camp_active and world.depot.house.tier > 0 and world.carry.available_on_shelf("crude_oil") > 0 and (world.inventory.settlement.level < 27 or world.inventory.world_state.get("world_01_works",{}).get("recipe","") != "rubber"):
		jobs.fuel = Rules.REFINERY_SECONDS-world.inventory.settlement.refinery.seconds
	var journal: Dictionary = world.inventory.settlement
	for kind in STATIONS:
		if not world.settlement_loop._running(kind): continue
		if kind == "meat" and (world.shore_catch.cook_seconds > 0 or world.shore_catch.recipe_can_run()): continue
		jobs[kind] = maxf(0.0,Rules.CYCLE_SECONDS[kind]-journal.work_seconds[kind])
	return jobs

static func skip_work(world, shop, kind: String, token: String) -> bool:
	var pending := production(world)
	if not pending.has(kind): return false
	var seconds: float = pending[kind]
	var amount: float = shop.reduction(seconds,token)
	if amount <= 0: return false
	var journal: Dictionary = world.inventory.settlement
	if kind == "fish":
		return world.shore_catch.advance_recipe(amount)
	if kind == "fuel":
		var before: int = journal.refinery.batches
		world.depot.advance_refinery(amount)
		return not world.persist_blocked and journal.refinery.batches == before+1
	var previous: float = journal.work_seconds[kind]
	journal.work_seconds[kind] = minf(Rules.CYCLE_SECONDS[kind],previous+amount)
	if amount == seconds:
		journal.work_seconds[kind] = Rules.CYCLE_SECONDS[kind]
		if not world.settlement_loop._finish_cycle(kind):
			if not world.persist_blocked: journal.work_seconds[kind] = previous
			return false
	if not shop.free_wait(seconds): shop.tokens_used(token)
	return true

static func claim_offline(world) -> bool:
	var paid := false
	var pending: Dictionary = world.get_meta("offline_work",{})
	world.remove_meta("offline_work")
	var journal: Dictionary = world.inventory.settlement
	for kind in pending:
		if pending[kind].output != output(journal,kind): continue
		var credit: float = minf(pending[kind].seconds,away_cap(world.inventory))
		var funded := mini(journal.hoppers[kind],pending[kind].funded)
		for cycle in funded:
			if credit <= 0 or not production(world).has(kind): break
			var needed: float = Rules.CYCLE_SECONDS[kind]-journal.work_seconds[kind]
			journal.work_seconds[kind] += minf(needed,credit)
			paid = true
			if credit < needed: break
			credit -= needed
			journal.work_seconds[kind] = Rules.CYCLE_SECONDS[kind]
			if not world.settlement_loop._finish_cycle(kind): break
	return paid

static func raid_wait(world) -> float:
	var raids = world.encounters.raids
	var p = raids.pressure
	if not p.armed or raids.clock.phase != "quiet" or not p.group.is_empty() or p.surge_pending: return 0
	return maxf(0,p.hold_s if p.hold_s > 0 else p.group_s)

static func shorten_raid_wait(world, shop, token: String) -> bool:
	var seconds := raid_wait(world)
	var amount: float = shop.reduction(seconds,token)
	if amount <= 0: return false
	var p = world.encounters.raids.pressure
	# Ordinary scheduler picks the next group on resume. Keep surge, warning,
	# spawn validation, health, fights, and all rewards entirely unchanged.
	if p.hold_s > 0: p.hold_s -= amount
	else: p.group_s -= amount
	if not shop.free_wait(seconds): shop.tokens_used(token)
	return true

static func customer_wait(world) -> float:
	var journal: Dictionary = world.inventory.settlement
	if journal.level < 2 or not journal.has("campaign") or not world.settlement_loop.can_transact(): return 0
	if not world.counter.active or not world.counter.queue.is_empty() or not journal.market.order.is_empty(): return 0
	var level := Rules.Levels.current(journal)
	var index := int(journal.served) - int(journal.campaign.start_served)
	if journal.level >= 11: index = load("res://levels/world_orders.gd").deliveries(journal,world.inventory.world_state)
	if level == null or index < 0 or index >= level.delivery_count(): return 0
	return maxf(0,journal.campaign.next_order_in)

static func shorten_customer_wait(world, shop, token: String) -> bool:
	var seconds := customer_wait(world)
	var amount: float = shop.reduction(seconds,token)
	if amount <= 0: return false
	# Admission, order generation and sale still belong to the settlement.
	world.inventory.settlement.campaign.next_order_in = seconds - amount
	if not shop.free_wait(seconds): shop.tokens_used(token)
	return true

static func ready_order(counter) -> int:
	if not counter.active or counter.queue.is_empty() or not counter.world.settlement_loop.can_transact(): return 0
	var id := int(counter.queue.front().order)
	if not counter.front_ready(id): return 0
	if counter.sale_order: return id if counter.sale_order == id else 0
	var journal: Dictionary = counter.world.inventory.settlement
	var order: Dictionary = journal.market.order
	if order.get("id") != id or not counter._order_on_board(order): return 0
	var feed = counter._serving_feed()
	if feed and not feed.ready(journal.market.sold.meal,int(order.goods.get("meal",0))): return 0
	return id

static func deliver(counter) -> bool:
	var order := ready_order(counter)
	if not order: return false
	# Let the real queue freeze and stage the order. _serve takes payment
	# exactly once and moves the same visitor to the departure lane.
	if not counter.sale_order:
		if not counter.freeze_order.is_valid(): return false
		var frozen: Dictionary = counter.freeze_order.call(order)
		if frozen.is_empty() or ready_order(counter) != order: return false
		counter._prepare_sale(frozen)
	if counter.sale_order != order: return false
	counter._serve(counter.FOOD_TO_BOARD + counter.EXCHANGE_TIME + 0.01)
	return counter.sale_order == 0 and not counter.leaving.is_empty() and counter.leaving.back().order == order
