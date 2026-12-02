extends "res://tests/qa_t11_basic_placement.gd"
func _fund(id:String) -> bool:
	for kind in field.inventory.remaining(id):
		var due: int = field.inventory.remaining(id)[kind]
		if kind in field.inventory.KINDS:
			for index in due:
				field.inventory.collect("%s-%s-fixture-%d"%[id,kind,index],kind)
			if not field.inventory.payment(id,kind,false,due):return false
		else:
			var raw := "wood" if kind=="planks" else "stone"
			field.inventory.settlement["processed_"+raw] += due
			for index in due:
				var token := "%s-%s-fixture-%d"%[id,kind,index]
				field.inventory.collected[token] = raw
			field.inventory.settlement.hand_products[kind] += due
			if not field.inventory.payment(id,kind,false,due):return false
	field._inventory_changed()
	if field.persist_blocked: return false
	field._finish_purchase(id)
	return field.inventory.complete(id)

func writer(profile:String)->void:
	var truck=field.snow_truck
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","snow_garage","snow_truck"]:
		verify("fund "+id,_fund(id))
	for i in 8: await physics_frame
	print("TRUCK INIT ",truck.state()," tier ",field.depot.house.tier, " owned ",truck.owned())
	verify("one owned, healthy truck",truck.owned() and truck.state().purchases==1 and truck.state().hp==truck.MAX_HP and field.depot.house.tier==3)
	truck.body.position=truck.garage.to_global(Vector3(0,0,-4.8))
	truck.body.rotation.y=truck.garage.rotation.y
	verify("out of bay with wood and stone aboard",not truck.parked() and field.inventory.vehicle_collect("legacy-probe-wood","wood") and field.inventory.vehicle_collect("legacy-probe-stone","stone"))
	verify("damage persists through game save",truck.receive_damage(7) and truck.state().hp==truck.MAX_HP-7)
	field.flush_saves()
	var f=FileAccess.open(profile.path_join("returning-truck-witness.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"receipt":field.inventory.paid.snow_truck,"park":truck.state().park,"hp":truck.state().hp,"wood":field.inventory.stored.wood,"stone":field.inventory.stored.stone}))
	f.close()

func placement_cold(profile:String)->void:
	var data=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("returning-truck-witness.json")))
	var truck=field.snow_truck
	verify("cold open retains one owned vehicle and paid garage",not field.persist_blocked and truck.owned() and truck.body.visible and truck.state().purchases==1 and field.inventory.build_order.count("snow_truck")==1 and field.inventory.build_order.count("snow_garage")==1)
	if "--legacy-after-deposit" in OS.get_cmdline_user_args():
		verify("second cold load retains the deposited resources and damage",truck.state().cargo.is_empty() and field.inventory.stored.wood==data.wood+1 and field.inventory.stored.stone==data.stone+1 and truck.state().hp==data.hp)
		return
	verify("cold open retains HP and resource counts",truck.state().hp==int(data.hp) and truck.state().cargo=={"wood":1,"stone":1})
	verify("cold open retains exact purchase receipt",field.inventory.paid.snow_truck.size()==data.receipt.size() and data.receipt.keys().all(func(k):return field.inventory.paid.snow_truck.get(k,-1)==int(data.receipt[k])))
	verify("cold open retains outdoor parking location",not truck.parked() and truck.body.position.distance_to(Vector3(data.park[0],0,data.park[1]))<.02)
	truck._set_parked_transform()
	truck.step(.4)
	field.flush_saves()
	verify("park service banks both cargo resources once",truck.state().cargo.is_empty() and field.inventory.stored.wood==data.wood+1 and field.inventory.stored.stone==data.stone+1 and not field.persist_blocked)
	truck.step(.4)
	verify("remaining parked does not duplicate credit or heal",field.inventory.stored.wood==data.wood+1 and field.inventory.stored.stone==data.stone+1 and truck.state().hp==data.hp)
