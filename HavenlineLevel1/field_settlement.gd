extends RefCounted
## Receipts produced by Level 1's survivor, kitchen and trading counter.

const Market=preload("res://field_market.gd")
const Crew=preload("res://field_crew.gd")
const Logistics=preload("res://field_logistics.gd")
const Kinds = preload("res://field_resource_kinds.gd")
const LEGACY := {"survivor_paid":false, "survivor_wood":0, "processed_wood":0, "processed_stone":0, "owl_hits":0, "rescued":false, "worker_carry_token":"", "worker_deliveries":0, "worker_receipts":[], "cooked":0, "served":0, "level":1}
const KINDS := Kinds.STATION_KINDS
const WORKER_LOAD := Kinds.WORKER_LOAD
const REFINERY_SECONDS := 1.65
const REFINERY_TOKEN := "refinery-fuel-"
const REFINERY_EMPTY := {"batches":0, "seconds":0.0}
const HOPPER_CAPACITY := 4
const ROAST_RACK_CAPACITY := 4
const COUNTER_RACK_CAPACITY := 2
const FISH_MEAL := "fish_meal"
const FISH_MEAL_EMPTY := {"ready": 0, "on_belt": false, "counter": [], "sold": 0}
const LINE_EMPTY := Logistics.TRANSIT
const LINE_CLOCK := Logistics.CLOCK
const CYCLE_SECONDS := Kinds.CYCLE_SECONDS
const HAND_PRODUCTS := Kinds.HAND_PRODUCTS
const CARGO_KINDS := Kinds.CARGO_KINDS
const VEHICLE := {"hp":0,"park":[],"wreck":"","cargo":{},"salvage":{},"lost":{},"spent":{},"purchases":0}
const TRUCK_QUOTE_STANDARD := "standard"
const TRUCK_QUOTE_AUTOMATED := "automated"
const Levels = preload("res://levels/level_registry.gd")
const WORLD_ONE_SAVE_LEVELS := 50
const RETIRED_VEHICLE := "retired_vehicle"
const SECOND_CREW := {"id":"camp_hauler", "hp":Crew.SURVIVOR_HP, "job":"collect", "carry_token":"", "receipts":[]}
const CAMPAIGN := {"start_served":0, "next_order_in":0.0, "crew2":{}}
const L1_EXIT := ["center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat",
	"expansion_2", "orbit_upgrade", "camp_cooker", "saw_bench"]
const EMPTY := {
	"vehicle":VEHICLE, "refinery":REFINERY_EMPTY, "truck_quote":"", "market":Market.EMPTY, "stag_health":3,
	"survivor_hp":18,"owl_hp":12,"survivor_replacement_wood":0,"survivor_replacements":0,
	"owl_replacement_meat":0,"owl_replacements":0,
	"owl_meat":0, "owl_legacy":false, "hand_products":HAND_PRODUCTS, "pocket_cash":0, "house_cash":0, "withdrawn":{},
	"survivor_paid":false, "survivor_wood":0, "processed_wood":0, "processed_stone":0,
	"owl_hits":0, "rescued":false, "worker_carry_token":"", "worker_deliveries":0,
	"worker_receipts":[], "cooked":0, "served":0, "level":1,
	"hoppers":Kinds.HOPPERS_EMPTY,
	"work_seconds":Kinds.WORK_SECONDS_EMPTY, "held_meal":0, "worker_supply":"",
	"worker_load":WORKER_LOAD,"worker_meal":0,
	"line_load":LINE_EMPTY, "line_progress":LINE_CLOCK, "counter_stock":0,"product_store":Logistics.STORE, "dispatch_cursor":0,
}

