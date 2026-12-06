extends RefCounted
## Isolated lab only. The constructor oracle stands in for C's reviewed receipt
## adapter; this object is not capable of authenticating or paying a live receipt.
## Neither a UI level, a boolean "verified" nor matching price implies ownership.

enum Result { ACCEPTED, REPLAY, HELD }

var _oracle: Dictionary
var _seen: Dictionary = {}
var _scope_receipt: Dictionary = {}
var _last_revision := 0


func _init(fixture_accepted_events: Dictionary) -> void:
	_oracle = fixture_accepted_events.duplicate(true)


func _scope(world_id: String, local_level: int, item_id: String) -> String:
	return "%s/%d/%s" % [world_id, local_level, item_id]


func _owned(local_level: int, item_id: String) -> bool:
	return _scope_receipt.has(_scope("world_01", local_level, item_id))


func _prerequisites_met(level: int, item_id: String) -> bool:
	match [level, item_id]:
		[21, "storehouse_upgrade"]:
			return _owned(21, "storehouse_upgrade_step1")
		[23, "caravan_post_step2"]:
			return _owned(23, "caravan_post_step1")
		[23, "caravan_post"]:
			return _owned(23, "caravan_post_step2")
		[27, "snow_truck"]:
			return _owned(27, "snow_garage")
		[46, "contract_board_step2"]:
			return _owned(46, "contract_board_step1")
		[46, "contract_board"]:
			return _owned(46, "contract_board_step2")
		_:
			return true


func observe(event: Dictionary) -> Result:
	if event.size() != 6 or not event.get("receipt_id") is String or event.receipt_id.is_empty() 			or not event.get("world_id") is String or event.world_id != "world_01" 			or not event.get("local_level") is int or event.local_level < 1 or event.local_level > 50 			or not event.get("item_id") is String or event.item_id.is_empty() or "/" in event.item_id 			or not event.get("status") is String or event.status != "paid" 			or not event.get("revision") is int or event.revision < 1:
		return Result.HELD
	# Oracle compares exact receipt content, not just the asserted status or ID.
	var approved: Variant = _oracle.get(event.receipt_id)
	if not approved is Dictionary or approved != event:
		return Result.HELD
	var scope := _scope(event.world_id, event.local_level, event.item_id)
	if _seen.has(event.receipt_id):
		return Result.REPLAY
	if event.revision <= _last_revision or _scope_receipt.has(scope) 			or not _prerequisites_met(event.local_level, event.item_id):
		return Result.HELD
	_seen[event.receipt_id] = true
	_scope_receipt[scope] = event.receipt_id
	_last_revision = event.revision
	return Result.ACCEPTED


func fixture_grants() -> Dictionary:
	var recruit_count := 0
	for level in [6, 14, 22, 30, 38]:
		recruit_count += 1 if _owned(level, "survivor_recruit") else 0
	return {
		"offline_vault": _owned(21, "storehouse_upgrade"),
		"left_receiving_port": _owned(15, "storehouse_addon_b"),
		"caravan_orders": _owned(23, "caravan_post"),
		"staging": _owned(45, "storehouse_addon_e"),
		"contract_orders": _owned(46, "contract_board"),
		"new_truck": _owned(27, "snow_truck"),
		"extra_survivors": recruit_count,
		"native_rescue": _owned(1, "survivor_plot"),
	}


func fixture_survivor_slots() -> Array[String]:
	# These are scoped purchase identities, not live actor IDs or spend authority.
	# A replacement event cannot add a roster slot through this projection.
	var slots: Array[String] = []
	if _owned(1, "survivor_plot"):
		slots.append(_scope("world_01", 1, "survivor_plot"))
	for level in [6, 14, 22, 30, 38]:
		if _owned(level, "survivor_recruit"):
			slots.append(_scope("world_01", level, "survivor_recruit"))
	return slots
