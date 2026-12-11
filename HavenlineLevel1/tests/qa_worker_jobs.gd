extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Save = preload("res://field_save.gd")
const SELF := "res://tests/qa_worker_jobs.gd"
const WorkshopProfile = preload("res://tests/qa_workshop_profile.gd")
const WORKER_CAMP := ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker","saw_bench","quarry_drill","watchtower","orbit_upgrade"]
var game
var worker
var errors := PackedStringArray()
var checks := PackedStringArray()
var scenes := {}
var phases := []
var observations := {}
var output := OS.get_environment("WORKER_PROOF")
var timelapsed := 0.
var recording := OS.get_environment("WORKER_VISUALS") == "1"
var render_next := 0.

func _initialize() -> void: call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks.append(label)
	if not ok: errors.append(label)

func setup_camp(leave_tower := false, seed_meat := true) -> void:
	var book = game.inventory
	for id: String in WORKER_CAMP:
		if leave_tower and id == "watchtower": continue
		for kind: String in book.remaining(id):
			for i in int(book.remaining(id)[kind]):
				book.collect("buy-%s-%s-%d"%[id,kind,i],kind)
				book.payment(id,kind,false)
	game._apply_hearth(true,false)
	if not book.settlement.survivor_paid:
		for i in book.survivor_cost: book.collect("rescue-wood-%d"%i,"wood")
		book.carried.wood -= book.survivor_cost
		book.settlement.survivor_wood = book.survivor_cost
		book.settlement.survivor_paid = true
	game.actor.position = worker.RESCUE
	worker.advance(1./60.)
	check(book.settlement.rescued,"paid helper physically rescued")
	game.actor.position=Vector3(4,0,1)
	game.camera.position=game.actor.position+game.camera_follow_offset
	for kind: String in ["stone","meat","wood"]:
		if kind == "meat" and not seed_meat: continue
		for i in 2:
			book.collect("ingredients-%s-%d"%[kind,i],kind)
			book.deposit(kind)
	game._inventory_changed()

func tick(dt: float) -> void:
	game.lifecycle.advance(dt)
	game.resource_rock.advance(dt)
	game.step_tree(dt)
	game.step_technical_gates(dt)
	game._step_drops(dt)
	game.settlement_loop.advance(dt)
	timelapsed += dt
	if phases.is_empty() or phases.back().phase != worker.phase:
		phases.append({"second":snappedf(timelapsed,.01),"phase":worker.phase,"x":worker.actor.position.x,"z":worker.actor.position.z})

func still(key: String) -> void:
	if not recording or output.is_empty() or scenes.has(key): return
	scenes[key] = true
	var game_camera: Camera3D = game.camera
	observations[key] = {"player_position":str(game.actor.position),"worker_position":str(worker.actor.position),"worker_rotation_y":worker.actor.rotation.y,"zoom":game.get_zoom_ratio(),"viewport":str(root.size),"player_at_counter":game.counter.at_service(game.actor.position),"worker_stocking":game.counter.at_service(worker.actor.position),"served":game.inventory.settlement.served}
	if key.begins_with("510-of-each"):
		var top_y := INF
		for group: Array in worker.pack.pieces.values():
			for resource: Node3D in group:
				if not resource.is_visible_in_tree(): continue
				for mesh:MeshInstance3D in resource.find_children("*","MeshInstance3D",true,false):
					var box: AABB = mesh.get_aabb()
					for corner in 8:
						top_y = minf(top_y,game_camera.unproject_position(mesh.to_global(box.get_endpoint(corner))).y)
		var boot_y := game_camera.unproject_position(worker.actor.global_position).y
		var head_y := game_camera.unproject_position(worker.actor.global_position + Vector3.UP*1.50).y
		observations[key].projected_body_px=boot_y-head_y
		observations[key].projected_loaded_heights=(boot_y-top_y)/(boot_y-head_y)
		observations[key].display_counts=worker.pack.presented.duplicate()
	await process_frame
	RenderingServer.force_draw()
	root.get_texture().get_image().save_jpg(output.path_join(key+".jpg"),.9)

func film() -> void:
	if not recording or output.is_empty() or timelapsed < render_next: return
	render_next=timelapsed+.075
	await process_frame
	RenderingServer.force_draw()
	var folder := output.path_join("frames")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_jpg(folder.path_join("f%06d.jpg"%roundi(timelapsed*60)),.84)

