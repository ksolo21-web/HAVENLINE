extends SceneTree
const Book=preload("res://field_inventory.gd")
const Progress=preload("res://field_progression.gd")
const EARLY:=["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]
const MACHINES:=["camp_cooker","saw_bench","quarry_drill"]
const LINES:=["meal_conveyor","supply_conveyors"]
var checks:={}
var counter:=0

func _initialize() -> void:call_deferred("run")

func new_book():
	var b=Book.new()
	assert(b.configure(Progress.offers()))
	return b

func buy(b,id:String,spend:Dictionary) -> bool:
	if not b.offer_open(id):return false
	for kind:String in b.remaining(id):
		var n:int=b.remaining(id)[kind]
		for j in n:
			counter+=1
			if not b.collect("synthetic-bill-probe-%d"%counter,kind):return false
		if not b.payment(id,kind,false,n):return false
		spend[kind]=spend.get(kind,0)+n
	return b.complete(id)

func row(order:Array) -> Dictionary:
	var b=new_book()
	var total:={}
	var bill:={}
	var trace:=[]
	for id:String in order:
		bill[id]=b.remaining(id)
		if not buy(b,id,total):return {"blocked":id}
		trace.append(id)
	var snap:Dictionary=b.snapshot()
	var gate=new_book()
	var restored:bool=gate.restore(snap) and gate.build_order==b.build_order and gate.settlement.truck_quote==b.settlement.truck_quote and gate.paid==b.paid
	return {"order":trace,"total_bundles":total,"quote":b.settlement.truck_quote,"truck_bill":bill.get("snow_truck",{}),"restore":restored,"paid":b.paid}

func run() -> void:
	var b=new_book()
	checks["only hearth payable before first expansion"] = Progress.OFFERS.keys().filter(func(k):return b.offer_open(k))==["center_hearth"]
	var tally:={}
	checks["hearth and west expansion do not depend on unavailable storage"] = not b.storage_open("stone") and buy(b,"center_hearth",tally) and buy(b,"expansion_1",tally)
	checks["reinforced and advanced tiers cannot skip the sequential starter purchase"] = not b.offer_open("storage_stone") and not b.offer_open("storage_meat") and not b.offer_open("expansion_2")
	checks["starter shelf takes meat and fuel before it can take stone"] = buy(b,"storage_wood",tally) and b.storage_open("meat") and b.storage_open("fuel") and not b.storage_open("stone")
	checks["second expansion still barred with reinforced storehouse only"] = buy(b,"storage_stone",tally) and b.storage_open("stone") and not b.offer_open("expansion_2")
	checks["advanced storehouse completes eastern expansion prerequisites"] = buy(b,"storage_meat",tally) and b.offer_open("expansion_2")
	var camp:=row(EARLY)
	var k:=row(EARLY+["camp_cooker"])
	var m:=row(EARLY+MACHINES)
	var bare_truck:=row(EARLY+["snow_garage","snow_truck"])
	var garage_first:=row(EARLY+MACHINES+["snow_garage"]+LINES+["snow_truck"])
	var lines_first:=row(EARLY+MACHINES+LINES+["snow_garage","snow_truck"])
	var one_belt:=row(EARLY+MACHINES+["supply_conveyors","snow_garage","meal_conveyor","snow_truck"])
	checks["pre-garage order, not pre-truck order, sets the price"] = garage_first.quote=="standard" and one_belt.quote=="standard" and lines_first.quote=="automated"
	checks["same final work and same truck cost six more wood and four more stone when both belts are first"] = garage_first.truck_bill=={"wood":24,"stone":16} and lines_first.truck_bill=={"wood":30,"stone":20} and not lines_first.truck_bill.has("metal")
	checks["all rows obey native payment and round-trip their snapshot"] = [camp,k,m,bare_truck,garage_first,lines_first,one_belt].all(func(x):return x.get("restore",false))
	checks["vehicle can be bought without cooker, belts or watchtower in current rules"] = bare_truck.order==EARLY+["snow_garage","snow_truck"]
	checks["current T12 planning numbers are physical bundles not UI units"] = Progress.units(1)==10 and Progress.units(lines_first.truck_bill.wood-garage_first.truck_bill.wood)==60
	for rec in [camp,k,m,bare_truck,garage_first,lines_first,one_belt]:rec.erase("paid")
	print("T12_WORLD1_LIVE_BILLS ",JSON.stringify({"checks":checks,"east":camp,"cooker":k,"machines":m,"bare_truck":bare_truck,"garage_first":garage_first,"lines_first":lines_first,"one_belt":one_belt,"basic_survivor_wood":Progress.SURVIVOR_BUNDLES,"prerequisites":Progress.PREREQUISITES,"retail_base_bundles":Progress.OFFERS}))
	quit(1 if checks.values().has(false) else 0)
