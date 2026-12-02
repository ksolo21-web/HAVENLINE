extends SceneTree
const Inventory = preload("res://field_inventory.gd")
const Progress = preload("res://field_progression.gd")
var checks := {}
var outcomes := {}
func check(label: String, ok: bool) -> void:
	checks[label] = ok
func fill(book, id: String) -> bool:
	for key: String in book.remaining(id):
		var due: int = book.remaining(id)[key]
		for i: int in due:
			if not book.collect("seed-%s-%s-%d" % [id,key,i],key): return false
		if due > 0 and not book.payment(id,key,false,due): return false
	return book.complete(id)
func try_deposit(book, id: String) -> Dictionary:
	var before_stock: int = book.carried.wood
	var before_paid: int = book.paid[id].wood
	var offered: bool = book.offer_open(id)
	var accepted: bool = book.payment(id,"wood",false,1)
	return {"open":offered,"accepted":accepted,"spent":before_stock-book.carried.wood,"paid_delta":book.paid[id].wood-before_paid}
func _initialize() -> void:
	var book := Inventory.new()
	check("live catalog and progression initialized",book.configure(Progress.offers()) and book.staged)
	check("fresh campaign is L1",book.settlement.level == 1)
	check("carry adequate wood for negative control",book.collect("offer-probe-stock","wood"))
	for id: String in ["watchtower","quarry_drill","snow_garage","snow_truck"]:
		check("fresh "+id+" closed with no debit",try_deposit(book,id)=={"open":false,"accepted":false,"spent":0,"paid_delta":0})
	for id: String in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker","saw_bench"]:
		check("normal ledger payment completes "+id,fill(book,id))
	check("still in L1 after completing saw",book.settlement.level==1)
	check("truck stays closed before garage",try_deposit(book,"snow_truck")=={"open":false,"accepted":false,"spent":0,"paid_delta":0})
	for id: String in ["watchtower","quarry_drill","snow_garage"]:
		check("additional wood available for "+id,book.collect("attempt-"+id,"wood"))
		outcomes[id]=try_deposit(book,id)
		check("observed L1 tender for "+id,outcomes[id]=={"open":true,"accepted":true,"spent":1,"paid_delta":1})
	check("garage completes through normal ledger tender",fill(book,"snow_garage"))
	check("wood available for truck attempt",book.collect("attempt-truck","wood"))
	outcomes["snow_truck"]=try_deposit(book,"snow_truck")
	check("observed L1 tender for truck",outcomes.snow_truck=={"open":true,"accepted":true,"spent":1,"paid_delta":1} and book.settlement.level==1)
	check("a paid garage with truck tender retains standard quote",book.settlement.truck_quote=="standard")
	var failed := checks.values().count(false)
	print("F23_OFFER_WITNESS ",JSON.stringify({"checks":checks,"observed_l1_deposits":outcomes,"failed":failed}))
	quit(1 if failed else 0)
