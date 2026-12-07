extends RefCounted
## Public Gem offer IDs and the existing physical purchase receipts they fulfill.
const PATH := "res://levels/data/w1_class_b_plots.json"
static var _by_id: Dictionary
static var _by_receipt: Dictionary
static var _by_level: Dictionary
static var _loaded := false

static func _load() -> void:
	if _loaded: return
	_loaded = true
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not raw is Dictionary: return
	for entry: Dictionary in raw.offers:
		entry.make_read_only()
		_by_id[entry.offer_id] = entry
		_by_receipt[entry.receipt_id] = entry
		var offers: Array = _by_level.get_or_add(int(entry.level), [])
		offers.append(entry)

static func by_id(offer_id: String) -> Dictionary:
	_load()
	return _by_id.get(offer_id, {})

static func by_receipt(receipt_id: String) -> Dictionary:
	_load()
	return _by_receipt.get(receipt_id, {})

static func at_level(level: int) -> Array:
	_load()
	return _by_level.get(level, [])

static func title(offer_id: String) -> String:
	return offer_id.capitalize()
