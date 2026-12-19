extends "res://field_survivor.gd"
## Physical floor jobs for paid recruit receipts. Use the existing routing,
## machine clocks and stock. No copy of a good is minted while walking.
const Logistics = preload("res://field_logistics.gd")
const Records = preload("res://campaign/records.gd")
const Art = preload("res://field_art.gd")
const JOBS := [
	["crew_forester_m","wood"], ["crew_hauler_f","stone"],
	["crew_ballista_m","meat"], ["crew_hauler_f","wood"]]
var material := ""
var parcel: Node3D
var outbound := false
var completed := 0
var home := Vector3.ZERO
var number := 0
var loading_route: LoadingRoute

# The public belt grid still reserves the smaller starter storehouse. In
# the Tier 2 levels the forester must also clear the wider physical shell.
# Filter a private copy of the public cells once per floor rebuild. Keep
# the player's grid, other walkers and the authored service points intact.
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
		aisles.buildings.append(shell)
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
		grid.fill_solid_region(aisles._grid_bounds(shell.grow(Aisles.WAYPOINT_BODY_RADIUS)), true)
		aisles.ready = true

	func walker_waypoint(start: Vector3, target: Vector3) -> Vector3:
		return aisles.waypoint(start, target)

func _conveyor_waypoint(network, before: Vector3, destination: Vector3) -> Vector3:
	var depot = world.depot
	if not depot.t2_balance_mounts or not network.aisles or not network.aisles.ready:
		loading_route = null
		return super._conveyor_waypoint(network, before, destination)
	var shell: Rect2 = depot.house.TierTwo.FOOTPRINT
	shell.position += Vector2(depot.SITE.x, depot.SITE.z)
	if not loading_route or loading_route.floor != network.aisles or loading_route.shell != shell:
		loading_route = LoadingRoute.new(network.aisles, shell)
	return super._conveyor_waypoint(loading_route, before, destination)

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
	home = _supply_apron(material) if slot != 3 else _shelf_apron()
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
	if outbound:
		return Records.view(world.inventory).get("supply",false) == true and world.carry.available_on_shelf(material) > 0 and world.settlement_loop.available_to_feeder(material)
	var product: String = Logistics.PRODUCT[material]
	return Logistics.rack(journal,material) > 0 and Logistics.receiving_space(journal,product)

func try_delivery() -> bool:
	# A belt, the player or another carrier can finish first. The source
	# remains authoritative until handoff, including on a cold restart.
	if phase != "deliver" or not _has_cargo() or not can_load(): return false
	var target := _supply_apron(material) if outbound else _shelf_apron()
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
		home = _supply_apron(material) if number != 6 else _shelf_apron()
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
	var dest := _shelf_apron() if at_shelf else _supply_apron(material)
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
	var arrived: bool = at_shelf and at_bay(dest)
	if not arrived: arrived = _walk(dest,dt,not collecting)
	if _has_cargo(): actor._hold_bundle()
	if not arrived: return
	if collecting:
		phase = "lift"
		waiting = 0
	else:
		try_delivery()
		unload()
