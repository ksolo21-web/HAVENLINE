extends Node3D

const Human = preload("res://field_human.gd")
const Crew = preload("res://field_crew.gd")
const Progress = preload("res://field_progression.gd")
const Wildlife = preload("res://field_wildlife.gd")
const RESCUE_OFFSET := Vector3(-5.10, 0, 2.60)
const PINE_OFFSET := Vector2(-3.60, 1.80)
# A three-quarter flank keeps both gloves and the contact side of the trunk visible.
const STANCE_OFFSET := Vector3(-4.34, 0, 1.74)
const PINE_APPROACH_OFFSET := Vector3(-3.17, 0, 2.94)
var harvest_base := Vector3.ZERO
var RESCUE: Vector3:
	get: return harvest_base + RESCUE_OFFSET

func update_harvest_sites(wood: Vector2) -> void:
	harvest_base = Vector3(wood.x, 0.0, wood.y)
	if is_instance_valid(tree) and tree.phase != "falling":
		tree.position = harvest_base + Vector3(PINE_OFFSET.x, 0.0, PINE_OFFSET.y)
	if is_instance_valid(actor) and world and not world.inventory.settlement.rescued:
		actor.position = RESCUE
const READY := Vector3(-2.7,0,1.72)
# Workers have their own travel pace in world metres per second.
const EMPTY_SPEED := 3.6
const LADEN_SPEED := 2.8
const ACCELERATION := 7.2
const BRAKING := 10.0
const FOOT_RADIUS := .25
const FORESTER_AXE_STANDOFF := 1.27  # v7 hand-keyed chop: trunk centre sits 1.27 m ahead of the rig origin at contact (bit on the right flank)
const SUPPLIES := ["wood","stone","meat"]
var world
var worker_id := "forester"
var actor: Node3D
var core_motion: Node3D
var tree
var phase := "waiting_rescue"
var contacts := 0
var contact_position := Vector3.INF
var step_cycle := .0
var travel_speed := 0.0
var restored_service := ""
var swing_time := .0
var swing_landed := false
var pickup_token := ""
var drop_floor := 0
var waiting := .0
var route: Array[Vector3] = []
var supply_model: Node3D
var pack: Node3D
var pack_view = preload("res://field_inventory.gd").new()
var assigned_bank: Node3D
var timber_approach: Array[Vector3] = []
var forage_token := ""
var bank_approach: Array[Vector3] = []
var bank_swing := 0.0
var bank_hit := false
var failed_swings := 0
var previous_tree := ""
var previous_bank := ""
var work_clock := 0.0
var deferred_sources := {}
const CAMP_DUTIES := ["serve","assist","feed","collect","field"]
const FIELD_DUTIES := ["mining","wood","forage","hunt"]
# Warden issue 7 (0.10.8, Compass U2): first job after recruit or replacement.
const Tuning = preload("res://field_progression.gd")
const SURVIVOR_FIRST_JOB_ORDER := Tuning.SURVIVOR_FIRST_JOB_ORDER
const SURVIVOR_FIRST_JOB_TREE_RADIUS := Tuning.SURVIVOR_FIRST_JOB_TREE_RADIUS
const SURVIVOR_FIRST_JOB_TIE_METRES := Tuning.SURVIVOR_FIRST_JOB_TIE_METRES
const SURVIVOR_ASSIST_FOLLOW_DISTANCE := Tuning.SURVIVOR_ASSIST_FOLLOW_DISTANCE
const SURVIVOR_RETARGET_SECONDS := Tuning.SURVIVOR_RETARGET_SECONDS
const SURVIVOR_FIRST_JOB_GUARD_SECONDS := Tuning.SURVIVOR_FIRST_JOB_GUARD_SECONDS
var first_job_guard := 0.0
var first_job_duty := ""
var follow_retarget := 0.0
var last_first_job_candidates: Array = []
var camp_cursor := 0
var priority_order_available := true
var field_cursor := 0
var assisted_plot := ""
var output_pickup := ""
var output_cursor := 0
var repair_job := ""
var transfer_mesh: Node3D
var spend_kind := ""
var delivery_stream: Array[Dictionary] = []
var receipt_departure:=Vector3.ZERO
var launch_window:=.58
var unload_packets: Array[Dictionary] = []
var unload_apron := Vector3.INF
var unload_lane := Vector3.ZERO
var next_packet := 0
var dispatch_count := 0
var outdoor_route = preload("res://field_home_route.gd").new()
var walking_aisles: RefCounted
var walking_destination := Vector3.INF
var walking_origin := Vector3.INF
var walking_waypoint := Vector3.INF
const PICKUP_REACH := 1.22
# Check for waiting camp work after a bounded field circuit.
const FIELD_SHIFT_SECONDS := 38.
const WORK_WAIT_BUNDLES := 12
var shift_seconds := 0.0
var wildlife: Node3D
var hunt_contacted := false
var hunt_elapsed := 0.0
var hunt_retry := 0.0
var hunt_goal := Vector3.INF
var hunt_replans := 0
var defender: Node3D
var retaliation := {}
var defend_elapsed := 0.0
var defend_landed := false
var hit_flare := 0.0
var fallen_elapsed := .7
var health_label: Label3D
# Clear both open leaves before turning laterally on either side of the gate.
const GATE_LANDING := 2.55
const UNLOAD_WEST := Vector3(-1.38, 0, 1.34)
const UNLOAD_EAST := Vector3(1.88, 0, .65)
const RAW_RULES = preload("res://field_settlement.gd")

func make_customer(id: String) -> Node3D:
	if id not in ["cust_bald_m", "cust_brown_f", "cust_bun_f"]: return null
	var person := Human.new()
	person.configure(id)
	return person

func setup(host: Node3D) -> void:
	world = host
	actor = Human.new()
	actor.name = "RescuedForester"
	update_harvest_sites(world.field_env.wood_a_position())
	actor.rotation.y = -.50
	actor.configure("crew_forester_m")
	actor.add_to_group("snow_track_survivors")
	add_child(actor)
	health_label = Label3D.new()
	health_label.name = "SurvivorHealth"
	health_label.position.y = 2.15
	health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	health_label.font_size = 29
	health_label.pixel_size = .007
	health_label.modulate = Color("#ffd49a")
	health_label.hide()
	actor.add_child(health_label)
	wildlife = Wildlife.new()
	add_child(wildlife)
	wildlife.setup(world)
	pack = preload("res://field_carry.gd").new()
	add_child(pack)
	# B at 8 s: the top of the carried food stands roughly 2.3 worker heights.
	# The full six balances stay in worker_load independent of representative meshes.
	pack.visual_top = 1.90*2.30/.80
	pack.fit_to_viewport = false
	pack.setup(pack_view,actor,world.FieldArt.make)
	pack.rack.scale = Vector3.ONE
	_sync_pack()
	var journal: Dictionary = world.inventory.settlement
	camp_cursor = posmod(int(journal.served)+int(journal.processed_wood)+int(journal.processed_stone),CAMP_DUTIES.size())
	field_cursor = posmod(int(journal.worker_deliveries),FIELD_DUTIES.size())
	tree = world.add_resource_source("survivor-work-pine","wood",PINE_OFFSET + Vector2(harvest_base.x, harvest_base.z),1)
	if journal.rescued and not Crew.survivor_alive(journal):
		phase = "fallen"
		actor.hide()
	elif int(journal.worker_meal)>0:
		restored_service = "cooker_output"
		actor.position = _cooked_apron()
		_go_to_counter()
	elif not world.inventory.settlement.worker_supply.is_empty():
		restored_service = "store"
		actor.position = _shelf_apron()
		_begin_supply_run(world.inventory.settlement.worker_supply)
	elif not world.inventory.settlement.worker_carry_token.is_empty():
		actor.position = (harvest_base + STANCE_OFFSET)
		_begin_inbound(true)
	elif _has_finished_goods() or _worker_cash()>0:
		actor.position = READY
		_return_to_shelf()
	elif world.inventory.settlement.worker_load.values().any(func(n): return n > 0):
		actor.position = READY
		_begin_bin_delivery()
	elif world.inventory.settlement.rescued:
		actor.position = READY
		phase = "waiting_storage"

func at_rescue(at: Vector3) -> bool:
	return phase == "waiting_rescue" and world.inventory.settlement.get("survivor_paid",false) and at.distance_to(actor.global_position) <= 1.46

func sync_core_appearance() -> void:
	var wanted: bool = world.player_wardrobe.companion_selected and world.player_character() != 1 and can_defend()
	set_core_appearance(wanted)

func set_core_appearance(enabled: bool) -> bool:
	if enabled == is_instance_valid(core_motion): return true
	if enabled:
		var display := preload("res://field_companion_motion.gd").new()
		display.name = "Character1Companion"
		actor.add_child(display)
		if not display.bind(world, actor):
			display.queue_free()
			return false
		core_motion = display
		actor.tool_pose = Callable(display, "clear_tool_path")
		actor.body_model.hide()
	else:
		actor.tool_pose = Callable()
		actor.use_player_tools(false)
		core_motion.hide()
		core_motion.queue_free()
		core_motion = null
		actor.body_model.show()
	if world.tracks.living.has(actor):
		world.tracks.living[actor].sole_sample = Callable(core_motion.gait, "snow_contact_points") if enabled else Callable()
		world.tracks.reset_actor(actor)
	if phase in ["to_tree", "work_ready"] or (phase == "chopping" and not swing_landed):
		# The two rigs have different reach. Find a fresh approach after an
		# appearance change while preserving any already committed tree cuts.
		actor.work_strike_point = Vector3.INF
		actor.pose("idle", 0.)
		if not _begin_outbound():
			_go_home_bulk()
	elif phase in ["mining", "mining_approach"] and is_instance_valid(assigned_bank):
		# Re-enter the working stance for the new body. An accepted strike
		# remains on the bank and its existing receipt is never issued again.
		actor.work_strike_point = Vector3.INF
		actor.pose("idle", 0.)
		route = _bank_path(assigned_bank, actor.global_position)
		if route.is_empty():
			_go_home_bulk()
		else:
			phase = "mining_approach"
	return true

func _motion_contact(action: StringName, at: Vector3) -> void:
	if core_motion: core_motion.contact(action, at)

func can_claim(token: String) -> bool:
	if phase != "pickup" or token != pickup_token or not world.drops.has(token) or not is_instance_valid(tree): return false
	var item: Dictionary = world.drops[token]
	return item.kind == "wood" and item.at.distance_to(actor.global_position) <= .24 and item.from.distance_to(tree.global_position+Vector3.UP*.29) < .04 and item.age >= .41 and _travel_clear(actor.global_position,item.at,.035)

func at_wood_receiver() -> bool:
	return phase == "unload" and actor.global_position.distance_to(_shelf_apron()) < .23

func _begin_inbound(carrying: bool) -> void:
	var destination := _shelf_apron() if carrying and world.inventory.storage_open("wood") else READY
	route = _camp_route(actor.global_position,destination)
	if route.is_empty(): route.assign([destination])
	phase = "carrying" if carrying else "first_walk"

func _sync_pack() -> void:
	var journal: Dictionary = world.inventory.settlement
	var display: Dictionary = journal.worker_load.duplicate()
	if journal.worker_carry_token != "": display.wood += 1
	if journal.worker_supply != "": display[journal.worker_supply] += 1
	pack_view.carried = display
	var market: Dictionary = journal.get("market",{})
	var products: Dictionary = market.get("worker_products",{})
	pack_view.settlement.hand_products = {"planks":int(products.get("planks",0)),"blocks":int(products.get("blocks",0))}
	pack_view.settlement.held_meal = int(journal.worker_meal)
	pack_view.settlement.pocket_cash = int(market.get("worker_cash",0))
	pack.sync()
	actor.bundle.hide()

## --- Warden issue 7: first job (Compass spec U2) ------------------------------------------
## Read-only candidate list: [{duty, target, kind, order, distance}].
func first_job_candidates() -> Array:
	var out: Array = []
	var feet := actor.global_position
	var add := func(duty: String, target: Vector3, kind := ""):
		if not target.is_finite(): return
		out.append({"duty": duty, "target": target, "kind": kind, "order": SURVIVOR_FIRST_JOB_ORDER.find(duty),
			"distance": Vector2(feet.x, feet.z).distance_to(Vector2(target.x, target.z))})
	add.call("repair", _probe_repair())
	if _probe_assistance(): add.call("assist", _shelf_apron())
	var supply := _next_supply()
	if not supply.is_empty(): add.call("feed", _supply_apron(supply), supply)
	var raw := _probe_output()
	if not raw.is_empty(): add.call("collect", _supply_apron(raw), raw)
	if _can_deliver_counter(): add.call("serve", _counter_apron(), "counter")
	elif _can_fetch_meal(): add.call("serve", _meal_pickup_apron(), "meal")
	var pine := _probe_tree(feet)
	if pine: add.call("wood", pine.global_position)
	return out