# An unserved v4 roast was already on the player's hand. Preserve its location.
static func from_legacy(previous: Variant) -> Variant:
	if not previous is Dictionary or previous.size() != LEGACY.size() or not previous.has_all(LEGACY.keys()):
		return null
	if not _count(previous.cooked) or not _count(previous.served):
		return null
	var in_hand := int(previous.cooked) - int(previous.served)
	if in_hand < 0 or in_hand > 1: return null
	var updated: Dictionary = EMPTY.duplicate(true)
	updated.merge(previous.duplicate(true), true)
	updated.held_meal = in_hand
	for key in ["refinery","line_load","line_progress","counter_stock","product_store","dispatch_cursor","hand_products","pocket_cash","house_cash","withdrawn","owl_meat","owl_legacy","vehicle","truck_quote","market","stag_health","survivor_hp","owl_hp","survivor_replacement_wood","survivor_replacements","owl_replacement_meat","owl_replacements"]: updated.erase(key)
	return updated

static func from_pre_worker(previous: Variant) -> Variant:
	if not previous is Dictionary: return null
	var next: Dictionary = previous.duplicate(true)
	if not next.has("worker_load"): next.worker_load = WORKER_LOAD.duplicate()
	if not next.has("worker_meal"): next.worker_meal = 0
	return next

static func from_pre_conveyors(previous: Variant) -> Variant:
	if not previous is Dictionary: return null
	for key in ["line_load","line_progress","counter_stock"]:
		if previous.has(key): return null
	var next: Dictionary = previous.duplicate(true)
	next.line_load={"wood":0,"stone":0,"meat":0,"meal":0}
	next.line_progress={"wood":0.,"stone":0.,"meat":0.,"meal":0.}
	next.counter_stock=0
	return next

# Prior sales were recorded directly as owned earnings. Bank each existing
# receipt once, preserving the existing hand meal and outstanding belt stock.
static func from_pre_register(previous:Variant,paid_order:Array) -> Variant:
	if not previous is Dictionary: return null
	for key in ["hand_products","pocket_cash","house_cash","withdrawn","owl_meat","owl_legacy"]:
		if previous.has(key): return null
	# These earlier versions could only fill shelves and the counter via
	# bought belts. Validate their old physical capacities before widening
	# them to include the deeper, manually stocked warehouse and counter.
	if not _count(previous.get("held_meal")) or previous.held_meal>1:return null
	if not _count(previous.get("counter_stock")) or not previous.get("line_load") is Dictionary:return null
	for lane in ["meal","stored_meal"]:
		if not _count(previous.line_load.get(lane)):return null
	if previous.counter_stock+previous.line_load.meal+previous.line_load.stored_meal>COUNTER_RACK_CAPACITY:return null
	if previous.counter_stock>0 and Logistics.P.FOOD_LINE not in paid_order:return null
	if not previous.get("product_store") is Dictionary:return null
	for product:String in Logistics.STORE:
		var lane:String="meal_to_store" if product=="meal" else product
		var stock:Variant=previous.product_store.get(product)
		if not _count(stock) or not _count(previous.line_load.get(lane)):return null
		if stock+previous.line_load[lane]>Logistics.SPACE[product]:return null
		if stock>0 and not Logistics.allowed(lane,paid_order):return null
	var next:Dictionary = Crew.migrate(previous)
	next.hand_products = HAND_PRODUCTS.duplicate()
	next.pocket_cash = 0
	next.house_cash = next.get("served",0)
	next.withdrawn = {}
	return next

# Version 10 had neither vehicle and casualty state nor a typed customer ledger.
static func from_pre_market(previous: Variant) -> Variant:
	if not previous is Dictionary: return null
	var next: Dictionary = previous.duplicate(true)
	for key: String in ["vehicle","market","stag_health","survivor_hp","owl_hp","survivor_replacement_wood","survivor_replacements","owl_replacement_meat","owl_replacements"]:
		if next.has(key): return null
		match key:
			"vehicle": next.vehicle = VEHICLE.duplicate(true)
			"market":
				var legacy: Variant = Market.from_single_meal(previous)
				if not legacy is Dictionary: return null
				next.market = legacy
			_: next[key] = EMPTY[key]
	return next

