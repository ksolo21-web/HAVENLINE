extends RefCounted
const Loader = preload("res://levels/level_loader.gd")
const LevelDef = preload("res://levels/level_def.gd")
const WORLD_01 := ["w1_l01.json", "w1_l02.json", "w1_l03.json", "w1_l04.json", "w1_l05.json", "w1_l06.json", "w1_l07.json", "w1_l08.json", "w1_l09.json", "w1_l10.json"]
const VEHICLE_UNLOCK_LEVEL := 27
const VEHICLE_BILLS := {
	"snow_garage":{"wood":30,"stone":20,"planks":12,"blocks":8},
	"snow_truck":{"metal":32,"fuel":24,"rubber":24,"coal":12}
}
static var _campaign_offers := {}
static var _campaign_prerequisites := {}
static var _unlock_levels := {}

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

static func _index_offers() -> void:
	if not _campaign_offers.is_empty(): return
	for ordinal in range(1, WORLD_01.size()+1):
		var definition := by_ordinal(ordinal)
		if definition == null: return
		for id: String in definition.offers():
			_campaign_offers[id] = definition.offers()[id]
			_campaign_prerequisites[id] = definition.prerequisites()[id]
			_unlock_levels[id] = ordinal
	for id: String in VEHICLE_BILLS:
		_unlock_levels[id] = VEHICLE_UNLOCK_LEVEL
	_campaign_offers.make_read_only()
	_campaign_prerequisites.make_read_only()
	_unlock_levels.make_read_only()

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
	if not _unlock_levels.has(id): return {}
	var definition := by_ordinal(int(_unlock_levels[id]))
	if definition == null: return {}
	return definition.offer_definition(id)