## Nearest candidate; candidates within the tie distance go by list order.
static func pick_first_job(candidates: Array) -> Dictionary:
	if candidates.is_empty(): return {}
	var nearest := INF
	for c: Dictionary in candidates: nearest = minf(nearest, float(c.distance))
	var best := {}
	for c: Dictionary in candidates:
		if float(c.distance) > nearest + SURVIVOR_FIRST_JOB_TIE_METRES: continue
		if best.is_empty() or int(c.order) < int(best.order): best = c
	return best

func _probe_repair() -> Vector3:
	if not world.encounters or not world.encounters.raids: return Vector3.INF
	var sites = world.encounters.raids.sites
	if sites.director.phase == "attack": return Vector3.INF
	var book = world.inventory
	for id: String in sites.director.condition:
		var at: Vector3 = sites.repair_position(id)
		if not at.is_finite() or not world.field_env.is_inside_camp(at): continue
		var bill: Dictionary = sites.director.repair_bill(id)
		if bill.is_empty(): continue
		var ok := true
		for kind: String in bill:
			var due: int = maxi(0,int(bill[kind])-int(book.settlement.worker_load.get(kind,0)))
			if due > world.carry.available_on_shelf(kind): ok = false
		if ok: return at
	return Vector3.INF

func _assistance_candidates() -> Array:
	var book = world.inventory
	var candidates := [world.Progress.next_build(book)]
	var selected: String = world.settlement_loop.conveyors.menu.selected
	if selected in world.Progress.LINES and book.offer_open(selected):
		candidates.erase(selected)
		candidates.push_front(selected)
	for id: String in book.paid:
		if not candidates.has(id): candidates.append(id)
	return candidates

func _probe_assistance() -> bool:
	var book = world.inventory
	if not book.settlement.rescued: return false
	var candidates := _assistance_candidates()
	for id: String in candidates:
		if not book.offer_open(id) or not _plot_authorized(id): continue
		if id in ["snow_garage","snow_truck"]: continue
		var pad: Node3D = world.carry.receivers.get(id)
		if not pad or not pad.is_visible_in_tree(): continue
		if not _assistance_route_available(id, _assistance_stance(id, pad)): continue
		for kind: String in book.remaining(id):
			# Probe the same raw pack kinds as _prepare_assistance; refined
			# plot ingredients have no worker_load entries.
			if not book.settlement.worker_load.has(kind): continue
			var due := _still_due(id,kind)
			var carried := int(book.settlement.worker_load[kind])
			var amount := mini(maxi(0,due-carried),_available_plot_stock(id, kind)) if book.storage_open(kind) else 0
			if due > 0 and amount+carried > 0: return true
	return false

func _probe_output() -> String:
	for raw: String in ["wood","stone"]:
		if world.settlement_loop.worker_finished_output(raw) > 0 and _supply_apron(raw).is_finite(): return raw
	return ""

func _probe_tree(feet: Vector3) -> Node3D:
	var best: Node3D
	var nearest := SURVIVOR_FIRST_JOB_TREE_RADIUS
	for pine in world.trees:
		if not _source_available(pine,"rooted"): continue
		var d := Vector2(feet.x, feet.z).distance_to(Vector2(pine.global_position.x, pine.global_position.z))
		if d <= nearest:
			nearest = d
			best = pine
	return best

func _commit_first_job(c: Dictionary) -> bool:
	match String(c.duty):
		"repair": return _prepare_repair()
		"assist": return _prepare_assistance()
		"feed":
			_load_hopper_stock(String(c.kind))
			return not phase in ["waiting_rescue", "waiting_storage", "idle", "fallen"]
		"collect": return _begin_output_pickup()
		"serve":
			if String(c.kind) == "counter": _go_to_counter()
			else: _to_cooker()
			return true
		"wood":
			if not _choose_tree(actor.global_position): return false
			# Only a nearby pine: never a long first walk to a far field pine.
			var feet := actor.global_position
			if Vector2(feet.x, feet.z).distance_to(Vector2(tree.global_position.x, tree.global_position.z)) > SURVIVOR_FIRST_JOB_TREE_RADIUS: return false
			if not _dispatch_field_route(timber_approach): return false
			phase = "to_tree"
			return true
	return false

## Starts the survivor's first job in this frame. Never leaves the survivor
## in waiting_rescue / waiting_storage / idle.
func _begin_first_job(fall_back := true) -> bool:
	first_job_guard = SURVIVOR_FIRST_JOB_GUARD_SECONDS
	var candidates := first_job_candidates()
	last_first_job_candidates = candidates.duplicate(true)
	var before := phase
	while not candidates.is_empty():
		var choice := pick_first_job(candidates)
		if _commit_first_job(choice):
			first_job_duty = String(choice.duty)
			if before in ["waiting_rescue", "fallen"] and world.has_method("_combat_number"):
				world._combat_number(actor.global_position + Vector3.UP * 2.0, "Got it!", Color("#f8fbff"))
			return true
		candidates.erase(choice)
	if not fall_back: return false
	# Nothing nearby qualifies: follow the player at 2 m and re-check every
	# 0.5 s. Never default to a long outbound walk to a far field pine.
	first_job_duty = "assist_follow"
	phase = "assist_follow"
	waiting = 0.0
	follow_retarget = SURVIVOR_RETARGET_SECONDS
	route.clear()
	return true

## Keep the committed target; retarget in the same frame once it is invalid.
func _keep_first_job() -> void:
	var invalid := phase in ["waiting_storage", "waiting_rescue", "idle"]
	if first_job_duty == "wood" and phase == "to_tree" and (not is_instance_valid(tree) or tree.phase != "rooted"): invalid = true
	if first_job_duty == "assist" and phase == "assist_plot" and not world.inventory.offer_open(assisted_plot): invalid = true
	if invalid: _begin_first_job()

func assist_follow_point() -> Vector3:
	var player: Node3D = world.actor
	var back := player.global_basis.z
	back.y = 0.0
	if back.length_squared() < 1e-6: back = Vector3.BACK
	return player.global_position + back.normalized() * SURVIVOR_ASSIST_FOLLOW_DISTANCE

func _advance_assist_follow(dt: float) -> void:
	follow_retarget -= dt
	if follow_retarget <= 0.0:
		follow_retarget = SURVIVOR_RETARGET_SECONDS
		if _begin_first_job(false): return
	var target := assist_follow_point()
	if actor.global_position.distance_to(target) > .25:
		_walk(target, dt)
	else:
		step_cycle = fposmod(step_cycle+dt*.45,1)
		actor.pose("idle",step_cycle)

func _begin_outbound() -> bool:
	var staging: Vector3 = world.gates[0].to_global(Vector3(0,0,GATE_LANDING))
	var outside := _in_work_area(actor.global_position)
	var start := actor.global_position if outside else staging
	if not _choose_tree(start): return false
	if not _dispatch_field_route(timber_approach): return false
	phase="to_tree"
	return true

func _paid_walkways():
	if not world or not world.settlement_loop or not world.settlement_loop.conveyors or not world.camp_layout:
		return null
	var purchases: Array = world.inventory.build_order
	if world.Progress.SUPPLY_LINE not in purchases and world.Progress.FOOD_LINE not in purchases:
		return null
	# Layout is restored after the survivor and conveyors are constructed.
	# Rebuild before the first reservation or stride after a purchase or move.
	var belts = world.settlement_loop.conveyors
	belts.refresh_paths()
	return belts.network

func _service_apron(kind: String, ordinary: Vector3) -> Vector3:
	var network = _paid_walkways()
	if network:
		return network.accessible_service(kind)
	return Vector3(ordinary.x,0,ordinary.z)

func _shelf_apron() -> Vector3:
	var apron := _service_apron("store", world.depot.apron.global_position)
	if not apron.is_finite(): return apron
	var layout = world.camp_layout
	if not _paid_walkways() and is_instance_valid(layout) and world.field_env.camp_layout_level <= 2:
		var center: Vector2 = layout.center("storage_wood")
		var original: Vector2 = layout.original["storage_wood"]
		if not center.is_equal_approx(original):
			# A moved compact storehouse can put the front apron behind the
			# south gate leaf. Work the side that faces the public courtyard.
			var body: Rect2 = layout.footprint("storage_wood", center)
			var obstacles: Array[Rect2] = layout.obstacles()
			for side: float in [signf(original.x - center.x), -signf(original.x - center.x)]:
				if is_zero_approx(side): side = 1.0
				var edge := body.end.x if side > 0.0 else body.position.x
				var landing := Vector3(edge + side * (FOOT_RADIUS + .08), 0, body.end.y + 0.38)
				var feet := Vector2(landing.x, landing.z)
				if obstacles.any(func(rect: Rect2): return rect.grow(FOOT_RADIUS + 0.04).has_point(feet)): continue
				if world.field_env.is_inside_camp(landing) and world.depot.at_loading_area(landing) and _travel_clear(landing, landing, FOOT_RADIUS):
					return landing
	var gate = world.gates[0]
	var local: Vector3 = gate.to_local(apron)
	if not _paid_walkways() and gate.active and absf(local.x) < gate.half_span and local.z < 0.0 and local.z >= -gate.leaf_length:
		# The loading mat shares the gate throat in the compact camp.
		# Use a shoulder to start the next trip clear of the open leaves.
		var wall: Rect2 = world.depot.FOOTPRINT
		for side in [wall.position.x - FOOT_RADIUS - 0.11, wall.end.x + FOOT_RADIUS + 0.11]:
			var shoulder: Vector3 = world.depot.house.to_global(Vector3(side, 0.0, wall.end.y + 0.44))
			if world.field_env.is_inside_camp(shoulder) and world.depot.at_loading_area(shoulder) and _travel_clear(shoulder, shoulder, FOOT_RADIUS):
				return shoulder
	if not _travel_clear(apron, apron, FOOT_RADIUS):
		var toward: Vector3 = world.depot.house.global_position - apron
		toward.y = 0.0
		for step in range(1, 16):
			var landing := apron + toward.normalized() * (step * 0.02)
			if _travel_clear(landing, landing, FOOT_RADIUS):
				return landing
	return apron

func _cooked_apron() -> Vector3:
	var network = _paid_walkways()
	if network: return network.accessible_service("cooker_output")
	var landing: Vector3 = world.lakeshore.output_apron_position()
	var toward: Vector3 = world.lakeshore.guard.global_position - landing
	toward.y = 0.
	# Walk completion permits a 15 mm residual. Leave room inside the
	# transaction reach so an oblique approach can collect the cooked lot.
	var inside_reach := landing + toward.normalized() * 0.04
	if world.lakeshore.at_output(inside_reach) and _travel_clear(inside_reach, inside_reach, FOOT_RADIUS):
		return inside_reach
	return Vector3(landing.x, 0., landing.z)

func _counter_apron() -> Vector3:
	return _service_apron("counter",world.counter.service_point.global_position)

func _supply_apron(kind: String) -> Vector3:
	var ordinary: Vector3 = world.lakeshore.apron_position() if kind == "meat" else world.processors.apron_position(kind)
	# A worker can also carry building tender to a machine's unbuilt plot.
	if not world.inventory.is_machine_owned(kind): return ordinary
	var network = _paid_walkways()
	if network: return network.accessible_service(kind)
	if world.field_env.is_inside_camp(ordinary) and _travel_clear(ordinary, ordinary, FOOT_RADIUS): return ordinary
	var layout = world.camp_layout
	# Saved cargo resumes during settlement setup. The first supply tick resolves
	# its destination after the camp has restored its paid building positions.
	if not is_instance_valid(layout): return Vector3.INF
	var offer: String = world.Progress.MACHINES[kind]
	var run: Rect2 = layout.footprint(offer, layout.center(offer)).grow(FOOT_RADIUS + 0.10)
	var center := run.get_center()
	var best := Vector3.INF
	var nearest := INF
	for side in [Vector2(run.position.x, center.y), Vector2(run.end.x, center.y),
			Vector2(center.x, run.position.y), Vector2(center.x, run.end.y)]:
		var at := Vector3(side.x, 0.0, side.y)
		if not world.field_env.is_inside_camp(at) or not _travel_clear(at, at, FOOT_RADIUS): continue
		var recognized: bool = world.lakeshore.at_cooker(at) if kind == "meat" else world.processors.at_station(at) == kind
		var distance := ordinary.distance_squared_to(at)
		if recognized and distance < nearest:
			nearest = distance
			best = at
	return best

