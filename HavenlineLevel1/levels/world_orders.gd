extends RefCounted
## The campaign continues in the Build tab. A work order is paid in the published
## sequence. A prefix plus the open tender is sufficient to reconstruct every
## receipt, without adding hundreds of empty ledgers to every starter save.
const Definition = preload("res://levels/level_def.gd")
const Market = preload("res://field_market.gd")
const Cards = preload("res://levels/level_completion_cards.gd")
const PATH := "res://levels/data/world1_l11_l50.json"
const KEY := "world_01_works"
const FIRST := 11
const LAST := 50
const NATIVE := ["orbit_upgrade_9", "snow_garage", "snow_truck"]
const RECIPES := ["rubber", "steel", "frame"]
const EMPTY := {"first":11, "done":0, "partial":{}, "made":{"rubber":0,"steel":0,"frame":0},
	"recipe":"", "seconds":0.0, "finished":false,
	"yield_fraction":{}, "truck_fraction":{}, "issued":{}, "day":0,
	"goals":{"work":0,"order":0,"raid":0}, "earned_goals":0, "trade":"", "extra":0, "trade_level":0}

static var _definitions := {}
static var _recipes := {}
static var _production := {}
static var _daily := {}
static var _stations := {}
static var _work: Array = []
static var _offsets := {}
static var _receipts := {}
static var _subtotals: Array = [{}]
static var _native := {}

static func _load() -> void:
	if not _definitions.is_empty(): return
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_recipes = source.recipes
	_production = source.offline_production
	_daily = source.daily_goals
	for row: Dictionary in source.levels:
		var level := int(row.local_level)
		_offsets[level] = _work.size()
		_native[level] = []
		var required := []
		var offers := []
		var previous := ""
		for item: Dictionary in row.items:
			var id := String(item.id)
			required.append(id)
			var display := Cards.display_id(level, item.get("content_id", id))
			var title := "Feed Mill" if display == "saw_mk2" else display.capitalize()
			if item.kind == "project": title = "Works order " + id.get_slice("_", 2)
			if item.has("step_index"): title += "  %d/%d" % [item.step_index, item.step_count]
			var offer := {"id":id, "title":title, "bill":Definition._integer_bill(item.bill),
				"prerequisites":[] if previous.is_empty() or id in NATIVE else [previous], "unlock_level":level}
			offers.append(offer)
			if id in NATIVE:
				_native[level].append(id)
				continue
			previous = id
			var key := "world_01/%d/%s" % [level,id] if id == Definition.RECRUIT_ID else id
			_receipts[key] = _work.size()
			_work.append(offer)
			var totals: Dictionary = _subtotals.back().duplicate()
			for kind in offer.bill: totals[kind] = int(totals.get(kind,0)) + int(offer.bill[kind])
			_subtotals.append(totals)
		for id in row.effects:
			if row.effects[id].has("station"): _stations[id] = row.effects[id].station
		row.erase("items")
		row.offers = offers
		row.pad_anchors = {}
		row.exit_requires = {"paid":required, "state":[]}
		_definitions[level] = Definition.new(row)
	_offsets[LAST + 1] = _work.size()

static func definition(level: int) -> Definition:
	_load()
	return _definitions.get(level)

static func initial(level: int) -> Dictionary:
	_load()
	var state := EMPTY.duplicate(true)
	# Unpublished previews could already have a parked level beyond L11.
	# They have no work receipts and receive no materials or past purchases.
	state.first = level
	state.done = _offsets[level]
	return state

# Read-only projections may inspect parked campaigns before their first
# payment. Opening a report must never initialize or advance a saved ledger.
static func inspect(book) -> Dictionary:
	if book.world_state.has(KEY): return book.world_state[KEY]
	return initial(int(book.settlement.level))

static func ledger(book) -> Dictionary:
	if not book.world_state.has(KEY):
		book.world_state[KEY] = initial(int(book.settlement.level))
	return book.world_state[KEY]

static func owns(state: Dictionary, id: String) -> bool:
	if state.is_empty(): return false
	_load()
	var index := int(_receipts.get(id,-1))
	return index >= int(_offsets[int(state.first)]) and index < int(state.done)

static func current(level: int, state: Dictionary) -> Dictionary:
	_load()
	var index := int(state.done)
	if index < int(_offsets[level]) or index >= int(_offsets[level+1]): return {}
	return _work[index]

static func due(level: int, state: Dictionary) -> Dictionary:
	var result := {}
	for kind in current(level,state).get("bill",{}):
		result[kind] = int(_work[int(state.done)].bill[kind]) - int(state.partial.get(kind,0))
	return result

