extends SceneTree
const Guard := preload("res://t11/replacement_guard.gd")
var passed := 0
var failed := 0

func _initialize() -> void:
	var bill := {"wood": 12, "stone": 8}
	var stock := {"wood": 24, "stone": 16}
	var first := Guard.offer("cooker", 1, 0, bill)
	var frozen := first.duplicate(true)
	var ready := Guard.prepare(first, "cooker", 1, 0, bill, stock, 0)
	check(ready == {"status": "ready", "site": "cooker", "destruction_epoch": 1, "bill": bill, "target_tier": 1}, "first candidate")
	check(first == frozen and stock == {"wood": 24, "stone": 16}, "side effect free")
	check(Guard.prepare(first, "cooker", 1, 0, bill, stock, 0) == ready, "no commit means same offer remains usable")
	check(Guard.prepare(first, "cooker", 1, 40, bill, stock, 1).status == "unavailable", "after successful rebuild")
	check(Guard.prepare(first, "cooker", 1, 0, bill, stock, 1).status == "unavailable", "spent epoch cannot be used even with zero HP")
	check(Guard.prepare(first, "cooker", 2, 0, bill, stock, 1).status == "stale", "late first confirm during second wreck")
	var second := Guard.offer("cooker", 2, 0, bill)
	check(first != second, "same price and site still produce different intents")
	check(Guard.prepare(second, "cooker", 2, 0, bill, {"wood": 12, "stone": 7}, 1).status == "short", "shortage")
	check(Guard.prepare(second, "cooker", 2, 0, bill, {"wood": 12, "stone": 8}, 1).status == "ready", "second replacement using exact stock")
	check(Guard.prepare(second, "cooker", 2, 0, bill, stock, 2).status == "unavailable", "second replay")
	check(Guard.prepare(second, "cooker", 2, 0, bill, stock, 3).status == "unavailable", "invalid epoch regression")
	check(Guard.prepare(second, "cooker", 2, 0, bill, stock, -1).status == "unavailable", "invalid receipt")
	check(Guard.prepare(second, "cooker", 2, 0, {"wood": 11, "stone": 8}, stock, 1).status == "stale", "changed price")
	check(Guard.prepare(second, "saw", 2, 0, bill, stock, 1).status == "stale", "wrong site")
	check(Guard.prepare(second, "cooker", 2, 0, bill, {"wood": 99}, 1).status == "short", "no material substitution")
	check(Guard.prepare(second, "cooker", 2, 0, bill, {"wood": 24.5, "stone": 16}, 1).status == "unavailable", "invalid stock")
	check(Guard.offer("gate-south", 1, 0, bill).is_empty(), "gate stays repair only")
	check(Guard.offer("furnace", 1, 0, bill).is_empty(), "furnace loss policy not invented")
	check(Guard.offer("cooker", 1, 1, bill).is_empty(), "living equipment stays repair only")
	check(Guard.offer("cooker", 0, 0, bill).is_empty(), "unbound epoch")
	check(Guard.offer("cooker", 1, 0, {"meat": 1}).is_empty(), "unsupported native receipt kind")
	check(not Guard.offer("drill", 1, 0, {"metal": 2}).is_empty(), "native metal receipt kind")
	check(Guard.offer("cooker", 1, 0, {}).is_empty(), "no free repurchase")
	check(Guard.offer("cooker", 1, 0, {"wood": -1}).is_empty(), "invalid native bill")
	var tampered := second.duplicate(true)
	tampered.bill.wood = 0
	check(Guard.prepare(tampered, "cooker", 2, 0, bill, stock, 1).status == "stale", "client cannot set price")
	var float_intent := second.duplicate(true)
	float_intent.destruction_epoch = 2.0
	check(Guard.prepare(float_intent, "cooker", 2, 0, bill, stock, 1).status == "stale", "reject noncanonical epoch")
	float_intent = second.duplicate(true)
	float_intent.bill.wood = 12.0
	check(Guard.prepare(float_intent, "cooker", 2, 0, bill, stock, 1).status == "stale", "reject noncanonical bill")
	ready.bill.wood = 1
	check(first == frozen and bill.wood == 12, "candidate does not alias source")
	print("RESULT: %s (%d/%d)" % ["PASS" if failed == 0 else "FAIL", passed, passed + failed])
	quit(int(failed != 0))

func check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: ", label)
