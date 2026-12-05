extends SceneTree

const LabReceipts = preload("res://w1/camp/receipt_projection_fixture.gd")
var _pass := 0
var _fail := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("%s %s" % ["PASS" if ok else "FAIL", label])


func _event(id: String, level: int, item: String, rev: int) -> Dictionary:
	return {"receipt_id": id, "world_id": "world_01", "local_level": level,
		"item_id": item, "status": "paid", "revision": rev}


func _run() -> void:
	var events: Dictionary = {}
	for data in [
		["rescue", 1, "survivor_plot", 1],
		["stub", 5, "L5_project_2", 2],
		["recruit6", 6, "survivor_recruit", 3],
		["recruit14", 14, "survivor_recruit", 4],
		["receiver", 15, "storehouse_addon_b", 5],
		["tier3", 20, "storehouse_tier_3", 6],
		["vault1", 21, "storehouse_upgrade_step1", 7],
		["vault2", 21, "storehouse_upgrade", 8],
		["recruit22", 22, "survivor_recruit", 9],
		["caravan1", 23, "caravan_post_step1", 10],
		["caravan2", 23, "caravan_post_step2", 11],
		["caravan3", 23, "caravan_post", 12],
		["garage", 27, "snow_garage", 13],
		["truck", 27, "snow_truck", 14],
		["duplicate-truck", 27, "snow_truck", 15],
		["stage", 45, "storehouse_addon_e", 16],
		["board1", 46, "contract_board_step1", 17],
		["board2", 46, "contract_board_step2", 18],
		["board3", 46, "contract_board", 19],
		["unseen-stale", 30, "survivor_recruit", 11],
	]:
		events[data[0]] = _event(data[0], data[1], data[2], data[3])
	var model := LabReceipts.new(events)
	var before := model.fixture_grants()
	_check("unknown fake paid receipt earns nothing",
		model.observe(_event("counterfeit", 27, "snow_truck", 99)) == LabReceipts.Result.HELD
		and model.fixture_grants() == before)
	# An invalid oracle value must return HELD explicitly, not abort with a
	# script error and the enum's default ACCEPTED value.
	for bad in [["String", "paid"], ["int", 1], ["Array", []], ["bool", true],
			["StringName", &"paid"], ["null", null]]:
		var invalid_oracle := LabReceipts.new({"rescue": bad[1]})
		_check("malformed oracle %s explicitly held with no grants" % bad[0],
			invalid_oracle.observe(events.rescue) == LabReceipts.Result.HELD
			and invalid_oracle.fixture_grants() == before)
	var forged: Dictionary = events.truck.duplicate()
	forged.world_id = "world_02"
	_check("other world receipt earns nothing", model.observe(forged) == LabReceipts.Result.HELD)
	forged = events.vault2.duplicate()
	forged.local_level = 20
	_check("wrong scope using known ID held", model.observe(forged) == LabReceipts.Result.HELD)
	forged = events.vault1.duplicate()
	forged.status = "partial"
	_check("partial receipt earns nothing", model.observe(forged) == LabReceipts.Result.HELD)
	forged = events.rescue.duplicate()
	forged.revision = 1.0
	_check("floating-point revision denied", model.observe(forged) == LabReceipts.Result.HELD)
	_check("native rescue claim does not add extra survivor slot", model.observe(events.rescue) == LabReceipts.Result.ACCEPTED
		and model.fixture_grants().native_rescue and model.fixture_grants().extra_survivors == 0)
	_check("L5 paid source receipt is an inert apron stub", model.observe(events.stub) == LabReceipts.Result.ACCEPTED
		and not model.fixture_grants().left_receiving_port)
	_check("same raw recruit ID in L6/L14 yields two independent slots",
		model.observe(events.recruit6) == LabReceipts.Result.ACCEPTED
		and model.observe(events.recruit14) == LabReceipts.Result.ACCEPTED and model.fixture_grants().extra_survivors == 2)
	_check("recruit replay unchanged", model.observe(events.recruit6) == LabReceipts.Result.REPLAY
		and model.fixture_grants().extra_survivors == 2)
	_check("separate L15 receipt enables LEFT receiving", model.observe(events.receiver) == LabReceipts.Result.ACCEPTED
		and model.fixture_grants().left_receiving_port)
	_check("L20 storehouse tier cannot grant L21 offline vault", model.observe(events.tier3) == LabReceipts.Result.ACCEPTED
		and not model.fixture_grants().offline_vault)
	_check("out-of-order final vault stays held", model.observe(events.vault2) == LabReceipts.Result.HELD)
	_check("first vault receipt alone cannot activate extended cap", model.observe(events.vault1) == LabReceipts.Result.ACCEPTED
		and not model.fixture_grants().offline_vault)
	_check("verified ordered final vault earns once, replay harmless",
		model.observe(events.vault2) == LabReceipts.Result.ACCEPTED and model.observe(events.vault2) == LabReceipts.Result.REPLAY
		and model.fixture_grants().offline_vault)
	_check("L22 recruit still adds its own slot", model.observe(events.recruit22) == LabReceipts.Result.ACCEPTED
		and model.fixture_grants().extra_survivors == 3)
	_check("caravan orders not granted from a mid-build receipt",
		model.observe(events.caravan1) == LabReceipts.Result.ACCEPTED
		and model.observe(events.caravan2) == LabReceipts.Result.ACCEPTED and not model.fixture_grants().caravan_orders)
	_check("L23 caravan final ordered receipt enables orders",
		model.observe(events.caravan3) == LabReceipts.Result.ACCEPTED and model.fixture_grants().caravan_orders)
	_check("truck without paid garage held", model.observe(events.truck) == LabReceipts.Result.HELD
		and not model.fixture_grants().new_truck)
	_check("garage allows subsequent truck only, no free truck",
		model.observe(events.garage) == LabReceipts.Result.ACCEPTED and not model.fixture_grants().new_truck
		and model.observe(events.truck) == LabReceipts.Result.ACCEPTED and model.fixture_grants().new_truck)
	_check("different receipt cannot claim already used scope", model.observe(events["duplicate-truck"]) == LabReceipts.Result.HELD)
	_check("L45 staging cannot open L46 orders", model.observe(events.stage) == LabReceipts.Result.ACCEPTED
		and model.fixture_grants().staging and not model.fixture_grants().contract_orders)
	_check("L46 order type requires actual final board", model.observe(events.board3) == LabReceipts.Result.HELD
		and model.observe(events.board1) == LabReceipts.Result.ACCEPTED and model.observe(events.board2) == LabReceipts.Result.ACCEPTED
		and not model.fixture_grants().contract_orders and model.observe(events.board3) == LabReceipts.Result.ACCEPTED
		and model.fixture_grants().contract_orders)
	_check("unseen older revision cannot add inventory/ownership", model.observe(events["unseen-stale"]) == LabReceipts.Result.HELD
		and model.fixture_grants().extra_survivors == 3)
	print("W1_LANE_D_RECEIPTS %d pass, %d fail (mock accepted stream only)" % [_pass, _fail])
	quit(1 if _fail else 0)
