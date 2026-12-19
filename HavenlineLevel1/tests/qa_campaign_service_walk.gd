extends "res://tests/qa_campaign_pages.gd"
## Exercise the shipping input, gate, context and shared till in one trip.
## Do not place the actor at the desk, inject a selection or call visit_counter.
var finger_at := Vector2.ZERO
var origin := Vector2.ZERO
var tick := 0
var trace: FileAccess
var gate
var crossed := false

func run() -> void:
	if not shots and Session.isolated(self,"res://tests/qa_campaign_service_walk.gd"): return
	if shots and not Session.Profile.new().configure(OS.get_cmdline_user_args()):
		quit(2)
		return
	await boot_camp()
	var work := Orders.initial(11)
	world.inventory.world_state[Orders.KEY] = work
	await show_level(38,work)
	for candidate in world.gates:
		if candidate.gate_id=="gate-east": gate = candidate
	var sites = world.processors.mills
	check(gate and sites and sites.north,"L38 gate and hatch present")
	if gate and sites and sites.north:
		await walk(sites)
	print("CAMPAIGN_WALK checks=",passed," failed=",failed)
	if trace: trace.close()
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	quit(int(failed>0))

func finger_down(pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = finger_at
	touch.pressed = pressed
	root.push_input(touch,true)

func steer(diff: Vector3) -> void:
	var right: Vector3 = world.camera.global_basis.x
	var event := InputEventScreenDrag.new()
	event.position = origin + Vector2(diff.dot(right),diff.dot(right.cross(Vector3.UP))).normalized()*82.0
	event.relative = event.position-finger_at
	event.screen_relative = event.relative
	finger_at = event.position
	root.push_input(event,true)

func record() -> void:
	tick += 1
	var pos: Vector3 = world.actor.global_position
	var local: Vector3 = gate.to_local(pos)
	if absf(local.z)<.1 and absf(local.x)<gate.half_span and gate.angle>0.0: crossed = true
	if not trace: return
	var stock: Dictionary = world.inventory.settlement
	var stick := (finger_at-origin)/82.0 if world.touch_id>=0 else Vector2.ZERO
	trace.store_csv_line([tick,pos.x,pos.z,stick.x,stick.y,gate.angle,world.context.selected(),
		stock.pocket_cash,world.inventory.till_balance(),stock.held_meal,stock.counter_stock,stock.served])
	if tick in [1,52,137,148,282,337,351,434,448,455,461,467,485,656,779,818]:
		capture("walk-%04d"%tick)

func capture(label: String) -> void:
	if not shots: return
	# Sample a normal frame without pausing the motor between drag events.
	await process_frame
	RenderingServer.force_draw(false)
	var path := OS.get_environment("CAPTURE_DIR").path_join(label+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"captured "+label)

func walk(sites) -> void:
	var actor: CharacterBody3D = world.actor
	var start: Vector3 = world.depot.apron.global_position
	actor.global_position = start
	world.previous_dry_position = start
	world.camera.position = start + world.camera_follow_offset
	actor.velocity = Vector3.ZERO
	world.gait_motor.travel_speed = 0
	await physics_frame
	if shots:
		trace = FileAccess.open(OS.get_environment("CAPTURE_DIR").path_join("walk.csv"),FileAccess.WRITE)
		trace.store_line("tick,x,z,stick_x,stick_y,east_angle,selected,pocket,till,held_meal,counter_stock,served")
	# The conveyor receiver occupies the direct route south of the apron.
	# Use the back aisle and pass through the ordinary automatic east gate.
	var at: Vector3 = sites.north.to_global(world.counter.service_point.position)
	var gate_z: float = gate.global_position.z
	var points: Array[Vector2] = [Vector2(-9.64,-4.2),Vector2(-9.64,-9.62),
		Vector2(9.82,-9.62),Vector2(9.82,gate_z),Vector2(12.35,gate_z),
		Vector2(12.1,-12.65),Vector2(-4.05,-12.65),Vector2(at.x,at.z)]
	origin = root.get_visible_rect().size * Vector2(.30,.72)
	finger_at = origin
	finger_down(true)
	check(world.touch_id==0,"stick acquired")
	world.carry.set_physics_process(true)
	world.set_physics_process(true)
	for point in points:
		for frame in 440:
			var delta := Vector3(point.x-actor.position.x,0,point.y-actor.position.z)
			if delta.length()<.24: break
			steer(delta)
			await physics_frame
			record()
		var arrived := point.distance_to(Vector2(actor.position.x,actor.position.z))<.24
		check(arrived,"walk to %s at %s"%[point,actor.position])
		if not arrived: break
	finger_down(false)
	check(crossed and not world.field_env.is_inside_camp(actor.position),"walked out between open leaves")
	var stock: Dictionary = world.inventory.settlement
	var pocket: int = stock.pocket_cash
	var balance: int = world.inventory.till_balance()
	var orders: int = stock.served
	var payments := 0
	check(balance>0,"cash available on arrival")
	for i in 60:
		var before: int = stock.pocket_cash
		await physics_frame
		record()
		if stock.pocket_cash>before:
			payments += 1
			check(world.context.selected()=="counter","player context selected service")
			check(sites.north_service(actor.position,world.counter),"on staff side")
			var flights: Array = world.settlement_loop.exchange.flights
			check(flights.any(func(f): return f.kind=="money" and f.dock.distance_to(sites.north.global_position)<2.5),"cash travels from north")
			print("NORTH_PAYMENT tick=",tick," at=",actor.position," cash=",stock.pocket_cash-before)
		if i in [0,6,9,12,16,20,24,30,40,59]: capture("service-%02d"%i)
	check(payments==1 and stock.pocket_cash==pocket+balance and world.inventory.till_balance()==0,"shared payment once")
	check(stock.served==orders and stock.level==38,"service creates no extra order or exit")
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	if shots:
		await process_frame
		world.set_zoom_ratio(1.8)
		await snap("North-Walk-Pinch-Camp")
