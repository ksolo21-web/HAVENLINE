extends RefCounted
## Pure preview only. Live ownership, debit and persistence belong to the
## caller. Never interpret an empty bill without checking the action.

const EQUIPMENT := ["cooker", "saw", "drill", "tower"]
const PERIMETER := ["gate-south", "gate-east", "fence-south-west", "fence-south-east", "fence-east-north", "fence-east-south", "fence-north", "fence-west"]
const QUOTE_KINDS := ["wood", "stone", "meat"]
const MAX_INPUT := 1000000

static func _result(action: String, bill: Dictionary = {}, reset_to_level_one := false) -> Dictionary:
	return {"action": action, "bill": bill.duplicate(), "reset_to_level_one": reset_to_level_one}

static func _valid_price(price: Dictionary) -> bool:
	if price.is_empty():
		return false
	for kind in price:
		if kind not in QUOTE_KINDS or not price[kind] is int or price[kind] <= 0 or price[kind] > MAX_INPUT:
			return false
	return true

static func quote(id: String, hp: int, max_hp: int, current_price: Dictionary, level_one_price: Dictionary) -> Dictionary:
	if max_hp <= 0 or max_hp > MAX_INPUT or hp < 0 or hp > max_hp:
		return _result("unavailable")
	if id not in EQUIPMENT and id not in PERIMETER:
		return _result("unavailable")
	var missing := max_hp - hp
	if missing == 0:
		return _result("none")
	if id in PERIMETER:
		return _result("repair", {"wood": ceili(missing / 4.0), "stone": ceili(missing / 12.0)})
	if hp == 0:
		if not _valid_price(level_one_price):
			return _result("unavailable")
		return _result("rebuy", level_one_price, true)
	if not _valid_price(current_price):
		return _result("unavailable")
	if missing * 10 <= max_hp:
		return _result("repair")
	var bill := {}
	var denominator := 100 * max_hp
	for kind: String in current_price:
		var numerator: int = 35 * current_price[kind] * missing
		@warning_ignore("integer_division")
		bill[kind] = (numerator + denominator - 1) / denominator
	return _result("repair", bill)
