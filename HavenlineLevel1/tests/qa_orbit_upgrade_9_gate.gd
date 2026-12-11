extends SceneTree
## orbit_upgrade_9 stays closed through level 11 and opens at level 12.
const Registry = preload("res://levels/level_registry.gd")
const Inventory = preload("res://field_inventory.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func pay(book, id: String) -> bool:
	if not book.offer_open(id):
		return false
	for kind in book.remaining(id):
		for index in int(book.remaining(id)[kind]):
			var token := "gate-%s-%s-%d" % [id, kind, index]
			if not book.collect(token, kind) or not book.payment(id, kind, false):
				return false
	return book.complete(id)

func _initialize() -> void:
	for level in range(1, 12):
		check(not Registry.offer_available("orbit_upgrade_9", level), "orbit_upgrade_9 open at L%d" % level)
	check(not Registry.offer_available("orbit_upgrade_9", 8), "orbit_upgrade_9 opens at L8")
	for level in [12, 13, 27, 50]:
		check(Registry.offer_available("orbit_upgrade_9", level), "orbit_upgrade_9 missing at L%d" % level)
	check(not Registry.offer_available("orbit_upgrade_5", 3) and Registry.offer_available("orbit_upgrade_5", 4), "Five axes still open at L4")
	check(not Registry.offer_available("orbit_upgrade_7", 7) and Registry.offer_available("orbit_upgrade_7", 8), "Seven axes still open at L8")
	var book := Inventory.new()
	check(book.configure(Registry.campaign_offers()), "Campaign ledger configured")
	book.settlement.level = 8
	for id in ["center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat", "expansion_2", "orbit_upgrade", "orbit_upgrade_5", "orbit_upgrade_7"]:
		check(pay(book, id), id + " paid before the level 12 gate")
	book.collect("spare-stone", "stone")
	var carried: int = book.carried.stone
	var before: Dictionary = book.paid.orbit_upgrade_9.duplicate()
	check(not book.offer_open("orbit_upgrade_9") and not book.payment("orbit_upgrade_9", "stone", false), "orbit_upgrade_9 is not payable at L8")
	check(book.paid.orbit_upgrade_9 == before and book.carried.stone == carried, "L8 refusal spends nothing")
	book.settlement.level = 12
	check(book.offer_open("orbit_upgrade_9") and pay(book, "orbit_upgrade_9"), "orbit_upgrade_9 is payable at L12")
	print("ORBIT_UPGRADE_9_GATE failures=", failures)
	quit(1 if failures else 0)
