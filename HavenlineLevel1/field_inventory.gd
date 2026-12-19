extends RefCounted

const Progress = preload("res://field_progression.gd")
const Kinds = preload("res://field_resource_kinds.gd")
const Settlement = preload("res://field_settlement.gd")
const Crew = preload("res://field_crew.gd")
const Raid = preload("res://field_raid_director.gd")
const Transform = preload("res://field_world_transform.gd")
var settlement: = Settlement.EMPTY.duplicate(true)
var staged: = false
var campaign: bool = false
var build_order: Array = []
var legacy_axes: = false
var legacy_owl_contract := false
var legacy_level2: = false
const STORE_KEY := "store_v1"
var world_state: = {}

func works_finished() -> bool:
	return world_state.get("world_01_works",{}).get("finished",false)

func work_owned(id: String) -> bool:
	if settlement.level < 11: return false
	return load("res://levels/world_orders.gd").owns(world_state.get("world_01_works",{}),id)

const Missions = preload("res://mission_book.gd")
signal mission_completed(goal: String)

func mission_book() -> Missions:
	# Each inventory belongs to one local/cloud replica. Do not key by session
	# token, which rotates on reconnect and account linking.
	var ledger := Missions.new(world_state,"local",int(settlement.level))
	ledger.mission_completed.connect(mission_completed.emit)
	return ledger

func mission_event(event: String, context := {}) -> void:
	context.standing = build_order
	mission_book().record(event,int(settlement.level),context)

var world_transform: Transform

## 17 (0.10.8): axe ladder 1-3-5-7-9, no orbit_upgrade_10; legacy_full_orbit is
## always written false and ignored on restore.
## field_save.load_into renames any older profile on disk (Progress.PLAYGROUND_RESET_BACKUP)
## and starts fresh. In-memory restore() keeps the historical migrations (the
## official test_oil v15 check) but no longer honours legacy_full_orbit.
## V18 retains the v17 inventory and its stored truck quote.
const SAVE_VERSION: = 18
## Kind lists come from field_resource_kinds.gd (Docs/Engineering/resource-registry.md).
const ORIGINAL_KINDS: = Kinds.ORIGINAL_KINDS
const MINERALS: = Kinds.MINERALS
const PRE_SALVAGE_KINDS: = Kinds.PRE_SALVAGE_KINDS
const PRE_OIL_KINDS: = Kinds.PRE_OIL_KINDS
const KINDS: = Kinds.KINDS
const PAYMENT_KINDS := KINDS + ["rubber"]
const EMPTY: = Kinds.EMPTY
const TITLES: = Kinds.TITLES
const TRUCK_AUTOMATION_INCREMENT: = {"wood": 6, "stone": 4, "metal": 2}
const LEGACY_TRUCK_BILL: = {"wood": 44, "stone": 34, "metal": 24, "coal": 12}
const LEGACY_GARAGE_BILL: = {"planks": 24, "blocks": 20}
const GARAGE_CREDIT_INPUT: = Kinds.INPUT_FOR

var configured_costs: = {}
var costs: = {}
var legacy_prices: Array = []
var retired_locked_vehicles := false
var missions_changed := false
var survivor_cost: int:
	get:
		return Progress.OLD_SURVIVOR_BUNDLES if Progress.SURVIVOR in legacy_prices else Progress.SURVIVOR_BUNDLES
var paid: = {}
var collected: = {}
var carried: = EMPTY.duplicate()
var stored: = EMPTY.duplicate()

static func display_units(kind: String, amount: int) -> int:
	return amount if Kinds.is_fluid(kind) else Progress.units(amount)

func configure(offers: Dictionary) -> bool:
	if not costs.is_empty() or offers.is_empty():
		return false
	for id in offers:
		if not id is String or id.is_empty() or not offers[id] is Dictionary or offers[id].is_empty():
			return false
		for kind in offers[id]:
			if (kind not in PAYMENT_KINDS and kind not in Settlement.HAND_PRODUCTS) or not _natural(offers[id][kind]) or offers[id][kind] == 0:
				return false
	var next_staged: = offers.has(Progress.FIRST)
	var authored: Dictionary = Progress.Levels.campaign_offers() if next_staged else {}
	var next_campaign := next_staged and offers == authored
	if next_staged and not next_campaign:
		if offers.size() != Progress.PREREQUISITES.size() or not offers.has_all(Progress.PREREQUISITES.keys()):
			return false
	if next_staged:
		var transform: = Transform.new()
		if not transform.configure(offers, {}, []): return false
		world_transform = transform
	staged = next_staged
	campaign = next_campaign
	configured_costs = offers.duplicate(true)
	costs = offers.duplicate(true)
	for id in costs:
		paid[id] = {}
		for kind in costs[id]:
			paid[id][kind] = 0
	return true

func collect(source_token: String, kind: String) -> bool:
	if source_token.is_empty() or collected.has(source_token) or kind not in PAYMENT_KINDS or kind == "fuel":
		return false
	if kind == "rubber" and not campaign: return false
	collected[source_token] = kind
	if campaign and kind not in world_state.get("missions",{}).get("local",{}).get("discoveries",{}):
		mission_book().discover(kind)
	carried[kind] = int(carried.get(kind, 0)) + 1
	return true

func deposit(kind: String, amount: = 1) -> bool:
	if kind not in PAYMENT_KINDS or amount <= 0 or int(carried.get(kind, 0)) < amount or not storage_open(kind):
		return false
	carried[kind] -= amount
	stored[kind] = int(stored.get(kind, 0)) + amount
	return true

func hand_goods() -> Dictionary:
	return {"planks": int(settlement.hand_products.planks), "blocks": int(settlement.hand_products.blocks), "meal": int(settlement.held_meal), "money": int(settlement.pocket_cash)}

