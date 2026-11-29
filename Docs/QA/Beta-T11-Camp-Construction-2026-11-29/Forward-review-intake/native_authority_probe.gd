extends SceneTree
const Book = preload("res://field_inventory.gd")
const Progress = preload("res://field_progression.gd")
const HISTORICAL_FOUNDATION := "framework_anchor_seed_to_foundation"
const HISTORICAL_REINFORCED := "framework_anchor_foundation_to_reinforced"
var checks:Dictionary={}

func collect(book:Book, kind:String, amount:int, prefix:String) -> bool:
	for i in range(amount):
		if not book.collect(prefix+str(i),kind): return false
	return true

func _initialize() -> void:
	var b:=Book.new()
	var offers:=Progress.offers()
	checks["exact native offer catalogue loads"]=b.configure(offers)
	var empty:=b.snapshot()
	checks["historical foundation and reinforced recipes are not native offers"]=(not offers.has(HISTORICAL_FOUNDATION)
		and not offers.has(HISTORICAL_REINFORCED) and not b.offer_open(HISTORICAL_FOUNDATION))
	checks["unsupported T10 ids fail without touching balances"]=(not b.payment(HISTORICAL_FOUNDATION,"wood",true)
		and not b.payment(HISTORICAL_REINFORCED,"wood",false) and b.snapshot()==empty)
	# Reuse native existing bill as shape-only sample; never propose a T11 price.
	var extended:=offers.duplicate(true)
	extended[HISTORICAL_FOUNDATION]=offers[Progress.HEARTH].duplicate()
	checks["adding a catalogue key alone is rejected by native staged configuration"]=not Book.new().configure(extended)
	var hearth_quantity:=int(offers[Progress.HEARTH].wood)
	checks["existing hearth fixture seeds exact native carried requirement"]=collect(b,"wood",hearth_quantity,"hearth")
	checks["starter hearth cannot use stored-only path before storage is open"]=not b.storage_open("wood") and not b.payment(Progress.HEARTH,"wood",true)
	checks["existing native path accepts and persists partial carried payments in the ledger"]=(b.payment(Progress.HEARTH,"wood",false,1)
		and b.carried.wood==hearth_quantity-1 and b.paid[Progress.HEARTH].wood==1 and not b.complete(Progress.HEARTH)
		and not b.build_order.has(Progress.HEARTH))
	var resumed:=Book.new()
	checks["native snapshot restores the unfinished partial bill"]=(resumed.configure(offers) and resumed.restore(b.snapshot())
		and resumed.paid[Progress.HEARTH].wood==1 and resumed.carried.wood==hearth_quantity-1)
	checks["last native contribution creates one completion"]=(resumed.payment(Progress.HEARTH,"wood",false,hearth_quantity-1)
		and resumed.complete(Progress.HEARTH) and resumed.build_order.count(Progress.HEARTH)==1)
	var completed:=resumed.snapshot()
	checks["same native payment again refuses debit without changing anything"]=(not resumed.payment(Progress.HEARTH,"wood",false)
		and resumed.snapshot()==completed)
	checks["native bundle and visible quantity are explicitly distinct"]=(Book.display_units("wood",1)==10 and Book.display_units("fuel",1)==1)
	print("T11_NATIVE_AUTHORITY ",JSON.stringify({"checks":checks,"passed":not checks.values().has(false),
		"native_existing_hearth_only":true,"t11_shipping_recipe_tested":false,"save_disk_touched":false}))
	quit(1 if checks.values().has(false) else 0)
