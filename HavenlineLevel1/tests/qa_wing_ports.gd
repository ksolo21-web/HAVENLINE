extends "res://tests/qa_w1_camp_followup.gd"

const Ports = preload("res://field_wing_ports.gd")
const TEST := "res://tests/qa_wing_ports.gd"

func _initialize() -> void:
	if not Session.isolated(self, TEST): run.call_deferred()

func run() -> void:
	Session.prepare_headless_fields(self)
	if not preload("res://tests/qa_workshop_profile.gd").install_earned_start(OS.get_cmdline_user_args(), 10):
		quit(1)
		return
	world = Scene.instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	world.persist_requested = false
	world.carry.set_physics_process(false)
	while not world.get_node("BootWarmup").finished: await process_frame
	var env = world.field_env
	var belts = world.settlement_loop.conveyors
	var book = world.inventory
	var j: Dictionary = book.settlement
	check(env.attach_wing("fishing") == "locked" and not env.wing_ports, "no earlier unlock")
	var probe := Ports.new()
	var invalid: Dictionary = probe.definitions.fishing.duplicate(true)
	invalid.bounds[2] = 5
	check(probe.reason(invalid,Catalog.plan(11)) == "queue","west edge veto")
	invalid = probe.definitions.mill_bay.duplicate(true)
	invalid.run.insert(0,[-1,-5])
	check(not probe.reason(invalid,Catalog.plan(11)).is_empty(),"crossing veto")
	j.level = 11
	world._sync_camp_plan(false)
	world._refresh_field()
	check(env.wing_ports.active.keys() == ["PW"], "automatic west connection only")
	for key in ["mill_bay","harvesting_annex","smokehouse"]:
		check(env.attach_wing(key) == "", "attach " + key)
	check(env.attach_wing("snow_truck") == "occupied","alternative cannot displace east annex")
	belts.refresh_paths()
	check(belts.network.wing_tracks.size()==4,"four physical connections")
	core_access()
	for port in ["PW","PN","PE","PS"]:
		var socket := Catalog.point(Catalog.data.trunk_ports[port][0])
		for wall: Vector4 in env.wall_query_bounds:
			var solid := Rect2(Vector2(wall.x,wall.y),Vector2(wall.z-wall.x,wall.w-wall.y))
			check(not solid.grow(0.64).has_point(socket),port + " wall cut")
		var points: PackedVector3Array = belts.network.wing_tracks[port]
		check(Vector2(points[1].x, points[1].z).is_equal_approx(socket),port + " centerline")
		for i in range(1,points.size()):
			check(not Ports.touches(Vector2(points[i-1].x,points[i-1].z),Vector2(points[i].x,points[i].z),Rect2(-13.4,1.225,1.4,5.955).grow(0.33)),port+" guest clearance")
	j.held_meal = 1
	j.counter_stock = 0
	j.hoppers.stone = 0
	for kind in ["meat","wood","stone"]: book.collect("wing-input-"+kind,kind)
	var before: Dictionary = book.stored.duplicate()
	for port in ["PW","PN","PE","PS"]:
		check(belts.offer_wing(port) and not belts.offer_wing(port), "single flight "+port)
	belts.advance_wings(0.1)
	check(belts.wing_flights.size()==4 and book.stored==before,"no premature receipt")
	for tick in 400: belts.advance_wings(1.0/60.0)
	check(belts.wing_flights.is_empty(),"all deliveries settled")
	check(book.stored.meat==before.meat+1 and book.stored.wood==before.wood+1,"west and north into storehouse")
	check(j.hoppers.stone==1 and j.counter_stock==1 and j.held_meal==0,"east drill and south receiver")
	print("WING_PORTS ", failures)
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))
