extends "res://qa_t11_touch/native_touch_route.gd"
## Only seeds the original carried stock; it never manually calls deposit,
## changes actor position, starts a packet, or fires a landing callback.
const DELIVERY_MARK := "T11-REAL-DEPOT-TOUCH-DISPOSABLE\n"
var shots := {}
var landings := []
var sampling := false
var native_owner := false
var launch_custody := []
var landed_amount := {"wood":0,"stone":0}
var transferred := {}

func cargo() -> Dictionary:
	var inv=world.inventory
	return {"carried":{"wood":inv.carried.wood,"stone":inv.carried.stone},
		"stored":{"wood":inv.stored.wood,"stone":inv.stored.stone}}

func sample_tick() -> void:
	await super()
	if not sampling:
		return
	for packet: Dictionary in world.carry.flights:
		if packet.from!=world.carry.HAND or packet.to!=world.carry.STOCK:
			continue
		var n:=int(packet.sequence)
		var mesh := packet.mesh as Node3D
		if not shots.has(n):
			shots[n]={"kind":packet.kind,"qty":int(packet.units),"start_tick":delta_samples,
				"start":str(packet.start),"greatest_motion_m":0.0,"peak_t":0.0,"visible":false}
			launch_custody.append({"seq":n,"tick":delta_samples,"stock":cargo(),"progress":packet.t,
				"has_depot_selection":world.context.depot_target==world.carry.STOCK})
		var stat: Dictionary=shots[n]
		stat.greatest_motion_m=maxf(stat.greatest_motion_m,mesh.global_position.distance_to(packet.start))
		stat.peak_t=maxf(stat.peak_t,float(packet.t))
		stat.visible=stat.visible or mesh.is_visible_in_tree()
		if float(packet.t)>.15:
			stat.last= str(mesh.global_position)

func observed_landing(kind: String,destination: String) -> void:
	if not sampling:
		return
	if destination==world.carry.STOCK and landed_amount.has(kind):
		landed_amount[kind]+=1
	landings.append({"kind":kind,"destination":destination,"tick":delta_samples,
		"stock_at_callback":cargo()})

func through_native_waypoints(label: String,goal: Vector2,tol := .30,budget := 360) -> bool:
	var network=world.settlement_loop.conveyors.network
	var start:=pos2()
	var closest:=start.distance_to(goal)
	var max_step:=0.0
	var route=[]
	touch(STICK,safe_stick,true)
	var i:=0
	while i<budget and pos2().distance_to(goal)>tol:
		var now: Vector3=world.actor.global_position
		var nav: Vector3=network.walker_waypoint(now,Vector3(goal.x,now.y,goal.y))
		var planar := Vector3(nav.x-now.x,0,nav.z-now.z)
		if planar.length()<.08:
			planar=Vector3(goal.x-now.x,0,goal.y-now.z)
		var wish:=planar.normalized()
		var right: Vector3=world.camera.global_basis.x
		var near:=right.cross(Vector3.UP)
		var stick:=Vector2(wish.dot(right),wish.dot(near))*80.0
		drag(STICK,safe_stick+stick)
		var before:=pos2()
		await sample_tick()
		native_owner=native_owner or world.touch_id==STICK
		max_step=maxf(max_step,before.distance_to(pos2()))
		closest=minf(closest,pos2().distance_to(goal))
		if i%20==0:route.append({"at":str(pos2()),"suggested":str(nav)})
		i+=1
	touch(STICK,safe_stick,false)
	await sample_tick()
	var reached:=closest<=tol
	trace.append({"leg":label,"from":str(start),"to":str(pos2()),"target":str(goal),"closest_m":closest,
		"ticks":i,"max_tick_m":max_step,"samples":route,"passed":reached})
	return reached

