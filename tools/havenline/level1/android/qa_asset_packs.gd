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

func seed_owned_truck(args: PackedStringArray) -> bool:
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

func locate(pack: String, fetch: bool) -> String:
	if fetch: requested.append(pack)
	return ""

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var owned := "--owned" in args
	var guard := Store.Profile.new()
	if not guard.configure(args):
		push_error("Marked disposable asset test profile required")
		quit(2)
		return
	check(not ResourceLoader.exists(Delivery.TRUCK) and not ResourceLoader.exists(Delivery.GARAGE), "On-demand resource payload is absent")
	check(not ResourceLoader.exists(Delivery.CAMP_PROBE), "Fast-follow payload is absent")
	if owned and not seed_owned_truck(args):
		push_error("Could not write the grandfathered v18 purchase")
		quit(2)
		return
	field = Scene.instantiate()
	field.asset_delivery.locate_pack = locate
	root.add_child(field)
	for i in 120: await physics_frame
	check(field.field_ready and not field.persist_blocked, "Offline pack boots real field and opens its profile")
	check(not field.snow_truck.initialized, "Missing snow assets did not construct a vehicle")
	check(field.inventory.settlement.level == 1, "The save stays in Level 1")
	check(field.inventory.complete(Progress.TRUCK) == owned, "Original ownership is preserved")
	check(requested.has(Delivery.VEHICLES) == owned, "Only the saved owner requests the vehicle pack")
	check(requested.has(Delivery.EXPANDED_CAMP), "Fast-follow assets are requested on startup")
	if owned:
		var vehicle: Dictionary = field.inventory.vehicle_state()
		check(vehicle.purchases == 1 and vehicle.hp == 40 and not field.snow_truck.mounted, "Saved vehicle state is retained while it downloads")
	print("PAD_OFFLINE ", JSON.stringify({"owned":owned,"failures":failures,"requests":requested}))
	if not failures.is_empty():
		quit(1)
	else:
		root.close_requested.emit()