func house_goods() -> Dictionary:
	var goods: Dictionary = settlement.product_store.duplicate()
	goods.money = int(settlement.house_cash)
	return goods

func till_balance() -> int:
	return int(settlement.market.counter_cash)

func vehicle_state() -> Dictionary:
	return settlement.vehicle

func vehicle_collect(token: String, kind: String) -> bool:
	var vehicle: = vehicle_state()
	if vehicle.hp <= 0 or token.is_empty() or collected.has(token) or kind not in KINDS or kind == "fuel": return false
	collected[token] = kind
	_add_vehicle_cargo(vehicle.cargo, kind, 1)
	return true

func vehicle_load_from_player(kind: String, amount: int) -> bool:
	var vehicle: = vehicle_state()
	if vehicle.hp <= 0 or kind not in Settlement.CARGO_KINDS or amount <= 0: return false
	if (int(carried[kind]) if kind in KINDS else int(hand_goods()[kind])) < amount: return false
	_move_vehicle_goods(kind, - amount, false)
	_add_vehicle_cargo(vehicle.cargo, kind, amount)
	return true

func vehicle_bank() -> bool:
	var vehicle: = vehicle_state()
	if vehicle.hp <= 0 or vehicle.cargo.is_empty() or not complete("storage_meat"): return false
	for kind: String in vehicle.cargo:
		if kind in KINDS and not storage_open(kind): return false
	for kind: String in vehicle.cargo:
		_move_vehicle_goods(kind, int(vehicle.cargo[kind]), true)
	vehicle.cargo.clear()
	return true

func vehicle_wreck(is_inside: bool) -> bool:
	var vehicle: = vehicle_state()
	if vehicle.purchases <= 0 or vehicle.wreck != "": return false
	var target: Dictionary = vehicle.salvage if is_inside else vehicle.lost
	for kind: String in vehicle.cargo:
		_add_vehicle_cargo(target, kind, int(vehicle.cargo[kind]))
	vehicle.cargo.clear()
	vehicle.hp = 0
	vehicle.wreck = "inside" if is_inside else "outside"
	return true

func vehicle_recover_salvage() -> bool:
	var vehicle: = vehicle_state()
	if vehicle.salvage.is_empty(): return false
	for kind: String in vehicle.salvage:
		_move_vehicle_goods(kind, int(vehicle.salvage[kind]), false)
	vehicle.salvage.clear()
	return true

func vehicle_repurchase() -> bool:
	const OFFER: = "snow_truck"
	var vehicle: = vehicle_state()
	if not complete(OFFER) or vehicle.wreck == "" or not vehicle.salvage.is_empty(): return false
	var quote: = {OFFER: configured_costs[OFFER].duplicate()}
	if not campaign: _apply_truck_quote(quote, settlement.truck_quote)
	var bill: Dictionary = quote[OFFER]
	for kind: String in bill:
		var warehouse := int(stored.get(kind, 0)) if storage_open(kind) else 0
		if int(carried.get(kind, 0)) + warehouse < int(bill[kind]): return false
	for kind: String in bill:
		var amount: = int(bill[kind])
		var from_pack := mini(int(carried.get(kind, 0)), amount)
		if from_pack > 0: carried[kind] -= from_pack
		if amount > from_pack: stored[kind] -= amount - from_pack
		_add_vehicle_cargo(vehicle.spent, kind, amount)
	vehicle.purchases += 1
	vehicle.wreck = ""
	return true

func vehicle_pay_repair(bill: Dictionary) -> bool:
	var vehicle: = vehicle_state()
	if vehicle.hp <= 0 or bill.is_empty(): return false
	for kind in bill:
		if kind not in PAYMENT_KINDS or not _natural(bill[kind]) or int(bill[kind]) <= 0 or int(carried.get(kind, 0)) < int(bill[kind]): return false
	for kind: String in bill:
		var amount: = int(bill[kind])
		carried[kind] -= amount
		_add_vehicle_cargo(vehicle.spent, kind, amount)
	return true

func _add_vehicle_cargo(cargo: Dictionary, kind: String, amount: int) -> void :
	cargo[kind] = int(cargo.get(kind, 0)) + amount

func _move_vehicle_goods(kind: String, amount: int, warehouse: bool) -> void :
	if kind in KINDS:
		var stock: = stored if warehouse else carried
		stock[kind] += amount
	elif kind == "money":
		settlement["house_cash" if warehouse else "pocket_cash"] += amount
	elif warehouse:
		settlement.product_store[kind] += amount
	elif kind == "meal":
		settlement.held_meal += amount
	else:
		settlement.hand_products[kind] += amount

func payment(id: String, kind: String, from_storage: bool, amount: = 1) -> bool:
	if kind in Settlement.HAND_PRODUCTS:
		if from_storage and not complete("storage_wood"): return false
		var goods: Dictionary = settlement.product_store if from_storage else settlement.hand_products
		if not _pay_from(goods, id, kind, amount): return false
		settlement.market.construction_products[kind] += amount
		return true
	if from_storage and not storage_open(kind): return false
	return _pay_from(stored if from_storage else carried, id, kind, amount)

func worker_payment(id: String, kind: String, amount: int, line_authorized: = false) -> bool:
	if not settlement.rescued or ((id in Progress.LINES or id == Progress.AXES or id in Progress.ADDITIONAL_AXES) and not line_authorized): return false
	return _pay_from(settlement.worker_load, id, kind, amount)

