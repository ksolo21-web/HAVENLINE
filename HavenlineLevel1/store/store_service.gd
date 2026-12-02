extends RefCounted
## Purchase, restore, and refund-revert for the fake store.
## Grants are written only after a verified PURCHASED result.

const CatalogScript = preload("res://store/catalog.gd")
const Entitlements = preload("res://store/entitlements.gd")
const FakeBilling = preload("res://billing/fake_billing.gd")
const PlayStub = preload("res://billing/play_billing_stub.gd")
const Verifier = preload("res://billing/receipt_verifier.gd")
const FREE_LOOK := CatalogScript.FREE_LOOK_ID
## Explicit opt-in for a non-debug binary. Release export presets must not set this.
const DEBUG_FEATURE := "havenline_debug_billing"

var catalog := CatalogScript.new()
var entitlements := Entitlements.new()
var verifier := Verifier.new()
var billing = null
var pending := {}
var path := ""
var catalog_ok := false
var allow_fake := false


static func fake_billing_allowed(debug_build: Variant = null, feature_on: Variant = null) -> bool:
	var debug := OS.is_debug_build() if debug_build == null else bool(debug_build)
	var feature := OS.has_feature(DEBUG_FEATURE) if feature_on == null else bool(feature_on)
	return debug or feature


func boot(save_path: String, allow_fake_override: Variant = null) -> void:
	path = save_path
	allow_fake = fake_billing_allowed() if allow_fake_override == null else bool(allow_fake_override)
	catalog_ok = catalog.load_file()
	billing = _make_billing()
	pending.clear()
	if not billing_open():
		# Release sessions do not grant and do not rewrite field-store.cfg.
		entitlements.bind(save_path)
		entitlements.owned.clear()
		entitlements.equipped = FREE_LOOK
		entitlements.truck_paint = ""
		entitlements.garage_paint = ""
		entitlements.history.clear()
		return
	if catalog_ok and billing.has_method("bind_catalog"):
		billing.bind_catalog(catalog.items)
	entitlements.bind(save_path)
	if entitlements.existed and billing.has_method("use_secret"):
		billing.use_secret(entitlements.test_signing_key)
		billing.import_rows(entitlements.history)
	verifier.secret = String(billing.signing_secret()) if billing.has_method("signing_secret") else ""
	# Read the sidecar into memory. A boot must not write it: the inventory
	# publish lock can be in the same profile directory during _ready.
	if entitlements.existed:
		_reconcile(false)
	_adopt_slots()


func listed_products() -> Array:
	if not catalog_ok or billing == null or not billing.has_method("query_product_details"):
		return []
	var ids := PackedStringArray()
	for item in catalog.items:
		ids.append(String(item.id))
	var details: Array = billing.query_product_details(ids)
	var by_id := {}
	for row in details:
		if row is Dictionary:
			by_id[String(row.get("product_id", ""))] = row
	var listed: Array = []
	for item in catalog.items:
		if not by_id.has(item.id):
			continue
		var detail: Dictionary = by_id[item.id]
		if String(detail.get("price_usd", "")) != String(item.price_usd):
			continue
		var copy: Dictionary = item.duplicate(true)
		copy["price_label"] = String(detail.get("price", ""))
		listed.append(copy)
	return listed


func billing_open() -> bool:
	return billing != null and billing.has_method("grants_purchases") and billing.grants_purchases()


func shelf() -> Array:
	if billing_open():
		return listed_products()
	if not catalog_ok:
		return []
	var shown: Array = []
	for item in catalog.items:
		var copy: Dictionary = item.duplicate(true)
		copy["price_label"] = "$" + String(item.price_usd)
		copy["unavailable"] = true
		shown.append(copy)
	return shown


func owns(product_id: String) -> bool:
	return entitlements.owns(product_id)


func equipped() -> String:
	return entitlements.equipped


func truck_paint() -> String:
	return entitlements.truck_paint


func garage_paint() -> String:
	return entitlements.garage_paint


func wearing(product_id: String) -> bool:
	var item := catalog.get_item(product_id)
	if item.is_empty():
		return false
	match String(item.kind):
		"coat":
			return entitlements.equipped == product_id
		"truck_paint":
			return entitlements.truck_paint == product_id
		"garage_paint":
			return entitlements.garage_paint == product_id
	return false


func unequip(product_id: String) -> bool:
	if not wearing(product_id):
		return false
	match String(catalog.get_item(product_id).kind):
		"coat":
			entitlements.equipped = FREE_LOOK
		"truck_paint":
			entitlements.truck_paint = ""
		"garage_paint":
			entitlements.garage_paint = ""
		_:
			return false
	return _persist()


func purchase(product_id: String) -> Dictionary:
	if not billing_open():
		return _result("UNAVAILABLE", product_id, false, "billing unavailable")
	return _accept(product_id, billing.launch_purchase(product_id))


func settle_pending(product_id: String) -> Dictionary:
	if not billing_open() or not billing.has_method("complete_pending"):
		return _result("UNAVAILABLE" if not billing_open() else "ERROR", product_id, false, "billing unavailable")
	return _accept(product_id, billing.complete_pending(product_id))


