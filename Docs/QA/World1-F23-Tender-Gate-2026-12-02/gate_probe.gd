extends SceneTree
const Inventory = preload("res://field_inventory.gd")
const Progress = preload("res://field_progression.gd")
const EARLY = ["watchtower","quarry_drill","snow_garage","snow_truck"]
var results := {}
func check(key: String, ok: bool) -> void: results[key]=ok
func ledger():
	var b := Inventory.new()
	check("production catalogue enabled",b.configure(Progress.offers()) and b.staged)
	return b
func fund(book, kind:String, prefix:String, n:int) -> bool:
	for i: int in n:
		if not book.collect("%s-%s-%d"%[prefix,kind,i],kind): return false
	return true
func pay(book, id:String) -> bool:
	for kind: String in book.remaining(id):
		var n:int=book.remaining(id)[kind]
		if n>0 and (not fund(book,kind,id,n) or not book.payment(id,kind,false,n)): return false
	return book.complete(id)
func prep(book) -> void:
	for id: String in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker","saw_bench"]:
		check("normal prerequisites "+id,pay(book,id))
func write_fixture(book, key:String) -> void:
	var file = FileAccess.open("res://"+key+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(book.snapshot()))
	file.close()
func read_fixture(key:String):
	var result = ledger()
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://"+key+".json"))
	check("old "+key+" snapshot restores",result.restore(data))
	return result
func _initialize() -> void:
	var b = ledger()
	prep(b)
	if "--seed-legacy" in OS.get_cmdline_user_args():
		check("old garage can complete in L1",pay(b,"snow_garage"))
		check("old truck accepts deposit in L1",fund(b,"wood","partial",3) and b.payment("snow_truck","wood",false,3))
		write_fixture(b,"legacy-partial")
		check("old truck can complete in L1",pay(b,"snow_truck"))
		write_fixture(b,"legacy-owned")
	else:
		check("wood stocked in all tender channels",fund(b,"wood","stock",4) and b.deposit("wood",2))
		# Seed the already-rescued helper and a carried bundle only for this in-memory tender test.
		b.settlement.rescued=true
		b.settlement.worker_load.wood=1
		for id:String in EARLY:
			var snapshot:Dictionary=b.snapshot()
			check(id+" L1 prerequisites do not expose offer",not b.offer_open(id))
			check(id+" rejects all eligible tender paths without debit",not b.payment(id,"wood",false) and not b.payment(id,"wood",true) and not b.worker_payment(id,"wood",1) and b.snapshot()==snapshot)
		b.settlement.level=2
		check("L2 makes both station offers eligible",b.offer_open("watchtower") and b.offer_open("quarry_drill"))
		check("L2 permits normal tower tender",b.payment("watchtower","wood",false))
		check("L2 permits normal drill tender",b.payment("quarry_drill","wood",true))
		check("L2 still closes both vehicles",not b.offer_open("snow_garage") and not b.offer_open("snow_truck"))
		b.settlement.level=26
		check("L26 still closes garage",not b.offer_open("snow_garage"))
		b.settlement.level=27
		check("L27 opens garage but still requires it for truck",b.offer_open("snow_garage") and not b.offer_open("snow_truck"))
		check("L27 normal garage purchase opens truck",pay(b,"snow_garage") and b.offer_open("snow_truck"))
		var partial = read_fixture("legacy-partial")
		check("legacy L1 garage remains owned",partial.complete("snow_garage"))
		check("legacy partial truck contract keeps all three wood and quote",partial.paid.snow_truck.wood==3 and partial.settlement.truck_quote== "standard" and not partial.offer_open("snow_truck"))
		partial.settlement.level=27
		check("at L27 old partial contract reopens with same balance",partial.offer_open("snow_truck") and partial.remaining("snow_truck").wood==21)
		var owned = read_fixture("legacy-owned")
		check("old complete truck kept with no second purchase",owned.complete("snow_truck") and not owned.offer_open("snow_truck") and owned.settlement.truck_quote=="standard")
	print("F23_GATE ",JSON.stringify(results))
	quit(1 if results.values().has(false) else 0)
