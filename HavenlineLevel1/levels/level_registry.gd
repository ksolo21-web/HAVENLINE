extends RefCounted
const LAST_LEVEL := 50
const Loader = preload("res://levels/level_loader.gd")
const LevelDef = preload("res://levels/level_def.gd")
const WORLD_01 := ["w1_l01.json", "w1_l02.json", "w1_l03.json", "w1_l04.json", "w1_l05.json", "w1_l06.json", "w1_l07.json", "w1_l08.json", "w1_l09.json", "w1_l10.json"]
const VehiclePolicy = preload("res://levels/vehicle_policy.gd")
const VEHICLE_UNLOCK_LEVEL := VehiclePolicy.UNLOCK_LEVEL
const VEHICLE_BILLS := VehiclePolicy.BILLS
const SECOND_SURVIVOR_KEY := "world_01/6/survivor_recruit"
# Hold the lazy script resource for subsequent physics ticks and restore checks.
static var _orders: Script
static var _campaign_offers := {}
static var _campaign_prerequisites := {}
static var _unlock_levels := {}
static var _offer_rows := {}

static func by_ordinal(ordinal: int) -> LevelDef:
	if ordinal < 1 or ordinal > LAST_LEVEL: return null
	if ordinal > WORLD_01.size():
		if _orders == null: _orders = load("res://levels/world_orders.gd")
		return _orders.definition(ordinal)
	var definition := Loader.load_level(WORLD_01[ordinal - 1])
	if definition != null and definition.ordinal() != ordinal:
		push_error("Level registry: ordinal mismatch in " + WORLD_01[ordinal - 1])
		return null
	return definition

static func current(settlement: Dictionary) -> LevelDef:
	var level: Variant = settlement.get("level")
	if not (level is int or level is float) or not is_finite(level) or floor(level) != level:
		return null
	return by_ordinal(int(level))

static func ledger_offers(definition: LevelDef) -> Dictionary:
	var offers := definition.offers().duplicate()
	for id: String in VEHICLE_BILLS:
		if offers.has(id): offers[id] = VEHICLE_BILLS[id]
	offers.make_read_only()
	return offers

static func build_offer_index(definitions: Array[LevelDef]) -> Dictionary:
	var index := {"offers": {}, "prerequisites": {}, "unlocks": {}, "rows": {}}
	var axes: Array = load("res://field_progression.gd").ADDITIONAL_AXES
	for definition: LevelDef in definitions:
		var bills := ledger_offers(definition)
		for id: String in bills:
			var key := definition.purchase_key(id)
			index.offers[key] = bills[id]
			var required: Array = definition.prerequisites()[id].map(definition.purchase_key)
			required.make_read_only()
			index.prerequisites[key] = required
			var unlock := definition.ordinal()
			if id in axes:
				unlock = maxi(unlock, definition.unlock_level(id))
			index.unlocks[key] = unlock
			index.rows[key] = definition.offer_definition(id)
	for id: String in VEHICLE_BILLS:
		index.unlocks[id] = VEHICLE_UNLOCK_LEVEL
	for part: Dictionary in index.values(): part.make_read_only()
	return index

static func _index_offers() -> void:
	if not _campaign_offers.is_empty(): return
	var definitions: Array[LevelDef] = []
	for ordinal in range(1, WORLD_01.size()+1):
		var definition := by_ordinal(ordinal)
		if definition == null: return
		definitions.append(definition)
	var index := build_offer_index(definitions)
	_campaign_offers = index.offers
	_campaign_prerequisites = index.prerequisites
	_unlock_levels = index.unlocks
	_offer_rows = index.rows

static func campaign_offers() -> Dictionary:
	_index_offers()
	return _campaign_offers

static func campaign_prerequisites() -> Dictionary:
	_index_offers()
	return _campaign_prerequisites

static func offer_available(id: String, level: int) -> bool:
	_index_offers()
	return _unlock_levels.has(id) and level >= int(_unlock_levels[id])

static func offer_definition(id: String) -> Dictionary:
	_index_offers()
	return _offer_rows.get(id, {})

static func purchase_keys(id: String) -> Array:
	_index_offers()
	return _offer_rows.keys().filter(func(key): return _offer_rows[key].id == id)
