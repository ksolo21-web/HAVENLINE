extends RefCounted

const Store = preload("res://field_save.gd")

## Materialize an archived workshop as a current-format scene fixture. Normal
## gameplay deliberately resets pre-v17 disk saves, while the ledger still
## supports historical snapshots (field_inventory.gd:17-22).
static func prepare(args: PackedStringArray) -> bool:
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
	store.revision = fixture.revision
	return store.commit(inventory) == OK
