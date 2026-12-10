extends RefCounted

const Store = preload("res://field_save.gd")

## Seed the ledger entries that an existing owl owner paid in earlier builds.
static func install_owl_receipts(inventory: Store.Inventory, count: int) -> bool:
	var paid: int = inventory.settlement.owl_meat
	for index in range(paid, paid + count):
		if not inventory.collect("archived-owl-meat-%d" % index, "meat"): return false
		inventory.carried.meat -= 1
		inventory.settlement.owl_meat += 1
	return true

## Materialize an archived workshop as a current-format scene fixture. Normal
## gameplay deliberately resets pre-v17 disk saves, while the ledger still
## supports historical snapshots (field_inventory.gd:17-22).
static func fund_legacy(inventory: Store.Inventory, purchases: Array) -> bool:
	for id: String in purchases:
		for kind: String in inventory.remaining(id):
			var due: int = inventory.remaining(id)[kind]
			for index in due:
				if not inventory.collect("legacy-fixture-%s-%s-%d" % [id,kind,index],kind): return false
			if due>0 and not inventory.payment(id,kind,false,due): return false
	return true

static func install_legacy_start(args: PackedStringArray, purchases: Array) -> bool:
	var store := Store.new()
	var book := Store.Inventory.new()
	return store.requested(args) and store.configure(args) and not FileAccess.file_exists(store.directory.path_join(Store.PRIMARY)) \
		and book.configure(Store.Progress.offers()) and fund_legacy(book,purchases) and store.commit(book)==OK

static func install_earned_start(args: PackedStringArray, level: int) -> bool:
	var store := Store.new()
	var book := Store.Inventory.new()
	var state: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l%02d_start_v18.json" % level))
	return state is Dictionary and store.requested(args) and store.configure(args) \
		and not FileAccess.file_exists(store.directory.path_join(Store.PRIMARY)) \
		and book.configure(Store.Progress.Levels.campaign_offers()) and book.restore(state) and store.commit(book)==OK

static func prepare(args: PackedStringArray, legacy_preowned: Array = []) -> bool:
	var store := Store.new()
	if not store.requested(args) or not store.configure(args):
		return false
	var path := store.directory.path_join(Store.PRIMARY)
	var version := store._payload_version(path)
	if version >= Store.Inventory.SAVE_VERSION:
		return true
	var inventory := Store.Inventory.new()
	if not inventory.configure(Store.Progress.offers()):
		return false
	var fixture := store._read(inventory, path)
	if fixture.is_empty() or not inventory.restore(fixture.state):
		push_error("Expected a valid paid workshop fixture in the disposable profile")
		return false
	if not fund_legacy(inventory,legacy_preowned):return false
	store.revision = fixture.revision
	return store.commit(inventory) == OK
