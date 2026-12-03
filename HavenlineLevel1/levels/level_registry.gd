extends RefCounted
const Loader = preload("res://levels/level_loader.gd")
const LevelDef = preload("res://levels/level_def.gd")
const WORLD_01 := ["w1_l01.json", "w1_l02.json", "w1_l03.json", "w1_l04.json", "w1_l05.json", "w1_l06.json", "w1_l07.json", "w1_l08.json", "w1_l09.json", "w1_l10.json"]
const VEHICLE_UNLOCK_LEVEL := 27
const SECOND_SURVIVOR_KEY := "world_01/6/survivor_recruit"
const VEHICLE_BILLS := {
	"snow_garage":{"wood":30,"stone":20,"planks":12,"blocks":8},
	"snow_truck":{"metal":32,"fuel":24,"rubber":24,"coal":12}
}
static var _campaign_offers := {}
static var _campaign_prerequisites := {}
static var _unlock_levels := {}
static var _offer_rows := {}

static func by_ordinal(ordinal: int) -> LevelDef:
	if ordinal < 1 or ordinal > WORLD_01.size(): return null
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

static func build_offer_index(definitions: Array[LevelDef]) -> Dictionary:
	var index := {"offers": {}, "prerequisites": {}, "unlocks": {}, "rows": {}}
	for definition: LevelDef in definitions:
		for id: String in definition.offers():
			var key := definition.purchase_key(id)
			index.offers[key] = definition.offers()[id]
			var required: Array = definition.prerequisites()[id].map(definition.purchase_key)
			required.make_read_only()
			index.prerequisites[key] = required
			index.unlocks[key] = definition.ordinal()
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