func test_capacity() -> void:
	var book = game.inventory
	worker.actor.position=game.depot.APRON+Vector3(0,0,.9)
	game.actor.position=worker.actor.position+Vector3(2.7,0,.8)
	game.camera.position=game.actor.position+game.camera_follow_offset
	var at:Vector3=worker.actor.position
	# Fuel enters the ledger at the refinery. Move its earned stock into the
	# worker fixture with the matching shelf debit before checking every lane.
	for i in 51:
		book.collect("worker-refinery-%d"%i,"crude_oil")
		book.deposit("crude_oil")
		game.depot.advance_refinery(book.Settlement.REFINERY_SECONDS)
	check(book.stored.fuel==51,"all worker fuel is backed by refinery receipts")
	book.settlement.worker_load.fuel = book.stored.fuel
	book.stored.fuel = 0
	for kind: String in book.KINDS:
		if kind == "fuel": continue
		for i in 49: book.collect("worker-stock-%s-%d"%[kind,i],kind)
		book.carried[kind] -= 49
		book.settlement.worker_load[kind] = 49
		game._make_drops(kind,at,2,kind!="crude_oil")
	for d: Dictionary in game.drops.values(): d.age=.5
	worker._sweep_drops()
	for kind: String in book.KINDS:
		check(book.settlement.worker_load[kind]==51,"51 earned "+kind+" retained beyond the former limit")
		var units: Array=worker.pack.pieces[worker.pack.HAND+"/"+kind]
		check(not units.is_empty() and units[0].visible and units[0].get_meta("field_material") == kind,"own visible rack lane "+kind)
	await still("510-of-each-gameplay")
	if recording:
		var packed_lanes: Dictionary = worker.pack.presented.duplicate()
		var away: Vector3 = -game.camera.global_basis.z
		worker.actor.rotation.y=atan2(away.x,away.z)
		worker.pack.sync()
		await still("510-of-each-rear")
		game.actor.position = worker.actor.position + Vector3(-1.05,0,-1.40)
		game.camera.position = game.actor.position + game.camera_follow_offset
		game.set_zoom_ratio(2.0)
		worker.pack.sync()
		await still("510-of-each-pinch")
		game.set_zoom_ratio(1.0)
		# Walk a short flank approach with the real forester gait and pack attachment.
		var side := worker.actor.global_basis.x as Vector3
		var end:Vector3 = worker.actor.position+side*.68
		for frame in 18: worker._walk(end,1./60.,true)
		await still("510-of-each-flank-moving")
		for pose in ["510-of-each-rear","510-of-each-pinch","510-of-each-flank-moving"]:
			check(observations[pose].display_counts == packed_lanes,"all material rows retained across "+pose)
	check(game.drops.is_empty(),"no registered material is stranded at the former limit")
	var copy=game.Inventory.new()
	check(copy.configure(book.configured_costs) and copy.restore(book.snapshot()),"all independent full loads conserve receipts")
	var bad=book.snapshot()
	bad.settlement.worker_load.meat+=1
	check(not copy.restore(bad),"an extra bundle without a matching source receipt cannot restore")
	worker._begin_bin_delivery()
	worker.actor.position=game.depot.APRON
	var before: Dictionary=book.stored.duplicate()
	for frame in 75: tick(1./60.)
	for kind: String in book.KINDS:
		var outbound := int(book.settlement.worker_load[kind]) + (1 if book.settlement.worker_supply == kind else 0)
		check(book.stored[kind]+outbound == before[kind]+51 and (book.settlement.worker_load[kind]==0 or outbound>0),"bulk shelf delivery "+kind)
	check(copy.restore(book.snapshot()),"bulk transfer balanced after landing")

