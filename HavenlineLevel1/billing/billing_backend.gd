extends RefCounted
## Play Billing shaped interface. This build ships only the fake adapter.
## A real Play backend can replace it later. Nothing here talks to Play.

signal purchase_updated(result: Dictionary)
signal products_ready(products: Array)


func query_product_details(_ids: PackedStringArray) -> Array:
	return []


func launch_purchase(product_id: String) -> Dictionary:
	return {
		"state": "ERROR",
		"product_id": product_id,
		"token": "",
		"signature": "",
		"detail": "no billing backend",
	}


func acknowledge(_token: String) -> bool:
	return false


func query_owned() -> Array:
	return []