func writer_route() -> void:
	var base_sha:=FileAccess.get_sha256(primary)
	if not check("private marker, explicit native receiver step, and synthetic writer selected",
		FileAccess.get_file_as_string("res://QA_T11_DELIVERY_MARK")==DELIVERY_MARK
		and OS.get_cmdline_user_args().has("--t11-depot-only-step")
		and not OS.get_cmdline_user_args().has("--t11-freeze-fixture-work")):
		done("delivery")
		return
	world.carry.set_physics_process(true)
	world.carry.unit_landed.connect(observed_landing)
	await frames(8)
	if not check("unchanged loaded spawn and native gate route real touch",
		await walk("south gate",Vector2(0,4.25),.35) and await walk("south inner",Vector2(-2.30,4.25),.38)):
		done("delivery")
		return
	var book=world.inventory
	check("only carried materials fixture-seeded",
		book.collect("qa-depot-wood-1","wood") and book.collect("qa-depot-wood-2","wood")
		and book.collect("qa-depot-stone-1","stone"))
	world.carry.sync(true)
	var initial:=cargo()
	check("carry holds exact synthetic recipe; native storage empty before normal movement",
		initial.carried==Contract.COST and initial.stored=={"wood":0,"stone":0})
	var arrival:Vector3=world.depot.apron.global_position
	var load_point:=Vector2(arrival.x,arrival.z)
	sampling=true
	if not check("actual touch locomotion navigates native rail aisles to storehouse loading apron",
		await through_native_waypoints("native route to depot apron",load_point,.30)):
		done("delivery",{"flights":shots,"landings":landings,"end_stock":cargo()})
		return
	var wait_ticks:=0
	while cargo().stored!=Contract.COST and wait_ticks<125:
		await sample_tick()
		wait_ticks+=1
	sampling=false
	transferred=cargo()
	var flight_all:=true
	for row: Dictionary in shots.values():
		flight_all=flight_all and row.visible and row.peak_t>.35 and row.greatest_motion_m>.15
	check("normal receiver queues and animates native carry-to-storage packets",shots.size()==3 and flight_all
		and launch_custody.any(func(row: Dictionary)->bool:return row.has_depot_selection and row.stock.stored.wood==0 and row.stock.stored.stone==0))
	check("native typed landing callbacks conserve all seeded goods exactly once",
		landings.size()==3 and landed_amount==Contract.COST and transferred.stored==Contract.COST
		and transferred.carried=={"wood":0,"stone":0} and world.carry.flights.is_empty())
	var events_seen:={"wood":0,"stone":0}
	for event: Dictionary in world.events:
		var name:=String(event.get("event",""))
		if name.begins_with("deposit_") and events_seen.has(name.trim_prefix("deposit_")):
			events_seen[name.trim_prefix("deposit_")]+=1
	check("actual field landed callback records correct 2 wood and 1 stone game events",events_seen==Contract.COST)
	check("physical deposits did not alias a shelter completion or write the profile",
		admission.commits==0 and admission.trips==0 and book.qa_single_completed.is_empty() and FileAccess.get_sha256(primary)==base_sha)
	if not checks["native typed landing callbacks conserve all seeded goods exactly once"]:
		done("delivery",{"flights":shots,"landings":landings,"end_stock":transferred,
			"depot_selection":world.context.depot_target,"depot_distance":world.depot.loading_distance(world.actor.global_position)})
		return
	# Spare carried stock is added only after leaving the depot's control zone
	# so the prior delivered bundle can be forensically reconciled as exactly three.
	if not check("actual touch locomotion travels from depot apron to exterior construction arrival",
		await through_native_waypoints("depot back to exterior shelter arrival",Admission.ARRIVAL,.24)):
		done("delivery",{"flights":shots,"landings":landings,"end_stock":cargo()})
		return
	check("one spare carried wood added outside depot for custody separation",
		not world.depot.at_loading_area(world.actor.global_position) and book.collect("qa-depot-spare-after-delivery","wood"))
	await frames(75)
	check("eligible stationary exterior admission uses only physically landed store stock once",
		admission.trips==1 and admission.commits==1 and Contract.valid_receipt(world.inventory.qa_single_completed)
		and cargo().stored=={"wood":0,"stone":0} and cargo().carried=={"wood":1,"stone":0}
		and native_owner and max_tick_motion<.5)
	var committed_sha:=FileAccess.get_sha256(primary)
	await frames(14)
	check("same standing cannot write twice; exact native journal snapshot records delivered debit",
		committed_sha!=base_sha and admission.commits==1 and admission.trips==1 and FileAccess.get_sha256(primary)==committed_sha
		and world.field_save.committed_state.get(Contract.FIELD,{})==Contract.expected_receipt())
	done("delivery",{"completed_primary":committed_sha,"writer_pid":OS.get_process_id(),"native_carry_flights":shots,
		"native_typed_landings":landings,"launch_custody":launch_custody,"credited_delivery":transferred,"deposit_events":events_seen,
		"admission_reason":admission.reason,"automatic_work_stepping_isolated":true})