func test_assistance() -> void:
	var book = game.inventory
	worker.actor.position = game.depot.APRON
	var reserved: Dictionary = book.carried.duplicate()
	check(book.paid[game.Progress.TOWER].values().all(func(v):return v==0),"tower starts without any player contribution")
	var tower = game.Progress.TOWER
	for kind: String in book.remaining(tower):
		for i in book.remaining(tower)[kind]:
			book.collect("assistance-%s-%d"%[kind,i],kind)
		
		var remaining := int(book.remaining(tower)[kind])
		book.deposit(kind,remaining)
	check(worker._prepare_assistance(),"worker initiates an unstarted plot from earned stock")
	var before: Dictionary = book.settlement.worker_load.duplicate()
	check(before.wood > 0 and before.stone > 0 and before.meat == 0,"takes only the outstanding timber and stone from stock")
	for i in 1500:
		tick(1./60.)
		if book.complete(tower): break
	check(book.complete(tower),"worker physically starts and finishes the tower unassisted")
	check(book.build_order.count(tower)==1 and book.settlement.worker_load.wood == 0,"one tower receipt and materials consumed once")
	check(book.carried==reserved,"player backpack balances untouched")
	var copy=game.Inventory.new()
	check(copy.configure(book.configured_costs) and copy.restore(book.snapshot()),"assisted purchase round-trips without fictitious resource income")

func watch_counter() -> void:
	# Move to the interior aisle with the same virtual stick used on Android.
	# Deliberately stop outside the wider cashier interaction band.
	var target := Vector3(3.2,0,-4.75)
	var origin := Vector2(root.size.x*.28,root.size.y*.76)
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.position = origin
	touch.pressed = true
	root.push_input(touch,true)
	game.set_physics_process(true)
	for tick_index in 155:
		var delta: Vector3 = target-game.actor.position
		if delta.length() < .36: break
		var right: Vector3 = game.camera.global_basis.x
		var near := right.cross(Vector3.UP)
		var heading := Vector2(delta.dot(right),delta.dot(near)).normalized()
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = origin+heading*75.0
		drag.relative = heading*10.
		drag.screen_relative = drag.relative
		root.push_input(drag,true)
		await physics_frame
	touch.pressed = false
	root.push_input(touch,true)
	for i in 28: await physics_frame
	game.set_physics_process(false)
	check(game.actor.position.distance_to(target)<.75 and not game.counter.at_service(game.actor.position),"normal phone stick reached viewing aisle outside cashier zone")

func test_stored_meal() -> void:
	var b=game.inventory
	var j:Dictionary=b.settlement
	var belt=game.settlement_loop.conveyors
	check(WorkshopProfile.complete_l7_first_works(b), "The first works receipt opens the meal tender")
	game._finish_purchase("L7_project_1")
	# #137's earned start keeps old roasts at the station and counter. Stage
	# those extras in the player's pack to isolate the two new porter portions.
	var reserved: int = game.settlement_loop.Rules.waiting_meals(j) + int(j.counter_stock)-3
	j.held_meal+=reserved
	j.counter_stock=3
	game._inventory_changed()
	check(not game.persist_blocked and game.settlement_loop.Rules.waiting_meals(j)==0,"earned fixture preserves prior meals and leaves the cooker rack empty")
	var stock_before: int = j.counter_stock
	var cooked_before: int = j.cooked
	var served_before: int = j.served
	var sold_before: int = j.market.sold.meal
	var next: int = served_before-int(j.campaign.start_served)
	var two_orders: Array = game.Progress.Levels.by_ordinal(7).order_sizes_frozen().slice(next,next+2)
	belt.frame_clock = func(): return roundi(timelapsed * 60.)
	# Start a genuine porter trip before installing the kitchen connection.
	worker.actor.global_position=worker._shelf_apron()
	worker._load_hopper_stock("meat")
	check(j.worker_supply=="meat" and worker.phase=="supply_out","pre-upgrade porter holds the storehouse goods")
	for kind:String in b.remaining(game.Progress.FOOD_LINE):
		for i in int(b.remaining(game.Progress.FOOD_LINE)[kind]):
			b.collect("worker-food-line-%s-%d"%[kind,i],kind)
			b.payment(game.Progress.FOOD_LINE,kind,false)
	game._finish_purchase(game.Progress.FOOD_LINE)
	game.counter.set_active(true,int(j.served))
	game.counter.arrival_clock=180.
	j.campaign.next_order_in=70.
	worker.advance(1./60.)
	check(j.worker_supply.is_empty() or worker.phase=="supply_return","new connection recalls the existing porter supply to its own shelf")
	var manual_cooker_trip:=false
	for i in 2600:
		tick(1./60.)
		manual_cooker_trip=manual_cooker_trip or worker.phase=="meal_collect" or j.worker_supply=="meat" and worker.phase in ["supply_out","supply_unload"]
		if j.counter_stock==stock_before+2 or game.persist_blocked:break
	check(not manual_cooker_trip and j.worker_supply.is_empty() and j.worker_meal==0,"rescued worker ceded paid cooking and unloading to automation")
	check(j.counter_stock==stock_before+2 and j.cooked==cooked_before+2 and j.served==served_before and game.counter.queue.is_empty(),"existing two portions move through kitchen into the service buffer")
	check(not worker._can_fetch_meal(),"paid food line keeps its warehouse dispatch separate from the forester")
	game.counter.arrival_clock=0.
	j.campaign.next_order_in=0.
	for i in 60*160:
		tick(1./60.)
		if j.served>=served_before+2:break
	var sold: int = int(two_orders[0]) + int(two_orders[1])
	observations.stored_meal = {"served":j.served,"start_served":served_before,"sold":j.market.sold.meal-sold_before,"stock":j.counter_stock,"cooked":j.cooked-cooked_before,"in_hand":j.held_meal,"reserved":reserved,"next_order":j.campaign.next_order_in,"paused":game.persist_blocked}
	# Between the two scheduled orders the Level 7 crew may land further raw
	# meat. Count each cooked portion still in the actual belt/rack/store queue.
	var in_system: int = j.counter_stock+j.product_store.meal+j.line_load.meal+j.line_load.stored_meal+j.line_load.meal_to_store+game.settlement_loop.Rules.waiting_meals(j)
	check(j.served==served_before+2 and j.worker_meal==0 and j.market.sold.meal==sold_before+sold and in_system==stock_before+(j.cooked-cooked_before)-sold and j.held_meal==reserved,"two genuine customers paid once after unattended stock arrived")
	var copy=game.Inventory.new()
	check(not game.persist_blocked and copy.configure(b.configured_costs) and copy.restore(b.snapshot()),"stored-meal service conserved all paid resources")

