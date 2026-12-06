extends SceneTree
## Isolated landing readiness fixture, not added to product test discovery.
## Run directly against the pinned project with --headless --path HavenlineLevel1
## --script res://tests/w1/d/test_counter_landing_fixture.gd.
## Exact native methods are exercised with simulated landing deltas; no payment,
## real profile, order selection, physical meshes, or campaign state is used.
const Counter = preload("res://field_counter.gd")
const Exchange = preload("res://field_goods_exchange.gd")
const Market = preload("res://field_market.gd")
var checks := 0
var faults := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		faults += 1
		printerr(label)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var counter := Counter.new()
	var exchange := Exchange.new()
	var inventory := {"settlement": {"counter_stock": 0, "market": Market.EMPTY.duplicate(true)}}
	counter.world = {"inventory": inventory, "settlement_loop": {"exchange": exchange}}
	check(not counter._order_on_board({}), "no empty order")
	var paths := [
		[["planks", "planks"], {"planks": 2}],
		[["meal", "meal"], {"meal": 2}],
		[["meal", "blocks", "planks", "meal", "planks", "blocks"], {"meal": 2, "planks": 2, "blocks": 2}],
		[["blocks", "planks", "meal", "blocks", "planks", "meal"], {"meal": 2, "planks": 2, "blocks": 2}],
	]
	for spec in paths:
		inventory.settlement = {"counter_stock": 0, "market": Market.EMPTY.duplicate(true)}
		var field: Dictionary = inventory.settlement
		var order := {"goods": spec[1], "id": 35}
		for kind in order.goods:
			Market.add_to_counter(field, kind, order.goods[kind])
			exchange._stage({"destination": "counter", "kind": kind, "to_pack": false}, order.goods[kind])
		var starting := field.duplicate(true)
		var good := spec[0][0] as String
		exchange._stage({"destination": "shelf", "kind": good, "to_pack": false}, 1)
		check(not counter._order_on_board(order), "journal stock alone cannot settle a moving delivery")
		for index in spec[0].size():
			exchange._stage({"destination": "counter", "kind": spec[0][index], "to_pack": false}, -1)
			check(counter._order_on_board(order) == (index == spec[0].size() - 1),
				"customer must wait for exact final landing, order " + str(spec[0]))
			check(field == starting, "presentation readiness must not change custody")
		check(exchange.incoming_at("shelf", good) > 0 and counter._order_on_board(order),
			"unrelated shelf flight does not block the counter")
		Market.add_to_counter(field, good, -1)
		check(not counter._order_on_board(order), "durable shortage cannot be papered over by landing")
		exchange._stage({"destination": "shelf", "kind": good, "to_pack": false}, -1)
		check(exchange.destination_incoming.is_empty(), "destination counters clear after final landings")
	inventory.settlement = {"counter_stock": 2, "market": Market.EMPTY.duplicate(true)}
	var surplus: Dictionary = inventory.settlement
	Market.add_to_counter(surplus, "planks", 3)
	exchange._stage({"destination": "counter", "kind": "planks", "to_pack": false}, 1)
	var plank_order := {"goods": {"planks": 2}, "id": 35}
	check(counter._order_on_board(plank_order), "surplus plank still landing does not block")
	exchange._stage({"destination": "counter", "kind": "meal", "to_pack": false}, 2)
	check(counter._order_on_board(plank_order), "unrequested goods landing at same counter do not block")
	exchange._stage({"destination": "counter", "kind": "planks", "to_pack": false}, 1)
	check(not counter._order_on_board(plank_order), "only the required two settled planks count")
	exchange._stage({"destination": "counter", "kind": "planks", "to_pack": false}, -1)
	check(counter._order_on_board(plank_order), "one final required landing restores readiness")
	counter.service_point.free()
	counter.customer_point.free()
	counter.food_rest.free()
	counter.payment_rest.free()
	counter.guard.free()
	counter.free()
	exchange.cash_bay.free()
	exchange.free()
	print("NATIVE COUNTER LANDING %d/%d" % [checks - faults, checks])
	quit(1 if faults else 0)
