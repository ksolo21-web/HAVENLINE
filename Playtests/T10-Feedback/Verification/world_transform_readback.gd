extends SceneTree

const Inventory = preload("res://field_inventory.gd")
const Rules = preload("res://field_progression.gd")

var checks := {}
var counter := 0

func verify(name_: String, result: bool) -> void:
	checks[name_] = result
	if not result: push_error(name_)

func ledger() -> Inventory:
	var book := Inventory.new()
	book.configure(Rules.offers())
	return book

func fund(book: Inventory, id: String) -> bool:
	for kind in book.remaining(id):
		for _index in int(book.remaining(id)[kind]):
			counter += 1
			book.collect("qa-t10-"+str(counter),kind)
			if not book.payment(id,kind,false):
				return false
	return book.complete(id)

func _initialize() -> void:
	var book := ledger()
	verify("clean stages start at snowfield", book.world_transform.perimeter_stage() == 0)
	var before := book.snapshot()
	var component := book.world_transform.component_state()
	var blocked := book.world_transform.preview(Rules.FIRST,book.paid[Rules.FIRST],book.build_order)
	for i in 20:
		verify("repeat preview "+str(i),book.world_transform.preview(Rules.FIRST,book.paid[Rules.FIRST],book.build_order)==blocked)
	verify("blocked preview and invalid payment preserve published state and resource balances",
		not book.payment(Rules.FIRST,"wood",false) and before==book.snapshot() and component==book.world_transform.component_state())
	book.collect("qa-first-wood","wood")
	verify("partial hearth deposit stays at snowfield and credits exactly one bundle",
		book.payment(Rules.HEARTH,"wood",false) and book.world_transform.perimeter_stage()==0 and
		book.paid[Rules.HEARTH].wood==1 and book.carried.wood==0)
	var mid := ledger()
	verify("partial-paid state survives the original field save contract",mid.restore(book.snapshot()) and
		mid.snapshot()==book.snapshot() and mid.world_transform.perimeter_stage()==0)
	book = mid
	verify("hearth final authoritative receipt advances exactly once",fund(book,Rules.HEARTH) and book.world_transform.perimeter_stage()==1)
	verify("hearth visual transform receipt can be consumed once only",
		book.world_transform.take_presentation(Rules.HEARTH) and not book.world_transform.take_presentation(Rules.HEARTH))
	book.collect("qa-overpay-hearth","wood")
	before = book.snapshot()
	verify("duplicate hearth arrival cannot double debit",
		not book.payment(Rules.HEARTH,"wood",false) and before==book.snapshot())
	verify("initial paid perimeter advances framework to stage two",fund(book,Rules.FIRST) and book.world_transform.perimeter_stage()==2)
	verify("east expansion cannot skip ordinary warehouse prerequisites",
		not book.offer_open(Rules.SECOND) and not book.payment(Rules.SECOND,"wood",false) and book.world_transform.perimeter_stage()==2)
	for id in Rules.STORAGE:
		verify("paid warehouse stage "+id,fund(book,id))
	verify("east paid perimeter advances to stage three only after warehouses",
		fund(book,Rules.SECOND) and book.world_transform.perimeter_stage()==3)
	verify("east transition has exactly one visible presentation receipt",
		book.world_transform.take_presentation(Rules.SECOND) and not book.world_transform.take_presentation(Rules.SECOND))
	var cold := ledger()
	verify("completed paid stages reload without replay presentation",
		cold.restore(book.snapshot()) and cold.snapshot()==book.snapshot() and cold.world_transform.perimeter_stage()==3 and
		not cold.world_transform.take_presentation(Rules.HEARTH) and not cold.world_transform.take_presentation(Rules.SECOND))
	var altered := cold.snapshot()
	altered.build_order.reverse()
	before = cold.snapshot()
	verify("malformed stage history rejects with old state unchanged",
		not cold.restore(altered) and before==cold.snapshot() and cold.world_transform.perimeter_stage()==3)
	print("T10_WORLD_TRANSFORM_READBACK "+JSON.stringify({"checks":checks,"checked":checks.size()}))
	quit(1 if false in checks.values() else 0)