func _pay_from(stock: Dictionary, id: String, kind: String, amount: int) -> bool:
	if amount <= 0 or not offer_open(id) or not costs[id].has(kind) or amount > costs[id][kind] - paid[id][kind]:
		return false
	if not stock.has(kind) or stock[kind] < amount:
		return false
	var intent: = {}
	if staged and id in Transform.OFFERS:
		var due: = remaining(id)
		due[kind] -= amount
		if due.values().all( func(units): return units == 0):
			var delivered: Dictionary = paid[id].duplicate()
			delivered[kind] += amount
			intent = world_transform.prepare(id, delivered, build_order)
			if intent.is_empty(): return false
	stock[kind] -= amount
	paid[id][kind] += amount
	if not intent.is_empty() and not world_transform.accept_delivery(intent, paid[id]):
		stock[kind] += amount
		paid[id][kind] -= amount
		world_transform.discard_prepared(intent)
		return false
	if staged and complete(id):
		build_order.append(id)
		if campaign:
			mission_event("pad", {"id":id})
			if id.ends_with("/survivor_recruit"): mission_event("crew")
		if id == Progress.GARAGE:
			settlement.truck_quote = _truck_quote_at_garage(build_order)
			if not campaign: _apply_truck_quote(costs, settlement.truck_quote)
	return true

static func _truck_quote_at_garage(order: Array) -> String:
	var garage_index: = order.find(Progress.GARAGE)
	if garage_index < 0: return ""
	for line: String in Progress.LINES:
		var index: = order.find(line)
		if index < 0 or index >= garage_index: return Settlement.TRUCK_QUOTE_STANDARD
	return Settlement.TRUCK_QUOTE_AUTOMATED

static func _apply_truck_quote(offers: Dictionary, quote: String) -> void :
	if quote != Settlement.TRUCK_QUOTE_AUTOMATED: return
	var bill: Dictionary = offers[Progress.TRUCK]
	for kind: String in TRUCK_AUTOMATION_INCREMENT:
		if bill.has(kind): bill[kind] += TRUCK_AUTOMATION_INCREMENT[kind]

func storage_open(kind: String) -> bool:
	if campaign and kind in Settlement.HAND_PRODUCTS: return complete("storage_wood")
	if kind == "rubber": return campaign and Progress.Levels.offer_available(Progress.TRUCK, int(settlement.level)) and complete("storage_wood")
	if kind not in KINDS: return false


	if kind == "meat": return not staged or complete("storage_wood") or complete("storage_meat")
	if Kinds.is_fluid(kind): return not staged or complete("storage_wood")
	return not staged or complete("storage_stone" if kind in MINERALS else "storage_" + kind)

func is_machine_owned(kind: String) -> bool:
	return Progress.MACHINES.has(kind) and complete(Progress.MACHINES[kind])

func equipped_axes() -> int:
	if not complete(Progress.AXES): return Progress.AXE_LADDER_START
	var equipped: int = Progress.AXE_LADDER_START + Progress.AXE_LADDER_STEP
	for id: String in Progress.ADDITIONAL_AXES:
		if not complete(id): break
		equipped = mini(equipped + Progress.AXE_LADDER_STEP, Progress.AXE_LADDER_MAX)
	return equipped

func quarry_requires_east_wing() -> bool:
	# L2 admission alone leaves the quarry's authored slot outside the
	# palisade. A grandfathered paid machine is kept, never sold twice.
	return campaign and int(settlement.level) == 2 and not complete(Progress.MACHINES.stone) \
		and not complete(CampCatalog.PLOT_RECEIPTS[2])

var l2_tender_presented := Callable()

func offer_open(id: String) -> bool:
	if not costs.has(id) or complete(id): return false
	if not staged: return true
	if campaign and not Progress.Levels.offer_available(id, int(settlement.level)): return false
	if id == Progress.MACHINES.stone and quarry_requires_east_wing(): return false
	# Sequence new L7 purchases while accepting v18 receipts in their
	# historical order. The first works order does not open the fence.
	if campaign and id == Progress.FOOD_LINE and int(settlement.level) == 7 and not complete("L7_project_1"):
		return false
	if campaign and id == L2_SECOND_TENDER:
		# A new payment requires the East wing. Historical v18 receipts
		# can still restore in the order in which they were originally paid.
		if not complete(CampCatalog.PLOT_RECEIPTS[2]): return false
		if l2_tender_presented.is_valid() and not l2_tender_presented.call(): return false
	if id in Progress.STORAGE and Progress.next_storage(self) != id: return false
	for predecessor in _prerequisites(id):
		if not complete(predecessor): return false
	return true

func _prerequisites(id: String) -> Array:
	if campaign:
		return Progress.Levels.campaign_prerequisites()[id]
	return Progress.PREREQUISITES[id]

const L2_SECOND_TENDER := "L2_project_2"
const CampCatalog := preload("res://field_camp_catalog.gd")
const ClassBPlots := preload("res://field_class_b_plots.gd")
const GEM_PLOTS := "confirmed_gem_plots"

func gem_plot_open(id: String) -> bool:
	var plot := ClassBPlots.by_receipt(id)
	return (campaign and not plot.is_empty() and int(plot.level) == int(settlement.level)
		and offer_open(id))

func record_confirmed_gem_plot(id: String, receipt: String) -> bool:
	if not gem_plot_open(id) or not _valid_gem_receipt(receipt): return false
	var receipts: Dictionary = world_state.get(GEM_PLOTS, {})
	if receipt in receipts.values(): return false
	receipts[id] = receipt
	world_state[GEM_PLOTS] = receipts
	build_order.append(id)
	return true

static func _valid_gem_receipt(value: Variant) -> bool:
	return value is String and not value.is_empty() and value.length() <= 256

