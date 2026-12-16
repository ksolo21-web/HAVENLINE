extends RefCounted
## Only enumerate on request. Never advance the entire game, synthesize an
## order, material, level receipt or raid outcome, or bank unused skip time.
const Rules = preload("res://field_settlement.gd")
const Service = preload("res://store/store_service.gd")
const STATIONS := {"wood":"saw_bench", "stone":"quarry_drill", "meat":"camp_cooker"}

static func away_cap(book) -> int:
	if book.settlement.level < 11: return 0
	return 3600 * (12 if "storehouse_upgrade" in book.build_order else 8)

static func depart(world) -> void:
	if not world.field_ready or world.persist_blocked or away_cap(world.inventory) == 0: return
	var data: Dictionary = world.inventory.world_state.get(Service.KEY,Service.empty())
	if data.away_since == 0: data.away_since = int(Time.get_unix_time_from_system())
	world.inventory.world_state[Service.KEY] = data

static func arrive(world) -> void:
	var data: Dictionary = world.inventory.world_state.get(Service.KEY,{})
	if data.get("away_since",0) <= 0: return
	var seconds := clampi(int(Time.get_unix_time_from_system()) - int(data.away_since),0,away_cap(world.inventory))
	data.away_since = 0
	if seconds > 0:
		var pending := {}
		for kind in STATIONS:
			var book = world.inventory
			if book.settlement.hoppers[kind] > 0 and world.settlement_loop._running(kind):
				pending[kind] = {"seconds":seconds, "funded":book.settlement.hoppers[kind], "output":output(book.settlement,kind)}
		world.set_meta("offline_work",pending)

static func output(journal: Dictionary, kind: String) -> int:
	return int(journal.cooked if kind == "meat" else journal["processed_"+kind])

static func production(world) -> Dictionary:
	var jobs := {}
	if not world.settlement_loop.can_transact(): return jobs
	if world.shore_catch.recipe_can_run():
		jobs.fish = Rules.CYCLE_SECONDS.meat-world.shore_catch.cook_seconds
	if world.camp_active and world.depot.house.tier > 0 and world.carry.available_on_shelf("crude_oil") > 0:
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

static func deliver(counter) -> bool:
	var order: int = counter.sale_order
	if order == 0 or counter.sale_committed or not counter.front_ready(order): return false
	counter._serve(counter.FOOD_TO_BOARD + counter.EXCHANGE_TIME + 0.01)
	return counter.sale_order == 0 and not counter.leaving.is_empty() and counter.leaving.back().order == order
