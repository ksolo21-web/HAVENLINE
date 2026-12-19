extends SceneTree
## Run from outside the project so every preload resolves in the build under
## test. Only the owner of an explicitly marked disposable profile can write.
const Store = preload("res://field_save.gd")

func seed_inventory(book, store_build: bool) -> bool:
	var fixture := FileAccess.get_file_as_string("res://tests/fixtures/w1_l10_start_v18.json")
	if not book.restore(JSON.parse_string(fixture)): return false
	var ledger = book.mission_book()
	if not ledger.grant_reward("compat", {"kind":"gems", "qty":5}, "earned"): return false
	if not ledger.grant_purchased_gems(150, "paid"): return false
	if not ledger.grant_reward("compat", {"kind":"title", "label":"Hearthkeeper II", "qty":1}, "title"): return false
	if store_build:
		var shop = load("res://store/store_service.gd").new()
		shop.level = int(book.settlement.level)
		if not shop.purchase("pack", shop.quote("gem_pack_pocket")): return false
		if not shop.purchase("starter", shop.quote("first_hearth")): return false
		if not shop.equip("pennant"): return false
		book.world_state.store_v1 = shop.state
	return true

func exercise() -> bool:
	var args := OS.get_cmdline_user_args()
	var store := Store.new()
	if not store.requested(args) or not store.configure(args): return false
	var book := Store.Inventory.new()
	if not book.configure(Store.Progress.Levels.campaign_offers()): return false
	match args[-1]:
		"write-198", "write-199":
			if not seed_inventory(book, args[-1] == "write-198"): return false
		"rollback":
			if store.load_into(book) != OK: return false
			book.world_state.compat_revision = 1
		"reopen", "repair":
			if store.load_into(book) != OK: return false
		_:
			return false
	if args[-1] != "repair" and store.commit(book) != OK: return false
	# Return the decoded inventory as well as the actual save on disk. A
	# successful no-op commit alone cannot prove that a reader kept a section.
	print("WIRE ", JSON.stringify(book.snapshot()))
	return true

func _initialize() -> void:
	quit(0 if exercise() else 1)