func remaining(id: String) -> Dictionary:
	var result: = {}
	if id in world_state.get(GEM_PLOTS, {}): return result
	for kind in costs.get(id, {}):
		var due: = int(costs[id][kind]) - int(paid[id][kind])
		if not campaign and id == Progress.GARAGE and kind in LEGACY_GARAGE_BILL and due == 0: continue
		result[kind] = due
	return result

func complete(id: String) -> bool:
	if not costs.has(id):
		return false
	for count in remaining(id).values():
		if count > 0:
			return false
	return true

func payment_fraction(id: String) -> float:
	var total := 0
	for amount: int in costs.get(id, {}).values(): total += amount
	if total == 0: return 0.0
	var left := 0
	for amount: int in remaining(id).values(): left += amount
	return 1.0 - float(left) / float(total)

func snapshot() -> Dictionary:
	var state: = {"version": 1, "collected": collected.duplicate(), "carried": carried.duplicate(), "stored": stored.duplicate(), "paid": paid.duplicate(true)}
	for stock: Dictionary in [state.carried, state.stored]:
		if stock.get("rubber", 0) == 0: stock.erase("rubber")
	if staged:
		state.version = SAVE_VERSION
		state.legacy_level2 = legacy_level2
		if legacy_owl_contract: state.legacy_owl_contract = true
		state.legacy_prices = legacy_prices.duplicate()
		state.build_order = build_order.duplicate()
		state.legacy_axes = legacy_axes
		# Kept in the format (always false) so historical v15/v16 layouts still
		# validate; the full-orbit shortcut itself is gone (Warden issue 2).
		state.legacy_full_orbit = false
		state.world = world_state.duplicate(true)
		state.settlement = settlement.duplicate(true)
	return state

