extends RefCounted
## Display choices only. Store receipts and mission entitlements remain separate.
const Records = preload("res://campaign/records.gd")
const Store = preload("res://store/store_service.gd")
const TYPES := ["title","profile_badge","cosmetic","decor"]
const SLOTS := ["coat","axe","outfit","truck_paint","garage_paint","theme","decor","pennant","frame","emote","pet_cosmetic"]

static func items(inventory) -> Array:
	var choices := []
	var data: Dictionary = inventory.world_state
	var shop := Store.new()
	var saved := shop.restore(data.get(Store.KEY,{}))
	var selected = Records.view(inventory).get("look",{})
	if not selected is Dictionary: selected = {}
	var owned: Dictionary = data.get("missions",{}).get("local",{}).get("owned",{})
	var skus := {}
	for sku in shop.items:
		var item: Dictionary = shop.items[sku]
		if item.type not in SLOTS: continue
		skus[item.name] = sku
		if saved and shop.state.owned.has(sku):
			choices.append({"store":true,"id":sku,"slot":item.type,"name":item.name,
				"worn":shop.state.equipped.get(item.type)==sku,"art":sku})
	for kind in TYPES:
		var values: Array = owned.get(kind,[])
		for i in values.size():
			var title: String = values[i]
			var sku: String = skus.get(title,"")
			if saved and shop.state.owned.has(sku): continue
			var key := "%s/%d" % [kind,i]
			var slot: String = shop.items[sku].type if not sku.is_empty() else kind
			var active: bool = selected.get(slot) == key and not (saved and shop.state.equipped.has(slot))
			choices.append({"store":false,"id":key,"slot":slot,"name":title,"worn":active,"art":sku})
	return choices

static func toggle(inventory, id: String) -> bool:
	var data: Dictionary = inventory.world_state
	for choice in items(inventory):
		if choice.id != id: continue
		var shop := Store.new()
		if not shop.restore(data.get(Store.KEY,{})): return false
		if choice.store:
			if not shop.equip(id): return false
		else:
			shop.state.equipped.erase(choice.slot)
		# Preserve unknown store fields across rollbacks.
		if data.has(Store.KEY): data[Store.KEY].equipped = shop.state.equipped.duplicate()
		var journal := Records.edit(inventory)
		if not journal.get("look") is Dictionary: journal.look = {}
		journal.look.erase(choice.slot)
		if not choice.store and not choice.worn: journal.look[choice.slot] = id
		return true
	return false
