extends "res://billing/billing_backend.gd"
## Release billing stand-in. Google Play Billing stays on hold until Kaleb
## publishes, so this class never contacts Play, never loads a plugin, and
## never grants a purchase. A release build selects it instead of the fake adapter.


func grants_purchases() -> bool:
	return false


func query_product_details(_ids: PackedStringArray) -> Array:
	products_ready.emit([])
	return []


func launch_purchase(product_id: String) -> Dictionary:
	var result := {
		"state": "UNAVAILABLE",
		"product_id": product_id,
		"token": "",
		"signature": "",
		"acknowledged": false,
		"detail": "billing unavailable",
	}
	purchase_updated.emit(result)
	return result


func acknowledge(_token: String) -> bool:
	return false


func query_owned() -> Array:
	return []