func test_relocation() -> void:
	var moved := {}
	var journal: Dictionary = game.inventory.settlement
	var book = game.inventory
	var laid_wood := false
	var fed_meat := false
	var picked_meal := false
	var wood_before := 0
	var cooked_before := 0
	var served_before := 0
	var created_meat := false
	var stocked_moved_counter := false
	# The earned L2 profile starts with L1's cooked balance and one queued
	# raw unit. Finish that ordinary batch and let the player hold the roasts
	# before measuring, so they cannot satisfy the new worker-order witness.
	if game.Inventory.Settlement.waiting_roasts(journal) > 0 or journal.hoppers.meat > 0:
		var parked: Vector3 = game.actor.global_position
		for step in 180:
			if journal.hoppers.meat == 0: break
			game.settlement_loop._advance_production(1.0/60.0)
		game.actor.global_position = worker._cooked_apron()
		var collected := bool(game.settlement_loop.collect_meal())
		game.actor.global_position = parked
		check(collected and journal.held_meal > 0 and journal.hoppers.meat == 0 and game.Inventory.Settlement.waiting_roasts(journal) == 0,
			"starting kitchen stock conserved in player hands before worker relocation")
	for frame in 60*145:
		var last_at: Vector3 = worker.actor.global_position
		var last_wood: int = book.stored.wood
		var last_meat: int = journal.hoppers.meat
		var last_meal: int = journal.worker_meal
		tick(1./60.)
		if not moved.has("storage_wood") and worker.phase in ["carrying","bulk_return"] and (journal.worker_load.wood > 0 or not journal.worker_carry_token.is_empty()):
			var at := Vector2(-1.75,4.25)
			var old: Vector2 = game.camp_layout.center("storage_wood")
			moved.storage_wood = at.is_finite() and game.camp_layout.relocate("storage_wood",at) and game.camp_layout.center("storage_wood").distance_to(old)>1.
			wood_before = book.stored.wood
			observations.storage = {"dest":str(at), "baseline":wood_before, "phase":worker.phase}
			check(moved.storage_wood,"paid storage moved during loaded return")
		if bool(moved.get("storage_wood",false)) and book.stored.wood > maxi(wood_before,last_wood) and game.depot.at_loading_area(last_at):
			laid_wood = true
		if laid_wood and not created_meat and worker.phase == "bin_delivery" and game.depot.at_loading_area(worker.actor.global_position) and journal.worker_supply.is_empty() and game.settlement_loop.available_to_feeder("meat"):
			# Add source-backed raw stock; the real dispatch loop must choose
			# to load the meat without any test call to move the worker.
			var received := true
			for i in 2:
				if book.collect("relocation-witness-meat-%d"%i,"meat"):
					book.deposit("meat")
				else:
					received = false
			check(received,"relocated cooker feed is backed by two source receipts")
			game._inventory_changed()
			created_meat = true
			observations.load = {"at":str(worker.actor.position),"phase":worker.phase,"service":str(worker._supply_apron("meat"))}
		if created_meat and not moved.has("camp_cooker") and worker.phase=="supply_out" and journal.worker_supply=="meat":
			var at := Vector2(-3.0,-0.75)
			var old: Vector2 = game.camp_layout.center("camp_cooker")
			moved.camp_cooker = at.is_finite() and game.camp_layout.relocate("camp_cooker",at) and game.camp_layout.center("camp_cooker").distance_to(old)>1.5
			cooked_before = journal.cooked
			observations.cooker = {"dest":str(at),"baseline":cooked_before,"service":str(worker._supply_apron("meat"))}
			check(moved.camp_cooker,"paid cooker moved during loaded outbound route")
		if bool(moved.get("camp_cooker",false)) and journal.hoppers.meat > last_meat and game.lakeshore.at_cooker(last_at):
			fed_meat = true
		if fed_meat and journal.cooked > cooked_before and journal.worker_meal > last_meal and game.lakeshore.at_output(last_at):
			picked_meal = true
		if picked_meal and worker.phase=="meal_serve" and not moved.has("north_counter"):
			var alt: Dictionary = game.field_env.Catalog.slot(game.camp_layout.plan(),"service.counter_w_alt")
			var at: Vector2 = game.field_env.Catalog.point(alt.xz) if not alt.is_empty() else Vector2.INF
			var old: Vector2 = game.camp_layout.center("north_counter")
			moved.north_counter = at.is_finite() and game.camp_layout.relocate("north_counter",at) and game.camp_layout.center("north_counter").distance_to(old)>1.
			served_before = journal.served
			observations.counter = {"dest":str(at), "why":game.camp_layout.reason("north_counter",at) if at.is_finite() and not moved.north_counter else ""}
			check(moved.north_counter,"paid counter moved during real meal route")
		if moved.get("north_counter",false) and journal.worker_meal < last_meal and game.counter.at_service(last_at):
			stocked_moved_counter = true
		if stocked_moved_counter and journal.served > served_before: break
		if game.persist_blocked: break
	check(laid_wood,"earned wood deposited after move at the relocated door")
	check(fed_meat and picked_meal,"raw meat land, cook and meal pickup after the cooker moved")
	check(stocked_moved_counter and journal.served > served_before and not game.counter.at_service(game.actor.position),"customer paid at moved counter while player stayed away")
	var restored=game.Inventory.new()
	check(not game.persist_blocked and restored.configure(book.configured_costs) and restored.restore(book.snapshot()),"conserved all shelf, hopper and customer receipts after moves")
	observations["relocated"]=moved



