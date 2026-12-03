extends SceneTree
const Store=preload("res://field_save.gd")
const Registry=preload("res://levels/level_registry.gd")
const GARAGE="snow_garage"
const TRUCK="snow_truck"
const BILL={"metal":32,"fuel":24,"rubber":24,"coal":12}
var failures:=0

func _initialize() -> void:
	call_deferred("run")

func check(label: String, result: bool) -> void:
	print("TRUCK_QUOTE_CHECK ",JSON.stringify({"label":label,"passed":result}))
	if not result: failures+=1

func fund(book, with_bill: Dictionary) -> void:
	for kind in with_bill: book.carried[kind]=with_bill[kind]

func run() -> void:
	var store:=Store.new()
	var book:=Store.Inventory.new()
	if not book.configure(Registry.campaign_offers()) or not store.configure(OS.get_cmdline_user_args()) or store.load_into(book)!=OK:
		check("earned save opens",false)
		quit(2)
		return
	check("earned save contains both earlier conveyor receipts and no garage",
		book.settlement.level==11 and not book.complete(GARAGE) and
		Store.Progress.LINES.all(func(id):return id in book.build_order))
	book.settlement.level=27
	# Only the future bill, future material stock and simulated entry level are
	# staged. The public garage payment and quote transition remain unchanged.
	book.costs[GARAGE]=Registry.VEHICLE_BILLS[GARAGE].duplicate()
	book.paid[GARAGE]={"wood":0,"stone":0,"planks":0,"blocks":0}
	book.configured_costs[TRUCK]=BILL.duplicate()
	book.costs[TRUCK]=BILL.duplicate()
	book.paid[TRUCK]={"metal":0,"fuel":0,"rubber":0,"coal":0}
	book.stored["rubber"]=0
	check("truck remains locked until garage tender",not book.offer_open(TRUCK))
	var garage:Dictionary=book.costs[GARAGE].duplicate()
	fund(book,garage)
	for kind in ["planks","blocks"]: book.settlement.hand_products[kind]=garage[kind]
	for kind in garage:
		check("public garage payment accepts "+kind,book.payment(GARAGE,kind,false,garage[kind]))
	check("final debit completes garage and appends its real receipt",book.complete(GARAGE) and book.build_order[-1]==GARAGE)
	check("real garage payment chooses automated quote",not book.settlement.truck_quote.is_empty() and book.costs[TRUCK]=={"metal":34,"fuel":24,"rubber":24,"coal":12})
	fund(book,BILL)
	for kind in BILL:
		check("public truck payment accepts published quantity for "+kind,book.payment(TRUCK,kind,false,BILL[kind]))
	check("published bill leaves two metal outstanding",book.remaining(TRUCK).metal==2 and not book.complete(TRUCK))
	book.carried.metal=2
	check("two extra metal completes first public truck tender",book.payment(TRUCK,"metal",false,2) and book.complete(TRUCK))
	book.settlement.vehicle.purchases=1
	book.settlement.vehicle.hp=100
	check("wreck is recorded through public vehicle flow",book.vehicle_wreck(true))
	fund(book,BILL)
	check("published repurchase bill is refused without consuming resources",not book.vehicle_repurchase() and BILL.keys().all(func(k):return book.carried[k]==BILL[k]))
	book.carried.metal=34
	check("repurchase with surcharge charges 34 exactly once",book.vehicle_repurchase() and book.settlement.vehicle.spent.metal==34 and book.settlement.vehicle.purchases==2 and not book.vehicle_repurchase())
	print("TRUCK_QUOTE_RESULT ",JSON.stringify({"failures":failures}))
	quit(1 if failures else 0)
