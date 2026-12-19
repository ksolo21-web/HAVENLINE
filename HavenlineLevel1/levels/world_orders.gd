extends RefCounted
## The campaign continues in the Build tab. A work order is paid in the published
## sequence. A prefix plus the open tender is sufficient to reconstruct every
## receipt, without adding hundreds of empty ledgers to every starter save.
const Definition = preload("res://levels/level_def.gd")
const Cards = preload("res://levels/level_completion_cards.gd")
const PATH := "res://levels/data/world1_l11_l50.json"
const KEY := "world_01_works"
const FIRST := 11
const LAST := 50
const NATIVE := ["orbit_upgrade_9", "snow_garage", "snow_truck"]
const RECIPES := ["rubber", "steel", "frame"]
const EMPTY := {"first":11, "done":0, "partial":{}, "made":{"rubber":0,"steel":0,"frame":0},
	"recipe":"", "seconds":0.0, "finished":false}

static var _definitions := {}
static var _recipes := {}
static var _work: Array = []
static var _offsets := {}
static var _receipts := {}
static var _subtotals: Array = [{}]
static var _native := {}

static func _load() -> void:
	if not _definitions.is_empty(): return
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_recipes = source.recipes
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
			var title := Cards.display_id(level, item.get("content_id", id)).capitalize()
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
	return int(_subtotals[int(state.done)].get(kind,0)) - int(_subtotals[int(_offsets[int(state.first)])].get(kind,0)) + int(state.partial.get(kind,0))

static func _count(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= 0 and value <= 2147483647 and value == int(value)

static func _unlocked(level: int, state: Dictionary, kind: String) -> bool:
	match kind:
		"rubber": return level >= 27
		"steel": return owns(state, "smelter")
		"frame": return owns(state, "frame_workbench")
	return false

static func _stock(state: Dictionary, kind: String) -> int:
	return int(state.made[kind]) - _spent(state,kind) - (int(state.made.frame) if kind == "steel" else 0)

static func valid(world: Dictionary, journal: Dictionary, paid: Array, balances: Dictionary, products: Dictionary) -> bool:
	if not world.has(KEY): return true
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
	elif not _unlocked(level,state,state.recipe) or state.seconds >= _recipes[state.recipe].craft_s: return false
	for kind in RECIPES:
		if not _count(state.made[kind]) or (state.made[kind] > 0 and not _unlocked(level,state,kind)): return false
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
	return int(state.done) == _offsets[level+1] and _native[level].all(func(id): return id in paid) and int(journal.served)-int(journal.campaign.start_served) >= definition(level).delivery_count()

static func _bin(book, kind: String, shelf: bool) -> Dictionary:
	if kind in book.Settlement.HAND_PRODUCTS:
		return book.settlement.product_store if shelf else book.settlement.hand_products
	return book.stored if shelf else book.carried

static func _available(book, carry, kind: String, shelf: bool) -> int:
	if carry != null:
		return carry.available_on_shelf(kind) if shelf else carry.available_to_station(kind)
	return int(_bin(book,kind,shelf).get(kind,0))

static func stock(book, carry, kind: String) -> int:
	if kind in ["steel","frame"]: return _stock(ledger(book),kind)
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
	if level < FIRST or not book.campaign: return false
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
	if kind != "" and not _unlocked(int(book.settlement.level),state,kind): return false
	if state.recipe == kind: return false
	state.recipe = kind
	state.seconds = 0.0
	return true

static func produce(book, carry, delta: float) -> bool:
	var state := ledger(book)
	var kind := String(state.recipe)
	if kind.is_empty() or delta <= 0: return false
	var seconds := float(_recipes[kind].craft_s)
	if state.seconds + delta < seconds:
		state.seconds += delta
		return false
	state.seconds = 0.0
	var bill := ingredients(kind)
	for input in bill:
		if stock(book,carry,input) < bill[input]: return false
	for input in bill: _take(book,carry,input,int(bill[input]))
	state.made[kind] += 1
	if kind == "rubber": book.stored.rubber = int(book.stored.get("rubber",0)) + 1
	return true

static func objective(book) -> String:
	var level := int(book.settlement.level)
	var state := ledger(book)
	if state.finished: return "World 1 complete"
	var item := current(level,state)
	if not item.is_empty(): return "Build · " + item.title
	for id in _native[level]:
		if id not in book.build_order: return definition(level).titles()[id]
	var delivered := int(book.settlement.served)-int(book.settlement.campaign.start_served)
	return "Orders served   %d / %d" % [definition(level).orders_filled(delivered),definition(level).customer_demands()]
