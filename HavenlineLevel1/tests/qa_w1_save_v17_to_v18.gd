extends SceneTree

const Store = preload("res://field_save.gd")
const Profile = preload("res://tests/lifecycle_test_profile.gd")
const FIXTURES := "res://tests/fixtures/"
var failures: Array[String] = []

func check(label: String, passed: bool) -> void:
	if not passed:
		failures.append(label)
		push_error(label)

func ledger() -> Store.Inventory:
	var book := Store.Inventory.new()
	book.configure(Store.Progress.offers())
	return book

# JSON represents numbers as floats on read. Compare the entire wire state.
func wire_state(book: Store.Inventory) -> Dictionary:
	return JSON.parse_string(JSON.stringify(book.snapshot(), "", true, true))

func write_slot(path: String, state: Dictionary) -> void:
	var payload := JSON.stringify(state, "", true, true)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"format":1,"payload":payload,"sha256":payload.sha256_text()}))
	file.close()

func migrate(state: Dictionary, fixture := {}) -> void:
	var directory := Profile.make_directory()
	var args := PackedStringArray([Store.Profile.FLAG + directory])
	var store := Store.new()
	check("guarded profile",store.configure(args))
	var path := directory.path_join(Store.PRIMARY)
	write_slot(path,state)
	var digest := FileAccess.get_sha256(path)
	var book := ledger()
	var lock := directory.path_join(Store.LOCK)
	DirAccess.make_dir_absolute(lock)
	var owner := lock.path_join("owner-" + str(OS.get_process_id()))
	FileAccess.open(owner,FileAccess.WRITE).close()
	check("competing writer preserves v17",store.load_into(book)==ERR_BUSY and FileAccess.get_sha256(path)==digest)
	DirAccess.remove_absolute(owner)
	DirAccess.remove_absolute(lock)
	check("failed load cannot authorize a fresh ledger to overwrite v17",store.commit(book)==ERR_BUSY and FileAccess.get_sha256(path)==digest)
	var expected := state.duplicate(true)
	expected.version = 18.0
	check("v17 migrates on load",store.load_into(book)==OK and not store.playground_reset)
	var envelope: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check("durable v18 matches every v17 field",envelope.sha256==envelope.payload.sha256_text() and JSON.parse_string(envelope.payload)==expected)
	var migrated_digest := FileAccess.get_sha256(path)
	var cold := Store.new()
	check("cold reopen is idempotent",cold.configure(args) and cold.load_into(book)==OK and wire_state(book)==expected and FileAccess.get_sha256(path)==migrated_digest)
	if not fixture.is_empty():
		check("cold migrated save matches the checked-in v18 fixture",wire_state(book)==fixture)
	Profile.remove_owned(directory)

# Imported campaigns now include every earlier cache, even on a cold
# migration. Construct the full expected wire state from normal confirmations,
# independently of the migration code. No fixture fields are discarded.
func credited_world(original: Dictionary, level: int) -> Dictionary:
	const Book = preload("res://mission_book.gd")
	var expected := original.duplicate(true)
	var ledger_book := Book.new(expected)
	for past in range(1,level):
		ledger_book.confirm(past,Book.catalog.levels[str(past)].grants)
	return JSON.parse_string(JSON.stringify(expected))

