extends RefCounted
## Launch cosmetic catalog. Unknown ids are dropped. A malformed or incomplete
## list fails closed and sells nothing.

const PATH := "res://data/store/catalog_w1.json"
const BANNER := "TEST STORE: fake billing, no real charge"
const FREE_LOOK_ID := "look_18617"
const FREE_LOOK_NAME := "Character 1 18617"
const ORDER := [
	"cos_c1_coat_ember",
	"cos_c1_coat_spruce",
	"cos_truck_paint_aurora",
	"cos_garage_paint_aurora",
]
## Real coat mask. White is cloth. Black is everything else. Linear, lossless.
const COAT_MASK_PATH := "res://data/store/coat_mask.png"
const EXPECTED := {
	"cos_c1_coat_ember": {"name": "Ember coat", "kind": "coat", "price_usd": "1.99", "tint": "#e44818", "shell": "#e44818", "accent": "#ffc04a", "coat_mask": COAT_MASK_PATH},
	"cos_c1_coat_spruce": {"name": "Spruce coat", "kind": "coat", "price_usd": "1.99", "tint": "#0f6e38", "shell": "#0f6e38", "accent": "#e7c56a", "coat_mask": COAT_MASK_PATH, "value_scale": 0.326, "value_max": 0.28},
	"cos_truck_paint_aurora": {"name": "Aurora truck paint", "kind": "truck_paint", "price_usd": "2.99", "tint": "#3c7f8c"},
	"cos_garage_paint_aurora": {"name": "Aurora garage paint", "kind": "garage_paint", "price_usd": "0.99", "tint": "#5b4d86"},
}

var banner := BANNER
var items: Array = []


func load_file(path: String = PATH) -> bool:
	if not FileAccess.file_exists(path):
		items.clear()
		return false
	return load_data(JSON.parse_string(FileAccess.get_file_as_string(path)))


func load_data(parsed: Variant) -> bool:
	items.clear()
	if not parsed is Dictionary:
		return false
	if String(parsed.get("banner", "")) != BANNER:
		return false
	var raw: Variant = parsed.get("items", [])
	if not raw is Array:
		return false
	var accepted := {}
	for entry in raw:
		var item := _accept(entry)
		if item.is_empty() or accepted.has(item.id):
			continue
		accepted[item.id] = item
	if accepted.size() != ORDER.size():
		return false
	for id in ORDER:
		if not accepted.has(id):
			return false
		items.append(accepted[id])
	banner = BANNER
	return true


func has_id(product_id: String) -> bool:
	for item in items:
		if item.id == product_id:
			return true
	return false


func get_item(product_id: String) -> Dictionary:
	for item in items:
		if item.id == product_id:
			return item
	return {}


func _accept(entry: Variant) -> Dictionary:
	if not entry is Dictionary:
		return {}
	var id := String(entry.get("id", ""))
	if not EXPECTED.has(id):
		return {}
	var spec: Dictionary = EXPECTED[id]
	if String(entry.get("name", "")) != String(spec.name):
		return {}
	if String(entry.get("kind", "")) != String(spec.kind):
		return {}
	if String(entry.get("price_usd", "")) != String(spec.price_usd):
		return {}
	if entry.get("cosmetic_only") != true or entry.get("non_consumable") != true:
		return {}
	if entry.get("placeholder") != true:
		return {}
	if entry.get("gameplay_effect", false) == true:
		return {}
	var row := {
		"id": id,
		"name": String(spec.name),
		"kind": String(spec.kind),
		"price_usd": String(spec.price_usd),
		"tint": String(spec.tint),
		"placeholder": true,
		"cosmetic_only": true,
		"non_consumable": true,
	}
	if String(spec.kind) == "coat":
		if String(entry.get("coat_mask", "")) != String(spec.coat_mask):
			return {}
		if entry.get("coat_mask_placeholder") != false:
			return {}
		if not String(spec.coat_mask).begins_with("res://") or String(spec.coat_mask).ends_with(".glb"):
			return {}
		if String(entry.get("shell", "")) != String(spec.shell) or String(entry.get("accent", "")) != String(spec.accent):
			return {}
		row["coat_mask"] = String(spec.coat_mask)
		row["coat_mask_placeholder"] = false
		row["shell"] = String(spec.shell)
		row["accent"] = String(spec.accent)
		row["tint"] = String(spec.shell)
		if not _same_optional_number(entry, spec, "value_scale", row):
			return {}
		if not _same_optional_number(entry, spec, "value_min", row):
			return {}
		if not _same_optional_number(entry, spec, "value_max", row):
			return {}
	return row


func _same_optional_number(entry: Dictionary, spec: Dictionary, key: String, row: Dictionary) -> bool:
	if not spec.has(key):
		return true
	if not entry.has(key) or not is_equal_approx(float(entry[key]), float(spec[key])):
		return false
	row[key] = float(spec[key])
	return true
