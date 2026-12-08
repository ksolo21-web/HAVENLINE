extends RefCounted
## Spec §2a. The pilferer takes wood or stone from unreserved storehouse stock.
## Food, Gems and reserved stock are never candidates. L9–L10 only.

const COOLDOWN_S := 600.0
const LOST_M := 28.0
const FLEE_SCALE := 0.85
const FOIL_UNDER := 40
const CAP := 5
const KINDS := ["wood", "stone"]

static func unreserved(stock: int, reserved: int) -> int:
	return maxi(0, stock - maxi(0, reserved))

## Spec §2a storehouse multipliers. Tier 1 and 2 leave the amount unchanged.
static func house_multiplier(tier: int) -> float:
	match tier:
		3: return 0.6
		4: return 0.4
		5: return 0.25
		_: return 1.0

static func choose(level: int, wood: int, stone: int, reserved_wood: int, reserved_stone: int, cooldown_s: float, tier: int) -> Dictionary:
	var result := {"kind": "", "amount": 0, "foiled": true, "blocked": ""}
	if level < 9 or level > 10:
		result.blocked = "level"
		return result
	if cooldown_s > 0.0:
		result.blocked = "cooldown"
		return result
	var free_wood := unreserved(wood, reserved_wood)
	var free_stone := unreserved(stone, reserved_stone)
	if free_wood < FOIL_UNDER and free_stone < FOIL_UNDER:
		result.blocked = "under_40"
		return result
	var kind := "wood" if free_wood >= free_stone else "stone"
	var free := free_wood if kind == "wood" else free_stone
	var raw := mini(int(floor(float(free) * 0.03)), CAP)
	var amount := int(floor(float(raw) * house_multiplier(tier)))
	if amount <= 0:
		result.blocked = "zero"
		return result
	result.kind = kind
	result.amount = amount
	result.foiled = false
	return result
