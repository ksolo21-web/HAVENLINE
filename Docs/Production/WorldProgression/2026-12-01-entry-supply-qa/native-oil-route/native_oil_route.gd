extends "res://tests/qa_t11_basic_placement.gd"

func transit(target: Vector3, tolerance := .2, limit := 900) -> bool:
	for i in limit:
		if move_to([target.x, target.z], tolerance): return true
		await physics_frame
	steer(Vector2.ZERO)
	print("ROUTE_STUCK at=",field.actor.position," target=",target," hp=",field.player_hp)
	return false

func writer(profile: String) -> void:
	for id in ["center_hearth", "expansion_1", "storage_wood"]: open_site(id)
	var book = field.inventory
	var oil = field.fuel_salvage
	var gate: Vector3 = field.gates[1].global_position
	var stock0: int = oil.supply
	var start_time: float = field.simulation_time
	var before: Dictionary = book.paid.duplicate(true)
	verify("only prerequisite sites staged; no oil, fuel, coal, truck, or prior refinery cycle", book.build_order == ["center_hearth","expansion_1","storage_wood"] and book.carried.crude_oil==0 and book.stored.crude_oil==0 and book.stored.fuel==0 and book.stored.coal==0 and book.settlement.refinery.batches==0 and not field.snow_truck.owned())
	var interior := gate + Vector3(-1.25,0,0)
	var exterior := gate + Vector3(2.3,0,0)
	print("ROUTE_START ",field.actor.position," gate=",gate)
	for target: Vector3 in [Vector3(6,0,6.6),Vector3(10.0,0,5.7),exterior, Vector3(11.45,0,-3.8), Vector3(13.15,0,-8.4), oil.SITE + Vector3(0,0,1.25)]:
		if not await transit(target,.13,600):
			verify("outbound touch waypoints reachable",false)
			return
	verify("outbound touch goes around the camp and reaches oil well on foot", not field.snow_truck.mounted and not field.field_env.is_inside_camp(field.actor.position))
	var approach_time: float = field.simulation_time - start_time
	var saw_contact:=false
	for i in 180:
		await physics_frame
		if oil.supply<stock0: saw_contact=true
		if book.carried.crude_oil>0: break
	print("OIL ",oil.supply," feet=",field.actor.position," selected=",field.context.selected()," error=",oil.last_contact_error," carried=",book.carried.crude_oil," dumps=",field.drops.keys())
	verify("native pry reduced oil well stock and player picked up the physical crude",saw_contact and book.carried.crude_oil>0 and book.stored.fuel==0)
	if book.carried.crude_oil<1: return
	for target: Vector3 in [Vector3(13.15,0,-8.4),Vector3(11.45,0,-3.8),exterior,interior]:
		if not await transit(target,.18,600):
			verify("return touch waypoints reachable",false)
			return
	verify("return touch re-enters camp across the east gate with crude still carried",field.field_env.is_inside_camp(field.actor.position) and book.carried.crude_oil>0)
	for target: Vector3 in [Vector3(2.8,0,1.15),Vector3(0.6,0,1.65),Vector3(-3.05,0,1.50),field.depot.APRON]:
		if not await transit(target,.18,600):
			verify("return touch waypoints reachable",false)
			return
	for i in 600:
		await physics_frame
		if book.carried.crude_oil == 0 and book.stored.crude_oil==0 and book.stored.fuel>0: break
	var units: int=stock0-oil.supply
	var crude_ids: Array = book.collected.keys().filter(func(k): return book.collected[k]=="crude_oil")
	verify("real storehouse refined every extracted drum before truck ownership and with zero coal",units>0 and book.carried.crude_oil==0 and book.stored.crude_oil==0 and book.stored.fuel==units and book.stored.coal==0 and book.settlement.refinery.batches==units and not field.snow_truck.owned())
	verify("crude ids came from actual world drops and no extra plot purchase",crude_ids.size()==units and crude_ids.all(func(k):return String(k).begins_with("crude_oil-")) and book.paid==before)
	var recorded: Array = field.events.filter(func(e): return e.event in ["extract_crude_oil","drop_crude_oil","deposit_crude_oil"])
	verify("field logs record ordered extraction, ground landing and deposit", recorded.map(func(e):return e.event)==["extract_crude_oil","drop_crude_oil","deposit_crude_oil"])
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify("native journal committed without failure",not field.persist_blocked and field.last_good.stored.fuel==units)
	report={"fuel":units,"oil_stock":oil.supply,"crude_ids":crude_ids,"return_position":str(field.actor.position),"final_hp":field.player_hp,"approach_seconds":snappedf(approach_time,.001),"route_and_refine_seconds":snappedf(field.simulation_time-start_time,.001),"events":recorded}
	var witness:=FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
	witness.store_string(JSON.stringify(report))
	witness.close()

func placement_cold(profile: String) -> void:
	var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("t11-placement-witness.json")))
	var book=field.inventory
	verify("fresh process restores refined fuel, its exact batch count, and depleted oil well",not field.persist_blocked and book.stored.fuel==int(saved.fuel) and book.settlement.refinery.batches==int(saved.fuel) and field.fuel_salvage.supply == int(saved.oil_stock))
	verify("fresh process preserves all actual crude receipts and zero residual crude/coal",saved.crude_ids.all(func(id):return book.collected.get(id)=="crude_oil") and book.stored.crude_oil==0 and book.carried.crude_oil==0 and book.stored.coal==0 and not field.snow_truck.owned())
	report=saved
