extends RefCounted
## Staged data from the Compass ladder and World 1 draft, not a live offer registry.
## Higher-tier tuning is provisional. World level and tower tier are distinct.
const LADDER := [
	{"id":"watchtower","world_level":2,"bill":{"wood":12,"stone":10},"damage":3,"interval_s":1.65,"reach_m":13.0},
	{"id":"tower_L2","world_level":15,"bill":{"wood":8,"stone":8},"damage":3,"interval_s":1.45,"reach_m":14.0},
	{"id":"tower_L3","world_level":25,"bill":{"wood":10,"stone":12},"damage":4,"interval_s":1.35,"reach_m":14.0},
	{"id":"tower_L4","world_level":35,"bill":{"wood":12,"stone":16},"damage":4,"interval_s":1.2,"reach_m":15.0},
	{"id":"tower_L5","world_level":45,"bill":{"wood":16,"stone":18},"damage":4,"interval_s":1.0,"reach_m":16.0},
]

static func tier_data(tier: int) -> Dictionary:
	if tier < 1 or tier > LADDER.size():
		return {}
	return LADDER[tier - 1].duplicate(true)

static func next_offer(world_level: int, active_tier: int, highest_paid: int, destroyed: bool) -> Dictionary:
	if world_level < 1 or world_level > 50 or highest_paid < 0 or highest_paid > LADDER.size():
		return {}
	if active_tier < 0 or active_tier > highest_paid:
		return {}
	if destroyed:
		# Input is a journal projection: there is no operating tier at zero HP.
		if highest_paid == 0 or active_tier != 0:
			return {}
		return _offer(1, "rebuy")
	if active_tier == 0:
		return _offer(1, "build") if highest_paid == 0 and world_level >= LADDER[0].world_level else {}
	if active_tier == LADDER.size():
		return {}
	var target := active_tier + 1
	if target <= highest_paid:
		return _offer(target, "restore_tier")
	if world_level < LADDER[target - 1].world_level:
		return {}
	return _offer(target, "upgrade")

static func _offer(target: int, action: String) -> Dictionary:
	var entry := tier_data(target)
	entry["tower_tier"] = target
	entry["action"] = action
	return entry