func simulate(stop: String) -> void:
	var journal: Dictionary = game.inventory.settlement
	var parked:Vector3=game.actor.position
	var gathered_ore := false
	var landed_ore := false
	for i in 60*260:
		var shelf_before:int=game.inventory.stored.stone
		var stock_before:int=journal.worker_load.stone
		var landing:bool=worker.phase=="bin_delivery"
		tick(1./60.)
		if worker.phase in ["bulk_return","carrying"] and journal.worker_load.stone>0 and not game.field_env.is_inside_camp(worker.actor.position):
			gathered_ore=true
		if gathered_ore and landing and journal.worker_load.stone<stock_before and game.inventory.stored.stone>shelf_before:
			landed_ore=true
		if recording and worker.phase in ["supply_out","meal_collect","meal_serve"]:
			await film()
		if worker.phase=="supply_out" and not journal.worker_supply.is_empty(): await still("01-deliver-"+journal.worker_supply)
		if journal.worker_meal>0 and worker.phase=="meal_serve":
			await still("02-worker-meal")
			if stop == "interrupt":
				check(journal.served==0,"before counter payment no cash granted")
				game._persist_world()
				if not output.is_empty():
					DirAccess.copy_absolute(game.field_save.directory.path_join(Save.PRIMARY),output.path_join("Earned-worker-meal.save.json"))
				break
		if game.counter.at_service(worker.actor.position) and journal.counter_stock>0:
			await still("03-worker-counter")
		if journal.served > 0:
			await still("04-paid-order")
			if stop == "service" and not game.counter.leaving.is_empty(): break
		if stop == "jobs" and journal.processed_wood>0 and journal.processed_stone>0 and journal.served>0 and journal.worker_deliveries>0 and phases.any(func(x): return x.phase=="mining") and landed_ore: break
	check(game.actor.position.is_equal_approx(parked),"player stayed clear during survivor work")
	check(not game.persist_blocked,"worker jobs maintained valid save")
	if stop == "interrupt":
		check(journal.worker_meal>0,"survivor independently collected cooked stock")
	elif stop=="service":
		check(journal.served==1 and journal.worker_meal==0 and not game.counter.leaving.is_empty(),"resumed helper stocked the counter and one physical guest paid")
	else:
		check(journal.worker_deliveries>=1,"standing tree harvested and physically delivered")
		check(journal.processed_wood>0 and journal.processed_stone>0,"worker supplied independently purchased saw and drill")
		check(journal.cooked>0 and journal.served>0,"worker supplied paid cooker and served the waiting customer")
		check(phases.any(func(x): return x.phase=="mining"),"worker visibly mined a real bank")
		check(gathered_ore and landed_ore,"worker physically hauled mined stone from the field and landed it on the shelf")
		var final_book=game.Inventory.new()
		check(final_book.configure(game.inventory.configured_costs) and final_book.restore(game.inventory.snapshot()),"gather, production and customer payments conserved")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var mode: String = args[-1] if not args.is_empty() else ""
	if not mode in ["jobs","capacity","interrupt","service","assist","relocate","stored_meal"]:
		var status:=0
		for group in [["jobs"],["capacity"],["assist"],["relocate"],["stored_meal"],["interrupt","service"]]:
			var directory:=Session.make_directory()
			for step: String in group:
				if status==0: status=Session.child(SELF,directory,step)
			Session.remove_owned(directory)
		quit(status)
		return
	if not Save.Profile.new().configure(args):
		quit(2)
		return
	# #137 gates the quarry and tower until L2. Preserve the old owned camp for
	# job/production coverage and use earned L2 for an unbuilt tower.
	if mode != "service":
		var seeded: bool
		if mode in ["assist", "stored_meal", "relocate"]:
			# #137 opens the watchtower at L2 and the meal conveyor at L7.
			seeded = WorkshopProfile.install_earned_start(args,7 if mode=="stored_meal" else 2)
		else:
			seeded = WorkshopProfile.install_legacy_start(args,WORKER_CAMP)
		if not seeded:
			push_error("Could not create the worker test's guarded starting camp")
			quit(2)
			return
	game=load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	for i in 3: await process_frame
	worker=game.survivor
	if mode != "service":
		# For relocation, buy the real L2 east wing before moving sites; the
		# historical rectangular space can't supply those three simultaneous
		# alternate sites in the authored starter fence.
		if mode == "relocate":
			check(WorkshopProfile.fund_legacy(game.inventory, ["L2_project_1"]) and game.inventory.complete("L2_project_1"),
				"all three jobs run on the earned east-wing receipt")
			game._finish_purchase("L2_project_1")
		setup_camp(mode == "assist", mode != "relocate")
	if mode == "assist":
		test_assistance()
	elif mode == "capacity":
		await test_capacity()
	elif mode == "relocate":
		test_relocation()
	elif mode == "stored_meal":
		test_stored_meal()
	else:
		if mode=="service":
			check(game.inventory.settlement.worker_meal>0 and worker.phase=="meal_serve","cold load retains cooked stock in worker hands")
			if recording: await watch_counter()
		await simulate(mode)
	if checks.size() < 4: errors.append("scenario did not exercise the required transactions")
	var result={"mode":mode,"checks":checks,"errors":errors,"elapsed":timelapsed,"phases":phases,"observations":observations,"ledger":game.inventory.settlement}
	print("Worker jobs ",mode," ",checks.size()," checks; failures ",errors," ",observations.get("stored_meal",{}))
	if not output.is_empty():
		var f:=FileAccess.open(output.path_join(mode+".json"),FileAccess.WRITE)
		f.store_string(JSON.stringify(result,"\t")+"\n")
	await Session.drain_field_audio(self,game)
	game.queue_free()
	for i in 3: await process_frame
	quit(0 if errors.is_empty() else 1)
