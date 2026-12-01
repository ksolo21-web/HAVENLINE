extends "res://billing/billing_backend.gd"
## Scripted billing stand-in. Prices, purchases, restores, and refunds stay
## in this process. There is no Play call, no network call, and no plugin.

const Verifier = preload("res://billing/receipt_verifier.gd")

var secret := ""
var next_outcome := "PURCHASED"
var empty_catalog := false
var prices := {}
var names := {}
var owned := {}
var pending := {}
var ack_counts := {}
var serial := 0


func _init() -> void:
	secret = _fresh_secret()


func bind_catalog(items: Array) -> void:
	prices.clear()
	names.clear()
	for item in items:
		if not item is Dictionary:
			continue
		var id := String(item.get("id", ""))
		if id.is_empty():
			continue
		prices[id] = String(item.get("price_usd", ""))
		names[id] = String(item.get("name", id))


func signing_secret() -> String:
	return secret


func grants_purchases() -> bool:
	return true


func use_secret(value: String) -> void:
	if not value.is_empty():
		secret = value


func set_empty_catalog(enabled: bool) -> void:
	empty_catalog = enabled


func query_product_details(ids: PackedStringArray) -> Array:
	var products: Array = []
	if not empty_catalog:
		for id in ids:
			if not prices.has(id):
				continue
			products.append({
				"product_id": id,
				"title": String(names.get(id, id)),
				"price_usd": String(prices[id]),
				"price": "$" + String(prices[id]),
				"type": "non_consumable",
			})
	products_ready.emit(products)
	return products


func launch_purchase(product_id: String) -> Dictionary:
	if empty_catalog:
		return _finish("EMPTY_CATALOG", product_id, "", "", "empty catalog")
	if not prices.has(product_id):
		return _finish("UNKNOWN_ID", product_id, "", "", "unknown product")
	if owned.has(product_id) and next_outcome == "PURCHASED":
		var again: Dictionary = owned[product_id].duplicate(true)
		again["state"] = "PURCHASED"
		again["detail"] = "already owned"
		purchase_updated.emit(again)
		return again
	match next_outcome:
		"PENDING":
			var token := _token(product_id)
			pending[product_id] = token
			return _finish("PENDING", product_id, token, "", "pending")
		"CANCELLED":
			pending.erase(product_id)
			return _finish("CANCELLED", product_id, "", "", "cancelled")
		"ERROR":
			return _finish("ERROR", product_id, "", "", "error")
		"BAD_SIGNATURE":
			var bad_token := _token(product_id)
			return _finish("PURCHASED", product_id, bad_token, "bad-signature", "bad signature")
		"WRONG_PRODUCT":
			var wrong_token := _token(product_id)
			var wrong_signature := Verifier.signature_for(secret, "cos_wrong_product", wrong_token)
			return _finish("PURCHASED", product_id, wrong_token, wrong_signature, "wrong product")
		_:
			var bought_token := _token(product_id)
			var signature := Verifier.signature_for(secret, product_id, bought_token)
			pending.erase(product_id)
			var record := {
				"state": "PURCHASED",
				"product_id": product_id,
				"token": bought_token,
				"signature": signature,
				"acknowledged": false,
				"detail": "purchased",
			}
			owned[product_id] = record.duplicate(true)
			purchase_updated.emit(record)
			return record


func complete_pending(product_id: String) -> Dictionary:
	if not pending.has(product_id):
		return _finish("ERROR", product_id, "", "", "nothing pending")
	pending.erase(product_id)
	var saved := next_outcome
	next_outcome = "PURCHASED"
	var result := launch_purchase(product_id)
	next_outcome = saved
	return result


func acknowledge(token: String) -> bool:
	var product_id := _id_for_token(token)
	if product_id.is_empty():
		return false
	if int(ack_counts.get(token, 0)) >= 1:
		return true
	ack_counts[token] = 1
	owned[product_id]["acknowledged"] = true
	return true


func acknowledge_count(token: String) -> int:
	return int(ack_counts.get(token, 0))


func token_for(product_id: String) -> String:
	if not owned.has(product_id):
		return ""
	return String(owned[product_id].get("token", ""))


func query_owned() -> Array:
	return export_rows()


func export_rows() -> Array:
	var rows: Array = []
	for id in owned:
		rows.append(owned[id].duplicate(true))
	return rows


func import_rows(rows: Array) -> void:
	owned.clear()
	ack_counts.clear()
	pending.clear()
	for row in rows:
		if not row is Dictionary:
			continue
		var id := String(row.get("product_id", ""))
		var token := String(row.get("token", ""))
		if id.is_empty() or token.is_empty():
			continue
		owned[id] = {
			"product_id": id,
			"token": token,
			"signature": String(row.get("signature", "")),
			"acknowledged": row.get("acknowledged", false) == true,
			"state": "PURCHASED",
			"detail": "restored",
		}
		if owned[id].acknowledged:
			ack_counts[token] = 1


func revoke(product_id: String) -> void:
	owned.erase(product_id)
	pending.erase(product_id)


func _finish(state: String, product_id: String, token: String, signature: String, detail: String) -> Dictionary:
	var result := {
		"state": state,
		"product_id": product_id,
		"token": token,
		"signature": signature,
		"acknowledged": false,
		"detail": detail,
	}
	purchase_updated.emit(result)
	return result


func _token(product_id: String) -> String:
	serial += 1
	return "fake.%s.%d.%d" % [product_id, Time.get_ticks_usec(), serial]


func _id_for_token(token: String) -> String:
	for id in owned:
		if String(owned[id].get("token", "")) == token:
			return String(id)
	return ""


func _fresh_secret() -> String:
	var crypto := Crypto.new()
	var bytes := crypto.generate_random_bytes(32)
	if bytes.size() == 32:
		return bytes.hex_encode()
	return "runtime-%d-%d" % [Time.get_ticks_usec(), randi()]