func _available_surplus(kind: String) -> int:
	var stock: int = world.carry.available_on_shelf(kind)
	# Keep reserved player flights intact. A waiting cook/processor may take one
	# unit even while the next building still needs the same raw material.
	var remaining: Dictionary = world.inventory.remaining(world.next_project)
	return mini(stock,maxi(1,stock-int(remaining.get(kind,0))))

func _next_supply() -> String:
	if not world.inventory.complete(world.Progress.SECOND): return ""
	for offset in SUPPLIES.size():
		var kind: String = SUPPLIES[(dispatch_count+offset)%SUPPLIES.size()]
		if not world.settlement_loop.conveyors.line_live(kind) and world.settlement_loop.available_to_feeder(kind) and _available_surplus(kind)>0 and _supply_apron(kind).is_finite(): return kind
	return ""

func _begin_supply_run(kind: String) -> void:
	supply_model = world.FieldArt.make(kind)
	actor.add_child(supply_model)
	supply_model.hide()
	_sync_pack()
	supply_model.position = Vector3(0,.58,.235)
	route.assign([_supply_apron(kind)])
	phase = "supply_out"

func _needs_customer_meat() -> bool:
	var belts=world.settlement_loop.conveyors
	if world.settlement_loop.worker_market_needs("meal")==0 or belts.line_live("meat"):
		return false
	var journal:Dictionary=world.inventory.settlement
	if journal.hoppers.meat>0 or RAW_RULES.waiting_meals(journal)>0:
		return false
	return (
		world.settlement_loop.available_to_feeder("meat")
		and _available_surplus("meat")>0
		and _supply_apron("meat").is_finite()
	)

func _leave_shelf() -> void:
	if _has_finished_goods():
		world.settlement_loop.worker_bank_unrequested_goods()
		_sync_pack()
	if _worker_cash()>0:
		world.settlement_loop.worker_bank_cash()
		_sync_pack()
	if _prepare_repair(): return
	# Reserve one early service opportunity per field shift. A visible customer
	# can be served from stored meat before the porter sets out on a long haul.
	# Ordinary rotation still supplies the saw, quarry and construction plots.
	if priority_order_available and world.counter and world.counter.active:
		if _can_fetch_meal():
			priority_order_available=false
			_to_cooker()
			return
		if _needs_customer_meat():
			priority_order_available=false
			_load_hopper_stock("meat")
			return
	# Advance after each opportunity so a busy kitchen, full stockroom or a
	# stream of customers cannot starve an open contract or field gathering.
	for offset in CAMP_DUTIES.size():
		var duty: String = CAMP_DUTIES[camp_cursor]
		camp_cursor = (camp_cursor+1)%CAMP_DUTIES.size()
		match duty:
			"serve":
				if _can_deliver_counter():
					_go_to_counter()
					return
				if _can_fetch_meal():
					_to_cooker()
					return
			"assist":
				if _prepare_assistance(): return
			"collect":
				if _begin_output_pickup(): return
			"feed":
				var kind := _next_supply()
				if not kind.is_empty():
					_load_hopper_stock(kind)
					return
			"field":
				_start_field_job()
				return

func _begin_output_pickup() -> bool:
	var outputs := ["wood","stone"]
	for offset in outputs.size():
		var index := (output_cursor+offset)%outputs.size()
		var raw: String = outputs[index]
		if world.settlement_loop.worker_finished_output(raw)<=0: continue
		var apron := _supply_apron(raw)
		if not apron.is_finite(): continue
		output_cursor = (index+1)%outputs.size()
		output_pickup = raw
		route.assign([apron])
		phase = "collect_output"
		return true
	return false

func _prepare_repair() -> bool:
	var sites = world.encounters.raids.sites
	if sites.director.phase == "attack": return false
	var book = world.inventory
	for id: String in sites.director.condition:
		var at: Vector3 = sites.repair_position(id)
		if not at.is_finite() or not world.field_env.is_inside_camp(at): continue
		var bill: Dictionary = sites.director.repair_bill(id)
		if bill.is_empty(): continue
		var load := {}
		for kind: String in bill:
			var due: int = maxi(0,int(bill[kind])-int(book.settlement.worker_load.get(kind,0)))
			if due > world.carry.available_on_shelf(kind): break
			load[kind] = due
		if load.size() != bill.size(): continue
		for kind: String in load:
			book.stored[kind] -= load[kind]
			book.settlement.worker_load[kind] += load[kind]
		repair_job = id
		route.assign([at])
		phase = "repair_site"
		if world.settlement_loop.commit_receipt("worker_pickup",actor.global_position):
			_sync_pack()
			for kind: String in load:
				_draw_shelf_pickup(kind,load[kind])
		return true
	return false

func _deliver_repair(dt: float) -> void:
	var sites = world.encounters.raids.sites
	var at: Vector3 = sites.repair_position(repair_job)
	if sites.director.phase != "attack" and at.is_finite() and not sites.director.repair_bill(repair_job).is_empty():
		route.assign([at])
		if not _walk_route(dt,true): return
		if sites.worker_repair(repair_job):
			_motion_contact(&"repair",at)
			_sync_pack()
	repair_job = ""
	_begin_bin_delivery()

func _load_hopper_stock(kind: String) -> void:
	dispatch_count = (SUPPLIES.find(kind)+1)%SUPPLIES.size()
	var journal: Dictionary = world.inventory.settlement
	var space := RAW_RULES.HOPPER_CAPACITY-int(journal.hoppers[kind])-int(journal.line_load[kind])-int(world.carry.incoming(kind,kind))
	var amount := mini(_available_surplus(kind),space)
	if amount <= 0: return
	world.inventory.stored[kind] -= amount
	journal.worker_supply = kind
	journal.worker_load[kind] += amount-1
	if world.settlement_loop.commit_receipt("worker_pickup",actor.global_position):
		_begin_supply_run(kind)
		_draw_shelf_pickup(kind,amount)

func _draw_shelf_pickup(kind: String, amount: int) -> void:
	var exchange = world.settlement_loop.exchange
	exchange.draw_worker_transfer(kind,amount,exchange._shelf(kind),true)

func _advance_supply(dt: float) -> void:
	var journal: Dictionary = world.inventory.settlement
	var kind: String = journal.worker_supply
	# A connection may be bought while the porter is already on the way,
	# or after this load was saved. Return that owned cargo to its own bay.
	if phase in ["supply_out","supply_unload"] and world.settlement_loop.conveyors.line_live(kind):
		supply_model.hide()
		_sync_pack()
		route.assign([_shelf_apron()])
		phase = "supply_return"
	match phase:
		"supply_out":
			var apron := _supply_apron(kind)
			if not apron.is_finite():
				route.assign([_shelf_apron()])
				phase = "supply_return"
				return
			route.assign([apron])
			var reached := _walk_route(dt,true)
			actor.bundle.hide()
			if reached:
				waiting = 0.0
				phase = "supply_unload"
		"supply_unload":
			var recognized: bool = world.lakeshore.at_cooker(actor.global_position) if kind == "meat" else world.processors.at_station(actor.global_position) == kind
			if not recognized or actor.global_position.distance_to(_supply_apron(kind)) > .42:
				supply_model.hide()
				_sync_pack()
				phase = "supply_out"
				return
			# The player may have filled this hopper during the trip. Carry the
			# unit back to its own shelf instead of discarding it or overfilling.
			if not world.settlement_loop.available_to_feeder(kind):
				supply_model.hide()
				_sync_pack()
				route.assign([_shelf_apron()])
				phase = "supply_return"
				return
			if not supply_model.visible:
				supply_model.show()
				pack_view.carried[kind] -= 1
				pack.sync()
			waiting += dt
			var t := clampf(waiting/.16,0.,1.)
			var target: Vector3 = world.lakeshore.cooker_input.global_position if kind=="meat" else world.processors.input_position(kind)
			supply_model.global_position = _rack_from(kind).lerp(target,t)+Vector3.UP*.22*sin(PI*t)
			if t >= 1.0:
				journal.hoppers[kind] += 1
				if journal.worker_load[kind] > 0:
					journal.worker_load[kind] -= 1
					if world.settlement_loop.commit_receipt("spend_"+kind,target):
						waiting = 0.
						supply_model.hide()
						_sync_pack()
					return
				journal.worker_supply = ""
				if world.settlement_loop.commit_receipt("spend_"+kind,target):
					supply_model.queue_free()
					_sync_pack()
					pack.rack.show()
					route.assign([_shelf_apron()])
					phase = "supply_back"
		"supply_return":
			var reached := _walk_route(dt,true)
			actor.bundle.hide()
			if reached:
				var returning := 1+int(journal.worker_load[kind])
				world.inventory.stored[kind] += returning
				journal.worker_load[kind] = 0
				journal.worker_supply = ""
				var exchange = world.settlement_loop.exchange
				var shelf: Vector3 = exchange._shelf(kind)
				if world.settlement_loop.commit_receipt("deposit_"+kind,shelf):
					exchange.draw_worker_transfer(kind,returning,shelf,false)
					supply_model.queue_free()
					_sync_pack()
					_start_field_job()
		"supply_back":
			var destination := _shelf_apron() if world.inventory.storage_open("wood") else READY
			if _walk_route(dt,false) and actor.global_position.distance_to(destination) < .20:
				_leave_shelf()

func _travel_clear(start: Vector3, end: Vector3, radius: float) -> bool:
	return world.field_env.travel_clear(start,end,radius)

func _has_cargo() -> bool:
	if worker_id == "camp_hauler": return not world.inventory.settlement.campaign.crew2.carry_token.is_empty()
	var journal: Dictionary = world.inventory.settlement
	if _has_finished_goods() or _worker_cash()>0 or journal.worker_supply != "" or journal.worker_carry_token != "": return true
	return journal.worker_load.values().any(func(amount): return amount > 0)

func _has_finished_goods() -> bool:
	var journal: Dictionary = world.inventory.settlement
	return journal.worker_meal>0 or journal.get("market",{}).get("worker_products",{}).values().any(func(amount):return amount>0)

func _can_deliver_counter() -> bool:
	if not world.counter.active or not _counter_apron().is_finite(): return false
	if world.inventory.till_balance() > world.counter.cash_in_exchange(): return true
	var journal: Dictionary = world.inventory.settlement
	if int(journal.worker_meal)>0 and world.settlement_loop.counter_accepts("meal"): return true
	var products: Dictionary = journal.market.worker_products
	for kind: String in products:
		if int(products[kind])>0 and world.settlement_loop.counter_accepts(kind): return true
	return false

func _worker_cash() -> int:
	return int(world.inventory.settlement.get("market",{}).get("worker_cash",0))

func _yield_at_gate(from: Vector3, to: Vector3) -> Vector3:
	if not world.camp_active: return Vector3.INF
	for gate in world.gates:
		if not gate.active: continue
		var worker: Vector3 = gate.to_local(from)
		if absf(worker.x) > gate.HALF_SPAN or absf(worker.z) <= .22 or absf(worker.z) > GATE_LANDING+.35: continue
		var goal: Vector3 = gate.to_local(to)
		if worker.z * goal.z >= 0.0 or absf(goal.x) > .10: continue
		var player: Vector3 = gate.to_local(world.actor.global_position)
		if absf(player.x) > .67 or absf(player.z) > GATE_LANDING+.47: continue
		var side := signf(worker.z)
		var approaching: bool = world.actor.velocity.dot(gate.global_basis.z) * side > .15
		var through_lane := player.z * side
		if through_lane < -1.10 and not approaching: continue
		var turnout := Vector3(side*.78,0.,side*GATE_LANDING)
		if absf(worker.z) < gate.LEAF_LENGTH + FOOT_RADIUS + .12: turnout.x = worker.x
		return gate.to_global(turnout)
	return Vector3.INF


