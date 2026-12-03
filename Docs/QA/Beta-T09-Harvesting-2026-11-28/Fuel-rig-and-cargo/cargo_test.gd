extends "res://tests/qa_storage_stream.gd"

func packet_bounds(kind: String) -> AABB:
	var output: Array[AABB] = []
	var present: Array = field.carry.pieces[field.carry.HAND + "/" + kind]
	for unit: Node3D in present:
		if unit.visible:
			field.carry._sample_bounds(unit, Transform3D.IDENTITY, output)
	var bounds := output[0]
	for box in output: bounds = bounds.merge(box)
	return bounds

func route() -> void:
	for id in ["center_hearth","expansion_1","storage_wood"]: open_site(id)
	field.actor.position = field.depot.APRON + Vector3(0,0,2.05)
	var paid: Dictionary = field.inventory.paid.duplicate(true)
	for row in [["wood",10],["meat",20],["stone",4],["fuel",17]]: supply(row[0],row[1])
	field.carry.sync()
	var can := packet_bounds("fuel")
	var wood := packet_bounds("wood")
	var meat := packet_bounds("meat")
	var stone := packet_bounds("stone")
	verify("Authored can is compact and centered behind the pack", absf(can.get_center().x)<.01 and can.position.z>-.80 and can.end.y<1.005)
	verify("Fuel does not overlap the occupied wood meat or stone bays", not can.intersects(wood) and not can.intersects(meat) and not can.intersects(stone))
	verify("Seventeen fuel retain full custody behind one physical can",field.inventory.carried.fuel==17 and field.carry.presented.fuel==1 and field.carry.fuel_bracket.visible)
	measurements["loaded"] = {"fuel_bounds":str(can),"wood_bounds":str(wood),"meat_bounds":str(meat),"stone_bounds":str(stone),"logical_fuel":field.inventory.carried.fuel}
	camera = field.camera
	var reached := await walk_to(field.depot.APRON + Vector3(0,0,.12))
	for i in 110: await physics_frame
	verify("Normal touch reaches the current loading apron",reached and field.depot.at_apron(field.actor.position))
	verify("Seventeen fuel and the mixed stock transfer once",field.inventory.stored.fuel==17 and field.inventory.stored.wood==10 and field.inventory.stored.meat==20 and field.inventory.carried.stone==4 and field.inventory.paid==paid)
	verify("An emptied fuel bracket hides and stone stays visible",field.inventory.carried.fuel==0 and not field.carry.fuel_bracket.visible and field.carry.presented.stone>0)
	measurements["final"]={"carried":field.inventory.carried.duplicate(),"stored":field.inventory.stored.duplicate()}
	field._persist_world()
