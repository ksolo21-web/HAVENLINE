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

func writer(profile: String) -> void:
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
	var selected: Dictionary = all[0]
	var site: Vector3 = selected.position
	var start: Vector3 = field.actor.position
	var start_t: float = field.simulation_time
	var paid: Dictionary=field.inventory.paid.duplicate(true)
	var outward := [Vector3(10,0,9),site-Vector3(1.8,0,.68)]
	for at: Vector3 in outward:
		if not await transit(at):
			verify("touch route to native nearest coal bank",false)
			return
	var source = field.lifecycle.loaded.get(selected.id)
	verify("touch route streamed the exact native nearest coal bank",is_instance_valid(source) and source.get_meta("resource_kind")=="coal" and start.distance_to(field.actor.position)>125 and not field.snow_truck.mounted)
	var book=field.inventory
	for retry in 4:
		for frame in 155:
			await physics_frame
			if book.carried.coal>=4: break
		if book.carried.coal>=4: break
		var angle:float = 2.70 + retry*.66
		var offset:=Vector3(cos(angle),0,sin(angle)) * 1.75
		await transit(site + offset, .15, 240)
	var tokens: Array = book.collected.keys().filter(func(k):return book.collected[k]=="coal")
	var depletions: Array = field.events.filter(func(e):return e.event=="deplete_coal")
	verify("native orbit mines the actual coal and the player picks up at least four unseeded bundles",book.carried.coal>=4 and tokens.size()>=4 and not depletions.is_empty() and Vector2(depletions[0].x,depletions[0].z).distance_to(Vector2(site.x,site.z))<.02)
	if book.carried.coal<4: return
	var gate: Vector3=field.gates[1].global_position
	for at: Vector3 in [Vector3(10.0,0,8.9),gate+Vector3(2.3,0,0),gate-Vector3(1.25,0,0),Vector3(2.8,0,1.15),Vector3(.6,0,1.65),Vector3(-3.05,0,1.50),field.depot.APRON]:
		if not await transit(at):
			verify("native return route with coal",false)
			return
	for i in 500:
		await physics_frame
		if book.carried.coal==0 and book.stored.coal==tokens.size(): break
	var deposits: Array = field.events.filter(func(e):return e.event=="deposit_coal")
	verify("normal storehouse unload banks the gathered coal without new plot charges",book.stored.coal==tokens.size() and book.stored.coal>=4 and book.carried.coal==0 and book.paid==paid and not deposits.is_empty())
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify("native journal accepted the real coal balance",not field.persist_blocked and field.last_good.stored.coal==tokens.size())
	report.merge({"bank_id":selected.id,"bank_distance_from_origin_m":site.length(),"units":book.stored.coal,"tokens":tokens,"time_seconds":snappedf(field.simulation_time-start_t,.001),"depletions":depletions,"deposits":deposits,"final_hp":field.player_hp})
	var witness:=FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
	witness.store_string(JSON.stringify(report))
	witness.close()

func placement_cold(profile: String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("t11-placement-witness.json")))
	var book=field.inventory
	verify("fresh process restored the exact native coal balance and open bay",not field.persist_blocked and book.stored.coal==int(report.units) and book.carried.coal==0 and book.storage_open("coal") and not field.snow_truck.owned())
	verify("all coal pickup IDs persisted once and retain their type",report.tokens.size()==int(report.units) and report.tokens.all(func(k):return book.collected.get(k)=="coal"))
