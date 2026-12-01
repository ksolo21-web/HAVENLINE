extends "res://tests/qa_t11_basic_placement.gd"

func transit(target: Vector3, tolerance := .24, limit := 4200) -> bool:
	var prior: Vector3=field.actor.position
	var safe := prior
	var tries := 0
	for i in limit:
		if i%42==0:
			if prior.distance_to(field.actor.position)<.45 and i>0 and safe==prior:
				tries+=1
				var toward: Vector3=(target-field.actor.position).normalized()
				var side:=toward.cross(Vector3.UP) * (1.0 if tries%2==1 else -1.0)
				safe=field.actor.position+side*(1.65+.65*floorf((tries-1)/2.))+toward*.55
				if not field.field_env.travel_clear(field.actor.position,safe,.32):
					safe=field.actor.position-side*2.5
			else:
				safe=field.actor.position
			prior=field.actor.position
		var aim:=safe if not safe.is_equal_approx(prior) else target
		if move_to([aim.x,aim.z], tolerance) and aim==target: return true
		await physics_frame
	steer(Vector2.ZERO)
	print("ROUTE_STUCK at=",field.actor.position," target=",target," hp=",field.player_hp)
	return false

func gather_coal(profile: String) -> void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone"]: open_site(id)
	await physics_frame
	var terrain=field.world_landscape
	var all: Array = []
	for x in range(-7,8):
		for z in range(-7,8):
			for row: Dictionary in terrain.describe_chunk(Vector2i(x,z)):
				if row.kind=="coal": all.append(row)
	all.sort_custom(func(a,b):return a.position.length_squared()<b.position.length_squared())
	for r:Dictionary in all.slice(0,8): print("BANK ",r.id," ",r.position," radius=",r.position.length()," straight=",field.river.travel_clear(Vector2(0,6),Vector2(r.position.x,r.position.z),.32))
	report={"banks":all.slice(0,8).map(func(r):return [r.id,str(r.position)])}
	verify("nearest authored and seeded coal access lies at least 128m from camp origin",not all.is_empty() and all[0].position.length()>=128.)
	verify("Tier 2 mineral bin opens with zero coal and no truck",field.inventory.storage_open("coal") and field.inventory.stored.coal==0 and not field.snow_truck.owned())
	var book=field.inventory
	var records:Array=[]
	var gate:Vector3=field.gates[1].global_position
	var paid:Dictionary=book.paid.duplicate(true)
	for n in 3:
		var selected:Dictionary=all[n]
		var site:Vector3=selected.position
		var before:int=book.stored.coal
		var begun:float=field.simulation_time
		var route:Array = [] if n==0 else [Vector3(-3.05,0,1.50),Vector3(.6,0,1.65),Vector3(2.8,0,1.15),gate-Vector3(1.25,0,0),gate+Vector3(2.3,0,0)]
		route.append_array([Vector3(10,0,9),site-Vector3(1.8,0,.68)])
		for at:Vector3 in route:
			if not await transit(at):
				verify("outbound coal bank %d"%n,false)
				return
		var source=field.lifecycle.loaded.get(selected.id)
		verify("touch streams actual coal bank %d"%n,is_instance_valid(source) and source.get_meta("resource_kind")=="coal")
		for frame in 420:
			await physics_frame
			if book.carried.coal>=9:break
		var tokens: Array=book.collected.keys().filter(func(k):return book.collected[k]=="coal")
		var coal_here: int=book.carried.coal
		verify("native coal bank %d yielded unseeded physical resource"%n,coal_here>=7 and tokens.size()==before+coal_here)
		if coal_here<7:return
		for at:Vector3 in [Vector3(10.0,0,8.9),gate+Vector3(2.3,0,0),gate-Vector3(1.25,0,0),Vector3(2.8,0,1.15),Vector3(.6,0,1.65),Vector3(-3.05,0,1.50),field.depot.APRON]:
			if not await transit(at):
				verify("return from coal bank %d"%n,false)
				return
		for i in 500:
			await physics_frame
			if book.carried.coal==0 and book.stored.coal==before+coal_here:break
		verify("normal unload from coal bank %d deposited its exact load"%n,book.carried.coal==0 and book.stored.coal==before+coal_here and book.paid==paid and not field.snow_truck.owned())
		records.append({"bank":selected.id,"coal":coal_here,"seconds":snappedf(field.simulation_time-begun,.001)})
		print("COAL trip=",n," bank=",selected.id," gathered=",coal_here," total=",book.stored.coal," hp=",field.player_hp)
	verify("the new target of 22 coal is available on foot",book.stored.coal>=22 and book.carried.coal==0)
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify("native journal accepted all coal",not field.persist_blocked and field.last_good.stored.coal==book.stored.coal)
	var tokens:Array=book.collected.keys().filter(func(k):return book.collected[k]=="coal")
	report.merge({"units":book.stored.coal,"tokens":tokens,"trips":records})
	var witness:=FileAccess.open(profile.path_join("coal-witness.json"),FileAccess.WRITE)
	witness.store_string(JSON.stringify(report))
	witness.close()

