extends SceneTree
## The pack under test has had its optional resources physically removed.
const Store = preload("res://field_save.gd")
const Progress = preload("res://field_progression.gd")
const Scene = preload("res://field_opening.tscn")
const Delivery = preload("res://field_asset_delivery.gd")

var failures := PackedStringArray()
var requested := PackedStringArray()
var field: Node

func _initialize() -> void:
	call_deferred("run")

func check(passed: bool, message: String) -> void:
	if not passed:
		failures.append(message)
		push_error(message)

func seed_legacy_truck(args: PackedStringArray) -> bool:
	var book := Store.Inventory.new()
	if not book.configure(Progress.offers()): return false
	var serial := 0
	for id in [Progress.HEARTH, Progress.FIRST, "storage_wood", "storage_stone", "storage_meat", Progress.SECOND, Progress.GARAGE, Progress.TRUCK]:
		for kind in book.remaining(id):
			for count in int(book.remaining(id)[kind]):
				serial += 1
				if not book.collect("archived-purchase-%d" % serial, kind) or not book.payment(id, kind, false): return false
	book.vehicle_state().purchases = 1
	book.vehicle_state().hp = 40
	var save := Store.new()
	return save.configure(args) and save.commit(book) == OK and book.snapshot().version == 18

func seed_unlocked_owner(args: PackedStringArray, path: String) -> bool:
	var state: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var book := Store.Inventory.new()
	var save := Store.new()
	return state is Dictionary and book.configure(Progress.Levels.campaign_offers()) and book.restore(state) \
		and book.settlement.level == Progress.Levels.VEHICLE_UNLOCK_LEVEL and book.complete(Progress.TRUCK) \
		and save.configure(args) and save.commit(book) == OK

func locate(pack: String, fetch: bool) -> String:
	if fetch: requested.append(pack)
	return ""

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var legacy := "--legacy-owner" in args
	var owner_snapshot := ""
	for arg in args:
		if arg.begins_with("--owner-snapshot="): owner_snapshot = arg.trim_prefix("--owner-snapshot=")
	var owned := not owner_snapshot.is_empty()
	var guard := Store.Profile.new()
	if not guard.configure(args) or (legacy and owned):
		push_error("Marked disposable asset test profile required")
		quit(2)
		return
	check(not ResourceLoader.exists(Delivery.TRUCK) and not ResourceLoader.exists(Delivery.GARAGE), "On-demand resource payload is absent")
	check(not ResourceLoader.exists(Delivery.CAMP_PROBE), "Fast-follow payload is absent")
	if (legacy and not seed_legacy_truck(args)) or (owned and not seed_unlocked_owner(args, owner_snapshot)):
		push_error("Could not seed the asset delivery save fixture")
		quit(2)
		return
	field = Scene.instantiate()
	field.asset_delivery.locate_pack = locate
	root.add_child(field)
	for i in 120: await physics_frame
	check(field.field_ready and not field.persist_blocked, "Offline pack boots real field and opens its profile")
	check(not field.snow_truck.initialized, "Missing snow assets did not construct a vehicle")
	var level := Progress.Levels.VEHICLE_UNLOCK_LEVEL if owned else 1
	check(field.inventory.settlement.level == level, "The offline boot keeps the saved level")
	check(field.inventory.complete(Progress.TRUCK) == owned and field.inventory.complete(Progress.GARAGE) == owned,
		"Valid ownership is retained and legacy ownership is retired")
	check(requested.has(Delivery.VEHICLES) == owned, "Only the saved owner requests the vehicle pack")
	check(requested.has(Delivery.EXPANDED_CAMP), "Fast-follow assets are requested on startup")
	if owned:
		var vehicle: Dictionary = field.inventory.vehicle_state()
		check(vehicle.purchases == 1 and vehicle.hp == 40 and not field.snow_truck.mounted, "Saved vehicle state is retained while it downloads")
	if legacy:
		check(field.inventory.vehicle_state().purchases == 0
			and field.inventory.settlement.retired_vehicle.tender == {"wood":42,"stone":28},
			"Legacy tender is accounted for without requesting the vehicle pack")
	print("PAD_OFFLINE ", JSON.stringify({"owned":owned,"legacy_owner":legacy,"level":level,"failures":failures,"requests":requested}))
	if not failures.is_empty():
		quit(1)
	else:
		root.close_requested.emit()