func _conveyor_waypoint(network, before: Vector3, destination: Vector3) -> Vector3:
	if is_instance_valid(walking_aisles) and walking_aisles == network.aisles \
			and walking_destination.is_equal_approx(destination) and walking_waypoint.is_finite() \
			and before.distance_squared_to(walking_waypoint) > .12 * .12:
		# The last search already cleared this length of aisle. Walking down
		# the same segment does not require another grid search as each cell
		# rolls underfoot. A rebuild, detour or blocked stride drops the cache.
		var from := Vector2(walking_origin.x,walking_origin.z)
		var target := Vector2(walking_waypoint.x,walking_waypoint.z)
		var feet := Vector2(before.x,before.z)
		if from.distance_squared_to(target) > .001 \
				and Geometry2D.get_closest_point_to_segment(feet,from,target).distance_squared_to(feet) < .025 * .025:
			return walking_waypoint
	walking_aisles = network.aisles
	walking_origin = before
	walking_destination = destination
	walking_waypoint = network.walker_waypoint(before,destination)
	return walking_waypoint

func _walk(destination: Vector3, dt: float, carrying := false) -> bool:
	var before := actor.global_position
	if not destination.is_finite():
		travel_speed = 0.
		actor.pose("idle",step_cycle)
		return false
	destination.y = before.y
	var waypoint := destination
	var network = _paid_walkways()
	var turnout := _yield_at_gate(before,destination)
	if turnout.is_finite():
		waypoint = turnout
	elif world.camp_active and world.field_env.is_inside_camp(before) and world.field_env.is_inside_camp(destination) and world.camp_layout:
		if network:
			waypoint = _conveyor_waypoint(network,before,destination)
			if not waypoint.is_finite(): waypoint = before
		else:
			waypoint = world.camp_layout.next_waypoint(before,destination,FOOT_RADIUS)
	var heading := before.direction_to(waypoint)
	var distance := before.distance_to(waypoint)
	if distance <= .01:
		travel_speed = 0.
		actor.pose("idle",step_cycle)
		return before.distance_to(destination) <= .025
	var desired_yaw := atan2(heading.x,heading.z)
	var turn := angle_difference(actor.rotation.y,desired_yaw)
	if actor.forester_gait.turn_towards(actor, desired_yaw, dt, travel_speed < .6):
		travel_speed = 0.
		actor.bundle.hide()
		return false
	actor.rotation.y += clampf(turn,-8.5*dt,8.5*dt)
	var loaded := carrying or _has_cargo()
	var cruise := LADEN_SPEED if loaded else EMPTY_SPEED
	var corner_limit := lerpf(cruise,cruise*.38,smoothstep(.3,1.9,absf(turn)))
	var speed_limit := minf(corner_limit,sqrt(2.*BRAKING*distance))
	travel_speed = move_toward(travel_speed,speed_limit,(ACCELERATION if speed_limit > travel_speed else BRAKING)*dt)
	var next := before.move_toward(waypoint,travel_speed*dt)
	var inside_step: bool = network != null and world.field_env.is_inside_camp(before) and world.field_env.is_inside_camp(next)
	if not _travel_clear(before,next,FOOT_RADIUS) or (inside_step and not network.pedestrian_clear(before,next,FOOT_RADIUS)):
		walking_aisles = null
		travel_speed = 0.
		actor.pose("idle",step_cycle)
		return false
	actor.global_position = next
	var meters := before.distance_to(next)
	var pace := meters/maxf(dt,.0001)
	step_cycle = fposmod(step_cycle+meters/actor.forester_gait.stride_for_speed(pace),1.)
	actor.travel_pose(step_cycle,pace,loaded)
	actor.bundle.hide()
	return next.distance_to(destination) <= .015

func _walk_route(dt: float, carrying: bool) -> bool:
	if not route.is_empty() and _walk(route[0],dt,carrying):
		route.pop_front()
	return route.is_empty()

func advance(dt: float) -> void:
	if not actor or world.persist_blocked or world.reset_time>0: return
	work_clock+=dt
	var hunter := actor.global_position if phase in ["hunt_approach","hunt_strike"] else Vector3.INF
	wildlife.advance(dt,hunter)
	var journal: Dictionary = world.inventory.settlement
	if journal.rescued and not Crew.survivor_alive(journal):
		if core_motion: core_motion.start_frame()
		_advance_fallen(dt)
		if core_motion: core_motion.advance(dt, "fallen", false)
		return
	if phase == "fallen":
		_return_replacement()
		sync_core_appearance()
	if core_motion: core_motion.start_frame()
	hit_flare = maxf(0.0,hit_flare-dt)
	health_label.visible = hit_flare>0.0
	actor.forester_gait.pivot_frame = false
	var defending := _defend(dt)
	if defending and phase == "assist_plot":
		_pause_plot_transfer()
	elif not defending:
		_advance_tasks(dt)
	if actor.mode=="travel" and not actor.forester_gait.pivot_frame:
		actor.forester_gait.settle_contact(dt,actor)
	else:
		actor.forester_gait.previous_points.clear()
		actor.forester_gait.marker.fill(-1)
		actor.forester_gait.correction.fill(Vector3.ZERO)
	if core_motion:
		var struck := defend_landed if defending else (hunt_contacted if phase == "hunt_strike" else (bank_hit if actor.mode == "mine" else swing_landed))
		core_motion.advance(dt, "defend" if defending else phase, struck)

func can_defend() -> bool:
	return is_instance_valid(actor) and actor.is_visible_in_tree() and Crew.survivor_alive(world.inventory.settlement)

func provoked(attacker: Node3D) -> bool:
	return is_instance_valid(attacker) and float(retaliation.get(attacker.get_instance_id(),-1.0))>world.simulation_time

func apply_enemy_contact(attacker: Node3D, damage: int) -> bool:
	if damage<=0 or not can_defend() or not world.settlement_loop.can_transact(): return false
	if not is_instance_valid(attacker) or attacker not in world.enemies: return false
	var at := actor.global_position
	if at.distance_squared_to(attacker.global_position)>4.84 or not _travel_clear(attacker.global_position,at,.08):
		return false
	var journal: Dictionary = world.inventory.settlement
	var loss := mini(damage,int(journal.get("survivor_hp",Crew.SURVIVOR_HP)))
	journal.survivor_hp = int(journal.get("survivor_hp",Crew.SURVIVOR_HP))-loss
	if not world.settlement_loop.commit_receipt("survivor_hit",at,"hit"): return false
	health_label.text = "%d / %d" % [journal.survivor_hp,Crew.SURVIVOR_HP]
	hit_flare = 2.4
	world._combat_number(at+Vector3.UP*1.45,"−%d" % loss,Color("#ffc196"),actor)
	if journal.survivor_hp == 0:
		phase = "fallen"
		fallen_elapsed = 0.0
		defender = null
		_pause_plot_transfer()
		if is_instance_valid(transfer_mesh): transfer_mesh.queue_free()
		if is_instance_valid(supply_model): supply_model.queue_free()
		for flight: Dictionary in delivery_stream:
			if is_instance_valid(flight.get("mesh")): flight.mesh.queue_free()
		delivery_stream.clear()
		pack.rack.hide()
		world._event("survivor_fallen",at,"defeat")
		return true
	if defender != attacker:
		defender = attacker
		defend_elapsed = -.15
		defend_landed = false
	return true

func _advance_fallen(dt: float) -> void:
	fallen_elapsed += dt
	if fallen_elapsed<.55:
		actor.pose("idle",step_cycle)
		actor.rotation.z = 1.41*smoothstep(0.0,.45,fallen_elapsed)
	else:
		actor.hide()

func _return_replacement() -> void:
	actor.global_position = READY
	actor.rotation = Vector3(0,-.5,0)
	actor.show()
	pack.rack.show()
	retaliation.clear()
	_sync_pack()
	var journal: Dictionary = world.inventory.settlement
	if _has_finished_goods():
		_go_to_counter()
	elif not journal.worker_supply.is_empty():
		_begin_supply_run(journal.worker_supply)
	elif not journal.worker_carry_token.is_empty():
		phase = "carrying"
		route.assign([_shelf_apron()])
	elif journal.worker_load.values().any(func(amount): return amount > 0):
		_begin_bin_delivery()
	else:
		# A survivor re-bought after falling gets the same first-job rule.
		_begin_first_job()

func _defend(dt: float) -> bool:
	if not is_instance_valid(defender): return false
	if not defender.can_receive_swirl() or defender.global_position.distance_squared_to(actor.global_position)>3.85:
		defender = null
		actor.work_strike_point=Vector3.INF
		return false
	if not _travel_clear(actor.global_position,defender.global_position,.045):
		defender = null
		actor.work_strike_point=Vector3.INF
		return false
	travel_speed = 0.0
	actor.bundle.hide()
	var axis := actor.global_position.direction_to(defender.global_position)
	actor.rotation.y = rotate_toward(actor.rotation.y,atan2(axis.x,axis.z),dt*9.0)
	actor.work_strike_point=_defense_face()
	var previous: PackedVector3Array = actor.blade_points()
	defend_elapsed += dt
	actor.pose("chop",maxf(0.0,defend_elapsed)/Human.CHOP_SECONDS)
	if not defend_landed and defend_elapsed>=Human.CHOP_HIT_FROM and defend_elapsed<=Human.CHOP_HIT_TO:
		var next: PackedVector3Array = actor.blade_points()
		for i in mini(previous.size(),next.size()):
			if not defender.contact_segment(previous[i],next[i]): continue
			if not _travel_clear(actor.global_position,next[i],.055): continue
			defend_landed = defender.receive_hit(1,next[i])
			if defend_landed:
				retaliation[defender.get_instance_id()] = world.simulation_time+8.0
				world._event("survivor_defends",next[i],"impact_wood")
				break
	if defend_elapsed>=Human.CHOP_SECONDS:
		defend_elapsed = 0.0
		defend_landed = false
	return true

func _defense_face() -> Vector3:
	var surface: MeshInstance3D=defender.surface
	var skin: TriangleMesh=defender.hit_surface
	if not surface or not skin: return Vector3.INF
	var feet := actor.global_position
	var body := defender.global_position
	var axis := feet.direction_to(body).slide(Vector3.UP).normalized()
	for base: float in [.84,.70,.96,.59]:
		var height := base*float(defender.size_factor())
		var start := Vector3(feet.x,height,feet.z)
		var end := Vector3(body.x,height,body.z)+axis*.42
		var hit := skin.intersect_segment(surface.to_local(start),surface.to_local(end))
		if not hit.is_empty(): return surface.to_global(hit.position)+axis*.058
	return Vector3.INF

func _begin_hunt(origin: Vector3) -> bool:
	if not wildlife.is_huntable() or not world.inventory.storage_open("meat"):
		return false
	if not _in_work_area(wildlife.global_position): return false
	hunt_goal = wildlife.approach_from(origin)
	var approach := _outdoor_path(origin,hunt_goal)
	if not _dispatch_field_route(approach): return false
	hunt_replans = 0
	hunt_retry = 0.0
	phase = "hunt_approach"
	return true

func _advance_hunt(dt: float) -> void:
	if shift_seconds>=FIELD_SHIFT_SECONDS:
		_go_home_bulk()
		return
	if phase == "hunt_pickup":
		hunt_elapsed += dt
		_walk(wildlife.global_position,dt)
		_sweep_drops()
		if hunt_elapsed>=.82:
			_begin_inbound(true)
			phase = "bulk_return"
		return
	if not wildlife.is_huntable():
		_go_home_bulk()
		return
	if phase == "hunt_approach":
		actor.work_strike_point=Vector3.INF
		hunt_retry = maxf(0.0,hunt_retry-dt)
		if hunt_goal.distance_to(wildlife.global_position)>1.12 and hunt_retry==0.0 and _in_work_area(actor.global_position):
			hunt_retry = .38
			hunt_goal = wildlife.approach_from(actor.global_position)
			route = _outdoor_path(actor.global_position,hunt_goal)
			hunt_replans += 1
			if route.is_empty() or hunt_replans>8:
				_go_home_bulk()
				return
		if _walk_route(dt,false):
			hunt_contacted = false
			hunt_elapsed = 0.0
			phase = "hunt_strike"
		return
	var axis := actor.global_position.direction_to(wildlife.global_position)
	actor.rotation.y = rotate_toward(actor.rotation.y,atan2(axis.x,axis.z),dt*8.0)
	var hunt_level := Vector3.UP*.87
	var near: Vector3=wildlife.intersect_blade(actor.global_position+hunt_level,wildlife.global_position+hunt_level)
	actor.work_strike_point=near+axis*.07 if near.is_finite() else Vector3.INF
	var previous: PackedVector3Array = actor.blade_points()
	hunt_elapsed += dt
	actor.pose("chop",hunt_elapsed/Human.CHOP_SECONDS)
	if not hunt_contacted and hunt_elapsed>=Human.CHOP_HIT_FROM and hunt_elapsed<=Human.CHOP_HIT_TO:
		var next: PackedVector3Array = actor.blade_points()
		for i in mini(previous.size(),next.size()):
			var contact: Vector3 = wildlife.intersect_blade(previous[i],next[i])
			if not contact.is_finite(): continue
			if not wildlife.receive_hunting_contact(contact,actor.global_position): continue
			hunt_contacted = true
			world._record_field_event("survivor_hunt_hit",contact)
			if wildlife.hp<=0:
				hunt_elapsed = 0.0
				phase = "hunt_pickup"
			break
	if phase=="hunt_pickup" or hunt_elapsed<Human.CHOP_SECONDS: return
	if not hunt_contacted:
		hunt_goal = wildlife.approach_from(actor.global_position)
		route = _outdoor_path(actor.global_position,hunt_goal)
		hunt_replans += 1
		if route.is_empty() or hunt_replans>8:
			_go_home_bulk()
		else:
			phase = "hunt_approach"
	else:
		hunt_contacted = false
		hunt_elapsed = 0.0

