extends "res://field_survivor.gd"
## Physical floor jobs for paid recruit receipts. Use the existing routing,
## machine clocks and stock. No copy of a good is minted while walking.
const Logistics = preload("res://field_logistics.gd")
const Records = preload("res://campaign/records.gd")
const Art = preload("res://field_art.gd")
const JOBS := [
	["crew_forester_m","wood"], ["crew_hauler_f","stone"],
	["crew_ballista_m","meat"], ["crew_hauler_f","wood"]]
# Leave the centre of the public loading mat to the original camp hauler.
# The other four landings are within the same 1.18 m handoff radius.
const BERTHS := [Vector3(-.06,0,.91), Vector3(-.48,0,-.79),
	Vector3(.88,0,-.1), Vector3(-.85,0,.32)]
const CLEARANCE := 2.0 * FOOT_RADIUS
var material := ""
var parcel: Node3D
var outbound := false
var completed := 0
var home := Vector3.ZERO
var number := 0
var loading_route: LoadingRoute
var service_floor: RefCounted
var station := Vector3.INF
var landing := Vector3.INF

# The public belt grid still reserves the smaller starter storehouse. In
# the Tier 2 levels the forester must also clear the wider physical shell.
# Filter a private copy of public cells once per floor rebuild. On later
# shifts leave the other berths free even as workers come and go.
class LoadingRoute:
	const Aisles = preload("res://field_conveyor_aisles.gd")
	var floor: RefCounted
	var shell: Rect2
	var aisles := Aisles.new()

	func _init(source, footprint: Rect2) -> void:
		floor = source
		shell = footprint
		aisles.world = source.world
		aisles.boundary = source.boundary
		aisles.fence_cells = source.fence_cells
		aisles.rail_cells = source.rail_cells
		aisles.stock_machine = source.stock_machine
		aisles.hearth = source.hearth
		aisles.buildings.assign(source.buildings)
		aisles.public_cells = source.public_cells
		var grid := aisles.grid
		grid.region = source.grid.region
		grid.offset = source.grid.offset
		grid.cell_size = source.grid.cell_size
		grid.diagonal_mode = source.grid.diagonal_mode
		grid.update()
		grid.fill_solid_region(grid.region, true)
		for cell: Vector2i in source.public_cells:
			grid.set_point_solid(cell, false)
		if shell.has_area(): reserve(shell)
		aisles.ready = true

	func reserve(box: Rect2) -> void:
		aisles.buildings.append(box)
		var margin := box.grow(Aisles.WAYPOINT_BODY_RADIUS)
		aisles.grid.fill_solid_region(aisles._grid_bounds(margin), true)

	func walker_waypoint(start: Vector3, target: Vector3) -> Vector3:
		return aisles.waypoint(start, target)

func _conveyor_waypoint(network, before: Vector3, destination: Vector3) -> Vector3:
	var depot = world.depot
	if not network.aisles or not network.aisles.ready:
		loading_route = null
		return before
	var shell := Rect2()
	if depot.t2_balance_mounts:
		shell = depot.house.TierTwo.FOOTPRINT
		shell.position += Vector2(depot.SITE.x, depot.SITE.z)
	if not loading_route or loading_route.floor != network.aisles or loading_route.shell != shell:
		loading_route = LoadingRoute.new(network.aisles, shell)
		if not shell.has_area():
			var apron := _shelf_apron()
			for offset: Vector3 in BERTHS + [Vector3.ZERO]:
				var berth := apron + offset
				if berth.is_equal_approx(landing): continue
				loading_route.reserve(Rect2(Vector2(berth.x,berth.z),Vector2.ZERO).grow(FOOT_RADIUS))
	var next := super._conveyor_waypoint(loading_route, before, destination)
	return next if shell.has_area() else _pass_crew(network,before,next)

# Only check the short segment ahead, against the workers sharing this aisle.
# Give an approaching carrier space on the right. Never move another actor
# or cross a rail to do so. The original walk code still owns each footstep.
func _in_lane(start: Vector3, end: Vector3, peer) -> bool:
	if peer == self or not peer or not peer.actor.visible: return false
	var at: Vector3 = peer.actor.global_position
	if start.distance_squared_to(at) > 2.25: return false
	if (at-start).dot(end-start) <= 0.0: return false
	var near := Geometry3D.get_closest_point_to_segment(at,start,end)
	return near.distance_squared_to(at) < CLEARANCE*CLEARANCE

func _pass_crew(network, start: Vector3, next: Vector3) -> Vector3:
	if not next.is_finite() or start.is_equal_approx(next): return next
	var loop = world.settlement_loop
	var peers: Array = loop.recruits
	var blocking = loop.second_survivor
	if not _in_lane(start,next,blocking):
		blocking = null
		for other in peers:
			if _in_lane(start,next,other):
				blocking = other
				break
	if not blocking: return next
	var center: Vector3 = blocking.actor.global_position
	center.y = start.y
	var outward := center.direction_to(start)
	for angle: float in [PI/3,-PI/3,PI/6,-PI/6]:
		var step := center + outward.rotated(Vector3.UP,angle) * .81
		if _in_lane(start,step,loop.second_survivor): continue
		if peers.any(func(peer): return _in_lane(start,step,peer)): continue
		if _travel_clear(start,step,FOOT_RADIUS) and network.pedestrian_clear(start,step,FOOT_RADIUS):
			return step
	return start

