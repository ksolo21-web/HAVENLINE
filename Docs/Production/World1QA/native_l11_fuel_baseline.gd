extends "res://tests/qa_t11_basic_placement.gd"

func writer(profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood"]:
		open_site(id)
	var book = field.inventory
	verify("starter storehouse opens with no truck coal or fuel", field.depot.house.tier==1 and not field.snow_truck.owned() and book.stored.coal==0 and book.stored.fuel==0)
	verify("raw ore cannot pose as a refined fuel pickup", not book.collect("world1-false-fuel","fuel"))
	for i in 3: verify("typed crude receipt-%d" % i, book.collect("world1-crude-fixture-%d" % i,"crude_oil"))
	verify("fixture crude deposited in real storehouse ledger", book.deposit("crude_oil",3))
	field.carry.sync()
	var duration: float = book.Settlement.REFINERY_SECONDS
	field.depot.advance_refinery(duration * .5)
	verify("unfinished cycle does not credit fuel", book.stored.fuel==0 and book.stored.crude_oil==3)
	field.depot.advance_refinery(duration * .5)
	for i in 2: field.depot.advance_refinery(duration)
	field.depot.advance_refinery(duration)
	verify("three crude give three fuel before truck ownership without coal", book.stored.fuel==3 and book.stored.crude_oil==0 and book.stored.coal==0 and not field.snow_truck.owned())
	verify("each batch has exactly one native receipt", book.settlement.refinery.batches==3 and [1,2,3].all(func(n): return book.collected.get(book.Settlement.REFINERY_TOKEN + str(n))=="fuel") and not book.collected.has(book.Settlement.REFINERY_TOKEN+"4"))
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify("typed outputs committed", not field.persist_blocked and field.last_good.stored.fuel==3)
	report={"fuel":book.stored.fuel,"coal":book.stored.coal,"cycles":book.settlement.refinery.batches,"seconds_each":duration}
	var witness := FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
	witness.store_string(JSON.stringify(report))
	witness.close()

func placement_cold(profile: String) -> void:
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("t11-placement-witness.json")))
	var book = field.inventory
	verify("new process loads all three fuel with original stock retained", not field.persist_blocked and int(book.stored.fuel)==int(saved.fuel) and int(book.stored.coal)==0 and int(book.stored.crude_oil)==0 and int(book.settlement.refinery.batches)==3)
	verify("new process still has no truck", not field.snow_truck.owned())
