extends RefCounted
## Constructed only after schema validation. Shared lookups are recursively read-only.
const RECRUIT_ID := "survivor_recruit"
var _data: Dictionary
var _rows := {}
var _offers := {}
var _prerequisites := {}
var _titles := {}
var _anchors := {}
var _unlock_levels := {}
var _axe_costs := {}

func _init(data: Dictionary) -> void:
	_data = data
	var by_id := _rows
	for offer in data.offers:
		by_id[offer.id] = offer
		_offers[offer.id] = _integer_bill(offer.bill)
		_unlock_levels[offer.id] = int(offer.unlock_level)
	var legacy: Dictionary = data.get("legacy_progression", {})
	for id in legacy.get("prerequisite_order", by_id.keys()):
		_prerequisites[id] = by_id[id].prerequisites
	for id in legacy.get("title_order", by_id.keys()):
		_titles[id] = by_id[id].title
	for id in data.pad_anchors:
		var pair: Array = data.pad_anchors[id]
		_anchors[id] = Vector2(pair[0], pair[1])
	for id in legacy.get("axe_ladder", []):
		_axe_costs[id] = _offers[id]
	if legacy.has("old_offers"):
		for id in legacy.old_offers:
			legacy.old_offers[id] = _integer_bill(legacy.old_offers[id])
	for index in data.order_sizes_frozen.size():
		data.order_sizes_frozen[index] = int(data.order_sizes_frozen[index])
	for container in [_data, _rows, _offers, _prerequisites, _titles, _anchors, _unlock_levels, _axe_costs]:
		_freeze(container)

static func _integer_bill(source: Dictionary) -> Dictionary:
	var bill := {}
	for kind in source: bill[kind] = int(source[kind])
	return bill

static func _freeze(value: Variant) -> void:
	if value is Dictionary:
		if value.is_read_only(): return
		for child in value.values(): _freeze(child)
		value.make_read_only()
	elif value is Array:
		if value.is_read_only(): return
		for child in value: _freeze(child)
		value.make_read_only()

func ordinal() -> int: return int(_data.campaign_ordinal)

func purchase_key(id: String) -> String:
	if id == RECRUIT_ID:
		return "%s/%d/%s" % [_data.world_id, int(_data.local_level), id]
	return id

func offers() -> Dictionary: return _offers
func prerequisites() -> Dictionary: return _prerequisites
func titles() -> Dictionary: return _titles
func pad_anchors() -> Dictionary: return _anchors
func unlock_level(id: String) -> int: return _unlock_levels[id]
func start_state() -> Dictionary: return _data.start_state
func end_state() -> Dictionary: return _data.end_state
func exit_conditions() -> Dictionary: return _data.exit_requires
func customer_demands() -> int: return int(_data.customer_demands)
func order_sizes_frozen() -> Array: return _data.order_sizes_frozen
func raid() -> Dictionary: return _data.raid
func minutes() -> Dictionary: return _data.minutes
func legacy_progression() -> Dictionary: return _data.legacy_progression
func axe_ladder_costs() -> Dictionary: return _axe_costs

func offer_definition(id: String) -> Dictionary: return _rows.get(id, {})
func demand_arrival_s() -> float: return float(_data.demand_arrival_s)
