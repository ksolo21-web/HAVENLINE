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

func travel(target: Vector3) -> bool:
	var river=field.river
	var current:=Vector2(field.actor.position.x,field.actor.position.z)
	var dest:=Vector2(target.x,target.z)
	if river.travel_clear(current,dest,.32): return await transit(target)
	var near_z:Vector2=river.banks_at(current.x)
	var far_z:Vector2=river.banks_at(dest.x)
	var current_side:int=0 if current.y<(near_z.x+near_z.y)*.5 else 1
	var dest_side:int=0 if dest.y<(far_z.x+far_z.y)*.5 else 1
	var routes: Array[Vector2] = [river.shore_detour(current,.7)]
	if current_side!=dest_side:
		var ford:PackedVector2Array=river.crossing_approaches(.7)
		routes.append_array([river.shore_detour(ford[current_side],.7),ford[current_side],ford[dest_side],river.shore_detour(ford[dest_side],.7)])
	routes.append_array([river.shore_detour(dest,.7),dest])
	print("FORD ",current," -> ",dest," ",routes)
	for at:Vector2 in routes:
		if not await transit(Vector3(at.x,0,at.y), .18): return false
	return true

func writer(profile: String) -> void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone"]: open_site(id)
	await physics_frame
	var terrain=field.world_landscape
	var ore: Dictionary = {"metal":[],"slate":[]}
	for x in range(-9,10):
		for z in range(-9,10):
			for row: Dictionary in terrain.describe_chunk(Vector2i(x,z)):
				if ore.has(row.kind): ore[row.kind].append(row)
	var paid: Dictionary=field.inventory.paid.duplicate(true)
	var book=field.inventory
	var start_t:float=field.simulation_time
	verify("new save has open mineral bays, zero tracked ore and no vehicle",book.storage_open("metal") and book.storage_open("slate") and book.stored.metal==0 and book.stored.slate==0 and book.carried.metal==0 and book.carried.slate==0 and not field.snow_truck.owned())
	if not await transit(Vector3(10,0,9)):
		verify("native route reaches the outside waypoint",false)
		return
	for kind:String in ["metal","slate"]:
		var from:Vector3=field.actor.position
		ore[kind].sort_custom(func(a,b):return a.position.distance_squared_to(from)<b.position.distance_squared_to(from))
		print("CANDIDATES ",kind," ",ore[kind].slice(0,4))
		if ore[kind].is_empty():
			verify("charted district contains "+kind,false)
			return
		var selected:Dictionary=ore[kind][0]
		var site:Vector3=selected.position
		if not await travel(site-Vector3(1.8,0,.68)):
			verify("dry on-foot route reaches "+kind,false)
			return
		var item=field.lifecycle.loaded.get(selected.id)
		verify("on foot streams "+kind+" source",is_instance_valid(item) and item.get_meta("resource_kind")==kind and not field.snow_truck.mounted)
		var needed:int=4 if kind=="metal" else 5
		for retry in 5:
			for frame in 160:
				await physics_frame
				if book.carried[kind]>=needed: break
			if book.carried[kind]>=needed: break
			var angle:float=2.70+retry*.66
			await transit(site+Vector3(cos(angle),0,sin(angle))*1.75, .15, 240)
		var hits:Array=field.events.filter(func(e):return e.event=="deplete_"+kind and Vector2(e.x,e.z).distance_to(Vector2(site.x,site.z))<.02)
		print("CARRIED ",book.carried," BUNDLES AT ",selected.id," HIT ",hits," HP ",field.player_hp)
		verify("native orbit and pickup earn "+str(needed)+" or more "+kind,book.carried[kind]>=needed and not hits.is_empty())
		if book.carried[kind]<needed: return
		report[kind]={"source":selected.id,"position":[site.x,site.z],"units":book.carried[kind],"events":hits}
	verify("both materials are carried at once with neither already banked",book.carried.metal>=4 and book.carried.slate>=5 and book.stored.metal==0 and book.stored.slate==0)
	var gate:Vector3=field.gates[1].global_position
	for at:Vector3 in [Vector3(10,0,8.9),gate+Vector3(2.3,0,0),gate-Vector3(1.25,0,0),Vector3(2.8,0,1.15),Vector3(.6,0,1.65),Vector3(-3.05,0,1.50),field.depot.APRON]:
		if not await travel(at):
			verify("native return route reaches storehouse",false)
			return
	for i in 550:
		await physics_frame
		if book.carried.metal==0 and book.carried.slate==0: break
	for kind:String in ["metal","slate"]:
		var tokens:Array=book.collected.keys().filter(func(k):return book.collected[k]==kind)
		var banked:Array=field.events.filter(func(e):return e.event=="deposit_"+kind)
		report[kind]["tokens"]=tokens
		report[kind]["deposits"]=banked
		verify("normal depot banks all "+kind+" stock of the exact type",book.stored[kind]==report[kind].units and book.carried[kind]==0 and tokens.size()==report[kind].units and banked.size()==report[kind].units)
	verify("typed cargo route does not mutate any paid offer or use a truck",book.paid==paid and not field.snow_truck.owned() and not field.snow_truck.mounted)
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify("native save accepts both exact balances",not field.persist_blocked and field.last_good.stored.metal==report.metal.units and field.last_good.stored.slate==report.slate.units)
	report["seconds"]=snappedf(field.simulation_time-start_t,.001)
	report["remaining_hp"]=field.player_hp
	var witness:=FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
	witness.store_string(JSON.stringify(report))
	witness.close()

func placement_cold(profile: String) -> void:
	var file:=profile.path_join("t11-placement-witness.json")
	if not FileAccess.file_exists(file):
		verify("writer finished route and recorded evidence",false)
		return
	report=JSON.parse_string(FileAccess.get_file_as_string(file))
	for kind:String in ["metal","slate"]:
		var book=field.inventory
		verify("cold native save preserved typed "+kind+" balance and pickup receipts",not field.persist_blocked and book.stored[kind]==int(report[kind].units) and book.carried[kind]==0 and book.storage_open(kind) and report[kind].tokens.all(func(k):return book.collected.get(k)==kind))
