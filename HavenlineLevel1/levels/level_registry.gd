extends RefCounted
const Loader = preload("res://levels/level_loader.gd")
const LevelDef = preload("res://levels/level_def.gd")
const WORLD_01 := ["w1_l01.json"]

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
