extends RefCounted
## Owned cosmetics for the fake store. Temporary sidecar until a later save
## hook. This does not touch SAVE_VERSION or the strict field profile.

const Catalog = preload("res://store/catalog.gd")
const FREE_LOOK := Catalog.FREE_LOOK_ID

var path := ""
var owned := {}
## Coat slot. look_18617 is the free default. Truck and garage are separate slots.
var equipped := FREE_LOOK
var truck_paint := ""
var garage_paint := ""
var test_signing_key := ""
var history: Array = []
var existed := false


func bind(save_path: String) -> void:
	path = save_path
	owned = {}
	equipped = FREE_LOOK
	truck_paint = ""
	garage_paint = ""
	test_signing_key = ""
	history = []
	existed = false
	if save_path.is_empty() or not FileAccess.file_exists(save_path):
		return
	var prefs := ConfigFile.new()
	if prefs.load(save_path) != OK:
		return
	existed = true
	var look := String(prefs.get_value("equipped", "look", FREE_LOOK))
	equipped = String(prefs.get_value("equipped", "coat", look))
	truck_paint = String(prefs.get_value("equipped", "truck_paint", ""))
	garage_paint = String(prefs.get_value("equipped", "garage_paint", ""))
	test_signing_key = String(prefs.get_value("billing", "test_signing_key", ""))
	if prefs.has_section("grants"):
		for id in prefs.get_section_keys("grants"):
			var product_id := String(id)
			var token := String(prefs.get_value("grants", product_id, ""))
			if token.is_empty():
				continue
			var row := {
				"product_id": product_id,
				"token": token,
				"signature": String(prefs.get_value("signatures", product_id, "")),
				"acknowledged": bool(prefs.get_value("acknowledged", product_id, false)),
			}
			owned[product_id] = row
			history.append(row.duplicate(true))
	if equipped != FREE_LOOK and not owned.has(equipped):
		equipped = FREE_LOOK
	if not truck_paint.is_empty() and not owned.has(truck_paint):
		truck_paint = ""
	if not garage_paint.is_empty() and not owned.has(garage_paint):
		garage_paint = ""


func save_file() -> bool:
	# Sidecar only. Never the inventory primary, its lock directory, or its stage file.
	if path.get_file() != "field-store.cfg" or path.contains("field-inventory-v1"):
		return false
	if path.is_empty():
		return false
	var parent := path.get_base_dir()
	if not parent.is_empty() and not DirAccess.dir_exists_absolute(parent):
		if DirAccess.make_dir_recursive_absolute(parent) != OK:
			return false
	var prefs := ConfigFile.new()
	prefs.load(path)
	for section in ["grants", "signatures", "acknowledged"]:
		if not prefs.has_section(section):
			continue
		for key in prefs.get_section_keys(section):
			prefs.erase_section_key(section, key)
	for id in owned:
		prefs.set_value("grants", String(id), String(owned[id].token))
		prefs.set_value("signatures", String(id), String(owned[id].signature))
		prefs.set_value("acknowledged", String(id), owned[id].acknowledged == true)
	prefs.set_value("equipped", "look", equipped)
	prefs.set_value("equipped", "coat", equipped)
	prefs.set_value("equipped", "truck_paint", truck_paint)
	prefs.set_value("equipped", "garage_paint", garage_paint)
	prefs.set_value("billing", "test_signing_key", test_signing_key)
	return prefs.save(path) == OK


func grant(product_id: String, token: String, signature: String) -> void:
	if owned.has(product_id):
		return
	owned[product_id] = {
		"product_id": product_id,
		"token": token,
		"signature": signature,
		"acknowledged": false,
	}


func mark_acknowledged(product_id: String) -> void:
	if owned.has(product_id):
		owned[product_id]["acknowledged"] = true


func apply_owned(records: Array) -> Array:
	var keep := {}
	var removed: Array = []
	for row in records:
		if not row is Dictionary:
			continue
		var id := String(row.get("product_id", ""))
		if id.is_empty():
			continue
		keep[id] = true
		owned[id] = {
			"product_id": id,
			"token": String(row.get("token", "")),
			"signature": String(row.get("signature", "")),
			"acknowledged": row.get("acknowledged", false) == true,
		}
	var drop: Array = []
	for id in owned:
		if not keep.has(String(id)):
			drop.append(String(id))
	for id in drop:
		owned.erase(id)
		removed.append(id)
		_clear_slot(String(id))
	history.clear()
	for id in owned:
		history.append(owned[id].duplicate(true))
	return removed


func owns(product_id: String) -> bool:
	return owned.has(product_id)


func _clear_slot(product_id: String) -> void:
	if equipped == product_id:
		equipped = FREE_LOOK
	if truck_paint == product_id:
		truck_paint = ""
	if garage_paint == product_id:
		garage_paint = ""