func writer(profile: String) -> void:
	await gather_coal(profile)
	if not FileAccess.file_exists(profile.path_join("coal-witness.json")) or checks.values().has(false): return
	await gather_oil(profile)

func gather_oil(profile: String) -> void:
	var book = field.inventory
	var oil = field.fuel_salvage
	var gate: Vector3 = field.gates[1].global_position
	var stock0: int = oil.supply
	verify("original physical oil well starts with ten drums",stock0==10)
	var coal:int=book.stored.coal
	var start_time: float = field.simulation_time
	var before: Dictionary = book.paid.duplicate(true)
	verify("native coal is already banked; no starting oil, fuel, truck or refinery cycle", coal>=22 and book.carried.crude_oil==0 and book.stored.crude_oil==0 and book.stored.fuel==0 and book.settlement.refinery.batches==0 and not field.snow_truck.owned())
	var interior := gate + Vector3(-1.25,0,0)
	var exterior := gate + Vector3(2.3,0,0)
	var reached_well := true
	var returned_with_cargo := true
	var gathered := true
	var per_trip: Array = []
	var recorded: Array = []
	var refill_wait := 0.0
	var approach_time := 0.0
	for trip in 18:
		var trip_start: float = field.simulation_time
		if oil.supply==0:
			var till:float=field.simulation_time
			for frame in 5700:
				await physics_frame
				if oil.supply>0:break
			refill_wait=field.simulation_time-till
			verify("empty well replenishes during played time before next departure",oil.supply==10 and refill_wait>0 and refill_wait<=91. and book.carried.crude_oil==0)
			if oil.supply!=10:return
		var outward: Array = [Vector3(-3.05,0,1.50),Vector3(.6,0,1.65),Vector3(2.8,0,1.15),interior,exterior]
		outward.append_array([Vector3(11.45,0,-3.8),Vector3(13.15,0,-8.4),oil.SITE+Vector3(0,0,1.25)])
		for target: Vector3 in outward:
			if not await transit(target,.13,600):
				verify("outbound trip %d joystick waypoints reached" % trip,false)
				return
		reached_well = reached_well and not field.snow_truck.mounted and not field.field_env.is_inside_camp(field.actor.position)
		if trip==0: approach_time=field.simulation_time-start_time
		var tries:=0
		for attempt in 5:
			tries+=1
			for i in 400:
				await physics_frame
				if book.carried.crude_oil>0:break
			if book.carried.crude_oil>0:break
			print("REAPPROACH trip=",trip," attempt=",attempt," feet=",field.actor.global_position," hp=",field.player_hp," face=",oil.working_face(field.actor.global_position))
			for target:Vector3 in [oil.SITE+Vector3(0,0,4.1),oil.SITE+Vector3(0,0,1.25)]:
				if not await transit(target,.12,480):break
		print("OIL tries=",tries," trip=",trip," stock=",oil.supply," selected=",field.context.selected()," carried=",book.carried.crude_oil," hp=",field.player_hp)
		gathered = gathered and book.carried.crude_oil==1 and book.stored.fuel==trip and book.stored.coal==coal
		if not gathered:
			verify("trip %d native pry and physical pickup" % trip,false)
			return
		recorded.append_array(field.events.filter(func(e):return e.t>=trip_start-.001 and e.event in ["extract_crude_oil","drop_crude_oil"]))
		var pickup_t:float=field.simulation_time
		for target: Vector3 in [Vector3(13.15,0,-8.4),Vector3(11.45,0,-3.8),exterior,interior]:
			if not await transit(target,.18,600):
				verify("return trip %d joystick waypoints reached" % trip,false)
				return
		returned_with_cargo = returned_with_cargo and field.field_env.is_inside_camp(field.actor.position) and book.carried.crude_oil==1
		for target: Vector3 in [Vector3(2.8,0,1.15),Vector3(0.6,0,1.65),Vector3(-3.05,0,1.50),field.depot.APRON]:
			if not await transit(target,.18,600):
				verify("return trip %d depot waypoints reached" % trip,false)
				return
		for i in 600:
			await physics_frame
			if book.carried.crude_oil==0 and book.stored.crude_oil==0 and book.stored.fuel==trip+1 and book.stored.coal==coal: break
		if book.stored.fuel!=trip+1:
			verify("trip %d refined once" % trip,false)
			return
		recorded.append_array(field.events.filter(func(e):return e.t>=pickup_t-.001 and e.event in ["deposit_crude_oil","refine_fuel"]))
		per_trip.append(snappedf(field.simulation_time-trip_start,.001))
	verify("all 18 touch routes reached the actual oil well on foot",reached_well)
	verify("all 18 trips returned through the east gate carrying actual crude",returned_with_cargo)
	verify("native pry reduced oil well stock and player picked up each physical crude",gathered)
	var units: int=per_trip.size()
	var crude_ids: Array = book.collected.keys().filter(func(k): return book.collected[k]=="crude_oil")
	verify("real storehouse refined every extracted drum before truck ownership without spending banked coal",units==18 and book.carried.crude_oil==0 and book.stored.crude_oil==0 and book.stored.fuel==units and book.stored.coal==coal and book.settlement.refinery.batches==units and not field.snow_truck.owned())
	verify("crude ids came from actual world drops and no extra plot purchase",crude_ids.size()==units and crude_ids.all(func(k):return String(k).begins_with("crude_oil-")) and book.paid==before)
	var expected := {"extract_crude_oil":18,"drop_crude_oil":18,"deposit_crude_oil":18,"refine_fuel":18}
	var seen := {"extract_crude_oil":0,"drop_crude_oil":0,"deposit_crude_oil":0,"refine_fuel":0}
	var ordered := true
	for row: Dictionary in recorded:
		seen[row.event] += 1
		ordered = ordered and seen.extract_crude_oil>=seen.drop_crude_oil and seen.drop_crude_oil>=seen.deposit_crude_oil and seen.deposit_crude_oil>=seen.refine_fuel
	verify("18 exact extraction, landing, deposit, and refinery events in causal order",seen==expected and ordered)
	var refinery_ids: Array = book.collected.keys().filter(func(k): return book.collected[k]=="fuel")
	var exact_ids: Array = range(1,19).map(func(n): return book.Settlement.REFINERY_TOKEN+str(n))
	verify("the native ledger records one distinct fuel output per drum", refinery_ids.size()==18 and exact_ids.all(func(id):return refinery_ids.has(id)))
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify("native journal committed without failure",not field.persist_blocked and field.last_good.stored.fuel==units and book.settlement.refinery.batches==18)
	var coal_witness:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("coal-witness.json")))
	report={"coal_leg":coal_witness,"coal":coal,"coal_ids":book.collected.keys().filter(func(k):return book.collected[k]=="coal"),"fuel":units,"oil_stock":oil.supply,"crude_ids":crude_ids,"return_position":str(field.actor.position),"final_hp":field.player_hp,"approach_seconds":snappedf(approach_time,.001),"route_and_refine_seconds":snappedf(field.simulation_time-start_time,.001),"events":recorded,"fuel_ids":refinery_ids,"trip_seconds":per_trip,"refill_wait_seconds":snappedf(refill_wait,.001)}
	var witness:=FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
	witness.store_string(JSON.stringify(report))
	witness.close()