func restore() -> Dictionary:
	if not billing_open():
		return {"state": "UNAVAILABLE", "owned": [], "removed": [], "equipped": FREE_LOOK, "saved": false}
	return _reconcile(true)


func _reconcile(write_file: bool) -> Dictionary:
	var accepted: Array = []
	for row in billing.query_owned():
		if not row is Dictionary:
			continue
		var id := String(row.get("product_id", ""))
		if not catalog.has_id(id):
			continue
		if not verifier.verify(id, String(row.get("token", "")), String(row.get("signature", ""))):
			continue
		accepted.append(row)
	var removed: Array = entitlements.apply_owned(accepted)
	for id in removed:
		pending.erase(id)
	var saved := true
	if write_file:
		saved = _persist()
	return {
		"state": "RESTORED" if saved else "ERROR",
		"owned": entitlements.owned.keys(),
		"removed": removed,
		"equipped": entitlements.equipped,
		"saved": saved,
	}


func refund(product_id: String) -> Dictionary:
	if billing.has_method("revoke"):
		billing.revoke(product_id)
	pending.erase(product_id)
	return restore()


func select_look(look_id: String) -> bool:
	if look_id == FREE_LOOK:
		entitlements.equipped = FREE_LOOK
		return _persist()
	if not catalog.has_id(look_id) or not entitlements.owns(look_id):
		return false
	match String(catalog.get_item(look_id).get("kind", "")):
		"coat":
			entitlements.equipped = look_id
		"truck_paint":
			entitlements.truck_paint = look_id
		"garage_paint":
			entitlements.garage_paint = look_id
		_:
			return false
	return _persist()


func _adopt_slots() -> void:
	# Older sidecars stored every cosmetic in equipped/look. Move paints into their slots.
	if not catalog_ok:
		return
	var look := entitlements.equipped
	if look != FREE_LOOK and catalog.has_id(look):
		var kind := String(catalog.get_item(look).get("kind", ""))
		if kind == "truck_paint":
			entitlements.truck_paint = look
			entitlements.equipped = FREE_LOOK
		elif kind == "garage_paint":
			entitlements.garage_paint = look
			entitlements.equipped = FREE_LOOK
	if entitlements.equipped != FREE_LOOK and not entitlements.owns(entitlements.equipped):
		entitlements.equipped = FREE_LOOK
	if not entitlements.truck_paint.is_empty() and not entitlements.owns(entitlements.truck_paint):
		entitlements.truck_paint = ""
	if not entitlements.garage_paint.is_empty() and not entitlements.owns(entitlements.garage_paint):
		entitlements.garage_paint = ""


func _accept(product_id: String, launched: Dictionary) -> Dictionary:
	var state := String(launched.get("state", "ERROR"))
	if state == "PENDING":
		pending[product_id] = true
		return _result(state, product_id, false, "pending")
	pending.erase(product_id)
	if state != "PURCHASED":
		return _result(state, product_id, false, String(launched.get("detail", state)))
	var token := String(launched.get("token", ""))
	var signature := String(launched.get("signature", ""))
	if not catalog.has_id(product_id) or not verifier.verify(product_id, token, signature):
		if billing.has_method("revoke"):
			billing.revoke(product_id)
		return _result("REJECTED", product_id, false, "not verified")
	var fresh := not entitlements.owns(product_id)
	entitlements.grant(product_id, token, signature)
	if fresh:
		if not billing.has_method("acknowledge") or not billing.acknowledge(token):
			entitlements.owned.erase(product_id)
			if billing.has_method("revoke"):
				billing.revoke(product_id)
			return _result("ERROR", product_id, false, "acknowledge failed")
		entitlements.mark_acknowledged(product_id)
	if not _persist():
		if fresh:
			entitlements.owned.erase(product_id)
			if billing.has_method("revoke"):
				billing.revoke(product_id)
		return _result("ERROR", product_id, false, "save failed")
	return _result("PURCHASED", product_id, true, "purchased")


func _persist() -> bool:
	if billing.has_method("signing_secret"):
		entitlements.test_signing_key = String(billing.signing_secret())
	if billing.has_method("export_rows"):
		entitlements.history = billing.export_rows()
	return entitlements.save_file()


func _result(state: String, product_id: String, granted: bool, detail: String) -> Dictionary:
	return {
		"state": state,
		"product_id": product_id,
		"granted": granted,
		"detail": detail,
		"equipped": entitlements.equipped,
	}


func _make_billing():
	if not allow_fake:
		return PlayStub.new()
	var args := OS.get_cmdline_user_args()
	for arg in args:
		var text := String(arg)
		if not text.begins_with("--fake-billing="):
			continue
		var loaded: Variant = load(text.trim_prefix("--fake-billing="))
		if loaded is Script:
			var made: Variant = loaded.new()
			if made != null and made.has_method("launch_purchase") and made.has_method("query_owned") and made.has_method("grants_purchases") and made.grants_purchases():
				return made
	return FakeBilling.new()
