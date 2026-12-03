extends SceneTree

const Inventory = preload("res://field_inventory.gd")
const Rules = preload("res://field_progression.gd")
const Save = preload("res://field_save.gd")

var checks := {}
var serial := 0

func verify(label: String, flag: bool) -> void:
	checks[label] = flag
	if not flag: push_error(label)

func ledger() -> Inventory:
	var book := Inventory.new()
	book.configure(Rules.offers())
	return book

func buy(book: Inventory, item: String) -> bool:
	var due := book.remaining(item)
	for kind in due:
		for _i in due[kind]:
			serial += 1
			book.collect("independent-"+str(serial),kind)
			if not book.payment(item,kind,false):
				return false
	return book.complete(item)

func legacy_v14(book: Inventory) -> Dictionary:
	var snapshot := book.snapshot()
	snapshot.version = 14
	snapshot.erase("legacy_full_orbit")
	for upgrade: String in Rules.ADDITIONAL_AXES:
		snapshot.paid.erase(upgrade)
	return JSON.parse_string(JSON.stringify(snapshot))

func _initialize() -> void:
	var mode := OS.get_cmdline_user_args()
	if "--cold" in mode:
		var cold_save := Save.new()
		var cold_book := ledger()
		verify("passes new process cold restore",cold_save.configure(mode) and cold_save.load_into(cold_book)==OK)
		verify("retains earned ten only for old fully paid save",cold_book.equipped_axes()==10 and cold_book.legacy_full_orbit and
			cold_book.build_order.count(Rules.AXES)==1 and cold_book.carried.wood==1 and cold_book.world_transform.perimeter_stage()==3)
		finish()
		return
	var book := ledger()
	verify("fresh save uses schema 15 and one axe",book.snapshot().version==15 and book.equipped_axes()==1 and not book.legacy_full_orbit)
	for item: String in [Rules.HEARTH, Rules.FIRST]+Rules.STORAGE+[Rules.SECOND]:
		verify("fund valid prerequisite "+item,buy(book,item))
	var old_empty := legacy_v14(book)
	var empty := ledger()
	verify("old player who never paid stays at one axe",empty.restore(old_empty) and empty.equipped_axes()==1 and not empty.legacy_full_orbit)
	book.collect("independent-partial","stone")
	verify("one old stone starts actual part payment",book.payment(Rules.AXES,"stone",false))
	var partial := ledger()
	verify("old paid one stone stays at one axe and keeps partial payment",
		partial.restore(legacy_v14(book)) and partial.equipped_axes()==1 and
		not partial.legacy_full_orbit and int(partial.paid[Rules.AXES].stone)==1)
	var forged := partial.snapshot()
	forged.legacy_full_orbit = true
	var before := partial.snapshot()
	verify("inconsistent v15 legacy flag fails closed and preserves the live book",not partial.restore(forged) and partial.snapshot()==before)
	forged = before.duplicate(true)
	forged.erase("legacy_full_orbit")
	verify("missing v15 migration flag fails closed",not partial.restore(forged) and partial.snapshot()==before)
	verify("one newly finished upgrade equips only three",buy(book,Rules.AXES) and book.equipped_axes()==3 and not book.legacy_full_orbit)
	book.collect("independent-retained-unspent","wood")
	var legacy := ledger()
	verify("fully paid old v14 keeps ten and does not reopen the next upgrade",
		legacy.restore(legacy_v14(book)) and legacy.equipped_axes()==10 and legacy.legacy_full_orbit and
		not legacy.offer_open(Rules.ADDITIONAL_AXES[0]) and legacy.carried.wood==1 and legacy.world_transform.perimeter_stage()==3)
	var save := Save.new()
	verify("first re-save of migrated book writes durable new schema",save.configure(mode) and save.commit(legacy)==OK)
	finish()

func finish() -> void:
	print("T10_MIGRATION_READBACK "+JSON.stringify({"checks":checks,"checked":checks.size()}))
	quit(1 if false in checks.values() else 0)