static func _spent(state: Dictionary, kind: String) -> int:
	var start: Dictionary = _subtotals[int(_offsets[int(state.first)])]
	var end: Dictionary = _subtotals[int(state.done)]
	return int(end.get(kind,0)) - int(start.get(kind,0)) + int(state.partial.get(kind,0))

static func _count(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= 0 and value <= 2147483647 and value == int(value)

static func unlocked(level: int, state: Dictionary, kind: String) -> bool:
	match kind:
		"rubber": return level >= 27
		"steel": return int(state.first) > 31 or owns(state, "smelter")
		"frame": return int(state.first) > 41 or owns(state, "frame_workbench")
	return false

static func _stock(state: Dictionary, kind: String) -> int:
	return int(state.made[kind]) - _spent(state,kind) - (int(state.made.frame) if kind == "steel" else 0)

static func valid(world: Dictionary, journal: Dictionary, paid: Array, balances: Dictionary, products: Dictionary) -> bool:
	if not world.has(KEY): return true
	if not journal.has("campaign"): return false
	_load()
	var state: Variant = world[KEY]
	var level := int(journal.level)
	if not state is Dictionary or not state.has_all(EMPTY.keys()) or state.size()!=EMPTY.size(): return false
	if level < FIRST or level > LAST or not _count(state.first) or state.first < FIRST or state.first > level: return false
	if not _count(state.done) or state.done < _offsets[level] or state.done > _offsets[level+1]: return false
	for prior in range(int(state.first),level):
		for id in _native[prior]:
			if id not in paid: return false
	if not state.finished is bool or (state.finished and (level!=LAST or not exit_met(journal, paid, world, true))): return false
	if not _count(state.day) or not _count(state.earned_goals): return false
	# First-preview saves used individual w1-station-* collection receipts.
	# Those are already in balances and must never be credited a second time.
	if state.issued is Dictionary:
		for kind in state.issued:
			if kind not in balances or not _count(state.issued[kind]): return false
			if ("crude" if kind == "crude_oil" else kind) not in _production.kinds: return false
			balances[kind] += int(state.issued[kind])
	elif not _count(state.issued): return false
	if not state.goals is Dictionary or state.goals.size()!=3 or not state.goals.has_all(EMPTY.goals.keys()): return false
	for count in state.goals.values():
		if not _count(count) or count > _daily.bank_days: return false
	if state.earned_goals + state.goals.work + state.goals.order + state.goals.raid > _daily.bank_goals: return false
	for fractions in [state.yield_fraction,state.truck_fraction]:
		if not fractions is Dictionary: return false
		for kind in fractions:
			var n: Variant = fractions[kind]
			if kind not in balances or not (n is float or n is int) or not is_finite(n) or n < 0 or n >= 1: return false
	if not _count(state.extra) or not _count(state.trade_level) or state.trade_level > level: return false
	if state.trade_level == level and deliveries(journal,world) < 0: return false
	if not _valid_trade(state,journal): return false
	var bill: Dictionary = current(level,state).get("bill",{})
	if not state.partial is Dictionary: return false
	for kind in state.partial:
		var units: Variant = state.partial[kind]
		if not _count(units) or units == 0 or units > bill.get(kind,0): return false
	if not bill.is_empty() and due(level,state).values().all(func(n): return n == 0): return false
	if not state.made is Dictionary or not state.made.has_all(RECIPES) or state.made.size()!=RECIPES.size(): return false
	if not state.recipe is String or not (state.seconds is int or state.seconds is float) or not is_finite(state.seconds) or state.seconds < 0: return false
	if state.recipe == "":
		if state.seconds != 0: return false
	elif not unlocked(level,state,state.recipe) or state.seconds >= _recipes[state.recipe].craft_s: return false
	for kind in RECIPES:
		if not _count(state.made[kind]) or (state.made[kind] > 0 and not unlocked(level,state,kind)): return false
	if _stock(state,"steel") < 0 or _stock(state,"frame") < 0: return false
	# Reconcile every unit against the original inventory's source receipts.
	for kind in balances: balances[kind] -= _spent(state,kind)
	for kind in products: products[kind] += _spent(state,kind)
	balances.rubber += int(state.made.rubber)
	for kind in RECIPES:
		for input in ingredients(kind):
			var amount := int(ingredients(kind)[input]) * int(state.made[kind])
			if input in products: products[input] += amount
			elif input in balances: balances[input] -= amount
	return true

static func exit_met(journal: Dictionary, paid: Array, world: Dictionary, allow_finished := false) -> bool:
	_load()
	var level := int(journal.level)
	var state: Dictionary = world.get(KEY,{})
	if state.is_empty() or (state.finished and not allow_finished) or not journal.has("campaign"): return false
	return int(state.done) == _offsets[level+1] and _native[level].all(func(id): return id in paid) and deliveries(journal,world) >= definition(level).delivery_count()

static func _bin(book, kind: String, shelf: bool) -> Dictionary:
	if kind in book.Settlement.HAND_PRODUCTS:
		return book.settlement.product_store if shelf else book.settlement.hand_products
	return book.stored if shelf else book.carried

static func _available(book, carry, kind: String, shelf: bool) -> int:
	if carry != null:
		return carry.available_on_shelf(kind) if shelf else carry.available_to_station(kind)
	return int(_bin(book,kind,shelf).get(kind,0))

static func stock(book, carry, kind: String) -> int:
	if kind in ["steel","frame"]: return _stock(inspect(book),kind)
	return _available(book,carry,kind,true) + _available(book,carry,kind,false)

static func _take(book, carry, kind: String, count: int) -> void:
	if kind in ["steel","frame"]: return # Derived from production minus bills.
	var shelf := mini(count,_available(book,carry,kind,true))
	if shelf: _bin(book,kind,true)[kind] -= shelf
	if count > shelf: _bin(book,kind,false)[kind] -= count-shelf
	if kind in book.Settlement.HAND_PRODUCTS: book.settlement.market.construction_products[kind] += count
	if kind == "crude_oil" and book.stored.crude_oil == 0: book.settlement.refinery.seconds = 0.0

static func fund(book, carry, id: String) -> bool:
	var level := int(book.settlement.level)
	if level < FIRST or level > LAST or not book.campaign: return false
	var state := ledger(book)
	if id.is_empty() or current(level,state).get("id") != id: return false
	var cost := due(level,state)
	var changed := false
	var full := true
	for kind in cost:
		var count := mini(stock(book,carry,kind),int(cost[kind]))
		if count < cost[kind]: full = false
		if count <= 0: continue
		_take(book,carry,kind,count)
		state.partial[kind] = int(state.partial.get(kind,0)) + count
		changed = true
	if full:
		state.done += 1
		state.partial = {}
		goal(book,"work")
		book.mission_event("pad", {"id":definition(level).purchase_key(id)})
		if id == Definition.RECRUIT_ID: book.mission_event("crew")
	return changed

static func ingredients(kind: String) -> Dictionary:
	_load()
	var bill: Dictionary = _recipes[kind].inputs.duplicate()
	if bill.has("crude"):
		bill.crude_oil = bill.crude
		bill.erase("crude")
	return bill

static func select(book, kind: String) -> bool:
	var state := ledger(book)
	if kind != "" and not unlocked(int(book.settlement.level),state,kind): return false
	if state.recipe == kind: return false
	state.recipe = kind
	state.seconds = 0.0
	return true

static func produce(book, carry, delta: float) -> bool:
	var state := ledger(book)
	var kind := String(state.recipe)
	if kind.is_empty() or delta <= 0 or not is_finite(delta): return false
	var seconds := float(_recipes[kind].craft_s)
	if state.seconds == 0.0:
		var required := ingredients(kind)
		for input in required:
			if stock(book,carry,input) < required[input]: return false
	if state.seconds + delta < seconds:
		state.seconds += delta
		return false
	state.seconds = 0.0
	var bill := ingredients(kind)
	for input in bill:
		if stock(book,carry,input) < bill[input]: return false
	for input in bill: _take(book,carry,input,int(bill[input]))
	state.made[kind] += 1
	book.mission_event("craft")
	load("res://campaign/milestones.gd").first(book.mission_book(),kind)
	if kind == "rubber":
		book.stored.rubber = int(book.stored.get("rubber",0)) + 1
		if kind not in book.world_state.get("missions",{}).get("local",{}).get("discoveries",{}):
			book.mission_book().discover(kind)
	return true

static func objective(book, show_count := true) -> String:
	var level := int(book.settlement.level)
	var state := inspect(book)
	if state.finished: return "World 1 complete"
	var item := current(level,state)
	if not item.is_empty(): return "Build · " + item.title
	for id in _native[level]:
		if id not in book.build_order: return definition(level).titles()[id]
	var delivered := deliveries(book.settlement,book.world_state)
	var filled := definition(level).orders_filled(delivered)
	var goal := definition(level).customer_demands()
	# The Camp overview already shows the count in the subtitle.
	if not show_count: return "Serve customers" if filled < goal else "All orders served"
	return "Orders served   %d / %d" % [filled, goal]

# The first two workers already have live jobs. Further recruits make the
# additional passive deliveries from T85, without duplicating those two jobs.
const RECRUIT_AT := [14,22,30,38]
const CREW_SPLIT := {"wood":0.45,"stone":0.35,"meat":0.20}
const CREW_PER_MIN := 2.2

static func recruits(state: Dictionary) -> int:
	var crew := 0
	for level in RECRUIT_AT:
		if owns(state,"world_01/%d/survivor_recruit" % level): crew += 1
	return crew

static func rates(book, encounters = null) -> Dictionary:
	var state := inspect(book)
	var result := {}
	var base: Dictionary = _production.base_stations_bundles_per_min
	if book.settlement.rescued and book.settlement.survivor_hp > 0: result.wood = base.forester.wood
	if book.complete("quarry_drill") and (encounters == null or not encounters.is_machine_down("stone")):
		result.stone = base.quarry_drill.stone
	if book.complete("camp_cooker") and (encounters == null or not encounters.is_machine_down("meat")):
		result.meat = base.camp_cooker.meat
	if book.complete("storage_wood"): result.crude_oil = base.oil_extractor.crude
	for id in _stations:
		if not owns(state,id): continue
		for kind in _stations[id]:
			result[kind] = float(result.get(kind,0)) + float(_stations[id][kind])
	for kind in result: result[kind] *= _production.station_rate_multiplier
	var crew := recruits(state)
	if crew > 0:
		for kind in CREW_SPLIT:
			result[kind] = float(result.get(kind,0)) + CREW_PER_MIN * crew * float(CREW_SPLIT[kind])
	return result

static func _issue(book, state: Dictionary, kind: String, amount: int) -> int:
	# Passive production has no world pickup to de-duplicate. Keep a cumulative
	# source receipt per material instead of growing every save by one string
	# per bundle. Regular pickups keep their original unique source tokens.
	if amount <= 0 or not book.storage_open(kind): return 0
	if not state.issued is Dictionary: state.issued = {}
	if kind not in book.world_state.get("missions",{}).get("local",{}).get("discoveries",{}):
		book.mission_book().discover(kind)
	state.issued[kind] = int(state.issued.get(kind,0)) + amount
	book.stored[kind] = int(book.stored.get(kind,0)) + amount
	return amount

static func station_output(book, seconds: float, offline: bool, encounters = null) -> bool:
	if seconds <= 0 or not book.campaign or book.settlement.level < FIRST: return false
	var state := ledger(book)
	if offline:
		var upgrade: Dictionary = _production.cap_upgrade
		var hours := int(upgrade.cap_h if owns(state,upgrade.item_id) else _production.base_cap_h)
		seconds = minf(seconds,3600.0 * hours) * float(_production.active_rate_multiplier)
	var produced := 0
	var output := rates(book,encounters)
	for kind in output:
		var amount := float(state.yield_fraction.get(kind,0)) + seconds*float(output[kind])/60.0
		var units := floori(amount + 0.0000001)
		state.yield_fraction[kind] = maxf(0.0,amount - units)
		produced += _issue(book,state,kind,units)
	return produced > 0

static func truck_yield(book, kind: String, base: int) -> int:
	var state := ledger(book)
	var multiplier := float(definition(int(book.settlement.level))._data.truck_gather_multiplier)
	var total := float(state.truck_fraction.get(kind,0)) + base*multiplier
	var count := floori(total + 0.0000001)
	state.truck_fraction[kind] = maxf(0.0,total-count)
	return count

# UTC day numbers make time-zone changes and backward device clocks harmless.
static func roll_day(state: Dictionary, unix := Time.get_unix_time_from_system()) -> void:
	var today := floori(unix/86400.0)
	if today <= state.day: return
	var days := int(today - state.day) if state.day > 0 else 1
	var room := int(_daily.bank_goals) - int(state.earned_goals)
	for count in state.goals.values(): room -= int(count)
	for i in mini(days,int(_daily.bank_days)):
		for action in state.goals:
			if room > 0 and state.goals[action] < _daily.bank_days:
				state.goals[action] += 1
				room -= 1
	state.day = today

static func goal(book, action: String) -> void:
	var state := ledger(book)
	roll_day(state)
	if state.goals.get(action,0) > 0:
		state.goals[action] -= 1
		state.earned_goals += 1
		load("res://campaign/milestones.gd").progress(book,"regular")

static func claim_goal(book, carry) -> bool:
	var state := ledger(book)
	if state.earned_goals <= 0: return false
	var level := int(book.settlement.level)
	var needed := due(level,state)
	var minutes := float(_daily.reward_hands_on_min)
	var hand: Dictionary = definition(level)._data.hand_bundles_per_min
	var delivered := 0
	for kind in ["wood","stone"]:
		var shortfall := maxi(0,int(needed.get(kind,0))-stock(book,carry,kind))
		var count := _issue(book,state,kind,mini(shortfall,floori(minutes*float(hand[kind]))))
		delivered += count
		minutes -= float(count)/float(hand[kind])
	if delivered == 0: return false
	state.earned_goals -= 1
	return true

# A caravan or contract may need an extra counter load. It is a paid
# delivery, not an extra level objective. Keep start_served immutable.
static func deliveries(journal: Dictionary, world: Dictionary) -> int:
	var state: Dictionary = world.get(KEY,{})
	var extra := int(state.extra) if state.get("trade_level",0) == journal.level else 0
	return int(journal.served) - int(journal.campaign.start_served) - extra

const TRADE_PRODUCTS := {"planks":"planks","blocks":"blocks","caravan":"planks","contract":"blocks"}
const TRADE_KEYS := {"caravan":"caravan_post","contract":"contract_board","jerky":"smokehouse"}

static func _valid_trade(state: Dictionary, journal: Dictionary) -> bool:
	var order: Dictionary = journal.market.order
	var label: Variant = state.trade
	if not label is String: return false
	if label == "": return order.is_empty() or Market.is_meal_order(order)
	if state.trade_level != journal.level: return false
	if label in TRADE_KEYS and not owns(state,TRADE_KEYS[label]): return false
	if label == "jerky": return Market.is_meal_order(order)
	if not label in TRADE_PRODUCTS: return false
	var kind: String = TRADE_PRODUCTS[label]
	var held := Market.available(journal,kind)
	if held < 1 or held > 4: return false
	if order.is_empty(): return label in ["contract","caravan"] and held <= 2
	return order.goods == {kind:mini(2,held)}

static func prepare_trade(book, carry, exchange, index: int, can_cook: bool) -> Dictionary:
	var journal: Dictionary = book.settlement
	var level := int(journal.level)
	var def := definition(level)
	var amount := def.portions(index)
	var id := int(journal.served)+1
	var state := ledger(book)
	if state.trade_level != level:
		state.trade_level = level
		state.extra = 0
	if state.trade == "":
		var choices: Array = def._data.demand_types
		var wanted: String = choices[index % choices.size()]
		if wanted in TRADE_KEYS and not owns(state,TRADE_KEYS[wanted]): wanted = "meal"
		if wanted in TRADE_PRODUCTS:
			var product: String = TRADE_PRODUCTS[wanted]
			var qty := ceili(amount * float({"caravan":1.5,"contract":2}.get(wanted,1)))
			var available := _available(book,carry,product,true)
			if exchange != null: available = mini(available,exchange._shelf_amount(product))
			# Reserve the whole consignment atomically. A down machine or an
			# empty warehouse cannot leave a customer waiting for missing stock.
			if available >= qty and Market.available(journal,product) == 0:
				journal.product_store[product] -= qty
				Market.add_to_counter(journal,product,qty)
				state.trade = wanted
		elif wanted == "jerky" and can_cook:
			# Smokehouse finishes the same cooked meat on the meal line.
			state.trade = wanted
	if state.trade in TRADE_PRODUCTS:
		var product: String = TRADE_PRODUCTS[state.trade]
		var goods := {product:mini(2,Market.available(journal,product))}
		return {"id":id,"goods":goods,"price":Market.price(goods)}
	return Market.new_order(id,amount) if can_cook else {}

static func finish_trade(book) -> void:
	var state := ledger(book)
	var journal: Dictionary = book.settlement
	if state.trade in TRADE_PRODUCTS and Market.available(journal,TRADE_PRODUCTS[state.trade]) > 0:
		state.extra += 1
		journal.campaign.next_order_in = 0.0
		return
	var completed: String = state.trade
	state.trade = ""
	var def := definition(int(journal.level))
	var batches := deliveries(journal,book.world_state)
	journal.campaign.next_order_in = def.after_delivery(batches,owns(state,"customer_lane_2"))
	if def.orders_filled(batches) > def.orders_filled(batches-1):
		goal(book,"order")
		if completed in ["jerky","caravan","contract"]:
			load("res://campaign/milestones.gd").first(book.mission_book(),completed)
		if completed in ["caravan","contract"]:
			load("res://campaign/milestones.gd").progress(book,"open_road")