func _advance_tasks(dt: float) -> void:
	if first_job_guard > 0.0:
		first_job_guard = maxf(0.0, first_job_guard - dt)
		_keep_first_job()
	if phase == "assist_follow":
		_advance_assist_follow(dt)
		return
	if not restored_service.is_empty():
		var network = _paid_walkways()
		var floor_point: Vector3
		if network: floor_point = network.accessible_service(restored_service)
		elif restored_service == "cooker_output":
			floor_point = _cooked_apron()
			# Restore uses the rebuilt camp, not the constructor's vanilla
			# cooker position. Either working side can resume a meal delivery.
			if not floor_point.is_finite() or not world.lakeshore.at_output(floor_point) or not _travel_clear(floor_point, floor_point, FOOT_RADIUS):
				floor_point = _supply_apron("meat")
		else: floor_point = _shelf_apron()
		if floor_point.is_finite(): actor.global_position = floor_point
		restored_service = ""
	var journal: Dictionary = world.inventory.settlement
	if phase in ["to_tree","work_ready","chopping","falling","pickup","foraging","mining_approach","mining","hunt_approach","hunt_strike","hunt_pickup"]:
		shift_seconds+=dt
		if shift_seconds>=FIELD_SHIFT_SECONDS and phase in ["to_tree","work_ready","pickup","foraging","mining_approach"]:
			_go_home_bulk()
			return
	if phase in ["carrying","bulk_return","supply_pickup","supply_return","supply_back","bin_delivery"] and world.inventory.storage_open("wood"):
		var door := _shelf_apron()
		if phase == "bin_delivery": door = _shared_unload_position(door)
		if not route.is_empty(): route[-1] = door
		elif actor.global_position.distance_to(door) > .20: route = _camp_route(actor.global_position, door)
	match phase:
		"waiting_rescue":
			step_cycle=fposmod(step_cycle+dt*.45,1)
			actor.pose("idle",step_cycle)
			if not journal.survivor_paid: return
			if not journal.rescued:
				if not world.settlement_loop.recruit_paid_survivor(): return
				if at_rescue(world.actor.global_position):
					world.present_character_contact(&"rescue",actor.global_position)
					_motion_contact(&"rescue",world.actor.global_position)
			sync_core_appearance()
			_begin_first_job()
		"first_walk":
			if _walk_route(dt,false): phase = "waiting_storage"
		"waiting_storage":
			waiting=maxf(0.0,waiting-dt)
			step_cycle = fposmod(step_cycle+dt*.45,1)
			actor.pose("idle",step_cycle)
			if journal.rescued and waiting<=0.0:
				if _can_fetch_meal():
					_to_cooker()
				elif not world.inventory.storage_open("wood"):
					_start_field_job()
				else:
					route.assign([_shelf_apron()])
					phase = "supply_pickup"
		"collect_output":
			if world.settlement_loop.worker_finished_output(output_pickup)<=0:
				_return_to_shelf()
				return
			var apron := _supply_apron(output_pickup)
			if not apron.is_finite():
				_return_to_shelf()
				return
			route.assign([apron])
			if _walk_route(dt,false):
				actor.pose("receive",.48)
				if world.settlement_loop.collect_worker_output(output_pickup):
					_motion_contact(&"deposit",world.processors.output_position(output_pickup))
				_sync_pack()
				_return_to_shelf()
		"repair_site":
			_deliver_repair(dt)
		"meal_collect":
			if not _can_fetch_meal():
				_return_to_shelf()
				return
			route.assign([_meal_pickup_apron()])
			if _walk_route(dt,false):
				if world.settlement_loop.collect_worker_meal(): _go_to_counter()
				else: _return_to_shelf()
				_sync_pack()
		"meal_serve":
			if not _can_deliver_counter():
				_return_to_shelf()
				return
			route.assign([_counter_apron()])
			if _walk_route(dt,false):
				actor.rotation.y = PI
				actor.pose("receive",.48 if world.counter.sale_order != 0 else .22)
				if world.settlement_loop.worker_stock_counter():
					_motion_contact(&"service",world.counter.payment_rest.global_position)
				_sync_pack()
				_return_to_shelf()
		"hunt_approach","hunt_strike","hunt_pickup":
			_advance_hunt(dt)
		"foraging","mining_approach","mining","bulk_return","bin_delivery":
			_work_field(dt)
		"assist_plot":
			_deliver_to_plot(dt)
		"supply_pickup":
			var destination := _shelf_apron() if world.inventory.storage_open("wood") else READY
			if _walk_route(dt,false) and actor.global_position.distance_to(destination) < .20:
				_leave_shelf()
		"supply_out","supply_unload","supply_return","supply_back":
			_advance_supply(dt)
		"to_tree":
			if not _working_tree():
				_go_home_bulk()
			elif _walk_route(dt,false):
				phase = "work_ready"
		"work_ready":
			actor.pose("idle",step_cycle)
			if not _working_tree():
				_go_home_bulk()
			elif tree.cooldown <= 0.:
				var heading := _harvest_heading(tree, false)
				if not core_motion and actor.forester_gait.turn_towards(actor, heading, dt, true): return
				actor.rotation.y = rotate_toward(actor.rotation.y, heading, 3.5 * dt)
				if absf(angle_difference(actor.rotation.y, heading)) > 0.01: return
				drop_floor = world.drop_id
				_begin_swing()
		"chopping":
			_step_swing(dt)
		"falling":
			actor.pose("idle",step_cycle)
			waiting+=dt
			if not is_instance_valid(tree) or waiting>2.4:
				if is_instance_valid(tree): _defer_source(tree)
				_go_home_bulk()
			elif tree.phase == "credited":
				pickup_token = _nearest_new_bundle()
				if pickup_token.is_empty(): _go_home_bulk()
				else: phase = "pickup"
			elif tree.phase == "rooted":
				_go_home_bulk()
		"pickup":
			if not is_instance_valid(tree):
				_go_home_bulk()
				return
			if not world.drops.has(pickup_token):
				pickup_token = _nearest_new_bundle()
				if pickup_token.is_empty(): _go_home_bulk()
			if phase == "pickup":
				_walk(world.drops[pickup_token].at,dt)
				if can_claim(pickup_token):
					if world.inventory.storage_open("wood") and journal.worker_carry_token.is_empty() and journal.worker_deliveries==0:
						if not world.claim_worker_wood(pickup_token):return
						_sync_pack()
					_sweep_drops()
					pickup_token=""
					if journal.worker_deliveries==0 and journal.worker_carry_token!="": _begin_inbound(true)
					else: _go_home_bulk()

		"carrying":
			if _walk_route(dt,true):
				phase = "unload"
				waiting = 0.
		"unload":
			if not at_wood_receiver():
				phase = "carrying"
				actor.bundle.hide()
				_sync_pack()
				route.assign([_shelf_apron()])
				return
			waiting += dt
			var u := clampf(waiting/.28,0,1)
			var target: Vector3 = world.carry._floor_position("wood",int(world.inventory.stored.wood))
			if not actor.bundle.visible:
				receipt_departure=_rack_from("wood")
				actor.bundle.show()
				pack_view.carried.wood=maxi(0,int(pack_view.carried.wood)-1)
				pack.sync(true)
			actor.bundle.global_position = receipt_departure.lerp(target,u)+Vector3.UP*.28*sin(u*PI)
			if u >= 1. and world.receive_worker_wood():
				_motion_contact(&"deposit", target)
				actor.bundle.hide()
				pack.rack.show()
				_sync_pack()
				if journal.worker_load.values().any(func(n): return n > 0): _begin_bin_delivery(true)
				else: _leave_shelf()

func _begin_swing() -> void:
	var aim := _work_face(tree,actor.global_position,false)
	if not aim.is_finite():
		failed_swings += 1
		if _reposition_for_swing(): return
		_defer_source(tree)
		_go_home_bulk()
		return
	actor.rotation.y = _harvest_heading(tree, false)
	actor.work_strike_point=aim
	if not core_motion: travel_speed = 0.
	swing_time = -Human.EQUIP_SECONDS if not core_motion and actor.mode != "chop" else 0.
	swing_landed = false
	if swing_time < 0.:
		actor.change_harvesting_grip(false, true, 0.)
	else:
		actor.pose("chop", 0., true)
	phase = "chopping"

func _step_swing(dt: float) -> void:
	if not is_instance_valid(tree) or not world.surfaces.has(tree):
		_go_home_bulk()
		return
	if tree.phase != "rooted" and not swing_landed:
		waiting=0.0
		phase = "falling"
		return
	if tree.phase=="rooted" and not actor.work_strike_point.is_finite():
		_begin_swing()
		return
	if swing_time < 0.:
		swing_time = minf(0., swing_time + dt)
		actor.change_harvesting_grip(false, true, 1. + swing_time/Human.EQUIP_SECONDS)
		return
	if not core_motion and swing_time >= Human.CHOP_SECONDS and tree.phase != "rooted" and swing_landed:
		swing_time += dt
		var progress := (swing_time - Human.CHOP_SECONDS)/Human.STOW_SECONDS
		actor.change_harvesting_grip(false, false, clampf(progress, 0., 1.))
		if progress < 1.: return
	var before: PackedVector3Array = actor.blade_points()
	swing_time += dt
	if core_motion or (swing_time <= Human.CHOP_SECONDS + dt and actor.mode == "chop"):
		actor.pose("chop", swing_time/Human.CHOP_SECONDS, true)
	if not swing_landed and swing_time>=Human.CHOP_HIT_FROM and swing_time<=Human.CHOP_HIT_TO:
		var after: PackedVector3Array = actor.blade_points()
		var contact := _swept_contact(tree,before,after)
		if not contact.is_empty():
			var hit: Vector3 = contact.position
			world.tree_input_sequence=maxi(world.tree_input_sequence,tree.last_sequence)+1
			var strength := Progress.axe_strike_strength(world.inventory.equipped_axes())
			swing_landed = tree.strike(tree.TREE_ID,world.tree_input_sequence,actor.global_position,actor.global_basis.z,contact.direction,hit,true,strength)
			if swing_landed:
				contacts+=1
				contact_position=hit
				world.lifecycle.record_strike(tree)
				world._event("impact_wood",hit,"",tree)
				world._record_field_event("survivor_chop_contact",hit)
	if not core_motion and swing_time >= Human.CHOP_SECONDS and swing_time < Human.CHOP_SECONDS + Human.STOW_SECONDS and tree.phase != "rooted" and swing_landed:
		return
	if swing_time >= Human.CHOP_SECONDS:
		actor.work_strike_point=Vector3.INF
		failed_swings=0 if swing_landed else failed_swings+1
		if failed_swings > 0 and _reposition_for_swing(): return
		if failed_swings >= 3:
			_defer_source(tree)
			_go_home_bulk()
			return
		if tree.phase=="rooted":
			_begin_swing()
		else:
			previous_tree=String(tree.get_meta("field_source_id"))
			waiting=0.0
			phase="falling"

