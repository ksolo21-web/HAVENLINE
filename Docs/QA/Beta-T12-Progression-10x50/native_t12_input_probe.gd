extends SceneTree
const Book=preload("res://field_inventory.gd")
const Progress=preload("res://field_progression.gd")
const Settle=preload("res://field_settlement.gd")
var checks:Dictionary={}

func fund(book:Book,id:String) -> bool:
	if not book.offer_open(id):
		return false
	for kind:String in book.remaining(id):
		var n:int=book.remaining(id)[kind]
		for i in range(n):
			if not book.collect("native-probe-%s-%s-%d"%[id,kind,i],kind):
				return false
		if n>0 and not book.payment(id,kind,false,n):
			return false
	return book.complete(id)

func _initialize() -> void:
	var book=Book.new()
	checks["native catalogue and settlement start"]=book.configure(Progress.offers())
	checks["no prebuilt starter storage"]=not book.storage_open("wood") and not book.storage_open("meat") and not book.storage_open("fuel")
	checks["pay hearth then expand and buy starter"]=fund(book,Progress.HEARTH) and fund(book,Progress.FIRST) and fund(book,"storage_wood")
	checks["starter admits wood meat and fuel but no minerals"]=book.storage_open("wood") and book.storage_open("meat") and book.storage_open("fuel") and not book.storage_open("stone") and not book.storage_open("metal")
	checks["first meat and fuel actually enter warehouse"]=book.collect("probe-meat","meat") and book.deposit("meat") and book.collect("probe-fuel","fuel") and book.deposit("fuel") and book.stored.meat==1 and book.stored.fuel==1
	checks["reinforcement unlocks typed mineral deposits"]=fund(book,"storage_stone") and book.collect("probe-stone","stone") and book.deposit("stone") and book.storage_open("coal") and book.storage_open("slate") and book.storage_open("metal")
	checks["advanced prerequisite is not initial meat access"]=fund(book,"storage_meat") and Progress.house_tier(book)==3 and book.stored.meat==1 and book.stored.fuel==1 and book.stored.stone==1
	var fresh=Book.new()
	checks["stock and tier survive native in-memory snapshot restore"]=fresh.configure(Progress.offers()) and fresh.restore(book.snapshot()) and Progress.house_tier(fresh)==3 and fresh.stored==book.stored
	var old_order=["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","watchtower","orbit_upgrade"]
	var state={"rescued":true,"worker_deliveries":1,"served":1,"processed_wood":1,"processed_stone":1,"owl_hits":1}
	checks["old readiness ingredients alone do not permit new Continue"]=not Settle.ready_to_continue(state,old_order)
	checks["new Continue still requires each of the added machines"]=not Settle.ready_to_continue(state,old_order+["camp_cooker","saw_bench"])
	checks["all existing facts can meet native live readiness"]=Settle.ready_to_continue(state,old_order+["camp_cooker","saw_bench","quarry_drill"])
	state.served=0
	checks["purchase alone is not enough without actual served receipt"]=not Settle.ready_to_continue(state,old_order+["camp_cooker","saw_bench","quarry_drill"])
	var ok=not checks.values().has(false)
	print("T12_FACTS ",JSON.stringify({"checks":checks,"passed":ok,"native_save_written":false,"new_T12_levels_assigned":false}))
	quit(0 if ok else 1)