static func vehicle_total(state: Dictionary, kind: String) -> int:
	var vehicle: Dictionary = state.get("vehicle", {})
	var total := int(state.get(RETIRED_VEHICLE, {}).get("cargo", {}).get(kind, 0))
	for bucket: String in ["cargo","salvage","lost","spent"]:
		total += int(vehicle.get(bucket, {}).get(kind, 0))
	return total

static func _vehicle_valid(vehicle: Variant) -> bool:
	if not vehicle is Dictionary or not vehicle.has_all(VEHICLE.keys()) or vehicle.size() != VEHICLE.size(): return false
	if not _count(vehicle.hp) or not _count(vehicle.purchases) or vehicle.wreck not in ["","inside","outside"]: return false
	if not vehicle.park is Array or vehicle.park.size() not in [0,3]: return false
	for coordinate in vehicle.park:
		if not (coordinate is int or coordinate is float) or not is_finite(float(coordinate)): return false
	for bucket: String in ["cargo","salvage","lost","spent"]:
		if not vehicle[bucket] is Dictionary: return false
		for kind in vehicle[bucket]:
			if (kind not in CARGO_KINDS and not (kind == "rubber" and bucket == "spent")) or not _count(vehicle[bucket][kind]): return false
	if vehicle.purchases == 0:
		return vehicle.hp == 0 and vehicle.wreck == "" and vehicle.park.is_empty() and ["cargo","salvage","lost","spent"].all(func(bucket): return vehicle[bucket].is_empty())
	if vehicle.wreck != "":
		return vehicle.hp == 0 and vehicle.cargo.is_empty()
	return vehicle.hp > 0