func _reposition_for_swing() -> bool:
	if failed_swings >= 3 or not _working_tree(): return false
	var from := actor.global_position
	var radial: Vector3 = (from - tree.global_position).slide(Vector3.UP).normalized()
	if radial.is_zero_approx(): radial = -actor.global_basis.z
	var direction := 1.0 if failed_swings == 1 else -1.0
	for angle: float in [PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
		var stance: Vector3 = tree.global_position + radial.rotated(Vector3.UP, angle * direction) * (.72 if core_motion else FORESTER_AXE_STANDOFF)
		if not _in_work_area(stance) or not _work_face(tree, stance, false).is_finite(): continue
		var path := _outdoor_path(from, stance)
		if path.is_empty(): continue
		route = path
		actor.work_strike_point = Vector3.INF
		phase = "to_tree"
		return true
	return false

func _nearest_new_bundle() -> String:
	var selected := ""
	var nearest := INF
	for id: String in world.drops:
		var item: Dictionary = world.drops[id]
		if item.kind != "wood" or id.get_slice("-",1).to_int() <= drop_floor: continue
		if item.from.distance_to(tree.global_position+Vector3.UP*.29) > .04: continue
		var dist := actor.global_position.distance_to(item.at)
		if dist < nearest:
			nearest = dist
			selected = id
	return selected

func _can_fetch_meal() -> bool:
	if not world.counter or not world.counter.active or _has_finished_goods(): return false
	return _counter_apron().is_finite() and _meal_pickup_apron().is_finite()

func _meal_pickup_apron() -> Vector3:
	var source: Vector3 = world.settlement_loop.market_worker_product_source()
	if not source.is_finite(): return source
	if source.is_equal_approx(world.depot.apron.global_position): return _shelf_apron()
	return _cooked_apron()

func _to_cooker() -> void:
	route.assign([_meal_pickup_apron()])
	phase = "meal_collect"

func _go_to_counter() -> void:
	# The counter may still be installing when a saved order resumes.
	route.clear()
	phase = "meal_serve"

func _return_to_shelf() -> void:
	var door := _shelf_apron() if world.inventory.storage_open("wood") else READY
	route = _camp_route(actor.global_position, door)
	phase = "supply_pickup"

func _rack_from(kind: String) -> Vector3:
	return pack._place(pack.HAND,kind,maxi(0,int(pack_view.carried[kind])-1))

func _start_field_job() -> void:
	priority_order_available=true
	shift_seconds=0.
	if world.inventory.settlement.worker_deliveries == 0 and world.inventory.storage_open("wood") and _begin_outbound(): return
	var outside := _in_work_area(actor.global_position)
	var staging: Vector3 = actor.global_position if outside else world.gates[0].to_global(Vector3(0,0,GATE_LANDING))
	var target := _closest_drop(staging)
	assigned_bank = _choose_bank(staging)
	route.clear()
	for offset in FIELD_DUTIES.size():
		var duty: String = FIELD_DUTIES[field_cursor]
		field_cursor = (field_cursor+1)%FIELD_DUTIES.size()
		match duty:
			"forage":
				if target.is_empty(): continue
				if not _dispatch_field_route(_outdoor_path(staging,world.drops[target].at)): continue
				forage_token = target
				phase = "foraging"
			"hunt":
				if not _begin_hunt(staging): continue
			"mining":
				if not is_instance_valid(assigned_bank): continue
				if not _dispatch_field_route(bank_approach): continue
				phase = "mining_approach"
			"wood":
				if not _begin_outbound(): continue
		return
	if outside: _begin_inbound(_has_cargo())
	else:
		waiting=.65
		phase="waiting_storage"

func _in_work_area(point: Vector3) -> bool:
	return not world.field_env.is_inside_camp(point)

func _dispatch_field_route(outdoors: Array[Vector3]) -> bool:
	if outdoors.is_empty(): return false
	var origin := actor.global_position
	if _in_work_area(origin):
		route = outdoors.duplicate()
	else:
		var preserve_pine_approach := (harvest_base + PINE_APPROACH_OFFSET) in outdoors
		route = _camp_route(origin,(harvest_base + PINE_APPROACH_OFFSET) if preserve_pine_approach else outdoors[-1])
		if preserve_pine_approach and not route.is_empty(): route.append(outdoors[-1])
	return not route.is_empty()

func _camp_route(from: Vector3, to: Vector3) -> Array[Vector3]:
	var outbound := not _in_work_area(from)
	if outbound and not _in_work_area(to): return [to]
	if not outbound and _in_work_area(to): return _outdoor_path(from,to)
	var best: Array[Vector3] = []
	var distance := INF
	for gate in world.gates:
		if not gate.active: continue
		var inside: Vector3 = gate.to_global(Vector3(0.,0.,-GATE_LANDING))
		var outside: Vector3 = gate.to_global(Vector3(0.,0.,GATE_LANDING))
		var external := _outdoor_path(outside,to) if outbound else _outdoor_path(from,outside)
		if external.is_empty(): continue
		var interior := from if outbound else to
		var cost := interior.distance_to(inside) + GATE_LANDING*2.
		var previous := outside if outbound else from
		for point in external:
			cost += previous.distance_to(point)
			previous = point
		if cost >= distance: continue
		distance = cost
		if outbound:
			best = [inside,outside]
			best.append_array(external)
		else:
			best = external
			best.append_array([inside,to])
	return best

func resource_observer() -> Vector3:
	return actor.global_position if can_defend() else Vector3.INF

func active_worksite() -> Node3D:
	if not can_defend(): return null
	if phase in ["to_tree","work_ready","chopping","falling","pickup"] and is_instance_valid(tree): return tree
	if phase in ["mining_approach","mining"] and is_instance_valid(assigned_bank): return assigned_bank
	return null

func _clear_outdoor_leg(a: Vector2,b: Vector2) -> bool:
	if not _travel_clear(Vector3(a.x,0,a.y),Vector3(b.x,0,b.y),FOOT_RADIUS+.015): return false
	if outdoor_route.bank.is_empty(): return true
	var span := Rect2(a,Vector2.ZERO).expand(b).grow(.01)
	return not span.intersects(outdoor_route.lake_bounds) or not outdoor_route._crosses(a,b,outdoor_route.bank)

func _outdoor_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var path: Array[Vector3] = []
	var a := Vector2(from.x,from.z)
	var b := Vector2(to.x,to.z)
	outdoor_route.update(world,a)
	if not _clear_outdoor_leg(a,b):
		var corners: PackedVector2Array = outdoor_route.points.duplicate()
		# Stay past the swinging leaves before turning along the exterior wall.
		for gate in world.gates:
			if not gate.active: continue
			for lateral in [0.0,-2.0,2.0]:
				var mouth: Vector3 = gate.to_global(Vector3(lateral,0.,GATE_LANDING))
				corners.append(Vector2(mouth.x,mouth.z))
		for endpoint in [a,b]:
			var dry: Vector2 = world.river.shore_detour(endpoint,FOOT_RADIUS+.015)
			if not dry.is_equal_approx(endpoint): corners.append(dry)
		corners.append(a)
		corners.append(b)
		var graph := AStar2D.new()
		for i in corners.size(): graph.add_point(i,corners[i])
		for i in corners.size():
			for j in range(i):
				if _clear_outdoor_leg(corners[i],corners[j]): graph.connect_points(i,j)
		var detour := graph.get_point_path(corners.size()-2,corners.size()-1)
		if detour.is_empty(): return path
		for i in range(1,detour.size()-1): path.append(Vector3(detour[i].x,0,detour[i].y))
	path.append(to)
	return path

func _closest_drop(origin: Vector3, material := "", source := Vector3.INF) -> String:
	var selected := ""
	var best := INF
	for token: String in world.drops:
		var item: Dictionary = world.drops[token]
		if not material.is_empty() and item.kind!=material: continue
		if source.is_finite() and source.distance_squared_to(item.from)>1.0: continue
		if not _in_work_area(item.at): continue
		if item.kind not in RAW_RULES.WORKER_LOAD or item.age < .30: continue
		var score := origin.distance_squared_to(item.at)
		if item.kind == "meat": score *= .12
		if score < best and not _outdoor_path(origin,item.at).is_empty():
			best = score
			selected = token
	return selected

func _working_tree() -> bool:
	return is_instance_valid(tree) and world.surfaces.has(tree) and tree.phase=="rooted"

func _defer_source(site: Node3D) -> void:
	deferred_sources[String(site.get_meta("field_source_id"))]=work_clock+8.0

func _source_available(site: Node3D, expected_phase: String) -> bool:
	if not is_instance_valid(site) or site.phase!=expected_phase or not _in_work_area(site.global_position): return false
	return world.surfaces.has(site) and float(deferred_sources.get(site.get_meta("field_source_id"),0.0))<=work_clock

func _face_site(site: Node3D) -> void:
	var toward: Vector3 = site.global_position-actor.global_position
	actor.rotation.y=atan2(toward.x,toward.z)

func _harvest_heading(site: Node3D, mining: bool) -> float:
	var toward := site.global_position - actor.global_position
	var offset := Human.BakedSwing.PICK_HEADING if mining else Human.BakedSwing.AXE_HEADING
	if core_motion:
		offset = -.74 if mining else -.14
	return atan2(toward.x, toward.z) + offset

func _work_face(site: Node3D, feet: Vector3, mining: bool) -> Vector3:
	if not is_instance_valid(site) or not world.surfaces.has(site): return Vector3.INF
	var geometry: MeshInstance3D=world.surfaces[site][0]
	var solver = preload("res://field_hit_point.gd")
	var rig: Skeleton3D = core_motion.motion.rig if is_instance_valid(core_motion) else actor.skeleton
	var profile: Dictionary = solver.profile(float(world.layout.actor_height),rig,actor.global_position)
	if not is_instance_valid(core_motion):
		# The forester carries a different shaft/grip assembly from the companion.
		# The baked Mixamo swing sets the reach: shoulder to blade at the contact beat.
		var shoulder_at := maxf(Human.BakedSwing.strike_height(mining), float(profile.shoulder) - float(profile.hip) * .15)
		var baked_reach := Vector2(Human.BakedSwing.reach(mining), shoulder_at - Human.BakedSwing.strike_height(mining)).length()
		profile.tool_reach = maxf(baked_reach - float(profile.arm) * .90, .20)
		# Strike where the baked blade actually lands, a chest-high bite of trunk, so the arms are extended at contact.
		profile.strike_drop = maxf((float(profile.shoulder) - Human.BakedSwing.strike_height(mining)) / float(profile.arm), .10)
	var toward := feet.direction_to(site.global_position).slide(Vector3.UP).normalized()
	var hit: Dictionary = solver.solve(profile,feet,toward,{
		"faces":world.surfaces[site][1], "bounds":geometry.get_aabb(), "transform":geometry.global_transform
	},mining)
	if hit.ok and _travel_clear(feet,hit.point,.035): return hit.point
	return Vector3.INF

func _swept_contact(site: Node3D, before: PackedVector3Array, after: PackedVector3Array) -> Dictionary:
	var surface: MeshInstance3D=world.surfaces[site][0]
	var faces: TriangleMesh=world.surfaces[site][1]
	for i in mini(before.size(),after.size()):
		var start := surface.to_local(before[i])
		var step := surface.to_local(after[i]) - start
		var length := step.length()
		if length == 0.0: continue
		# Normalize the ray for short animated steps and bound it to the sweep.
		var impact := faces.intersect_ray(start, step / length)
		if impact.is_empty() or start.distance_squared_to(impact.position) > length * length: continue
		var hit := surface.to_global(impact.position)
		if _travel_clear(actor.global_position,hit,.035): return {"position":hit,"direction":after[i]-before[i]}
	return {}

func _choose_tree(origin: Vector3, look_beyond_live := true) -> bool:
	var selected: Node3D
	var best := INF
	var first: bool = world.inventory.settlement.worker_deliveries==0
	for pine in world.trees:
		if not _source_available(pine,"rooted"): continue
		var id: String = pine.get_meta("field_source_id","")
		var score := origin.distance_squared_to(pine.global_position)
		if first and id=="survivor-work-pine": score-=220.0
		elif id==previous_tree: score+=65.0
		if score>=best: continue
		var proposed: Array[Vector3]=[]
		var outward: Vector3=pine.global_position.direction_to(origin)
		var practice_stance: Vector3 = (harvest_base + STANCE_OFFSET) if core_motion else pine.global_position + pine.global_position.direction_to((harvest_base + STANCE_OFFSET)) * FORESTER_AXE_STANDOFF
		if id=="survivor-work-pine" and _work_face(pine,practice_stance,false).is_finite():
			proposed=_outdoor_path(origin,practice_stance)
			if first and not proposed.is_empty() and _clear_outdoor_leg(Vector2(harvest_base.x + PINE_APPROACH_OFFSET.x, harvest_base.z + PINE_APPROACH_OFFSET.z),Vector2(practice_stance.x,practice_stance.z)):
				var visible_path := _outdoor_path(origin,harvest_base + PINE_APPROACH_OFFSET)
				if not visible_path.is_empty():
					proposed=visible_path
					proposed.append(practice_stance)
		if proposed.is_empty():
			for octant:int in [0,1,-1,2,-2,3,-3,4]:
				var stance: Vector3=pine.global_position+outward.rotated(Vector3.UP,octant*PI/4.0)*(.72 if core_motion else FORESTER_AXE_STANDOFF)
				if not _in_work_area(stance) or not _work_face(pine,stance,false).is_finite(): continue
				proposed=_outdoor_path(origin,stance)
				if not proposed.is_empty(): break
		if proposed.is_empty(): continue
		selected=pine
		best=score
		timber_approach=proposed
	if not is_instance_valid(selected):
		return look_beyond_live and world.forest.offer_worker_trees(origin) and _choose_tree(origin,false)
	if tree!=selected: failed_swings=0
	tree=selected
	return true

func _choose_bank(origin: Vector3) -> Node3D:
	var best := INF
	var selected: Node3D
	for bank in world.rocks:
		if not _source_available(bank,"seated"): continue
		var kind: String = bank.get_meta("resource_kind")
		if kind not in RAW_RULES.WORKER_LOAD: continue
		var score := origin.distance_squared_to(bank.position)+mini(100,int(world.inventory.stored[kind]))*5.
		if kind!="stone": score+=80.0
		if bank.get_meta("field_source_id")==previous_bank: score+=32.0
		if score>=best: continue
		var viable := _bank_path(bank, origin)
		if viable.is_empty(): continue
		best=score
		selected=bank
		bank_approach=viable
	return selected

func _bank_path(bank: Node3D, origin: Vector3) -> Array[Vector3]:
	var from_bank := bank.global_position.direction_to(origin).slide(Vector3.UP).normalized()
	if from_bank.is_zero_approx(): from_bank = Vector3.BACK
	var radii := [1.66, 1.60, 1.54, 1.48, 1.39] if core_motion else [1.52, 1.45, 1.39, 1.33, 1.26, 1.14, .97]
	outdoor_route.update(world, Vector2(origin.x, origin.z))
	var blocked_side: Rect2 = outdoor_route.fence.grow(-outdoor_route.CLEARANCE + .39)
	for radius: float in radii:
		for octant: int in [0, 1, -1, 2, -2, 3, -3, 4]:
			var stance := bank.global_position + from_bank.rotated(Vector3.UP, octant * PI / 4.) * radius
			if not _in_work_area(stance) or not _work_face(bank, stance, true).is_finite(): continue
			if blocked_side.has_point(Vector2(stance.x, stance.z)): continue
			var path := _outdoor_path(origin, stance)
			if not path.is_empty(): return path
	return []

func _carried_bundles(kind: String) -> int:
	var journal: Dictionary = world.inventory.settlement
	var occupied := int(journal.worker_load[kind])
	if kind == "wood" and journal.worker_carry_token != "": occupied += 1
	if kind == journal.worker_supply: occupied += 1
	return occupied

func _sweep_drops() -> void:
	var pickups: Array[Dictionary] = []
	for token: String in world.drops.keys():
		var drop: Dictionary = world.drops[token]
		if drop.age < .30 or actor.position.distance_squared_to(drop.at) > PICKUP_REACH*PICKUP_REACH: continue
		var kind: String = drop.kind
		if kind not in RAW_RULES.WORKER_LOAD: continue
		if not _travel_clear(actor.position,drop.at,.035): continue
		if world.inventory.collected.has(token): continue
		world.inventory.collected[token] = kind
		world.inventory.settlement.worker_load[kind] += 1
		pickups.append({"token":token,"kind":kind,"source":drop.mesh.global_position})
	if not pickups.is_empty() and world.settlement_loop.commit_receipt("worker_pickup",actor.position):
		_sync_pack()
		for pickup in pickups:
			world._remove_drop(pickup.token)
			world.settlement_loop.exchange.draw_worker_transfer(pickup.kind,1,pickup.source,true)

func _continue_field_shift() -> bool:
	var journal:Dictionary=world.inventory.settlement
	if journal.worker_deliveries==0 or shift_seconds>=FIELD_SHIFT_SECONDS:return false
	var packed:=0
	for kind:String in RAW_RULES.WORKER_LOAD:
		packed += _carried_bundles(kind)
	if packed>=WORK_WAIT_BUNDLES and _can_fetch_meal():return false
	if journal.worker_load.wood>0 and journal.worker_load.stone>0 and packed>=5: return false
	var loose:=_closest_drop(actor.position)
	if not loose.is_empty():
		forage_token=loose
		route=_outdoor_path(actor.position,world.drops[loose].at)
		phase="foraging"
		return true
	# Alternate productive sites without a return to the storehouse in between.
	# A second kind goes in its own rack slot.
	var bank:=_choose_bank(actor.position)
	var can_chop:=_choose_tree(actor.position)
	if can_chop and (not bank or int(journal.worker_load.wood)<=int(journal.worker_load[bank.get_meta("resource_kind")])):
		route=timber_approach.duplicate()
		phase="to_tree"
		return true
	if bank:
		assigned_bank=bank
		route=bank_approach.duplicate()
		phase="mining_approach"
		return true
	return false

func _go_home_bulk() -> void:
	actor.work_strike_point=Vector3.INF
	if _continue_field_shift():return
	var carrying:=_has_cargo()
	_begin_inbound(carrying)
	if carrying and world.inventory.settlement.worker_carry_token.is_empty():phase="bulk_return"

func _begin_bin_delivery(after_wood_receipt:=false) -> void:
	# Keep a two-part timber receipt and the rest of its pack inside the same
	# landing beat as a regular mixed unload.
	launch_window=.32 if after_wood_receipt else .58
	var carried: Dictionary = world.inventory.settlement.worker_load
	for kind: String in carried:
		if carried[kind] > 0 and not world.inventory.storage_open(kind):
			# Use gathered goods directly, including early stone before its bay exists.
			if _prepare_assistance(false): return
			break
	unload_packets.clear()
	next_packet = 0
	var remaining: Dictionary = world.inventory.settlement.worker_load.duplicate()
	for course in 8:
		for kind: String in RAW_RULES.WORKER_LOAD:
			if not world.inventory.storage_open(kind): continue
			var total := int(world.inventory.settlement.worker_load[kind])
			var amount := mini(int(remaining[kind]),ceili(total/8.0))
			if amount == 0: continue
			unload_packets.append({"kind":kind,"amount":amount})
			remaining[kind] -= amount
	if unload_packets.is_empty():
		_start_field_job()
		return
	unload_apron = Vector3.INF
	unload_lane = Vector3.ZERO
	route.assign([_shelf_apron()])
	phase = "bin_delivery"
	waiting = 0.0

func _shared_unload_position(landing: Vector3) -> Vector3:
	if landing.is_equal_approx(unload_apron): return landing + unload_lane
	# Reserve once on approach. The restored camp layout is now available, and
	# a moving conveyor endpoint will naturally acquire its own reservation.
	var player: Vector3 = world.actor.global_position
	if next_packet > 0 or not world.camp_layout or player.distance_to(landing) >= 3.5 or actor.position.distance_to(landing) >= 3.5:
		return landing
	unload_apron = landing
	unload_lane = Vector3.ZERO
	var side := 1.0 if player.x <= landing.x else -1.0
	# Work from the outer shoulder of the loading mat. The worker turns across
	# the threshold, with the pack on the shelf side and the doorway free.
	var network = _paid_walkways()
	var shoulder := UNLOAD_EAST if side > 0.0 else UNLOAD_WEST
	for offset: Vector3 in [shoulder, Vector3(side * 1.38, 0, -side * .25)]:
		var candidate := landing + offset
		if not world.depot.at_loading_area(candidate) or not _travel_clear(landing, candidate, FOOT_RADIUS): continue
		var accessible: bool = network.pedestrian_clear(landing, candidate, FOOT_RADIUS) if network else world.camp_layout.next_waypoint(landing, candidate, FOOT_RADIUS).is_equal_approx(candidate)
		if accessible:
			unload_lane = candidate - landing
			break
	return landing + unload_lane

func _work_field(dt: float) -> void:
	match phase:
		"foraging":
			if not _walk_route(dt,false): return
			if world.drops.has(forage_token):
				_walk(world.drops[forage_token].at,dt)
				_sweep_drops()
			if not world.drops.has(forage_token):
				var other := _closest_drop(actor.position)
				if other != "" and actor.position.distance_to(world.drops[other].at) < 4.5:
					forage_token = other
					route = _outdoor_path(actor.position,world.drops[other].at)
				else: _go_home_bulk()
		"mining_approach":
			if not _source_available(assigned_bank,"seated"):
				_go_home_bulk()
			elif _walk_route(dt,false):
				if actor.forester_gait.turn_towards(actor, _harvest_heading(assigned_bank, true), dt, true): return
				failed_swings=0
				_begin_mining()
		"mining":
			_step_mining(dt)
		"bulk_return":
			_sweep_drops()
			if _walk_route(dt,true): _begin_bin_delivery()
		"bin_delivery":
			if not _walk_route(dt,false): return
			if next_packet == 0 and not unload_lane.is_zero_approx():
				# Present the loaded side of the rack along the shared work edge.
				# A worker coming from behind the house plants a turn before dispatch.
				var edge := (UNLOAD_EAST - UNLOAD_WEST) * signf(unload_lane.x)
				if actor.forester_gait.turn_towards(actor, atan2(edge.x,edge.z), dt, true): return
			_unload_stream(dt)

func _begin_mining() -> void:
	var aim:=_work_face(assigned_bank,actor.global_position,true)
	if not aim.is_finite():
		_defer_source(assigned_bank)
		_go_home_bulk()
		return
	actor.rotation.y = _harvest_heading(assigned_bank, true)
	actor.work_strike_point=aim
	if not core_motion: travel_speed = 0.
	bank_swing = -Human.EQUIP_SECONDS if not core_motion and actor.mode != "mine" else 0.
	bank_hit = false
	if bank_swing < 0.:
		actor.change_harvesting_grip(true, true, 0.)
	else:
		actor.pose("mine", 0., true)
	phase = "mining"

func _step_mining(dt: float) -> void:
	if not is_instance_valid(assigned_bank) or not world.surfaces.has(assigned_bank):
		_go_home_bulk()
		return
	if assigned_bank.phase=="seated" and not actor.work_strike_point.is_finite():
		_begin_mining()
		return
	if bank_swing < 0.:
		bank_swing = minf(0., bank_swing + dt)
		actor.change_harvesting_grip(true, true, 1. + bank_swing/Human.EQUIP_SECONDS)
		return
	if not core_motion and bank_swing >= Human.MINE_SECONDS and assigned_bank.phase != "seated" and bank_hit:
		bank_swing += dt
		var progress := (bank_swing - Human.MINE_SECONDS)/Human.STOW_SECONDS
		actor.change_harvesting_grip(true, false, clampf(progress, 0., 1.))
		if progress < 1.: return
	var before: PackedVector3Array = actor.blade_points()
	bank_swing += dt
	if core_motion or (bank_swing <= Human.MINE_SECONDS + dt and actor.mode == "mine"):
		actor.pose("mine", bank_swing/Human.MINE_SECONDS, true)
	if not bank_hit and bank_swing>=Human.MINE_HIT_FROM and bank_swing<=Human.MINE_HIT_TO and assigned_bank.phase=="seated":
		var contact:=_swept_contact(assigned_bank,before,actor.blade_points())
		if not contact.is_empty():
			world.rock_input_sequence=maxi(world.rock_input_sequence,assigned_bank.last_sequence)+1
			var strength := Progress.axe_strike_strength(world.inventory.equipped_axes())
			bank_hit=assigned_bank.strike(assigned_bank.ROCK_ID,world.rock_input_sequence,actor.global_position,actor.global_basis.z,true,strength)
			if bank_hit:
				var kind: String=assigned_bank.get_meta("resource_kind")
				world.lifecycle.record_strike(assigned_bank)
				world._event("impact_"+kind,contact.position,"",assigned_bank)
				world._record_field_event("survivor_mine_contact",contact.position)
				if assigned_bank.phase=="mined":
					previous_bank=String(assigned_bank.get_meta("field_source_id"))
					world.lifecycle.finish_harvest(assigned_bank)
	if bank_swing < Human.MINE_SECONDS: return
	if not core_motion and bank_swing < Human.MINE_SECONDS + Human.STOW_SECONDS and assigned_bank.phase != "seated" and bank_hit:
		return
	actor.work_strike_point=Vector3.INF
	if assigned_bank.phase!="seated":
		var kind:String=assigned_bank.get_meta("resource_kind")
		forage_token=_closest_drop(actor.global_position,kind,assigned_bank.global_position)
		if forage_token.is_empty(): _go_home_bulk()
		else:
			route=_outdoor_path(actor.global_position,world.drops[forage_token].at)
			phase="foraging"
		return
	failed_swings=0 if bank_hit else failed_swings+1
	if failed_swings>=2:
		_defer_source(assigned_bank)
		_go_home_bulk()
	else: _begin_mining()

func _unload_stream(dt: float) -> void:
	waiting += dt
	var interval := minf(.055,launch_window/maxi(1,unload_packets.size()-1))
	while next_packet < unload_packets.size() and waiting >= next_packet*interval:
		var packet := unload_packets[next_packet]
		next_packet += 1
		var kind: String = packet.kind
		var item: Node3D = world.FieldArt.make(kind)
		add_child(item)
		item.global_position = _rack_from(kind)
		delivery_stream.append({"kind":kind,"amount":packet.amount,"mesh":item,"from":item.global_position,"age":0.0})
	for transfer in delivery_stream.duplicate():
		transfer.age += dt
		var t := clampf(transfer.age/.245,0,1)
		var kind: String = transfer.kind
		var target: Vector3 = world.carry._floor_position(kind,int(world.inventory.stored[kind]))
		transfer.mesh.global_position = transfer.from.lerp(target,t)+Vector3.UP*.3*sin(PI*t)
		if t < 1: continue
		var amount := mini(int(transfer.amount),int(world.inventory.settlement.worker_load[kind]))
		world.inventory.settlement.worker_load[kind] -= amount
		world.inventory.stored[kind] += amount
		transfer.mesh.queue_free()
		delivery_stream.erase(transfer)
		_sync_pack()
		if not world.settlement_loop.commit_receipt("deposit_"+kind,target): return
		_motion_contact(&"deposit",target)
	if next_packet == unload_packets.size() and delivery_stream.is_empty(): _leave_shelf()

func _still_due(id: String, kind: String) -> int:
	return maxi(0,int(world.inventory.remaining(id).get(kind,0))-world.carry._outstanding(kind,id,false))

func _assistance_stance(id: String, pad: Node3D) -> Vector3:
	if id in world.Progress.MACHINES.values():
		return _supply_apron(world.Progress.MACHINES.find_key(id))
	return pad.global_position

func _assistance_route_available(id: String, stance: Vector3) -> bool:
	if id != world.inventory.L2_SECOND_TENDER: return true
	if not stance.is_finite(): return false
	var from := actor.global_position
	if not world.field_env.is_inside_camp(from) or not world.field_env.is_inside_camp(stance):
		return not _camp_route(from, stance).is_empty()
	var network = _paid_walkways()
	if network: return network.aisles.route_out_ok(stance, FOOT_RADIUS)
	var path: PackedVector2Array = world.camp_layout.walking_path(from, stance, FOOT_RADIUS)
	return not path.is_empty() and path[-1].is_equal_approx(Vector2(stance.x, stance.z))

func _available_plot_stock(id: String, kind: String) -> int:
	var stock: int = world.carry.available_on_shelf(kind)
	if id != world.inventory.L2_SECOND_TENDER or kind != "meat" or not world.counter.active or not world.inventory.is_machine_owned("meat"): return stock
	var journal: Dictionary = world.inventory.settlement
	var level: Variant = world.Progress.Levels.current(journal)
	var index := int(journal.served) - int(journal.campaign.start_served)
	if journal.level >= 11: index = load("res://levels/world_orders.gd").deliveries(journal,world.inventory.world_state)
	if not world.inventory.campaign or level == null or index < 0 or (index >= level.delivery_count() and not world.inventory.works_finished()): return stock
	var ready: int = journal.counter_stock + journal.worker_meal + journal.product_store.meal + RAW_RULES.waiting_meals(journal)
	var outstanding := maxi(0, level.portions(index) - ready - int(journal.hoppers.meat))
	return maxi(0, stock - outstanding)

func _prepare_assistance(use_shelf := true) -> bool:
	var book = world.inventory
	if not book.settlement.rescued: return false
	# Prefer the published next offer, including partially funded contracts.
	# Other visible projects may progress when the next one needs unavailable stock.
	var candidates := _assistance_candidates()
	for id: String in candidates:
		if not book.offer_open(id): continue
		if not _plot_authorized(id): continue
		if id in ["snow_garage","snow_truck"]: continue # Vehicle purchase is an explicit player project.
		var pad: Node3D = world.carry.receivers.get(id)
		if not pad or not pad.is_visible_in_tree(): continue
		var stance := _assistance_stance(id, pad)
		if not _assistance_route_available(id, stance): continue
		var loaded := false
		var picked_up := {}
		for kind: String in book.remaining(id):
			if not book.settlement.worker_load.has(kind): continue
			var due := _still_due(id,kind)
			var carried := int(book.settlement.worker_load[kind])
			var amount := 0
			if use_shelf and book.storage_open(kind):
				amount = mini(maxi(0,due-carried), _available_plot_stock(id, kind))
			book.stored[kind] -= amount
			book.settlement.worker_load[kind] += amount
			if amount > 0: picked_up[kind] = amount
			loaded = loaded or (due > 0 and amount+carried > 0)
		if not loaded: continue
		assisted_plot = id
		_sync_pack()
		if not world.settlement_loop.commit_receipt("worker_pickup",actor.position): return true
		for kind: String in picked_up:
			_draw_shelf_pickup(kind,picked_up[kind])
		route.clear()
		phase = "assist_plot"
		waiting = 0.
		return true
	return false

func _plot_authorized(id: String) -> bool:
	if id == world.Progress.AXES:
		return world.opening_hud.camp_dock.tracking == id or world.inventory.paid[id].values().any(func(value): return value > 0)
	if id in world.Progress.ADDITIONAL_AXES:
		return world.offer_floors[id].visible
	return id not in world.Progress.LINES or world.settlement_loop.conveyors.menu.selected == id

func _deliver_to_plot(dt: float) -> void:
	var book = world.inventory
	if not book.offer_open(assisted_plot) or not _plot_authorized(assisted_plot):
		_stop_plot_work()
		return
	var pad: Node3D = world.carry.receivers[assisted_plot]
	var stance := _assistance_stance(assisted_plot, pad)
	if route.is_empty() or not route[-1].is_equal_approx(stance):
		if not _assistance_route_available(assisted_plot, stance):
			_stop_plot_work()
			return
		route = _camp_route(actor.global_position, stance)
	if route.is_empty() or not _walk_route(dt,true) or not _travel_clear(actor.position,pad.global_position,.035):
		_pause_plot_transfer()
		return
	if not is_instance_valid(transfer_mesh):
		var due: Dictionary = book.remaining(assisted_plot)
		for kind: String in due:
			if book.settlement.worker_load.get(kind,0) > 0 and _still_due(assisted_plot,kind) > 0:
				spend_kind = kind
				break
		if spend_kind.is_empty():
			_stop_plot_work()
			return
		transfer_mesh = world.FieldArt.make(spend_kind)
		add_child(transfer_mesh)
		waiting = 0.
	pad.set_payment_focus(true,true)
	transfer_mesh.show()
	waiting += dt
	var t := clampf(waiting/.25,0,1)
	transfer_mesh.global_position = _rack_from(spend_kind).lerp(pad.global_position+Vector3.UP*.12,t)+Vector3.UP*.32*sin(PI*t)
	if t < 1: return
	var amount := mini(_still_due(assisted_plot,spend_kind),int(book.settlement.worker_load[spend_kind]))
	if amount > 0 and book.worker_payment(assisted_plot,spend_kind,amount,_plot_authorized(assisted_plot)):
		_sync_pack()
		if not world.settlement_loop.commit_receipt("spend_"+spend_kind,pad.global_position): return
		if book.complete(assisted_plot):
			world._finish_purchase(assisted_plot)
			_motion_contact(&"build",pad.global_position)
		else:
			_motion_contact(&"deposit",pad.global_position)
	transfer_mesh.queue_free()
	transfer_mesh = null
	spend_kind = ""

func transferring_to_plot(id: String) -> bool:
	return assisted_plot == id and is_instance_valid(transfer_mesh)

func _pause_plot_transfer() -> void:
	var pad: Node3D = world.carry.receivers.get(assisted_plot)
	if is_instance_valid(pad): pad.set_payment_focus(false,true)
	if is_instance_valid(transfer_mesh): transfer_mesh.hide()

func _stop_plot_work() -> void:
	_pause_plot_transfer()
	if is_instance_valid(transfer_mesh): transfer_mesh.queue_free()
	transfer_mesh = null
	spend_kind = ""
	assisted_plot = ""
	if world.inventory.settlement.worker_load.values().any(func(n): return n > 0):
		_begin_bin_delivery()
	else:
		_return_to_shelf()

# The second worker owns one independent pickup-and-delivery slot. The first
# worker keeps its original job queue, receipts, and in-flight inventory.
func setup_hauler(host: Node3D) -> void:
	world = host
	var crew: Dictionary = world.inventory.settlement.campaign.crew2
	worker_id = crew.id
	actor = Human.new()
	actor.name = "CampHauler"
	actor.configure("crew_hauler_f")
	actor.add_to_group("snow_track_survivors")
	add_child(actor)
	actor.global_position = world.depot.apron.global_position
	phase = crew.job
	actor.visible = crew.hp > 0

func advance_hauler(dt: float) -> void:
	if not world.settlement_loop.can_transact() or dt <= 0.0: return
	var crew: Dictionary = world.inventory.settlement.campaign.crew2
	if int(crew.hp) == 0: return
	if crew.job == "deliver":
		if world.depot.at_loading_area(actor.global_position) or _walk(_shelf_apron(),dt,true):
			deliver_hauler_receipt(crew.carry_token)
		return
	var best := INF
	var choice := ""
	for token: String in world.drops:
		if not RAW_RULES.is_wood_drop(token) or token == world.survivor.pickup_token or token == world.survivor.forage_token: continue
		if token == world.inventory.settlement.worker_carry_token or world.inventory.collected.has(token): continue
		var drop: Dictionary = world.drops[token]
		if drop.age < 0.41 or not world.field_env.is_inside_camp(drop.at): continue
		var distance := actor.global_position.distance_squared_to(drop.at)
		if distance < best:
			best = distance
			choice = token
	if choice.is_empty():
		actor.pose("idle",step_cycle)
		return
	if not _walk(world.drops[choice].at,dt): return
	# The checkpoint must contain either the ground drop or its durable owner.
	var drop: Dictionary = world.drops[choice]
	world.drops.erase(choice)
	crew.carry_token = choice
	crew.job = "deliver"
	if not world.settlement_loop.commit_receipt("worker_pickup", actor.global_position):
		if not world.drops.has(choice): world.drops[choice] = drop
		return
	phase = crew.job
	if is_instance_valid(drop.mesh): world.FieldArt.give(drop.mesh)

func deliver_hauler_receipt(token: String) -> bool:
	var crew: Dictionary = world.inventory.settlement.campaign.crew2
	if not world.settlement_loop.can_transact() or crew.hp <= 0 or crew.job != "deliver": return false
	if token.is_empty() or crew.carry_token != token or token in crew.receipts or world.inventory.collected.has(token): return false
	if not world.depot.at_loading_area(actor.global_position) and actor.global_position.distance_to(_shelf_apron()) > 0.23: return false
	world.inventory.collected[token] = "wood"
	world.inventory.stored.wood += 1
	crew.receipts.append(token)
	crew.carry_token = ""
	crew.job = "collect"
	phase = crew.job
	return world.settlement_loop.commit_receipt("worker_delivery",world.depot.bins.wood.global_position)