func _services() -> void:
	var network = _paid_walkways()
	if not network or not network.aisles or not network.aisles.ready:
		service_floor = null
		station = Vector3.INF
		landing = Vector3.INF
		return
	if network.aisles == service_floor: return
	service_floor = network.aisles
	station = _supply_apron(material)
	var shelf := _shelf_apron()
	landing = shelf
	if not station.is_finite() or not shelf.is_finite():
		service_floor = null
		return
	# The sixth recruit shares the saw, never the forester's standing spot.
	if number == 6:
		station = _stand(network,station,Vector3(0,0,.68),false)
	# The Tier 2 route ends on the first reachable edge of the apron.
	if not world.depot.t2_balance_mounts:
		landing = _stand(network,shelf,BERTHS[number-3],true)

func _stand(network, center: Vector3, offset: Vector3, shelf: bool) -> Vector3:
	for quarter in 4:
		var spot := center + offset.rotated(Vector3.UP,quarter*PI/2.0)
		if shelf and not world.depot.at_loading_area(spot): continue
		if _travel_clear(spot,spot,FOOT_RADIUS) and network.pedestrian_clear(center,spot,FOOT_RADIUS):
			return spot
	return Vector3.INF

func assign(host, slot: int) -> void:
	world = host
	number = slot+3
	worker_id = "survivor_%d" % number
	name = worker_id
	material = JOBS[slot][1]
	actor = Human.new()
	add_child(actor)
	actor.configure(JOBS[slot][0])
	actor.add_to_group("snow_track_survivors")
	_services()
	home = station
	if not home.is_finite():
		# An inventory callback can precede the first conveyor rebuild.
		# Keep the actor hidden until a public service point exists.
		actor.hide()
		home = Vector3.ZERO
	actor.global_position = home
	phase = "waiting"
	waiting = 0.35 * slot

func _has_cargo() -> bool:
	return is_instance_valid(parcel)

func can_load() -> bool:
	var journal: Dictionary = world.inventory.settlement
	# At pickup, count goods that another worker already went to fetch.
	# No reservation is persisted. The actual handoff still checks live stock.
	var taken := 0
	if phase == "waiting" and material == "wood":
		for peer in world.settlement_loop.recruits:
			if peer != self and peer.material == material and peer.outbound == outbound and peer.phase != "waiting":
				taken += 1
	if outbound:
		return Records.view(world.inventory).get("supply",false) == true and world.carry.available_on_shelf(material) > taken and world.settlement_loop.available_to_feeder(material)
	var product: String = Logistics.PRODUCT[material]
	return Logistics.rack(journal,material) > taken and Logistics.receiving_space(journal,product)

func try_delivery() -> bool:
	# A belt, the player or another carrier can finish first. The source
	# remains authoritative until handoff, including on a cold restart.
	if phase != "deliver" or not _has_cargo() or not can_load(): return false
	var target := station if outbound else _shelf_apron()
	if not target.is_finite(): return false
	if outbound:
		if actor.global_position.distance_to(target)>0.42: return false
	elif not at_bay(target): return false
	var inventory = world.inventory
	if outbound:
		inventory.stored[material] -= 1
		inventory.settlement.hoppers[material] += 1
	else:
		var product: String = Logistics.PRODUCT[material]
		inventory.settlement.product_store[product] += 1
	completed += 1
	phase = "waiting"
	if not world.settlement_loop.commit_receipt("worker_delivery",target): return false
	if not outbound:
		var exchange = world.settlement_loop.exchange
		var goods: String = Logistics.PRODUCT[material]
		exchange.deliver_parcel(goods,actor,parcel.global_position)
	return true

func at_bay(target: Vector3) -> bool:
	return actor.global_position.distance_to(target) <= 1.18 and world.depot.at_loading_area(actor.global_position)

func unload() -> void:
	if _has_cargo():
		parcel.hide()
		parcel.queue_free()
		parcel = null
	phase = "waiting"
	waiting = 0.6
	actor.pose("idle",step_cycle)

func work(dt: float) -> void:
	if not actor.visible:
		_services()
		home = station
		if not home.is_finite(): return
		actor.global_position = home
		actor.show()
	if phase == "waiting":
		waiting -= dt
		if waiting > 0: return
		waiting = 0.85
		outbound = number == 6
		if not can_load():
			outbound = not outbound
			if not can_load(): return
		phase = "fetch"
	var collecting := phase in ["fetch","lift"]
	var at_shelf := outbound == collecting
	_services()
	var dest := landing if at_shelf else station
	if not dest.is_finite():
		unload()
		return
	if phase == "lift":
		waiting += dt
		actor.pose("receive",minf(1,waiting/0.5))
		if waiting < 0.5: return
		if not can_load() or actor.global_position.distance_to(dest) > 0.42:
			unload()
			return
		parcel = Art.make(material if outbound else Logistics.PRODUCT[material])
		actor.add_child(parcel)
		# FieldArt anchors on the underside. The rig's carry grips are at
		# x ±0.235, y 0.823. Keep the long axis across both palms.
		var kind: String = material if outbound else Logistics.PRODUCT[material]
		var bounds: AABB = Art.source_bounds[kind]
		if bounds.size.z > bounds.size.x: parcel.rotate_y(PI*0.5)
		parcel.position = Vector3(0,0.80,0.293)
		actor._hold_bundle()
		phase = "deliver"
		return
	# Unload at the first reachable edge of the same apron. The centre
	# can be occupied by the second hauler even when no request is active.
	var arrived: bool = at_shelf and not collecting and world.depot.t2_balance_mounts and at_bay(dest)
	if not arrived: arrived = _walk(dest,dt,not collecting)
	if _has_cargo(): actor._hold_bundle()
	if not arrived: return
	if collecting:
		phase = "lift"
		waiting = 0
	else:
		try_delivery()
		unload()
