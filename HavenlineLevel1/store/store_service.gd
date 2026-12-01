extends RefCounted
## Purchase, restore, and refund-revert for the fake store.
## Grants are written only after a verified PURCHASED result.

const CatalogScript = preload("res://store/catalog.gd")
const Entitlements = preload("res://store/entitlements.gd")
const FakeBilling = preload("res://billing/fake_billing.gd")
const Verifier = preload("res://billing/receipt_verifier.gd")
const FREE_LOOK := CatalogScript.FREE_LOOK_ID

var catalog := CatalogScript.new()
var entitlements := Entitlements.new()
var verifier := Verifier.new()
var billing = FakeBilling.new()
var pending := {}
var path := ""
var catalog_ok := false


func boot(save_path: String) -> void:
	path = save_path
	catalog_ok = catalog.load_file()
	billing = _make_billing()
	pending.clear()
	if catalog_ok and billing.has_method("bind_catalog"):
		billing.bind_catalog(catalog.items)
	entitlements.bind(save_path)
	if entitlements.existed and billing.has_method("use_secret"):
		billing.use_secret(entitlements.test_signing_key)
		billing.import_rows(entitlements.history)
	verifier.secret = String(billing.signing_secret()) if billing.has_method("signing_secret") else ""
	if entitlements.existed:
		restore()


func listed_products() -> Array:
	if not catalog_ok:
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


func owns(product_id: String) -> bool:
	return entitlements.owns(product_id)


func equipped() -> String:
	return entitlements.equipped


func purchase(product_id: String) -> Dictionary:
	return _accept(product_id, billing.launch_purchase(product_id))


func settle_pending(product_id: String) -> Dictionary:
	if not billing.has_method("complete_pending"):
		return _result("ERROR", product_id, false, "pending not supported")
	return _accept(product_id, billing.complete_pending(product_id))


func restore() -> Dictionary:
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
	var saved := _persist()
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
	if look_id != FREE_LOOK and not entitlements.owns(look_id):
		return false
	entitlements.equipped = look_id
	return _persist()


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
	var args := OS.get_cmdline_user_args()
	for arg in args:
		var text := String(arg)
		if not text.begins_with("--fake-billing="):
			continue
		var loaded: Variant = load(text.trim_prefix("--fake-billing="))
		if loaded is Script:
			var made: Variant = loaded.new()
			if made != null and made.has_method("launch_purchase") and made.has_method("query_owned"):
				return made
	return FakeBilling.new()
