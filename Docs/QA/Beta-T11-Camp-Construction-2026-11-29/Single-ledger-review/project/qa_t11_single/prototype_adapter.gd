extends RefCounted
const Inventory = preload("res://field_inventory.gd")
const NativeSave = preload("res://field_save.gd")
const Contract = preload("res://qa_t11_single/synthetic_contract.gd")

var live: Inventory
var journal: NativeSave
var pending := {}

func setup(book: Inventory, native_journal: NativeSave) -> bool:
	if native_journal.native_profile or not native_journal.directory.begins_with("/tmp/havenline-l1-v3-t11-single-"):
		return false
	live = book
	journal = native_journal
	return true

func submit(request: Variant) -> Dictionary:
	if not is_instance_valid(live) or not is_instance_valid(journal) or not Contract.valid_receipt(request):
		return {"status":"invalid"}
	if not live.qa_single_completed.is_empty():
		return {"status":"replayed"} if Contract.valid_receipt(live.qa_single_completed) else {"status":"invalid_state"}
	for kind: String in Contract.COST:
		if live.stored[kind] < Contract.COST[kind]:
			return {"status":"insufficient_stored"}
	var draft := Inventory.new()
	if not draft.configure(live.configured_costs) or not draft.restore(live.snapshot()):
		return {"status":"invalid_current"}
	for kind: String in Contract.COST:
		draft.stored[kind] -= Contract.COST[kind]
	draft.qa_single_completed = Contract.expected_receipt()
	pending = Contract.expected_receipt()
	var err := journal.commit(draft)
	pending.clear()
	if err != OK:
		return {"status":"journal_rejected","error":err}
	live = draft
	return {"status":"committed"}