static func _count(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value == int(value) and value >= 0

static func _retired_vehicle_valid(account: Variant) -> bool:
	if not account is Dictionary or account.size() != 2: return false
	for bucket in ["tender", "cargo"]:
		if not account.get(bucket) is Dictionary: return false
		for kind in account[bucket]:
			# Archived payments may include crafted materials; cargo also records
			# goods, cash, and material spent maintaining the previous vehicle.
			if (kind not in CARGO_KINDS and kind != "rubber") or not _count(account[bucket][kind]):
				return false
			if bucket == "tender" and kind in ["meal", "money"]: return false
	return not account.tender.is_empty() or not account.cargo.is_empty()

static func waiting_meals(state: Dictionary) -> int:
	return Logistics.rack(state,"meat")


static func fish_meals(state: Dictionary) -> Dictionary:
	return state.get_or_add(FISH_MEAL, FISH_MEAL_EMPTY.duplicate(true))


static func waiting_roasts(state: Dictionary) -> int:
	return waiting_meals(state) - int(state.get(FISH_MEAL, {}).get("ready", 0))


static func cooked_fish_meals(state: Dictionary) -> int:
	var fish: Dictionary = state.get(FISH_MEAL, {})
	if fish.is_empty(): return 0
	return int(fish.ready) + int(fish.on_belt) + fish.counter.size() + int(fish.sold)


static func sell_fish_meals(state: Dictionary) -> void:
	if not state.has(FISH_MEAL): return
	var meals: Dictionary = state[FISH_MEAL]
	var sold: int = state.market.sold.meal
	while not meals.counter.is_empty() and int(meals.counter[0]) < sold:
		meals.counter.pop_front()
		meals.sold += 1


static func _valid_fish_meals(state: Dictionary) -> bool:
	var fish: Variant = state[FISH_MEAL]
	if state.level < 11 or not fish is Dictionary or fish.size() != FISH_MEAL_EMPTY.size() or not fish.has_all(FISH_MEAL_EMPTY.keys()):
		return false
	if not _count(fish.ready) or fish.ready > waiting_meals(state) or not _count(fish.sold) or fish.sold > state.market.sold.meal:
		return false
	if not fish.on_belt is bool or (fish.on_belt and state.line_load.meal != 1) or not fish.counter is Array:
		return false
	var prior := int(state.market.sold.meal) - 1
	var limit := int(state.market.sold.meal) + int(state.counter_stock)
	for slot in fish.counter:
		if not _count(slot) or slot <= prior or slot >= limit: return false
		prior = int(slot)
	return cooked_fish_meals(state) <= int(state.cooked)


static func is_wood_drop(token: String) -> bool:
	var suffix := token.trim_prefix("wood-")
	return token.begins_with("wood-") and suffix.is_valid_int() and suffix.to_int() > 0 and suffix == str(suffix.to_int())

static func valid(state: Variant, paid_order: Array, credits: Dictionary, survivor_cost: int, version: int, legacy_level2 := false) -> bool:
	if not state is Dictionary or not state.has_all(EMPTY.keys()) or state.size() != EMPTY.size() + int(state.has("campaign")) + int(state.has(RETIRED_VEHICLE)) + int(state.has(FISH_MEAL)):
		return false
	if state.has(RETIRED_VEHICLE) and (version < 18 or not _retired_vehicle_valid(state[RETIRED_VEHICLE])): return false
	var refinery: Variant = state.refinery
	if not refinery is Dictionary or refinery.size() != REFINERY_EMPTY.size() or not refinery.has_all(REFINERY_EMPTY.keys()): return false
	if not _count(refinery.batches) or not (refinery.seconds is int or refinery.seconds is float): return false
	if not is_finite(float(refinery.seconds)) or refinery.seconds < 0.0 or refinery.seconds >= REFINERY_SECONDS: return false
	if (refinery.batches > 0 or refinery.seconds > 0.0) and not "storage_wood" in paid_order: return false
	if state.truck_quote not in ["",TRUCK_QUOTE_STANDARD,TRUCK_QUOTE_AUTOMATED]: return false
	if (state.truck_quote != "") != ("snow_garage" in paid_order): return false
	if not _vehicle_valid(state.vehicle) or (state.vehicle.purchases > 0 and "snow_truck" not in paid_order): return false
	for key: String in ["survivor_hp","owl_hp","survivor_replacement_wood","survivor_replacements","owl_replacement_meat","owl_replacements"]:
		if not _count(state[key]): return false
	if not _count(state.stag_health) or state.stag_health > 3: return false
	if state.survivor_hp > 18 or state.owl_hp > 12 or state.survivor_replacement_wood >= survivor_cost or state.owl_replacement_meat >= Crew.OWL_MEAT: return false
	if state.survivor_replacement_wood > 0 and state.survivor_hp > 0: return false
	if state.owl_replacement_meat > 0 and state.owl_hp > 0: return false
	if not state.get("survivor_paid") is bool or not state.get("rescued") is bool or not state.get("worker_carry_token") is String:
		return false
	for key in ["worker_deliveries", "cooked", "served", "level", "survivor_wood", "processed_wood", "processed_stone", "owl_hits", "held_meal", "worker_meal"]:
		var value: Variant = state.get(key)
		if not _count(value):
			return false
	if not _count(state.get("counter_stock")): return false
	for column in ["line_load","line_progress"]:
		if not state.get(column) is Dictionary or state[column].size()!=LINE_EMPTY.size() or not state[column].has_all(LINE_EMPTY.keys()): return false
	for lane:String in LINE_EMPTY:
		var amount:Variant=state.line_load[lane]
		var t:Variant=state.line_progress[lane]
		if not _count(amount) or amount>1 or not (t is float or t is int) or not is_finite(t) or t<0. or t>1.: return false
		if amount==0 and t!=0.:return false
	if not Crew.valid(state,paid_order): return false
	if not state.get("hand_products") is Dictionary or state.hand_products.size()!=HAND_PRODUCTS.size() or not state.hand_products.has_all(HAND_PRODUCTS.keys()): return false
	for amount in state.hand_products.values():
		if not _count(amount): return false
	if not _count(state.get("pocket_cash")) or not _count(state.get("house_cash")): return false
	if not Market.valid(state,int(state.pocket_cash)+int(state.house_cash)+vehicle_total(state,"money")): return false
	if (state.market.counter_products.values().any(func(n): return n > 0) or not state.market.order.is_empty()) and "expansion_2" not in paid_order: return false
	if not state.get("withdrawn") is Dictionary: return false
	for kind in state.withdrawn:
		if not (kind in WORKER_LOAD or kind in Logistics.STORE or kind=="money") or not _count(state.withdrawn[kind]): return false
	if not Logistics.valid(state,paid_order): return false
	if state.counter_stock>0 and not "expansion_2" in paid_order:return false
	if state.has(FISH_MEAL) and (version < 18 or "meal_conveyor" not in paid_order or not _valid_fish_meals(state)): return false
	var max_level := 2 if version < 18 else WORLD_ONE_SAVE_LEVELS
	if state.level < 1 or state.level > max_level or waiting_meals(state) < 0 or waiting_meals(state) > ROAST_RACK_CAPACITY:
		return false
	if not state.get("worker_load") is Dictionary or state.worker_load.size() != WORKER_LOAD.size() or not state.worker_load.has_all(WORKER_LOAD.keys()): return false
	for kind: String in WORKER_LOAD:
		var bundles: Variant = state.worker_load[kind]
		if not _count(bundles): return false
		if bundles > 0 and not state.rescued: return false
	if state.worker_meal > 0 and not state.rescued: return false
	for column in ["hoppers","work_seconds"]:
		if not state.get(column) is Dictionary or state[column].size() != KINDS.size() or not state[column].has_all(KINDS):
			return false
	for kind: String in KINDS:
		var units: Variant = state.hoppers[kind]
		var elapsed: Variant = state.work_seconds[kind]
		if not _count(units) or units + state.line_load[kind] > HOPPER_CAPACITY: return false
		if not (elapsed is float or elapsed is int) or not is_finite(float(elapsed)) or elapsed < 0 or elapsed > CYCLE_SECONDS[kind]: return false
		if units == 0 and elapsed != 0: return false
		if units > 0 and "expansion_2" not in paid_order: return false
	if not state.get("worker_supply") is String or (state.worker_supply != "" and (
			state.worker_supply not in KINDS or not state.rescued or "expansion_2" not in paid_order or state.worker_carry_token != "")):
		return false
	if state.survivor_wood > survivor_cost or state.survivor_paid != (state.survivor_wood == survivor_cost): return false
	if state.survivor_wood > 0 and "center_hearth" not in paid_order: return false
	if state.rescued and not state.survivor_paid: return false
	if state.owl_hits > 0 and not Crew.ever_owned_owl(state): return false
	if (state.processed_wood > 0 or state.processed_stone > 0) and "expansion_2" not in paid_order: return false
	if state.cooked > 0 and "expansion_2" not in paid_order: return false
	if not state.get("worker_receipts") is Array or state.worker_receipts.size() != state.worker_deliveries:
		return false
	if state.worker_deliveries > 0 or state.worker_carry_token != "":
		if not state.rescued or "storage_wood" not in paid_order: return false
	if state.worker_carry_token != "" and (not is_wood_drop(state.worker_carry_token) or credits.has(state.worker_carry_token)):
		return false
	var unique := {}
	for id in state.worker_receipts:
		if not id is String or not is_wood_drop(id) or unique.has(id) or credits.get(id) != "wood": return false
		unique[id] = true
	var legacy_receipt: bool = state.level == 2 and (version < 18 or legacy_level2) and _original_receipts(state, paid_order)
	if not state.has("campaign"):
		return state.level == 1 or legacy_receipt or (state.level == 2 and version >= 18 and l1_exit(state,paid_order))
	var campaign: Variant = state.campaign
	if not campaign is Dictionary or not campaign.has_all(CAMPAIGN.keys()) or campaign.size() != CAMPAIGN.size():
		return false
	if not _count(campaign.start_served) or campaign.start_served > state.served:
		return false
	if not valid_second_crew(campaign.crew2, paid_order, credits, state.worker_receipts): return false
	var wait: Variant = campaign.next_order_in
	if not (wait is int or wait is float) or not is_finite(float(wait)) or wait < 0.0 or wait > 70.0:
		return false
	return state.level == 1 or legacy_receipt or ready_to_continue(state,paid_order)

# The legacy restore API asks whether the saved level was earned. The live
# Continue button checks the current level's exit independently.
static func ready_to_continue(state: Dictionary, paid_order: Array) -> bool:
	if state.level <= 1 or not state.has("campaign"): return l1_exit(state,paid_order)
	if not l1_exit(state,paid_order): return false
	# Future saves must still prove all currently published exit receipts.
	# Only the level registry can supply or unlock live campaign content.
	for ordinal in range(2, mini(int(state.level), Levels.WORLD_01.size() + 1)):
		var previous := Levels.by_ordinal(ordinal)
		if previous == null or not previous.exit_conditions().paid.all(func(id): return previous.purchase_key(id) in paid_order): return false
	return true

static func current_exit_met(state: Dictionary, paid_order: Array, world := {}) -> bool:
	if state.level >= 11 and state.level <= Levels.LAST_LEVEL:
		return load("res://levels/world_orders.gd").exit_met(state,paid_order,world)
	if state.level == 1:
		return l1_exit(state, paid_order)
	var definition := Levels.current(state)
	if definition == null:
		return false
	if not state.has("campaign"): return false
	var earned := int(state.served) - int(state.campaign.start_served)
	return earned >= definition.customer_demands() and definition.exit_conditions().paid.all(func(id): return definition.purchase_key(id) in paid_order)

static func l1_exit(state: Dictionary, paid_order: Array) -> bool:
	return state.rescued and state.worker_deliveries > 0 and state.processed_wood > 0 and state.served > 0 and L1_EXIT.all(func(id): return id in paid_order)

static func legacy_ready_to_continue(state: Dictionary, paid_order: Array) -> bool:
	return _original_receipts(state,paid_order) and ["camp_cooker","saw_bench","quarry_drill"].all(func(id): return id in paid_order)

# Previous trials could already have reached Level 2 with the original eight
# purchases. Preserve that earned level when those saves reopen.
static func _original_receipts(state: Dictionary, paid_order: Array) -> bool:
	return state.rescued and state.worker_deliveries > 0 and state.served > 0 and state.processed_wood > 0 and state.processed_stone > 0 and ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","watchtower","orbit_upgrade"].all(func(id): return id in paid_order)


static func valid_second_crew(crew: Variant, paid: Array, credits: Dictionary, first_receipts: Array) -> bool:
	if not crew is Dictionary: return false
	if not Levels.SECOND_SURVIVOR_KEY in paid: return crew.is_empty()
	if crew.size() != SECOND_CREW.size() or not crew.has_all(SECOND_CREW.keys()): return false
	if crew.id != SECOND_CREW.id or not _count(crew.hp) or crew.hp > Crew.SURVIVOR_HP: return false
	if crew.job not in ["collect", "deliver"] or not crew.carry_token is String: return false
	if not crew.receipts is Array: return false
	if crew.carry_token.is_empty() != (crew.job == "collect"): return false
	if not crew.carry_token.is_empty() and (not is_wood_drop(crew.carry_token) or credits.has(crew.carry_token)): return false
	var seen := {}
	for token in crew.receipts:
		if not token is String or not is_wood_drop(token) or credits.get(token) != "wood": return false
		if seen.has(token) or token in first_receipts: return false
		seen[token] = true
	return true