func migrate_locked_vehicles(historical: Dictionary, completed: bool) -> void:
	var state := historical.duplicate(true)
	var truck := Store.Progress.TRUCK
	var garage := Store.Progress.GARAGE
	if completed:
		var old_bill: Dictionary = Store.Progress.Levels.VehiclePolicy.HISTORICAL_BILLS[truck]
		for kind in old_bill:
			var outstanding := int(old_bill[kind]) - int(state.paid[truck][kind])
			for unit in outstanding:
				state.collected["old-truck-%s-%d" % [kind, unit]] = kind
		state.paid[truck] = old_bill.duplicate()
		state.build_order.append(truck)
		state.settlement.vehicle.hp = 80
		state.settlement.vehicle.purchases = 1
	var dir := Profile.make_directory()
	var args := PackedStringArray([Store.Profile.FLAG + dir])
	var path := dir.path_join(Store.PRIMARY)
	write_slot(path, state)
	var store := Store.new()
	var book := Store.Inventory.new()
	var loaded := store.configure(args) and book.configure(Store.Progress.Levels.campaign_offers()) and store.load_into(book) == OK
	var context := "completed truck" if completed else "partial truck"
	check("v17 %s is loaded without resetting" % context, loaded and not store.playground_reset)
	if loaded:
		var wire := wire_state(book)
		var order: Array = state.build_order.filter(func(id): return id not in [garage, truck])
		check("v17 %s preserves non-vehicle state" % context, wire.world == credited_world(state.world, int(state.settlement.level)) and wire.carried == state.carried \
			and wire.stored == state.stored and wire.collected == state.collected and wire.build_order == order)
		check("v17 %s drops vehicle ownership and tender" % context, not book.complete(garage) and not book.complete(truck) \
			and book.vehicle_state().purchases == 0 and book.paid[garage].values().all(func(n): return n == 0) \
			and book.paid[truck].values().all(func(n): return n == 0))
		var cold := Store.new()
		check("v17 %s cleanup survived the v18 reopen" % context, store._payload_version(path) == 18 \
			and cold.configure(args) and cold.load_into(book) == OK and wire_state(book) == wire)
	Profile.remove_owned(dir)

func _initialize() -> void:
	var l1_slot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES+"camp_hud_paid.json"))
	migrate(JSON.parse_string(l1_slot.payload))
	var historical: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES+"w1_l02_automated_v17.json"))
	var campaign: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES+"w1_l02_automated_v18.json"))
	migrate(historical, campaign)
	migrate_locked_vehicles(historical, true)
	migrate_locked_vehicles(historical, false)
	var book := ledger()
	var directory := Profile.make_directory()
	var args := PackedStringArray([Store.Profile.FLAG + directory])
	var path := directory.path_join(Store.PRIMARY)
	for level in [1,2]:
		campaign.settlement.level = float(level)
		write_slot(path,campaign)
		var cold := Store.new()
		check("cold v18 level %d"%level,cold.configure(args) and cold.load_into(book)==OK and wire_state(book)==campaign)
		historical.settlement.level = level
		check("v17 level %d"%level,book.restore(historical))
	# #137 validates campaign levels against their earned purchase history.
	# Changing only the ordinal of a pre-campaign save must not unlock them.
	var authored := Store.Inventory.new()
	check("configure campaign ledger",authored.configure(Store.Progress.Levels.campaign_offers()))
	for level in range(3,11):
		campaign.settlement.level = level
		historical.settlement.level = level
		check("reject unearned v18 level %d"%level,not book.restore(campaign))
		check("reject v17 level %d"%level,not book.restore(historical))
		var earned: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES+"w1_l%02d_start_v18.json"%level))
		write_slot(path,earned)
		# These fixtures predate the canonical vehicle bills and contain empty
		# entries shaped like their old prices. Expect only those slots to migrate.
		var expected := earned.duplicate(true)
		expected.world = credited_world(earned.world,level)
		for id in Store.Progress.Levels.VEHICLE_BILLS:
			check("earnings fixture has no vehicle tender for %s at level %d"%[id,level],
				earned.paid[id].values().all(func(amount): return amount == 0))
			expected.paid[id] = {}
			for kind in Store.Progress.Levels.VEHICLE_BILLS[id]: expected.paid[id][kind] = 0.0
		var cold := Store.new()
		check("cold v18 restores earned level %d"%level,cold.configure(args) and cold.load_into(authored)==OK and wire_state(authored)==expected)
	Profile.remove_owned(directory)
	for invalid in [0,11,1.5]:
		campaign.settlement.level = invalid
		check("reject invalid level %s"%invalid,not book.restore(campaign))
	print("SAVE18 ",JSON.stringify({"failures":failures}))
	quit(0 if failures.is_empty() else 1)
