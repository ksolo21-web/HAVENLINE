extends "res://tests/qa_campaign_pages.gd"
## Simultaneous real workers and one market on an isolated paid floor.
## Keep player profile, clocks and saved fixtures separate from the test.
func run() -> void:
	if not shots and Session.isolated(self,"res://tests/qa_campaign_floor.gd"): return
	if shots and not Session.Profile.new().configure(OS.get_cmdline_user_args()):
		quit(2)
		return
	await boot_camp()
	var work := Orders.initial(11)
	world.inventory.world_state[Orders.KEY] = work
	for level in [14,19,20,22,30,38]:
		await show_level(level,work)
		check(world.inventory.work_owned("customer_lane_2"),"second lane cadence from L14")
		check(is_instance_valid(world.processors.mills.north) == (level >= 20),"place only in published north slot")
	await team()
	await north()
	await roster()
	await show_level(14,work)
	check(not world.processors.mills.north and not world.processors.mills.footprints.has("service.counter_n"),"floor rollback")
	print("CAMPAIGN_FLOOR checks=",passed," failed=",failed)
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	quit(int(failed>0))

func observer(at: Vector3, zoom := 1.0) -> void:
	world.actor.global_position = at
	if shots:
		world.camera.global_position = at + world.camera_follow_offset
		world.set_zoom_ratio(zoom)

func team() -> void:
	var loop = world.settlement_loop
	var workers: Array = loop.recruits
	check(workers.size()==4,"four paid recruits")
	if workers.size()!=4: return
	var stock: Dictionary = world.inventory.settlement
	var before: Dictionary = stock.product_store.duplicate(true)
	var nearest := INF
	var contacts := 0
	var grip_error := 0.0
	var carried := {}
	var group := workers + [loop.second_survivor]
	observer(Vector3(6.29,0,-2.95))
	var moments := [0,35,58,90,405,450,495,720,775,804,840,883,940,1401,1435,1470,1560]
	for i in 3600:
		if i == 0 or i == 1400:
			stock.processed_wood += 2 if i==0 else 1
			stock.processed_stone += 1
			stock.cooked += 1
		if shots and i==405: observer(Vector3(3.49,0,-6.17))
		if shots and i==720: observer(Vector3(-6.9,0,-2.4))
		for worker in workers:
			worker.work(1.0/60.0)
			if worker._has_cargo():
				carried[worker.number] = true
				for side in ["L","R"]:
					var person = worker.actor
					var palm: Vector3 = person.skeleton.get_bone_global_pose(person.bones["Palm."+side]).origin
					var grip: Vector3 = person.rig_point_to_actor(palm)
					grip_error = maxf(grip_error,absf(grip.y-worker.parcel.position.y))
					grip_error = maxf(grip_error,absf(grip.z-worker.parcel.position.z))
					contacts += 1
		loop.exchange.advance(1.0/60.0)
		for a in workers.size():
			for b in range(a+1,group.size()):
				nearest = minf(nearest,group[a].actor.global_position.distance_to(group[b].actor.global_position))
		if shots and i in moments:
			await snap("Team-%04d-Camp"%i)
			if i == 940:
				world.set_zoom_ratio(2.0)
				await snap("Team-Pinch-Camp")
				world.set_zoom_ratio(1.0)
	var finished := 0
	for worker in workers: finished += worker.completed
	print("CREW minimum spacing ",nearest," m, ",contacts," palm samples, worst grip height/depth delta ",grip_error," m, deliveries ",finished)
	check(carried.size()==4 and grip_error<.05,"four two-handed carriers")
	check(nearest>=workers[0].FOOT_RADIUS*2,"walking and parked workers stay separate")
	check(finished==7,"each bundle credited once")
	for kind in before:
		check(stock.product_store[kind]==before[kind]+(3 if kind=="planks" else 2),"conserved "+kind)

func north() -> void:
	var sites = world.processors.mills
	var counter = world.counter
	var exchange = world.settlement_loop.exchange
	var desk: Node3D = sites.north
	if not desk:
		check(false,"physical north desk")
		return
	var at := desk.to_global(counter.service_point.position)
	var journal: Dictionary = world.inventory.settlement
	var cash: int = world.inventory.till_balance()
	var pocket: int = journal.pocket_cash
	var stock: int = journal.counter_stock
	var orders: int = journal.served
	check(world.field_env.travel_clear(at,at,world.layout.actor_radius),"service point is on walkable ground")
	check(sites.north_service(at,counter) and not sites.north_service(desk.to_global(Vector3(-1.54,0,0)),counter),"serve on staff side only")
	check(world.processors.reserves(desk.global_position),"solid north counter")
	observer(at)
	journal.cooked += 1
	journal.held_meal += 1
	var rows := []
	world.context._candidates(world,at,rows)
	check(rows.any(func(row): return row.kind=="customer_service" and row.id=="counter"),"discoverable from movement")
	if shots: await snap("North-Service-Camp")
	exchange.visit(1.0/60.0,"counter")
	check(cash>0 and journal.pocket_cash==pocket+cash and world.inventory.till_balance()==0,"shared till")
	check(stock+1==journal.counter_stock and journal.held_meal==0,"shared counter stock")
	check(journal.served==orders,"no extra customer")
	check(not exchange.visit_counter(false,at) and not exchange.visit_counter(false,counter.service_point.global_position),"neither counter replays")
	for flight in exchange.flights:
		check(flight.dock.distance_to(desk.global_position)<2.5,"cargo uses north anchors")
	for tick in 25:
		exchange.advance(1.0/60.0)
		if shots and tick in [1,8,16,23]: await snap("North-%02d-Camp"%tick)
	observer(at,1.8)
	if shots: await snap("North-Pinch-Camp")

func roster() -> void:
	var previews = load("res://campaign/opponents.gd").new()
	var before: Dictionary = world.inventory.snapshot().duplicate(true)
	var prefs: Dictionary = world.access.values
	var previous: bool = prefs.reduced_motion
	dock.choose("overview")
	var panel = dock.planning_panel
	for i in 4: await process_frame
	press(panel,panel.tabs[3])
	for key in ["wolf","alpha_wolf","raider","pilferer","polar_bear"]:
		var card = panel.card()
		previews.show(panel,card,key,"strike",2.2)
		var actors = card.find_children("*","AnimationPlayer",true,false)
		check(actors.size()>=1 and actors[0].is_playing(),"real attack "+key)
		card.queue_free()
		await process_frame
	prefs.reduced_motion = true
	var still = panel.card()
	previews.show(panel,still,"Polar Bear","strike",2.2)
	var animations = still.find_children("*","AnimationPlayer",true,false)
	check(not animations.is_empty() and not animations[0].is_playing(),"reduced motion")
	prefs.reduced_motion = previous
	var count: int = still.get_child_count()
	previews.show(panel,still,"unknown","strike",2.2)
	check(still.get_child_count()==count,"never substitute another species")
	press(panel,panel.close)
	await process_frame
	check(before==world.inventory.snapshot(),"viewing rigs earns nothing")