func placement_cold(profile: String) -> void:
	var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("t11-placement-witness.json")))
	var book=field.inventory
	verify("cold reboot preserves both physically gathered materials and zero leftover crude",not field.persist_blocked and book.stored.coal==int(saved.coal) and book.stored.fuel==int(saved.fuel) and book.carried.coal==0 and book.stored.crude_oil==0 and field.fuel_salvage.supply==int(saved.oil_stock))
	verify("all coal and refinery output receipts restore exactly once",saved.coal_ids.size()==int(saved.coal) and saved.coal_ids.all(func(k):return book.collected.get(k)=="coal") and saved.fuel_ids.size()==18 and saved.fuel_ids.all(func(k):return book.collected.get(k)=="fuel") and book.settlement.refinery.batches==18 and not book.collected.has(book.Settlement.REFINERY_TOKEN+"19"))
	for t in 150:await physics_frame
	verify("idle after cold reopen neither consumes coal nor creates extra fuel",not field.persist_blocked and book.stored.coal==int(saved.coal) and book.stored.fuel==18 and not field.snow_truck.owned())
	report=saved

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var profile := Session.Profile.new()
	if not profile.configure(args):
		quit(2)
		return
	field=Scene.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	layout=field.camp_layout
	await physics_frame
	if "--t11-place-read" in args: await placement_cold(profile._dir)
	else: await writer(profile._dir)
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	print("T11_BASIC_PLACEMENT ", JSON.stringify({"pid":OS.get_process_id(),"checks":checks,"checkpoint":report}))
	quit(1 if checks.is_empty() or checks.values().has(false) else 0)