static func _natural(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	return value >= 0 and is_finite(float(value)) and value == int(value)

static func _restore_garage_contract(receipts: Dictionary, prices: Dictionary, version: int) -> bool:
	var incoming: Variant = receipts.get(Progress.GARAGE)
	if not incoming is Dictionary: return false
	var raw: Dictionary = prices[Progress.GARAGE]
	if not raw.has_all(GARAGE_CREDIT_INPUT.values()): return true
	var old_bill: bool = incoming.size() == 2 and incoming.has_all(LEGACY_GARAGE_BILL.keys())
	var mixed_bill: bool = incoming.size() == 4 and incoming.has_all(LEGACY_GARAGE_BILL.keys()) and incoming.has_all(raw.keys())
	if not old_bill and not mixed_bill: return true
	if mixed_bill and version < 12: return false
	var processed: = 0
	for kind: String in LEGACY_GARAGE_BILL:
		if not _natural(incoming[kind]) or int(incoming[kind]) > int(LEGACY_GARAGE_BILL[kind]): return false
		processed += int(incoming[kind])
	if processed == 0:
		if mixed_bill: return false
		receipts[Progress.GARAGE] = {"wood": 0, "stone": 0}
		return true
	if version < 11: return false
	if processed == LEGACY_GARAGE_BILL.planks + LEGACY_GARAGE_BILL.blocks:
		if mixed_bill: return false
		prices[Progress.GARAGE] = LEGACY_GARAGE_BILL.duplicate()
		return true


	for kind: String in LEGACY_GARAGE_BILL:
		var input: String = GARAGE_CREDIT_INPUT[kind]
		var units: = int(incoming[kind])
		@warning_ignore("integer_division")
		var credit: int = int(raw[input]) * units / int(LEGACY_GARAGE_BILL[kind])
		raw[input] -= credit
		raw[kind] = units
		if old_bill: incoming[input] = 0
	return true

static func _restore_truck_contract(receipts: Dictionary, prices: Dictionary, quote: String, order: Array, version: int, pack: Dictionary, balances: Dictionary) -> bool:
	var id: = Progress.TRUCK
	var receipt: Variant = receipts.get(id)
	if not receipt is Dictionary: return false
	if receipt.size() != LEGACY_TRUCK_BILL.size() or not receipt.has_all(LEGACY_TRUCK_BILL.keys()): return true
	if version < 11: return false
	var legacy: = {id: LEGACY_TRUCK_BILL.duplicate()}
	_apply_truck_quote(legacy, quote)
	var old_bill: Dictionary = legacy[id]
	for kind: String in old_bill:
		if not _natural(receipt[kind]) or int(receipt[kind]) > int(old_bill[kind]): return false
	if id in order:
		prices[id] = old_bill
		return true
	if version >= 13: return false
	var paid_any: bool = receipt.values().any( func(n): return int(n) > 0)
	if paid_any and Progress.GARAGE not in order: return false
	if old_bill.keys().all( func(kind): return int(receipt[kind]) == int(old_bill[kind])): return false


	var due: Dictionary = prices[id]
	for kind: String in old_bill:
		var count: = int(receipt[kind])
		pack[kind] = int(pack[kind]) + count
		balances[kind] -= count
	receipts[id] = {}
	for kind: String in due:
		receipts[id][kind] = 0
	return true

func _retire_locked_vehicle_receipts(receipts: Dictionary, order: Array, journal: Dictionary) -> bool:
	var retired: Dictionary = journal.get(Settlement.RETIRED_VEHICLE, {"tender":{},"cargo":{}}).duplicate(true)
	var changed := false
	for id: String in Progress.Levels.VEHICLE_BILLS:
		for kind: String in receipts[id]:
			var amount := int(receipts[id][kind])
			if amount == 0: continue
			_add_vehicle_cargo(retired.tender, kind, amount)
			changed = true
		receipts[id] = {}
		for kind: String in configured_costs[id]: receipts[id][kind] = 0
		order.erase(id)
	if not changed: return false
	for bucket in ["cargo","salvage","lost","spent"]:
		for kind: String in journal.vehicle[bucket]:
			_add_vehicle_cargo(retired.cargo, kind, int(journal.vehicle[bucket][kind]))
	journal[Settlement.RETIRED_VEHICLE] = retired
	journal.vehicle = Settlement.VEHICLE.duplicate(true)
	journal.truck_quote = ""
	return true

func restore(data: Variant) -> bool:
	if not data is Dictionary: return false
	var migrations := preload("res://save_migrations.gd")
	var version: int = migrations.version_of(data.get("version"))
	if version < 1 or version > SAVE_VERSION: return false
	var repaired := false
	if data.get("world") is Dictionary and data.world.has("missions") and not Missions.valid(data.world.missions):
		push_warning("Invalid missions data. Resetting missions only.")
		data = data.duplicate()
		data.world = data.world.duplicate()
		data.world.missions = Missions.repair(data.world.missions)
		repaired = true
	# Versions 2..16 retain their original in-memory epoch decoder. At the
	# file boundary all staged versions below 17 follow the backup/reset policy.
	if version >= 17:
		if not migrations.finite_tree(data) or not migrations.matches_shape(data.get("settlement"), Settlement.EMPTY): return false
		if version < SAVE_VERSION:
			data = migrations.migrate(data, SAVE_VERSION, migrations.steps())
			if data.is_empty(): return false
			version = SAVE_VERSION
	var old: bool = version == 1
	var current: bool = version >= 6 and version <= SAVE_VERSION
	var has_settlement: bool = current or data.get("version") == 4 or data.get("version") == 5
	if old:
		if data.size() != 5: return false
	elif data.has("legacy_owl_contract") and (version < 18 or not is_same(data.legacy_owl_contract, true)):
		return false
	elif not staged or (version != 2 and version != 3 and not has_settlement) or data.size() - int(data.has("legacy_owl_contract")) != (12 if version >= 15 else (11 if current and version >= 7 else (10 if current else (9 if has_settlement else 8)))):
		return false
	for key in ["collected", "carried", "stored", "paid"]:
		if not data.get(key) is Dictionary:
			return false
	var pack: Dictionary = data.carried.duplicate()
	var warehouse: Dictionary = data.stored.duplicate()
	if version >= 18:
		if not pack.has("rubber"): pack.rubber = 0
		if not warehouse.has("rubber"): warehouse.rubber = 0
	var incoming: Dictionary = data.paid.duplicate(true)
	var order: Array = []
	var old_axes: = false
	if version >= 15 and not data.get("legacy_full_orbit") is bool: return false
	if staged and old:
		if incoming.size() != 2 or not incoming.has(Progress.HEARTH) or not incoming.has(Progress.AXES): return false
		for id in costs:
			if not incoming.has(id):
				incoming[id] = {}
				for kind in costs[id]: incoming[id][kind] = 0
	elif staged:
		if not data.get("build_order") is Array or not data.get("world") is Dictionary or not data.get("legacy_axes") is bool: return false
		order = data.build_order.duplicate()
		old_axes = data.legacy_axes
		if campaign and incoming.has(Progress.Levels.LevelDef.RECRUIT_ID):
			var old_id: String = Progress.Levels.LevelDef.RECRUIT_ID
			var key: String = Progress.Levels.SECOND_SURVIVOR_KEY
			if incoming.has(key): return false
			incoming[key] = incoming[old_id]
			incoming.erase(old_id)
			order = order.map(func(id): return key if id == old_id else id)


	if staged and not old and int(data.version) < 7:
		for id in Progress.MACHINES.values():
			if incoming.has(id):
				return false
			incoming[id] = {}
			for kind in costs[id]:
				incoming[id][kind] = 0
	if staged and not old and int(data.version) < 8:
		for id: String in Progress.LINES:
			if incoming.has(id): return false
			incoming[id] = {}
			for kind: String in costs[id]: incoming[id][kind] = 0
	if staged and not old and version < 11:
		for id: String in ["snow_garage", "snow_truck"]:
			if costs.has(id) and not incoming.has(id):
				incoming[id] = {}
				for kind: String in costs[id]: incoming[id][kind] = 0
	if staged and not old and version < 15:
		for id: String in Progress.ADDITIONAL_AXES:
			if incoming.has(id): return false
			incoming[id] = {"stone": 0, "meat": 0}
	# Pre-campaign v18 saves had exactly the original set of payment receipts.
	# Keep their paid amounts and append only the newly introduced zero columns.
	var migrating_original_offers := campaign and incoming.size() == Progress.OFFERS.size() and incoming.has_all(Progress.OFFERS.keys())
	if migrating_original_offers:
		for id in costs:
			if incoming.has(id): continue
			incoming[id] = {}
			for kind in costs[id]: incoming[id][kind] = 0
	if incoming.size() != costs.size():
		return false


	var types: Array = PRE_OIL_KINDS if version < 16 and not (old and data.carried.has("crude_oil")) else KINDS
	if (staged and not old and version < 14) or (old and data.carried.size() == PRE_SALVAGE_KINDS.size()):
		types = PRE_SALVAGE_KINDS
	if data.version == 2 or (old and data.carried.size() == ORIGINAL_KINDS.size()):
		types = ORIGINAL_KINDS
	if version >= 18: types = PAYMENT_KINDS
	var balances: = EMPTY.duplicate()
	balances.rubber = 0
	if data.collected.has(""): return false
	for token in data.collected:
		if not token is String: return false
	var issued: Array = data.collected.values()
	if not campaign and ("rubber" in issued or pack.get("rubber", 0) != 0 or warehouse.get("rubber", 0) != 0): return false
	var recognized: = 0
	for kind: String in types:
		var units: = issued.count(kind)
		balances[kind] = units
		recognized += units
	if recognized != issued.size(): return false
	for stock in [pack, warehouse]:
		if stock.size() != types.size():
			return false
		for kind in types:
			if not _natural(stock.get(kind)):
				return false
			balances[kind] -= int(stock[kind])
	var restored_costs: = configured_costs.duplicate(true)
	var contracts: Array = []
	var truck_quote: = ""
	var prior: Variant = data.get("settlement", {})
	if not prior is Dictionary: return false
	var level: Variant = prior.get("level", 1)
	if not _natural(level): return false
	var locked_vehicles: bool = campaign and int(level) < Progress.Levels.VEHICLE_UNLOCK_LEVEL
	var historical_garage := not campaign
	var historical_truck := not campaign
	if campaign:
		for id: String in Progress.Levels.VehiclePolicy.HISTORICAL_BILLS:
			var historical: Dictionary = Progress.Levels.VehiclePolicy.HISTORICAL_BILLS[id]
			var submitted: Variant = incoming.get(id)
			if not submitted is Dictionary or not submitted.values().all(_natural): return false
			if submitted.size() == historical.size() and submitted.has_all(historical.keys()):
				if submitted.values().all(func(n): return n == 0):
					incoming[id] = {}
					for kind: String in restored_costs[id]: incoming[id][kind] = 0
				elif locked_vehicles:
					restored_costs[id] = historical.duplicate()
					if id == Progress.TRUCK: historical_truck = true
			elif locked_vehicles and id == Progress.GARAGE and submitted.has_all(LEGACY_GARAGE_BILL.keys()):
				var registry_bill: Dictionary = configured_costs[id]
				var registry_receipt: bool = submitted.size() == registry_bill.size() and submitted.has_all(registry_bill.keys()) \
					and registry_bill.keys().all(func(kind): return submitted[kind] <= registry_bill[kind])
				var registry_owned: bool = registry_receipt and registry_bill.keys().all(func(kind): return submitted[kind] == registry_bill[kind])
				if not registry_receipt or (id in order and not registry_owned):
					restored_costs[id] = historical.duplicate()
					historical_garage = true
	if current and not data.get("legacy_prices") is Array: return false
	if staged:
		var chronology: = _truck_quote_at_garage(order)
		var default_quote: = Settlement.TRUCK_QUOTE_STANDARD if not chronology.is_empty() else ""
		var submitted_quote: Variant = prior.get("truck_quote", default_quote)
		if submitted_quote != default_quote and submitted_quote != chronology: return false
		truck_quote = submitted_quote
		# A locked campaign truck may have been completed at the fixed legacy
		# bill even when the save recorded an automated quote at the garage.
		if historical_truck:
			var bill: Dictionary = restored_costs[Progress.TRUCK]
			var tender: Dictionary = incoming[Progress.TRUCK]
			var fixed_legacy_truck := locked_vehicles and Progress.TRUCK in order \
				and bill.keys().all(func(kind): return tender.get(kind) == bill[kind])
			if not fixed_legacy_truck: _apply_truck_quote(restored_costs, truck_quote)
		var former: = Progress.old_offers()
		for id in restored_costs:
			var submitted: Variant = incoming.get(id)
			if not submitted is Dictionary or not submitted.values().all(_natural): return false
			var started: bool = submitted.values().any( func(n): return n > 0)
			if campaign and id in Progress.Levels.VEHICLE_BILLS and (not locked_vehicles or not current or id not in data.legacy_prices):
				continue
			if started and ( not current or id in data.legacy_prices):
				if not former.has(id): return false
				contracts.append(id)
				restored_costs[id] = former[id]
		# The 2026-12-11 demand shift lowered wood and raised stone or meat.
		# A receipt that matches the previous full bill still owns the plot.
		for id: String in Progress.PREVIOUS_L1_BILLS:
			if not restored_costs.has(id): continue
			var earlier_bill: Dictionary = Progress.PREVIOUS_L1_BILLS[id]
			var tender: Variant = incoming.get(id)
			if not tender is Dictionary or tender.size() != earlier_bill.size(): continue
			var unchanged := true
			for kind: String in earlier_bill:
				if int(tender.get(kind, -1)) != int(earlier_bill[kind]):
					unchanged = false
					break
			if unchanged:
				restored_costs[id] = earlier_bill.duplicate()
		if historical_garage and not _restore_garage_contract(incoming, restored_costs, version): return false
		if (not campaign or locked_vehicles) and not _restore_truck_contract(incoming, restored_costs, truck_quote, order, version, pack, balances): return false
		if has_settlement and data.get("settlement") is Dictionary and _natural(data.settlement.get("survivor_wood")) and data.settlement.survivor_wood > 0:
			if not current or Progress.SURVIVOR in data.legacy_prices: contracts.append(Progress.SURVIVOR)

		if current and (data.legacy_prices.size() != contracts.size() or not contracts.all( func(id): return id in data.legacy_prices)): return false
	var product_bills: = Settlement.HAND_PRODUCTS.duplicate()
	for id in restored_costs:
		var subtotal: Variant = incoming.get(id)
		if not subtotal is Dictionary or subtotal.size() != restored_costs[id].size():
			return false
		for kind in restored_costs[id]:
			if not _natural(subtotal.get(kind)) or subtotal[kind] > restored_costs[id][kind]:
				return false
			if kind in product_bills: product_bills[kind] += int(subtotal[kind])
			else: balances[kind] -= int(subtotal[kind])
	var next_settlement: Variant = data.get("settlement") if has_settlement else Settlement.EMPTY
	if data.version == 4:
		next_settlement = Settlement.from_legacy(next_settlement)
	if has_settlement and data.version < 7:
		next_settlement = Settlement.from_pre_worker(next_settlement)
	if has_settlement and data.version < 8:
		next_settlement = Settlement.from_pre_conveyors(next_settlement)
	if has_settlement and data.version < 9:
		next_settlement = Settlement.Logistics.from_previous(next_settlement, order)
	if has_settlement and data.version < 10:
		next_settlement = Settlement.from_pre_register(next_settlement, order)
	if version < 11:
		next_settlement = Settlement.from_pre_market(next_settlement) if has_settlement else Settlement.EMPTY
	if staged and next_settlement is Dictionary:
		next_settlement = next_settlement.duplicate()
		next_settlement.truck_quote = truck_quote
		if version < 14 and next_settlement.get("worker_load") is Dictionary and next_settlement.worker_load.size() == PRE_SALVAGE_KINDS.size() and not next_settlement.worker_load.has("fuel"):
			next_settlement.worker_load = next_settlement.worker_load.duplicate()
			next_settlement.worker_load.fuel = 0
		if version < 16:
			next_settlement.refinery = Settlement.REFINERY_EMPTY.duplicate()
			if next_settlement.get("worker_load") is Dictionary:
				next_settlement.worker_load = next_settlement.worker_load.duplicate()
				if not next_settlement.worker_load.has("crude_oil"):
					next_settlement.worker_load.crude_oil = 0
	var old_preview: = false
	if current and version >= 7:
		if not data.get("legacy_level2") is bool: return false
		old_preview = data.legacy_level2
	elif has_settlement and next_settlement is Dictionary:
		old_preview = next_settlement.get("level") == 2
	var survivor_due: = Progress.OLD_SURVIVOR_BUNDLES if Progress.SURVIVOR in contracts else Progress.SURVIVOR_BUNDLES
	if not Settlement.valid(next_settlement, order, data.collected, survivor_due, version, old_preview): return false
	var refined: = int(next_settlement.refinery.batches)
	var receipts: = 0
	for token: String in data.collected:
		if not token.begins_with(Settlement.REFINERY_TOKEN): continue
		var sequence: = token.trim_prefix(Settlement.REFINERY_TOKEN).to_int()
		if sequence <= 0 or sequence > refined or token != Settlement.REFINERY_TOKEN + str(sequence) or data.collected[token] != "fuel": return false
		receipts += 1
	if receipts != refined: return false
	if next_settlement.refinery.seconds > 0.0 and int(data.stored.get("crude_oil", 0)) == 0: return false
	var active_order: Dictionary = next_settlement.market.order
	if not active_order.is_empty() and not Settlement.Market.is_meal_order(active_order) and not (
			version == 18 and campaign and level >= 11 and data.get("world") is Dictionary and data.world.has("world_01_works")):
		if version >= 12: return false
		next_settlement.market = next_settlement.market.duplicate()
		next_settlement.market.order = {}
	var retired_tender: Dictionary = next_settlement.get(Settlement.RETIRED_VEHICLE, {}).get("tender", {})
	if data.get("world") is Dictionary and data.world.has("world_01_works"):
		if not campaign or not load("res://levels/world_orders.gd").valid(data.world,next_settlement,order,balances,product_bills): return false
	for product: String in product_bills:
		if product_bills[product] + int(retired_tender.get(product, 0)) != int(next_settlement.market.construction_products[product]): return false
	if old_preview and next_settlement.level < 2: return false
	if version < 18 and next_settlement.level == 2 and not old_preview and not Settlement.legacy_ready_to_continue(next_settlement, order): return false
	for kind: String in Settlement.KINDS:
		balances[kind] -= int(next_settlement.hoppers[kind]) + int(next_settlement.line_load[kind])
	for kind: String in PAYMENT_KINDS:
		balances[kind] -= int(next_settlement.worker_load.get(kind, 0)) + Settlement.vehicle_total(next_settlement, kind) + int(retired_tender.get(kind, 0))
	if next_settlement.worker_supply != "": balances[next_settlement.worker_supply] -= 1
	var raid_spend: Variant = Raid.repair_spend(data.get("world", {}))
	if not raid_spend is Dictionary: return false
	for kind in raid_spend:
		if kind not in KINDS or not _natural(raid_spend[kind]): return false
		balances[kind] -= int(raid_spend[kind])
	var cooked_meat := int(next_settlement.cooked) - Settlement.cooked_fish_meals(next_settlement)
	balances.meat -= cooked_meat + int(next_settlement.owl_meat) + int(next_settlement.owl_replacements) * Crew.OWL_MEAT + int(next_settlement.owl_replacement_meat)
	balances.wood -= int(next_settlement.survivor_wood) + int(next_settlement.processed_wood) + int(next_settlement.survivor_replacements) * survivor_due + int(next_settlement.survivor_replacement_wood)
	balances.stone -= int(next_settlement.processed_stone)
	balances.crude_oil -= refined
	if balances.values().any( func(n): return n != 0):
		return false
	var removed_vehicles := false
	if data.has("world") and not data.world is Dictionary: return false
	var store_state := {}
	if data.get("world", {}).has(STORE_KEY):
		var service = load("res://store/store_service.gd").new()
		if not service.restore(data.world[STORE_KEY]): return false
		store_state = service.state
	var gem_plots: Variant = data.get("world", {}).get(GEM_PLOTS, {})
	if not gem_plots is Dictionary: return false
	var gem_receipts := {}
	for id: Variant in gem_plots:
		if not campaign or not id is String or not restored_costs.has(id) or not _valid_gem_receipt(gem_plots[id]):
			return false
		# Pilot saves already used the construction receipt key, including
		# the narrower trial set's belt and final-extent keys.
		if ClassBPlots.by_receipt(id).is_empty() and id not in CampCatalog.PLOT_RECEIPTS.values(): return false
		if not Progress.Levels.offer_available(id, int(next_settlement.level)) or gem_plots[id] in gem_receipts:
			return false
		gem_receipts[gem_plots[id]] = true
	if staged:
		var finished: Array = []
		var funded: Array = []
		for id in restored_costs:
			var full: = true
			for kind in restored_costs[id]:
				if int(incoming[id][kind]) > 0 and not funded.has(id): funded.append(id)
				if int(incoming[id][kind]) != int(restored_costs[id][kind]): full = false
			if full and id in gem_plots: return false
			if full or id in gem_plots: finished.append(id)
		# Early v18 preview saves could carry a completed calendar truck
		# without a full tender. Validate the old vehicle and balances above,
		# then retire only that truck. Never credit its bill or refund stock.
		if campaign and version == 18 and not locked_vehicles and Progress.TRUCK in order and Progress.TRUCK not in finished:
			if order.find(Progress.GARAGE) < 0 or order.find(Progress.GARAGE) >= order.find(Progress.TRUCK): return false
			order.erase(Progress.TRUCK)
			var retired: Dictionary = next_settlement.get(Settlement.RETIRED_VEHICLE, {"tender":{}, "cargo":{}}).duplicate(true)
			for bucket in ["cargo","salvage","lost","spent"]:
				for kind in next_settlement.vehicle[bucket]:
					_add_vehicle_cargo(retired.cargo,kind,int(next_settlement.vehicle[bucket][kind]))
			if not retired.cargo.is_empty(): next_settlement[Settlement.RETIRED_VEHICLE] = retired
			next_settlement.vehicle = Settlement.VEHICLE.duplicate(true)
		if old:
			order = finished.duplicate()
			old_axes = funded.has(Progress.AXES)
		if order.size() != finished.size(): return false
		var earlier: Array = []
		for id in order:
			if not finished.has(id) or earlier.has(id): return false
			var required: Array = [Progress.HEARTH] if id == Progress.AXES and old_axes else _prerequisites(id)
			for previous in required:
				if not earlier.has(previous): return false
			earlier.append(id)
		for id in funded:
			# Legacy purchases are grandfathered. New works receipts can only
			# appear after the corresponding campaign level was entered.
			if campaign and not Progress.OFFERS.has(id) and not Progress.Levels.offer_available(id, int(next_settlement.level)):
				return false
			var required: Array = [Progress.HEARTH] if id == Progress.AXES and old_axes else _prerequisites(id)
			for previous in required:
				if not finished.has(previous): return false
		if old_axes and not funded.has(Progress.AXES): return false
		if locked_vehicles:
			removed_vehicles = _retire_locked_vehicle_receipts(incoming, order, next_settlement)
			for id: String in Progress.Levels.VEHICLE_BILLS:
				restored_costs[id] = configured_costs[id].duplicate()
				contracts.erase(id)
		var transform: = Transform.new()
		if not transform.configure(restored_costs, incoming, order): return false
		world_transform = transform
		costs = restored_costs
		legacy_prices = contracts
		build_order = order
		legacy_axes = old_axes
		legacy_level2 = old_preview
		world_state = {} if old else data.world.duplicate(true)
		if not store_state.is_empty(): world_state[STORE_KEY] = store_state
		legacy_owl_contract = migrating_original_offers or data.get("legacy_owl_contract", false) == true
		settlement = next_settlement.duplicate(true)
		if campaign and Missions.restore_campaign(world_state, int(settlement.level)): repaired = true
		settlement.refinery.batches = refined


		for key in Settlement.EMPTY:
			if Settlement.EMPTY[key] is int: settlement[key] = int(settlement[key])
		for kind: String in KINDS:
			settlement.worker_load[kind] = int(settlement.worker_load[kind])
		for product: String in Settlement.Logistics.STORE:
			settlement.product_store[product] = int(settlement.product_store[product])
		for product: String in Settlement.HAND_PRODUCTS:
			settlement.hand_products[product] = int(settlement.hand_products[product])
		for kind in settlement.withdrawn:
			settlement.withdrawn[kind] = int(settlement.withdrawn[kind])
		Settlement.Market.normalize(settlement.market)
		var vehicle: Dictionary = settlement.vehicle
		vehicle.hp = int(vehicle.hp)
		vehicle.purchases = int(vehicle.purchases)
		for bucket: String in ["cargo", "salvage", "lost", "spent"]:
			for kind: String in vehicle[bucket]:
				vehicle[bucket][kind] = int(vehicle[bucket][kind])
		for lane: String in Settlement.LINE_EMPTY:
			settlement.line_load[lane] = int(settlement.line_load[lane])
			settlement.line_progress[lane] = float(settlement.line_progress[lane])
		for kind: String in Settlement.KINDS:
			settlement.hoppers[kind] = int(settlement.hoppers[kind])
			settlement.work_seconds[kind] = float(settlement.work_seconds[kind])
	collected = data.collected.duplicate()
	for kind: String in KINDS:
		carried[kind] = int(pack.get(kind, 0))
		stored[kind] = int(warehouse.get(kind, 0))
	# Rubber becomes a stock entry when awarded. Empty early-camp stock
	# dictionaries keep their original inventory slots.
	carried.erase("rubber")
	stored.erase("rubber")
	if int(pack.get("rubber", 0)) > 0: carried.rubber = int(pack.rubber)
	if int(warehouse.get("rubber", 0)) > 0: stored.rubber = int(warehouse.rubber)
	for id in costs:
		paid[id] = {}
		for kind in costs[id]:
			paid[id][kind] = int(incoming[id][kind])
	retired_locked_vehicles = removed_vehicles
	missions_changed = repaired
	return true
