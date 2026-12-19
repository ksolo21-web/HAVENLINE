extends "res://tests/qa_save_migrations.gd"
## A reinstall can leave just the last verified backup. Reopen with a new
## inventory and store at each boundary, including the first real write.
const Shop = preload("res://store/store_service.gd")
const L10 := "res://tests/fixtures/w1_l10_start_v18.json"

func campaign() -> Store.Inventory:
	var book := Store.Inventory.new()
	check(book.configure(Store.Progress.Levels.campaign_offers()), "campaign configured")
	return book

func wire(book: Store.Inventory) -> Dictionary:
	return JSON.parse_string(JSON.stringify(book.snapshot(), "", true, true))

func reset_slot() -> void:
	Profile.remove_owned(directory)
	directory = Profile.make_directory()

func only_backup(raw: PackedByteArray) -> bool:
	return not FileAccess.file_exists(directory.path_join(Store.PRIMARY)) and bytes(Store.BACKUP) == raw

func funded_camp(compressed: bool) -> Store.Inventory:
	var book := campaign()
	check(book.restore(JSON.parse_string(FileAccess.get_file_as_string(L10))), "L10 fixture")
	var ledger := book.mission_book()
	check(ledger.grant_reward("qa", {"kind":"gems", "qty":5}, "earned"), "free receipt")
	check(ledger.grant_purchased_gems(150, "paid"), "paid receipt")
	var shop := Shop.new()
	shop.level = book.settlement.level
	check(shop.purchase("pack", shop.quote("gem_pack_pocket")), "preview pack")
	check(shop.purchase("bundle", shop.quote("first_hearth")) and shop.equip("pennant"), "owned and equipped")
	book.world_state.store_v1 = shop.state
	if compressed: book.world_state.future = "x".repeat(Store.COMPRESS_AT)
	return book

func recover_camp(compressed: bool) -> void:
	reset_slot()
	var original := funded_camp(compressed)
	var author := cold()
	check(author.commit(original) == OK, "seed verified saves")
	var backup := bytes(Store.BACKUP)
	check((backup.decode_u32(0) == 0x46504347) == compressed, "intended file encoding")
	check(bytes(Store.PRIMARY) == backup, "paired starting copies")
	check(DirAccess.remove_absolute(directory.path_join(Store.PRIMARY)) == OK, "simulate lost primary")

	# The old writer must never roll back its live journal. Even a new writer
	# racing startup must load the surviving copy before it can publish.
	check(author.load_into(original) == ERR_FILE_CORRUPT and only_backup(backup), "live writer detects deletion")
	check(cold().commit(campaign()) == ERR_BUSY and only_backup(backup), "no blank first write")
	var reader := cold()
	var book := campaign()
	var code := reader.load_into(book)
	check(code == OK and reader.recovery_outcome == "loaded-from-backup", "recover only backup")
	if code != OK: return
	check(not reader.recovery_notice.is_empty() and not reader.playground_reset, "recovery notice")
	check(bytes(Store.PRIMARY) == backup and bytes(Store.BACKUP) == backup, "byte-exact restoration")
	check(wire(book) == wire(original) and book.settlement.level == 10, "all L10 state restored")
	check(reader.commit(book) == OK and bytes(Store.PRIMARY) == backup, "unchanged commit")
	check(book.collect("after-recovery", "wood") and reader.commit(book) == OK, "first new progress")
	check(bytes(Store.PRIMARY) != backup and bytes(Store.BACKUP) == backup, "rotation kept verified L10")
	var again := campaign()
	var restart := cold()
	check(restart.load_into(again) == OK and restart.recovery_outcome == "loaded", "normal next restart")
	check(wire(again) == wire(book) and again.collected.has("after-recovery"), "first change survives")
	var ledger := again.mission_book()
	check(ledger.balance("purchased_gems") == 150 and ledger.balance("gems") == original.mission_book().balance("gems"), "balances")
	check(not ledger.grant_purchased_gems(150, "paid"), "no duplicate purchase credit")
	var shop := Shop.new()
	check(shop.restore(again.world_state.get("store_v1", {})), "store accepts recovered ledger")
	check(shop.state.gems == 36 and shop.state.receipts.has_all(["pack", "bundle"]), "store balance and receipts")
	check(shop.state.equipped.get("pennant") == "pennant" and shop.state.tokens.get("skip_30") == 3, "equipment and tokens")
	check(not FileAccess.file_exists(directory.path_join(Store.CORRUPT % 1)), "never archive a valid sole copy")

func recovery_guards() -> void:
	reset_slot()
	var reader := cold()
	check(reader.load_into(campaign()) == ERR_FILE_NOT_FOUND and reader.recovery_outcome.is_empty(), "fresh remains fresh")
	var future := v18()
	future.version = Store.Inventory.SAVE_VERSION + 1
	var raw := slot(JSON.stringify(future))
	put(Store.BACKUP, raw)
	check(reader.load_into(campaign()) == ERR_UNAVAILABLE and reader.recovery_outcome == "refused-newer", "future backup refused")
	check(only_backup(raw), "future backup intact")

	var v17 := slot(FileAccess.get_file_as_string(FIXTURES + "../w1_l02_automated_v17.json"))
	put(Store.BACKUP, v17)
	var lock := directory.path_join(Store.LOCK)
	check(DirAccess.make_dir_absolute(lock) == OK, "writer lock")
	var owner := Store.LOCK + "/owner-" + str(OS.get_process_id())
	var stage := Store.LOCK + "/inventory.stage"
	put(owner, PackedByteArray())
	put(stage, raw)
	check(reader.load_into(campaign()) == ERR_BUSY and only_backup(v17) and bytes(stage) == raw, "active purchase untouched")
	DirAccess.remove_absolute(directory.path_join(owner))
	put(Store.LOCK + "/owner-2099999999", PackedByteArray())
	var book := campaign()
	check(reader.load_into(book) == OK and reader.recovery_outcome == "loaded-from-backup", "recover after abandoned writer")
	check(book.settlement.level == 2 and bytes(Store.BACKUP) == v17, "v17 progress and source preserved")
	check(reader._payload_version(directory.path_join(Store.PRIMARY)) == 18, "normal migration published")

func _initialize() -> void:
	if Profile.isolated(self, get_script().resource_path): return
	if not setup(): return
	recover_camp(false)
	recover_camp(true)
	recovery_guards()
	finish({"suite":"backup-only", "encodings":["plain", "compressed"]})
