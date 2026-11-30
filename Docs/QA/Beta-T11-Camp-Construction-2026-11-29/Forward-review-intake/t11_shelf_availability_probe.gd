extends SceneTree

const Carry = preload("res://field_carry.gd")
const Ledger = preload("res://field_inventory.gd")
const Progress = preload("res://field_progression.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	print(("%s " % ("PASS" if ok else "FAIL")) + message)
	if not ok: failures += 1

func fund(book, id: String) -> void:
	for kind: String in book.remaining(id):
		var due: int = book.remaining(id)[kind]
		for i in due:
			assert(book.collect("fixture|" + id + "|" + kind + "|" + str(i), kind))
		assert(book.payment(id,kind,false,due))

func _initialize() -> void:
	var book := Ledger.new()
	assert(book.configure(Progress.offers()))
	var carry := Carry.new()
	carry.inventory = book
	check(not book.storage_open("wood") and carry.available_on_shelf("wood")==0,"closed native entitlement starts below any delivered-stock preview")
	for id in ["center_hearth","expansion_1","storage_wood"]: fund(book,id)
	check(book.storage_open("wood") and not book.storage_open("stone"),"starter wood entitlement does not open warehouse stone")
	for i in 4: assert(book.collect("shelf-current-wood" + str(i),"wood"))
	for i in 2: assert(book.deposit("wood"))
	var snap := book.snapshot()
	check(book.carried.wood==2 and book.stored.wood==2 and carry.available_on_shelf("wood")==2,"only committed delivered wood eligible")
	carry.flights.append({"kind":"wood","from":carry.HAND,"to":carry.STOCK,"units":1})
	check(carry.available_on_shelf("wood")==2,"scheduled incoming cannot fund a build before landing")
	carry.flights.append({"kind":"wood","from":carry.STOCK,"to":"storage_stone","units":1})
	check(book.stored.wood==2 and carry.available_on_shelf("wood")==1,"scheduled outgoing subtracts from spendable shelf wood before ledger debit")
	check(book.snapshot()==snap,"native read is nonmutating")
	carry.flights.pop_back()
	check(carry.available_on_shelf("wood")==2,"cancelling outbound restores available quota, not ledger units")
	carry.flights.clear()
	assert(book.deposit("wood"))
	check(carry.available_on_shelf("wood")==3 and book.stored.wood==3 and book.carried.wood==1,"only actual landing increases availability")
	fund(book,"storage_stone")
	check(book.storage_open("stone"),"paid reinforcement opens mineral storage")
	for i in 2: assert(book.collect("shelf-current-stone" + str(i),"stone"))
	assert(book.deposit("stone"))
	carry.flights.append({"kind":"wood","from":carry.STOCK,"to":"storage_meat","units":1})
	check(book.stored.stone==1 and carry.available_on_shelf("stone")==1,"reservation is typed; wood cannot reduce stone")
	carry.finished_goods.free()
	carry.free()
	quit(1 if failures else 0)
