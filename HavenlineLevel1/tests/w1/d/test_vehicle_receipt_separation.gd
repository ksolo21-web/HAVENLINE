extends SceneTree
## Checks a synthetic accepted event stream, not actual vehicle entitlement,
## payment collection, returning save migration, or production purchase routing.

const Receipts = preload("res://w1/camp/receipt_projection_fixture.gd")

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(label: String, condition: bool) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
	print("%s %s" % ["PASS" if condition else "FAIL", label])


func _event(id: String, level: int, item: String, rev: int, world := "world_01") -> Dictionary:
	return {"receipt_id": id, "world_id": world, "local_level": level,
		"item_id": item, "status": "paid", "revision": rev}


func _run() -> void:
	var wrong_slot := _event("garage-other-slot", 26, "snow_garage", 1)
	var reward := _event("other-entitlement", 27, "fixture_day30_vehicle", 2)
	var wrong_world := _event("garage-other-world", 27, "snow_garage", 3, "world_02")
	var early_vehicle := _event("vehicle-other-slot", 26, "snow_truck", 4)
	var garage := _event("level27-garage", 27, "snow_garage", 5)
	var vehicle := _event("level27-truck", 27, "snow_truck", 6)
	var oracle := {}
	for event in [wrong_slot, reward, wrong_world, early_vehicle, garage, vehicle]:
		oracle[event.receipt_id] = event
	var model := Receipts.new(oracle)
	var before := model.fixture_grants()
	_check("garages accepted in another level never satisfy L27 garage",
		model.observe(wrong_slot) == Receipts.Result.ACCEPTED
		and model.observe(vehicle) == Receipts.Result.HELD
		and model.fixture_grants() == before)
	_check("synthetic separate Day-30 reward item is not an L27 garage receipt",
		model.observe(reward) == Receipts.Result.ACCEPTED
		and model.observe(vehicle) == Receipts.Result.HELD
		and model.fixture_grants() == before)
	_check("oracle-listed wrong-world garage cannot satisfy World 1 gate",
		model.observe(wrong_world) == Receipts.Result.HELD
		and model.observe(vehicle) == Receipts.Result.HELD
		and model.fixture_grants() == before)
	_check("earlier-scope truck event grants no L27 truck in this projection",
		model.observe(early_vehicle) == Receipts.Result.ACCEPTED and model.fixture_grants() == before)
	var as_vehicle: Dictionary = reward.duplicate()
	as_vehicle.item_id = "snow_truck"
	_check("same reward receipt renamed as truck is held by exact event matching",
		model.observe(as_vehicle) == Receipts.Result.HELD and model.fixture_grants() == before)
	_check("proper garage admits no vehicle by itself",
		model.observe(garage) == Receipts.Result.ACCEPTED
		and model.observe(garage) == Receipts.Result.REPLAY and model.fixture_grants() == before)
	_check("only separate L27 truck event after paid L27 garage projects ownership",
		model.observe(vehicle) == Receipts.Result.ACCEPTED
		and model.observe(vehicle) == Receipts.Result.REPLAY and model.fixture_grants().new_truck)
	var after := before.duplicate()
	after.new_truck = true
	_check("replay of distinct events changes no other camp grants",
		model.observe(wrong_slot) == Receipts.Result.REPLAY
		and model.observe(reward) == Receipts.Result.REPLAY and model.fixture_grants() == after)
	print("W1_LANE_D_VEHICLE_RECEIPT_SEPARATION %d pass, %d fail (fixture only)" % [_passed, _failed])
	quit(1 if _failed else 0)
