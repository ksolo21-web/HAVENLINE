extends SceneTree

const Store = preload("res://field_save.gd")
const Registry = preload("res://levels/level_registry.gd")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Camp = preload("res://field_opening.tscn")
const SCRIPT := "res://tests/qa_w1_truck_cold_reopen.gd"
const LEGACY := "res://tests/fixtures/w1_l02_automated_v17.json"
const WRITE := "--truck-close"
const READ := "--truck-reopen"
const CARGO := {"wood": 1, "coal": 1}
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, label: String) -> void:
	if not value:
		failures.append(label)
		push_error(label)

func seed_owned_truck(path: String) -> bool:
	# Start from the authentic old quote and complete the historical receipt.
	# Bank-balance validation still accounts for every newly paid unit.
	var previous: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LEGACY))
	var truck := Store.Progress.TRUCK
	var bill := Store.Inventory.LEGACY_TRUCK_BILL.duplicate()
	for kind: String in bill:
		bill[kind] += Store.Inventory.TRUCK_AUTOMATION_INCREMENT.get(kind, 0)
		var missing := int(bill[kind]) - int(previous.paid[truck].get(kind, 0))
		for unit in missing:
			previous.collected["legacy-truck-%s-%d" % [kind, unit]] = kind
	previous.paid[truck] = bill
	previous.build_order.append(truck)
	previous.settlement.vehicle.hp = 73
	previous.settlement.vehicle.purchases = 1
	# Keep the truck outside the garage so automatic unloading cannot satisfy
	# the test by moving its cargo to the warehouse before shutdown.
	previous.settlement.vehicle.park = [12.0, 4.0, 0.0]
	var state := JSON.stringify(previous, "", true, true)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"format": 1, "payload": state, "sha256": state.sha256_text()}))
	file.close()
	return true

func check_new_purchase_gate() -> void:
	var fresh := Store.Inventory.new()
	check(fresh.configure(Registry.campaign_offers()), "configure fresh campaign ledger")
	var truck := Store.Progress.TRUCK
	var garage := Store.Progress.GARAGE
	check(fresh.collect("new-truck-gate-metal", "metal"), "fund a fresh truck-debit probe")
	# Satisfy the truck's predecessor in the isolated offer-rule probe so a
	# closed truck offer proves the level gate, independently of its garage.
	for kind: String in fresh.costs[garage]:
		fresh.paid[garage][kind] = fresh.costs[garage][kind]
	for level in range(1, 27):
		fresh.settlement.level = level
		check(not fresh.offer_open(truck), "fresh truck purchase locked at L%d" % level)
		check(not Registry.offer_available(garage, level), "fresh garage purchase locked at L%d" % level)
		check(not fresh.payment(truck, "metal", false), "fresh truck debit rejected at L%d" % level)
	check(fresh.carried.metal == 1, "locked attempts preserve the funded metal")
	fresh.settlement.level = 27
	check(Registry.offer_available(garage, 27), "fresh garage purchase opens at L27")
	check(fresh.offer_open(truck), "fresh truck purchase opens at L27 with its predecessor")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not (WRITE in args or READ in args):
		check_new_purchase_gate()
		if not failures.is_empty():
			quit(1)
			return
		var directory := Session.make_directory()
		if directory.is_empty():
			quit(2)
			return
		var seeded := seed_owned_truck(directory.path_join(Store.PRIMARY))
		var closed := seeded and Session.child(SCRIPT, directory, WRITE) == 0
		var reopened := closed and Session.child(SCRIPT, directory, READ) == 0
		Session.remove_owned(directory)
		quit(0 if reopened else 1)
		return

	var guard := Store.Profile.new()
	if not guard.configure(args):
		quit(2)
		return
	Session.prepare_headless_fields(self)
	var game = Camp.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	check(not game.persist_blocked, "disposable game opened the historical journal")
	check(game.inventory.settlement.level == 2, "returning player remains below L27")
	check(game.snow_truck.owned() and game.snow_truck.body.visible, "owned truck remains usable")
	check(game.snow_truck.state().hp == 73 and game.snow_truck.state().purchases == 1, "owned truck preserves purchase and damage state")
	if WRITE in args:
		check(game.inventory.vehicle_collect("cold-reopen-wood", "wood"), "wood loaded into owned truck")
		check(game.inventory.vehicle_collect("cold-reopen-coal", "coal"), "coal loaded into owned truck")
	check(game.snow_truck.state().cargo == CARGO, "owned truck contains the exact cargo")
	if not failures.is_empty():
		quit(1)
		return
	if WRITE in args:
		print("Historical owned truck loaded; closing through the game's normal save path.")
		game._close_field()
		return
	print("Cold reopen preserved the L2 truck and both cargo entries. New purchases open at L27.")
	await Session.drain_field_audio(self, game)
	game.free()
	quit(0)
