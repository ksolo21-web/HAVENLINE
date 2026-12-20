extends "res://tests/qa_snow_truck.gd"
## Reuse the future-save test's tender helper to pay every L10 exit bill.
const Inventory = preload("res://field_inventory.gd")
const Settlement = preload("res://field_settlement.gd")
const Book = preload("res://mission_book.gd")

func inventory() -> Inventory:
	var inv := Inventory.new()
	assert(inv.configure(Settlement.Levels.campaign_offers()))
	return inv

func fixture(level: int) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l%02d_start_v18.json" % level))

func reopen(data: Dictionary) -> Inventory:
	var inv := inventory()
	assert(inv.restore(JSON.parse_string(JSON.stringify(data))))
	return inv

func check_disk(data: Dictionary, expected: Dictionary) -> void:
	var dir := Profile.make_directory()
	var path := dir.path_join(Store.PRIMARY)
	var payload := JSON.stringify(data)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"format":1,"payload":payload,"sha256":payload.sha256_text()}))
	file.close()
	var digest := ""
	for attempt in 2:
		var store := Store.new()
		assert(store.configure(PackedStringArray([Profile.Profile.FLAG + dir])))
		var loaded := inventory()
		assert(store.load_into(loaded) == OK)
		assert(loaded.mission_book().state == expected)
		assert(loaded.build_order == data.build_order)
		if attempt == 0:
			assert(store.revision != payload.sha256_text())
			digest = FileAccess.get_sha256(path)
		else:
			assert(FileAccess.get_sha256(path) == digest)
	Profile.remove_owned(dir)

func check_locked_backfill() -> void:
	var dir := Profile.make_directory()
	var path := dir.path_join(Store.PRIMARY)
	var payload := JSON.stringify(fixture(8))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"format":1,"payload":payload,"sha256":payload.sha256_text()}))
	file.close()
	var digest := FileAccess.get_sha256(path)
	var lock := dir.path_join(Store.LOCK)
	assert(DirAccess.make_dir_absolute(lock) == OK)
	var stage := lock.path_join("inventory.stage")
	file = FileAccess.open(stage, FileAccess.WRITE)
	file.store_string(digest)
	file.close()
	var store := Store.new()
	assert(store.configure(PackedStringArray([Profile.Profile.FLAG + dir])))
	var loaded := inventory()
	assert(store.load_into(loaded) == OK)
	assert(loaded.mission_book().state.verified.has("7"))
	assert(FileAccess.get_sha256(path) == digest and FileAccess.get_file_as_string(stage) == digest)
	assert(DirAccess.remove_absolute(stage) == OK and DirAccess.remove_absolute(lock) == OK)
	assert(store.commit(loaded) == OK)
	assert(FileAccess.get_sha256(path) != digest)
	Profile.remove_owned(dir)

func _initialize() -> void:
	check_locked_backfill()
	for level in [1,3,8,12]:
		var data := inventory().snapshot() if level == 1 else fixture(mini(level,10))
		if level == 12:
			var camp := reopen(data)
			var ten := Registry.by_ordinal(10)
			for offer in ten.exit_conditions().paid:
				var id := ten.purchase_key(offer)
				if not camp.complete(id): pay_bill(camp,id)
			camp.settlement.level = 12
			data = camp.snapshot()
			data.world.erase("missions")
		var expected := Book.new({})
		for past in range(1,mini(level,11)):
			expected.confirm(past, Book.catalog.levels[str(past)].grants)
		if level > 1: check_disk(data, expected.state)
		for pass_index in 2:
			data = reopen(data).snapshot()
			assert(data.settlement.level == level)
			var restored := Book.new(data.world)
			assert(restored.state == expected.state)
			assert(restored.unlocked() == (level > 5))
			assert(restored.gem_balance() == (3 if level == 12 else 0))
			assert(restored.state.backfilled)
	for key in ["weeks","bank"]:
		var camp := reopen(fixture(8))
		var damaged := camp.snapshot()
		damaged.world.missions.local[key] = 18
		check_disk(damaged, Book.new({}).state)
		var repaired := reopen(damaged)
		assert(repaired.mission_book().state == Book.new({}).state)
		damaged.world.missions = repaired.world_state.missions
		assert(repaired.snapshot() == damaged)
		assert(reopen(repaired.snapshot()).mission_book().state == Book.new({}).state)
	var damaged := reopen(fixture(8)).snapshot()
	var account := Book.new(damaged.world)
	assert(account.grant_reward("free", {"kind":"gems","qty":49}, "first"))
	assert(account.grant_purchased_gems(200, "store"))
	var sibling := Book.new(damaged.world,"other")
	assert(sibling.grant_purchased_gems(30, "other-store"))
	account.state.weeks = 18
	var repaired := reopen(damaged)
	var wallet := repaired.mission_book()
	assert(wallet.state.weeks == 0 and wallet.state.counts.is_empty())
	assert(wallet.state.earned == 49 and wallet.gem_balance() == 249)
	assert(Book.new(repaired.world_state,"other").state == sibling.state)
	check_disk(damaged, wallet.state)
	var loaded := reopen(repaired.snapshot()).mission_book()
	assert(not loaded.grant_purchased_gems(200, "store"))
	assert(loaded.balance("purchased_gems") == 200)
	assert(not loaded.grant_reward("free", {"kind":"gems","qty":77}, "over"))
	assert(loaded.grant_reward("free", {"kind":"gems","qty":76}, "rest"))
	assert(loaded.state.earned == 125 and loaded.gem_balance() == 325)
	var ledger := Book.new({})
	var tagged := Book.new({})
	assert(tagged.grant_reward("purchase", {"kind":"gems","qty":1}, "tag"))
	assert(tagged.state.earned == 1)
	assert(ledger.grant_purchased_gems(200, "store"))
	assert(not ledger.grant_purchased_gems(200, "store"))
	assert(ledger.grant_reward("free", {"kind":"gems","qty":125}, "grant"))
	assert(not ledger.grant_reward("free", {"kind":"gems","qty":1}, "over"))
	assert(not ledger.grant_reward("purchase", {"kind":"gems","qty":1}, "overflow"))
	assert(ledger.grant_purchased_gems(20, "after"))
	assert(ledger.gem_balance() == 345 and ledger.state.earned == 125)
	print("MISSION MIGRATION PASS")
	quit()
