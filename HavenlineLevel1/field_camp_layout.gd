extends Node3D
const Finish = preload("res://field_finishes.gd")
## Player-owned building positions are absolute XZ coordinates in the level.
## The original building nodes continue owning their receivers, stock and state.
signal layout_changed

const Catalog := preload("res://field_camp_catalog.gd")
const Rules = preload("res://field_progression.gd")
const LayoutHUD = preload("res://field_layout_hud.gd")
const NAMES := {"center_hearth":"Furnace","storage_wood":"Storehouse","camp_cooker":"Cooker",
	"saw_bench":"Saw bench","quarry_drill":"Quarry drill","watchtower":"Watchtower","north_counter":"Customer counter"}
const HEIGHT := {"center_hearth":1.70,"storage_wood":5.09,"camp_cooker":1.85,
	"saw_bench":1.65,"quarry_drill":2.55,"watchtower":3.25,"north_counter":1.44}
const STARTER_STOREHOUSE_HEIGHT := 3.20
const CLEARANCE := .33
const VEHICLE_WALK_STEP := .32
const COUNTER := "north_counter"
# Build 11 reserved a different floor for the cooker. Keep its site only for
# older custom camps where the new kitchen would cover an existing purchase.
const BUILD11_KITCHEN := Vector2(-.10,-7.22)
const BUILD11_KITCHEN_PLOT := Vector2(-.10,-6.24)
const PREVIOUS_NORTH_WALL := -9.0
var previous_kitchen_site := false
var world
var active := false
var chosen := ""
var candidate := Vector2.ZERO
var candidate_reason := ""
var preview_set := false
var positions := {}
var original := {}
var overlay
var map_camera := Camera3D.new()
var overview_pan := Vector2.ZERO
var overview_pan_limit := Vector2.ZERO
var ghost := Node3D.new()
var ghost_material := Finish.tinted(Finish.PREVIEW,Color.WHITE)
var pointer := -2
var start_pointer := Vector2.ZERO
var dragging := false
var on_button := false
var graph_rects: Array[Rect2] = []
var graph_walls: Array[Dictionary] = []
var graph := AStar2D.new()
var route_radius := -1.
var route_stage := -1
var route_gates := -1
var route_graphs := {}
var route_revision := 0
var access_cache := {}
var tender_reflow_cache := {}

func install(host) -> void:
	world = host
	if not get_parent(): world.add_child(self)
	name = "CampLayout"
	for id: String in NAMES:
		original[id] = xz(building(id).global_position)
	apply_defaults()
	add_child(ghost)
	ghost.name = "BuildingPreview"
	ghost.hide()
	map_camera.name = "LayoutCamera"
	map_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	map_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(map_camera)
	overlay = LayoutHUD.new()
	world.opening_hud.get_parent().add_child(overlay)
	overlay.install(self)
	world.get_viewport().size_changed.connect(_fit_map)
	world.get_window().focus_exited.connect(cancel_gesture)
	world.field_env.perimeter_changed.connect(_invalidate_routes)

func plan() -> Dictionary:
	return world.field_env.camp_plan()

func _slot_center(row: Dictionary) -> Vector2:
	return Catalog.point(row.xz)

func apply_defaults() -> void:
	var prior := positions.duplicate()
	for id: String in NAMES:
		var row := Catalog.slot(plan(), id)
		if row.is_empty(): continue
		original[id] = _slot_center(row)
		_apply(id, original[id])
	# Keep old free placements when the grown plan can still reach them.
	for id: String in prior:
		if owned(id) and reason(id, prior[id], {}, false).is_empty():
			_apply(id, prior[id])
	_invalidate_routes()

func inside(at: Vector2) -> bool:
	return Catalog.inside(world.field_env.camp_fence, at)

func fits(rect: Rect2, margin := 0.0) -> bool:
	return Catalog.fits_rect(world.field_env.camp_fence, rect.grow(margin))

static func xz(at:Vector3) -> Vector2:
	return Vector2(at.x,at.z)

static func on_ground(p:Vector2) -> Vector3:
	return Vector3(p.x,0,p.y)

func owned(id:String) -> bool:
	if id == COUNTER: return world.inventory.complete(Rules.SECOND)
	if id == Rules.STORAGE[0]: return Rules.house_tier(world.inventory)>0
	return NAMES.has(id) and world.inventory.complete(id)

func building(id:String) -> Node3D:
	match id:
		"center_hearth": return world.field_env.hearth_shell.get_parent_node_3d()
		"storage_wood": return world.depot.house
		"camp_cooker": return world.lakeshore.cooker
		"saw_bench": return world.processors.machines.wood
		"quarry_drill": return world.processors.machines.stone
		"watchtower": return world.defense_tower
		"north_counter": return world.counter
	return null

func center(id:String) -> Vector2:
	return positions.get(id,original[id])

func bounds() -> Rect2:
	return Catalog.bounds(world.field_env.camp_fence)

func footprint(id:String, at:Vector2) -> Rect2:
	var size: Rect2
	match id:
		"center_hearth":
			var radius:float = world.field_env.hearth_footprint.shape.radius
			size = Rect2(-radius,-radius,2.*radius,2.*radius)
		"storage_wood": size = world.depot.FOOTPRINT
		"camp_cooker": size = world.lakeshore.BODY
		"saw_bench": size = world.processors.FOOTPRINT.wood
		"quarry_drill": size = world.processors.FOOTPRINT.stone
		"watchtower": size = world.defense_tower.FOOTPRINT
		"north_counter": size = Rect2(-world.counter.HALF_BAY,-world.counter.HALF_DEPTH,world.counter.HALF_BAY*2.,world.counter.HALF_DEPTH*2.)
	return Rect2(size.position+at,size.size)

func placement_footprint(id: String, at: Vector2) -> Rect2:
	if id == "storage_wood" and world.field_env.camp_layout_level >= 10:
		# Reserve the authored chapter footprint while the existing shell
		# continues to supply the actual collision and loading surfaces.
		var slot := Catalog.slot(world.field_env.camp_plan(), id)
		var size := Catalog.point(slot.size)
		return Rect2(at - size * 0.5, size)
	return footprint(id, at)

func building_height(id: String) -> float:
	if id == "storage_wood":
		var slot := Catalog.slot(world.field_env.camp_plan(), id)
		if slot.get("form") != "storehouse_t2":
			return STARTER_STOREHOUSE_HEIGHT
	return HEIGHT[id]

func footprint_outline(id:String, at:Vector2) -> PackedVector2Array:
	if id!=Rules.HEARTH: return corners(footprint(id,at))
	var ring:=PackedVector2Array()
	var radius:float=world.field_env.hearth_footprint.shape.radius
	for i in 32: ring.append(at+Vector2.from_angle(TAU*i/32.)*radius)
	return ring

func _intersects(body:Rect2, circular:bool, box:Rect2, padding:float) -> bool:
	if not circular: return body.grow(padding).intersects(box)
	var c:=body.get_center()
	return c.distance_to(c.clamp(box.position,box.end))<body.size.x*.5+padding

func service_areas(id:String, at:Vector2) -> Array[Rect2]:
	var result:Array[Rect2] = []
	match id:
		"camp_cooker":
			result.append(Rect2(at+Vector2(-1.38,.68),Vector2(2.76,.95)))
		"saw_bench":
			if world.field_env.camp_layout_level == 1:
				result.append(Rect2(at + xz(world.processors.apron_offset("wood")) - Vector2(.43,.48), Vector2(.86,.96)))
			else:
				result.append(Rect2(at+Vector2(-.10,.85),Vector2(1.10,.96)))
		"quarry_drill":
			result.append(Rect2(at+Vector2(-.45,1.10),Vector2(1.40,.98)))
		"north_counter":
			result.append(Rect2(at+Vector2(.955,1.34),Vector2(1.03,1.40)))
		"storage_wood":
			for mark in [world.depot.apron,world.depot.upgrade_mark]:
				if mark==world.depot.upgrade_mark and Rules.next_storage(world.inventory).is_empty(): continue
				var center := at + xz(_warehouse_service_offset(at, mark == world.depot.upgrade_mark))
				if at.is_equal_approx(self.center(id)):
					center = xz(mark.global_position)
				if at.is_equal_approx(original[id]):
					result.append(_plot_rect(mark,center))
				else:
					# The moved loading point needs a clear standing area.
					# The painted pad extends beyond the input surface.
					var radius := float(world.layout.actor_radius) + .12
					result.append(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
	return result

func _warehouse_service_offset(at: Vector2, upgrade: bool) -> Vector3:
	return Vector3(-2.1, 0, 3.25) if upgrade else Vector3(.4, 0, 2.8)

func _plot_rect(mark:Node3D, at:Vector2) -> Rect2:
	var edges: MeshInstance3D = mark.get_node("Brackets")
	var box := Transform3D(mark.global_basis * edges.transform.basis,Vector3.ZERO) * edges.get_aabb()
	return Rect2(at+Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))

func payment_pad_bounds(mark: Node3D, turn := 0.0) -> Rect2:
	var result := Rect2()
	for part: String in ["Platform", "Brackets", "Gray"]:
		var mesh := mark.get_node_or_null(part) as MeshInstance3D
		if not mesh or not mesh.mesh: continue
		var flat := Transform3D(mark.global_basis.rotated(Vector3.UP, turn), Vector3.ZERO) * mesh.transform * mesh.get_aabb()
		var rect := Rect2(xz(flat.position), xz(flat.size))
		result = result.merge(rect) if result.has_area() else rect
	return result

func payment_gate_bounds() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for gate in world.gates:
		var at := Catalog.gate_position(plan(), gate.gate_id)
		if not at.is_finite() or (gate.gate_id == "gate-east" and world.field_env.camp_layout_level < 11):
			continue
		var half_width: float = gate.half_span + gate.LEAF_DEPTH * 0.5 + gate.SAFETY_MARGIN
		var depth: float = gate.leaf_length + gate.LEAF_DEPTH * 0.5 + gate.SAFETY_MARGIN
		# The automatic leaves may swing toward either side of the fence.
		var clearance := Vector2(half_width, depth)
		if absf(gate.basis.z.x) > absf(gate.basis.z.z):
			clearance = Vector2(depth, half_width)
		result.append(Rect2(at - clearance, 2.0 * clearance))
	return result

func payment_pad_fits(at: Vector2, local: Rect2, reserved: Array[Rect2]) -> bool:
	var rect := Rect2(at + local.position, local.size)
	if not fits(rect, CLEARANCE): return false
	var cleared := rect.grow(CLEARANCE)
	for other in reserved:
		if other.intersects(cleared): return false
	return true

var payment_positions := {}

func payment_pad_position(mark: Node3D, preferred: Vector2, occupied: Array[Rect2] = [], reachable := Callable(), turn := 0.0) -> Vector2:
	var local := payment_pad_bounds(mark, turn)
	var key := [world.field_env.camp_layout_level, local, preferred]
	var cacheable := occupied.is_empty() and not reachable.is_valid()
	if cacheable and payment_positions.has(key): return payment_positions[key]
	var reserved := payment_gate_bounds() + occupied
	if payment_pad_fits(preferred, local, reserved) and (not reachable.is_valid() or reachable.call(preferred)):
		if cacheable: payment_positions[key] = preferred
		return preferred
	# This runs on pad construction and fence changes. Search the same
	# 0.25 m spacing used by the building placement UI.
	var floor := bounds()
	var lo := Vector2i(((floor.position - local.position - preferred) * 4.0).ceil())
	var hi := Vector2i(((floor.end - local.end - preferred) * 4.0).floor())
	var best := Vector2.INF
	var score := INF
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var offset := Vector2(x, z) * 0.25
			var distance := offset.length_squared()
			if distance >= score: continue
			var at := preferred + offset
			if payment_pad_fits(at, local, reserved) and (not reachable.is_valid() or reachable.call(at)):
				best = at
				score = distance
	if cacheable: payment_positions[key] = best
	return best

func place_conveyor_offer(id: String) -> void:
	if not world.inventory.offer_open(id): return
	var mark: Node3D = world.offer_floors[id]
	var radius: float = world.layout.actor_radius
	var floor := bounds().grow(-radius - .18)
	var solids := obstacles()
	var aisles = world.settlement_loop.conveyors.network.aisles
	var preferred: Vector2 = Rules.POSITIONS[id]
	if world.inventory.campaign:
		var authored := Catalog.conveyor_tender(id, world.inventory.settlement.level, world.field_env.camp_layout_level)
		if authored.is_finite():
			preferred = authored
			# Keep the unpaid deck out of existing serving and payment space.
			solids = campaign_pad_reservations(id)
			var gauge = world.settlement_loop.conveyors.network.gauge
			if gauge and gauge.receiver: solids.append(gauge.receiver.shell)
			if aisles:
				for rail: Array in aisles.rail_segments:
					solids.append(Rect2(rail[0], Vector2.ZERO).expand(rail[1]).grow(rail[2]))
	var standing := PackedVector2Array()
	if aisles:
		for cell: Vector2i in aisles.public_cells:
			var at: Vector2 = aisles._at(cell)
			if aisles.disc_clear(at, radius): standing.append(at)
	else:
		for cell: Vector2i in _vehicle_walkable_floor(floor, solids):
			standing.append(floor.position + Vector2(cell) * VEHICLE_WALK_STEP)
	var approach := payment_pad_bounds(mark).grow(.40)
	var apron: Vector3 = world.depot.apron.global_position
	var worker_radius: float = world.survivor.FOOT_RADIUS
	var reachable := func(at: Vector2) -> bool:
		var zone := Rect2(at + approach.position, approach.size)
		for feet: Vector2 in standing:
			if zone.has_point(feet) and world.field_env.travel_clear(on_ground(feet), on_ground(at), .10):
				return aisles != null or not walking_path(apron, on_ground(at), worker_radius).is_empty()
		return false
	var at := payment_pad_position(mark, preferred, solids, reachable)
	if not at.is_finite(): return
	mark.global_position = Vector3(at.x, mark.global_position.y, at.y)
	mark.set_meta(&"outside_camp_payment", false)
	world.Reach.forget(mark)

func campaign_pad_reservations(exclude_offer := "") -> Array[Rect2]:
	var result: Array[Rect2] = []
	for id: String in NAMES:
		if not owned(id): continue
		var at := center(id)
		result.append(placement_footprint(id, at))
		result.append_array(service_areas(id, at))
	for id: String in world.offer_floors:
		if id == exclude_offer or id in world.campaign_pending or not world.inventory.offer_open(id): continue
		var mark: Node3D = world.offer_floors[id]
		if not mark.visible: continue
		var box := payment_pad_bounds(mark)
		box.position += xz(mark.global_position)
		result.append(box)
	return result

# A player relocation can place a service lane on the open L2 tender.
# Keep the station move and the still-unpaid deck's placement consistent.
func _l2_tender_reflow(moving: String, at: Vector2, proposed: Dictionary) -> Vector3:
	var id: String = world.inventory.L2_SECOND_TENDER
	var mark: Node3D = world.offer_floors.get(id)
	if not is_instance_valid(mark) or not world.inventory.offer_open(id): return Vector3.INF
	var origin := xz(mark.global_position)
	var local := payment_pad_bounds(mark)
	var deck := Rect2(origin + local.position, local.size).grow(CLEARANCE)
	var changing := service_areas(moving, at)
	changing.append(placement_footprint(moving, at))
	if not changing.any(func(rect: Rect2): return rect.intersects(deck)): return Vector3.INF
	if world.carry.flights.any(func(flight): return flight.to == id): return Vector3.INF
	if world.survivor.transferring_to_plot(id): return Vector3.INF
	var key := [moving, at, proposed.hash(), mark.global_transform, world.inventory.build_order.size()]
	if tender_reflow_cache.has(key): return tender_reflow_cache[key]
	var occupied: Array[Rect2] = changing
	for other: String in NAMES:
		if other == moving or not owned(other): continue
		var center_at: Vector2 = proposed.get(other, center(other))
		occupied.append(placement_footprint(other, center_at))
		occupied.append_array(service_areas(other, center_at))
	for other: String in world.offer_floors:
		if other == id or not world.inventory.offer_open(other): continue
		var offer: Node3D = world.offer_floors[other]
		if not offer.visible: continue
		var bounds := payment_pad_bounds(offer)
		bounds.position += xz(offer.global_position)
		occupied.append(bounds)
	var preferred := Catalog.point(plan().projects[id].xz)
	var pose := fit_l2_tender(mark, preferred, occupied)
	if tender_reflow_cache.size() >= 32: tender_reflow_cache.clear()
	tender_reflow_cache[key] = pose
	return pose

func fit_l2_tender(mark: Node3D, preferred: Vector2, occupied: Array[Rect2]) -> Vector3:
	for yaw: float in [0.0, PI * 0.5]:
		var position := payment_pad_position(mark, preferred, occupied, Callable(), yaw - mark.global_rotation.y)
		if position.is_finite():
			return Vector3(position.x, yaw, position.y)
	return Vector3.INF

## Where an offered conveyor tender will stand once it is shown, without
## moving the hidden pad. Mirrors place_conveyor_offer: the authored campaign
## tender when one exists, otherwise the placement search from its position.
func _hidden_tender_position(id: String, mark: Node3D) -> Vector2:
	var preferred: Vector2 = Rules.POSITIONS[id]
	if world.inventory.campaign:
		var authored := Catalog.conveyor_tender(id, world.inventory.settlement.level, world.field_env.camp_layout_level)
		if authored.is_finite(): return authored
	return xz(mark.global_position) if preferred.is_equal_approx(xz(mark.global_position)) else preferred

func _fixed_clearance(counter_at := Vector2.INF, moving := "", tender_at := Vector3.INF) -> Array[Rect2]:
	var gate_z: float = world.field_env.south_gate_z()
	var gap := float(Catalog.data.door_clear) * 0.5
	var list: Array[Rect2] = [
		Rect2(Catalog.point(world.layout.start_xz) - Vector2.ONE * .33, Vector2.ONE * .66),
		Rect2(-gap, gate_z - 1.4, gap * 2.0, 1.4),
		Catalog.lane_rect(plan(), counter_at if counter_at.is_finite() else center(COUNTER)),
	]
	if world.inventory.complete(Rules.GARAGE):
		list.append(world.snow_truck.garage_footprint(Catalog.palisade_z(plan())))
	for id:String in world.offer_floors:
		if id in [Rules.GARAGE,Rules.TRUCK] or world.inventory.complete(id): continue
		if moving == Rules.STORAGE[0] and id in Rules.STORAGE: continue
		var plot:Node3D = world.offer_floors[id]
		var at := xz(plot.global_position)
		if id in Rules.LINES and not plot.visible:
			# A conveyor tender is only placed (place_conveyor_offer) when it is
			# selected, so a hidden one still sits at a stale authored spot that
			# can lie inside a machine slot (Warden PR #191 F1).
			if not world.inventory.offer_open(id): continue
			# Offered but not yet shown: reserve where it will appear.
			var tender := _hidden_tender_position(id, plot)
			if not tender.is_finite(): continue
			at = tender
		if id == world.inventory.L2_SECOND_TENDER and tender_at.is_finite():
			var local := _plot_rect(plot, Vector2.ZERO)
			list.append(Transform2D(plot.global_rotation.y - tender_at.y, xz(tender_at)) * local)
		else:
			list.append(_plot_rect(plot, at))
	return list

# Find clear floor connected to the same south-gate entry that a walking
# purchaser uses. Include the installed vehicle bay and conveyor collision.
func _vehicle_walkable_floor(floor: Rect2, solids: Array[Rect2]) -> Dictionary:
	var free := {}
	var radius := float(world.layout.actor_radius)+.045
	var network = world.settlement_loop.conveyors.network if world.settlement_loop and world.settlement_loop.conveyors else null
	var grown_solids:Array[Rect2]=[]
	for rect in solids: grown_solids.append(rect.grow(radius))
	var entry := Vector2(0.,world.field_env.south_gate_z()-.32)
	var nearest := INF
	var seed := Vector2i.ZERO
	for x in range(ceili(floor.size.x/VEHICLE_WALK_STEP)):
		for y in range(ceili(floor.size.y/VEHICLE_WALK_STEP)):
			var cell := Vector2i(x,y)
			var at := floor.position+Vector2(cell)*VEHICLE_WALK_STEP
			if not inside(at): continue
			var blocked:=false
			for solid in grown_solids:
				if solid.has_point(at):
					blocked=true
					break
			if blocked: continue
			if network and network.aisles and not network.aisles.disc_clear(at,radius):continue
			free[cell]=true
			var d:=at.distance_squared_to(entry)
			if d<nearest:
				seed=cell
				nearest=d
	var reached := {}
	if free.is_empty():return reached
	var queue:Array[Vector2i]=[seed]
	reached[seed]=true
	var cursor:=0
	while cursor<queue.size():
		var cell:=queue[cursor]
		cursor+=1
		for dir:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var neighbor:=cell+dir
			if free.has(neighbor) and not reached.has(neighbor):
				reached[neighbor]=true
				queue.append(neighbor)
	return reached

func place_vehicle_offers() -> void:
	if not (world.inventory.offer_open(Rules.GARAGE) or world.inventory.offer_open(Rules.TRUCK)):return
	var floor := bounds().grow(-float(world.layout.actor_radius)-.18)
	var occupied := _fixed_clearance()
	var solids:=obstacles()
	if world.inventory.complete(Rules.GARAGE):
		solids.append(world.snow_truck.garage_footprint(Catalog.palisade_z(plan())))
	var reached:=_vehicle_walkable_floor(floor,solids)
	for building_id: String in NAMES:
		var at := center(building_id)
		occupied.append(placement_footprint(building_id, at))
		occupied.append_array(service_areas(building_id,at))
	# 0.10.8 (spec e.8): the built garage and its door court are never a plot site.
	if world.inventory.complete(Rules.GARAGE):
		occupied.append(world.snow_truck.garage_footprint(Catalog.palisade_z(plan())).grow(preload("res://field_progression.gd").VEHICLE_PLOT_GARAGE_MARGIN))
	for id in [Rules.GARAGE,Rules.TRUCK]:
		if not world.inventory.offer_open(id): continue
		var mark: Node3D = world.offer_floors[id]
		var preferred: Vector2 = Rules.POSITIONS[id]
		var best := Vector2.INF
		var local_plot:=_plot_rect(mark,Vector2.ZERO).grow(.08)
		var best_sides:=0
		var nearest:=INF
		for key:Vector2i in reached:
			var at:=floor.position+Vector2(key)*VEHICLE_WALK_STEP
			var distance:=at.distance_squared_to(preferred)
			if best_sides==4 and distance>=nearest: continue
			var plot:=Rect2(at+local_plot.position,local_plot.size)
			if not floor.encloses(plot) or occupied.any(func(rect:Rect2):return rect.intersects(plot)):continue
			var sides:=0
			for dir:Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				var approach:=plot.get_center()+dir*(plot.size*.5+Vector2.ONE*.28)
				if reached.has(Vector2i(((approach-floor.position)/VEHICLE_WALK_STEP).round())):sides+=1
			if sides>best_sides or (sides>0 and sides==best_sides and distance<nearest):
				best=at
				best_sides=sides
				nearest=distance
		if not best.is_finite():
			best = _vehicle_fallback(id, mark)
		if best.is_finite():mark.global_position=Vector3(best.x,mark.global_position.y,best.y)
		preload("res://field_reach.gd").forget(mark)

# 0.10.8: guaranteed truck plot when no legal cell exists (full camp): the
# court in front of the garage door. Logged so Warden can see it happen.
func _vehicle_fallback(id: String, mark: Node3D) -> Vector2:
	if id == Rules.TRUCK and world.inventory.complete(Rules.GARAGE) and world.snow_truck.garage:
		var at: Vector3 = world.snow_truck.garage.to_global(preload("res://field_progression.gd").VEHICLE_PLOT_FALLBACK_LOCAL)
		push_warning("Vehicle plot %s: no legal cell, using garage door court %s" % [id, at])
		return Vector2(at.x, at.z)
	push_warning("Vehicle plot %s: no legal cell, keeping %s" % [id, mark.global_position])
	return Vector2.INF

func _near_slot(at: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var distance := 0.85
	for row: Dictionary in plan().slots + plan().get("counter_alternates", []):
		var candidate := at.distance_to(_slot_center(row))
		if candidate < distance:
			best = row
			distance = candidate
	return best

func _slot_available(row: Dictionary, id: String) -> bool:
	var home := Catalog.slot(plan(), id)
	if row.is_empty() or home.is_empty() or row.role != home.role: return false
	var at := _slot_center(row)
	for other: String in NAMES:
		if other != id and owned(other) and center(other).is_equal_approx(at): return false
	return true

func _snap(id: String, raw: Vector2) -> Vector2:
	var row := _near_slot(raw)
	if _slot_available(row, id): return _slot_center(row)
	return raw.snapped(Vector2(0.25, 0.25))

func reason(id:String, at:Vector2, proposed:Dictionary = {}, people:=true) -> String:
	if not owned(id): return "Purchase this building first"
	var body := placement_footprint(id, at)
	var aisle := service_areas(id,at)
	var row := Catalog.slot(plan(), id)
	var target := _near_slot(at)
	if not target.is_empty() and not _slot_available(target, id): return "role_mismatch"
	var counter_at := at if id == COUNTER else center(COUNTER)
	var counter_lane := Catalog.lane_rect(plan(), counter_at)
	if id == COUNTER and (row.is_empty() or (
			not at.is_equal_approx(_slot_center(row)) and Catalog.counter_site(plan(), at).is_empty())):
		return "customer_lane"
	if id == COUNTER and people and world.counter.sale_order != 0:
		return "customer_lane"
	if id != COUNTER and not fits(body, 0.05):
		return "outside"
	for sockets: Array in Catalog.data.trunk_ports.values():
		var corridor := Rect2(Catalog.point(sockets.front()), Vector2.ZERO).expand(Catalog.point(sockets.back()))
		if body.intersects(corridor.grow(.33)): return "belt_gap"
	if id != COUNTER and body.grow(0.1).intersects(counter_lane):
		return "customer_lane"
	if id == "watchtower" and at.distance_to(Vector2(0.0, world.field_env.south_gate_z())) > 13.0:
		return "role_mismatch"
	for use: Rect2 in aisle:
		if not fits(use):
			return "lane"
	var route_reason := _network_reason(id, at)
	if not route_reason.is_empty(): return route_reason
	for other:String in NAMES:
		if other == id or not owned(other): continue
		var other_at:Vector2 = proposed.get(other,center(other))
		var their_body := placement_footprint(other, other_at)
		# An unpaid pad can become a real machine later. Preserve its landing footprint.
		var collision:bool = _intersects(their_body,true,body,CLEARANCE) if other==Rules.HEARTH else _intersects(body,id==Rules.HEARTH,their_body,CLEARANCE)
		if collision: return "lane"
		for use:Rect2 in aisle:
			if _intersects(their_body,other==Rules.HEARTH,use,.08): return "lane"
		for other_use:Rect2 in service_areas(other,other_at):
			if _intersects(body,id==Rules.HEARTH,other_use,.08): return "lane"
	var tender_at := _l2_tender_reflow(id, at, proposed)
	for blocked:Rect2 in _fixed_clearance(counter_at, id, tender_at):
		if id == COUNTER and blocked == counter_lane:
			# The two surfaces abut; customer and service clearance remain separate.
			if body.intersects(blocked.grow(-.005)): return "customer_lane"
		elif _intersects(body,id==Rules.HEARTH,blocked,.10): return "door"
		for use:Rect2 in aisle:
			if use.intersects(blocked): return "lane"
	var key: Array = [id,at,world.inventory.build_order.size(),proposed.hash(), tender_at]
	if not access_cache.has(key):
		if access_cache.size()>=128: access_cache.clear()
		access_cache[key]=_can_reach_working_sides(id,at,proposed,tender_at)
	if not access_cache[key]: return "lane"
	if people:
		var walkers:Array = [world.actor]
		if world.survivor and world.survivor.actor.visible: walkers.append(world.survivor.actor)
		walkers.append_array(world.enemies)
		for walker in walkers:
			if not is_instance_valid(walker) or not walker.is_visible_in_tree(): continue
			var feet := Rect2(xz(walker.global_position),Vector2(.001,.001))
			if _intersects(body,id==Rules.HEARTH,feet,float(world.layout.actor_radius)+.07): return "Someone is standing here"
	return ""

func _network_reason(id: String, at: Vector2) -> String:
	var row := Catalog.slot(plan(), id)
	if row.is_empty() or at.is_equal_approx(_slot_center(row)): return ""
	var lap := Catalog.polygon(plan().lap)
	var delta := at - _slot_center(row)
	if id == Rules.STORAGE[0]:
		for i in [2, 3, 4]: lap[i] += delta
	if id == COUNTER:
		var alternate := Catalog.counter_site(plan(), at)
		lap[-1] = Catalog.point(alternate.lap_end) if not alternate.is_empty() else lap[-1] + delta
	var caps := Catalog.caps(world.field_env.camp_layout_level)
	if Catalog.path_length(lap) > caps.x: return "lap_cap"
	var network = world.settlement_loop.conveyors.network if world.settlement_loop and world.settlement_loop.conveyors else null
	return network.relocation_reason(id, at) if network else ""

# A legal-looking gap can still trap a worker if two buildings pinch the
# only path to a loading face. Check the paid layout with a player-sized disc.
func _can_reach_working_sides(moving:String, at:Vector2, proposed:Dictionary, tender_at := Vector3.INF) -> bool:
	var floor:=bounds().grow(-float(world.layout.actor_radius)-.19)
	const CELL:=.25
	var grid:=AStarGrid2D.new()
	var count:=Vector2i((floor.size/CELL).floor())+Vector2i.ONE
	grid.region=Rect2i(Vector2i.ZERO,count)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x in count.x:
		for y in count.y:
			var cell := Vector2i(x, y)
			var point := floor.position + Vector2(cell) * CELL
			if not inside(point) or Catalog.nearest_edge(world.field_env.camp_fence, point).distance_to(point) < 0.7:
				grid.set_point_solid(cell)
	var entry := Vector2(0.0, world.field_env.south_gate_z() - 0.90)
	var service_goals: Array[Rect2] = []
	var open_pads: Array[Node3D] = []
	for offer:String in world.offer_floors:
		if offer in [Rules.GARAGE,Rules.TRUCK]: continue
		if moving == Rules.STORAGE[0] and offer in Rules.STORAGE: continue
		var mark: Node3D = world.offer_floors[offer]
		var pad := xz(mark.global_position)
		# A concave pocket can fall in the AABB while being outside the
		# fence. Those purchase pads use the separate through-gate route.
		if world.inventory.offer_open(offer) and floor.has_point(pad) and inside(pad):
			open_pads.append(mark)
	for other:String in NAMES:
		if not owned(other): continue
		var pos:Vector2=at if other==moving else proposed.get(other,center(other))
		var body:=footprint(other,pos).grow(float(world.layout.actor_radius)+.04)
		var begin:=Vector2i(((body.position-floor.position)/CELL).ceil()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		var end:=Vector2i(((body.end-floor.position)/CELL).floor()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		if begin.x<=end.x and begin.y<=end.y: grid.fill_solid_region(Rect2i(begin,end-begin+Vector2i.ONE))
		for use: Rect2 in service_areas(other, pos): service_goals.append(use)
	var start:=Vector2i(((entry-floor.position)/CELL).round()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
	if grid.is_point_solid(start): return false
	for goal in service_goals:
		# A service rectangle can touch a gate throat, with its painted centre
		# nearer the leaf than a walking disc. Require a genuinely reachable
		# standing cell inside that same service area, not necessarily centre.
		var begin := Vector2i(((goal.position-floor.position)/CELL).ceil()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		var end := Vector2i(((goal.end-floor.position)/CELL).floor()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		var reachable := false
		for x in range(begin.x,end.x+1):
			for z in range(begin.y,end.y+1):
				var cell := Vector2i(x,z)
				if grid.is_point_solid(cell) or not goal.has_point(floor.position + Vector2(cell)*CELL):
					continue
				if grid.get_id_path(start,cell).is_empty(): continue
				reachable = true
				break
			if reachable: break
		if not reachable: return false
	# Reaching the printed centre isn't required to pay. Require a reachable
	# cell in the real capsule-aware payment zone, with the same solid
	# lattice used for every workstation.
	var reach: float = world.Reach.NEAR + float(world.layout.actor_radius)
	for mark in open_pads:
		var pad := xz(mark.global_position)
		var offset := Transform2D()
		var site := _plot_rect(mark, pad)
		if tender_at.is_finite() and mark == world.offer_floors.get(world.inventory.L2_SECOND_TENDER):
			var turn := mark.global_rotation.y - tender_at.y
			offset = Transform2D(turn, xz(tender_at)) * Transform2D(0.0, -pad)
			site = offset * site
		var area := site.grow(reach)
		var existing := offset.affine_inverse()
		var begin := Vector2i(((area.position-floor.position)/CELL).ceil()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		var end := Vector2i(((area.end-floor.position)/CELL).floor()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		var can_pay := false
		for x in range(begin.x, end.x+1):
			for z in range(begin.y, end.y+1):
				var cell := Vector2i(x,z)
				if grid.is_point_solid(cell): continue
				var feet := on_ground(existing * (floor.position + Vector2(cell)*CELL))
				if world.Reach.payment_distance(mark, feet, float(world.layout.actor_radius)) > world.Reach.NEAR:
					continue
				if grid.get_id_path(start,cell).is_empty(): continue
				can_pay = true
				break
			if can_pay: break
		if not can_pay: return false
	return true

func _apply(id:String, at:Vector2) -> void:
	var node := building(id)
	match id:
		"storage_wood":
			var depot = world.depot
			depot.position = on_ground(at - xz(depot.LOCAL_SITE))
			depot.apron.position = depot.LOCAL_SITE + _warehouse_service_offset(at, false) + Vector3.UP * depot.apron.position.y
			depot.upgrade_mark.position = depot.LOCAL_SITE + _warehouse_service_offset(at, true) + Vector3.UP * depot.upgrade_mark.position.y
			for mark: Node3D in [depot.apron, depot.upgrade_mark]:
				if world.inventory.campaign and at.is_equal_approx(original[id]) and world.field_env.camp_layout_level <= Rules.Levels.WORLD_01.size():
					var at_floor := payment_pad_position(mark, xz(mark.global_position))
					if at_floor.is_finite():
						mark.global_position = Vector3(at_floor.x, mark.global_position.y, at_floor.y)
				world.Reach.forget(mark)
			# The relocated yard already steps the gold upgrade deck off the
			# south gate. The first layout has to do the same, or the deck
			# sits in the palisade notch as a stray sparkle.
			_clear_south_notch(depot.upgrade_mark)
		"camp_cooker": world.lakeshore.move_cooker(on_ground(at))
		"north_counter": world.counter.move_to_civilian_lane(at)
		_: node.global_position = Vector3(at.x,node.global_position.y,at.y)
	if id == "center_hearth": world.layout.furnace_xz = [at.x, at.y]
	if at.is_equal_approx(original[id]): positions.erase(id)
	else: positions[id]=at

func _clear_south_notch(mark: Node3D) -> void:
	if not is_instance_valid(mark): return
	var gate_at := Catalog.gate_position(plan(), "gate-south")
	if not gate_at.is_finite(): return
	var pad := xz(mark.global_position)
	var deck := payment_pad_bounds(mark)
	var rect := Rect2(pad + deck.position, deck.size) if deck.has_area() else Rect2(pad, Vector2.ZERO)
	var on_notch := absf(pad.y - gate_at.y) < 1.35 and absf(pad.x - gate_at.x) < 3.2
	if not on_notch:
		for sweep in payment_gate_bounds():
			if rect.grow(CLEARANCE).intersects(sweep) and absf(sweep.get_center().y - gate_at.y) < 2.0:
				on_notch = true
				break
	if not on_notch: return
	var inward := pad + Vector2(0.0, -1.8)
	var cleared := payment_pad_position(mark, inward)
	if not cleared.is_finite(): return
	mark.global_position = Vector3(cleared.x, mark.global_position.y, cleared.y)
	world.Reach.forget(mark)

func relocate(id:String, at:Vector2) -> bool:
	if world.persist_blocked or not owned(id) or not at.is_finite(): return false
	var dest := _snap(id,at)
	if not reason(id,dest).is_empty(): return false
	var before := center(id)
	if before.is_equal_approx(dest): return true
	_apply(id,dest)
	world._persist_world()
	if world.persist_blocked:
		_apply(id,before)
		return false
	_invalidate_routes()
	layout_changed.emit()
	return true

func snapshot() -> Dictionary:
	var plots: Array[String] = []
	for level: int in Catalog.PLOT_RECEIPTS:
		var receipt: String = Catalog.PLOT_RECEIPTS[level]
		if world.inventory.complete(receipt):
			plots.append(receipt)
	# No receipt list is needed when no campaign plots were bought. Preserve
	# the existing empty-layout wire bytes; the reader accepts either form.
	var result := {}
	if not plots.is_empty(): result["_plots"] = plots
	for id: String in NAMES:
		if not owned(id): continue
		var p := center(id)
		var row := _near_slot(p)
		if _slot_available(row, id) and p.is_equal_approx(_slot_center(row)):
			result[id] = {"slot": row.id}
		elif positions.has(id):
			result[id] = [p.x, p.y]
	return result

func restore(data: Variant, saved_kitchen_site: Variant = null) -> bool:
	if saved_kitchen_site != null and not saved_kitchen_site is bool: return false
	if not data is Dictionary or data.size() > NAMES.size() + 1: return false
	if data.has("_plots"):
		if not data._plots is Array: return false
		for receipt in data._plots:
			if not receipt is String or not receipt in Catalog.PLOT_RECEIPTS.values() or not world.inventory.complete(receipt): return false
	var proposed := {}
	for id in data:
		if id == "_plots": continue
		if not id is String or not NAMES.has(id) or not owned(id): return false
		var raw: Variant = data[id]
		if raw is Dictionary:
			var row := Catalog.slot(plan(), String(raw.get("slot", "")))
			if row.is_empty() or not _slot_available(row, id): return false
			if not _slot_center(row).is_equal_approx(original[id]): proposed[id] = _slot_center(row)
			continue
		if not raw is Array or raw.size() != 2: return false
		for n in raw:
			if not (n is int or n is float) or not is_finite(float(n)): return false
		proposed[id] = Vector2(raw[0], raw[1])
	# A pre-polygon move is a free placement. If it no longer fits, use the
	# authored slot rather than fail the save or discard the building receipt.
	for id: String in proposed:
		if reason(id, proposed[id], proposed, false).is_empty():
			_apply(id, proposed[id])
	_invalidate_routes()
	layout_changed.emit()
	return true

func set_smokehouse(site: Rect2) -> void:
	world.field_env.smokehouse_site = site
	_invalidate_routes()

func obstacles() -> Array[Rect2]:
	var bodies:Array[Rect2] = []
	if world.field_env.smokehouse_site.has_area(): bodies.append(world.field_env.smokehouse_site)
	for id:String in NAMES:
		if owned(id): bodies.append(footprint(id,center(id)))
	return bodies

func _invalidate_routes() -> void:
	route_revision += 1
	access_cache.clear()
	tender_reflow_cache.clear()
	route_graphs.clear()
	route_radius = -1.

static func corners(rect:Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])

# Plan around open leaves even while a gate is shut. A worker who has just
# crossed the threshold must be able to turn without clipping either leaf.
func _open_leaves_clear(a: Vector2, b: Vector2) -> bool:
	for gate in world.gates:
		if not gate.active or gate.breached or gate.gate_id == "gate-west-civilian": continue
		var clearance: float = route_radius + gate.LEAF_DEPTH * 0.5
		for side in [-1.0, 1.0]:
			var hinge := Vector3(side * gate.half_span, 0.0, 0.0)
			var tip := hinge + Vector3(0.0, 0.0, -gate.leaf_length)
			var start := xz(gate.to_global(hinge))
			var end := xz(gate.to_global(tip))
			if not Rect2(start, Vector2.ZERO).expand(end).grow(clearance).intersects(Rect2(a, Vector2.ZERO).expand(b).grow(0.001)):
				continue
			var closest := Geometry2D.get_closest_points_between_segments(a, b, start, end)
			if closest[0].distance_squared_to(closest[1]) <= clearance * clearance:
				return false
	return true

func _clear(a:Vector2,b:Vector2) -> bool:
	var span := Rect2(a,Vector2.ZERO).expand(b).grow(.001)
	for wall: Dictionary in graph_walls:
		if not span.intersects(wall.bounds): continue
		var center: Vector2 = wall.center
		var half: Vector2 = wall.half
		if world.field_env._intersects_box((a - center).rotated(wall.angle), (b - center).rotated(wall.angle), -half, half):
			return false
	for rect:Rect2 in graph_rects:
		if not span.intersects(rect) or rect.has_point(a) or rect.has_point(b): continue
		var poly := corners(rect)
		for index in 4:
			if Geometry2D.segment_intersects_segment(a,b,poly[index],poly[(index+1)%4])!=null:
				return false
	return _open_leaves_clear(a, b)

func _prepare_graph(radius:float) -> void:
	graph = AStar2D.new()
	graph_rects = []
	graph_walls = []
	route_radius = radius
	var fence: PackedVector2Array = world.field_env.camp_fence
	var floor := bounds().grow(-.07-radius)
	for solid in obstacles(): graph_rects.append(solid.grow(radius+.05))
	# Use the same oriented, radius-expanded palisade boxes as travel_clear.
	for row: Array in world.layout.walls_xz:
		var center := Vector2(row[0], row[1])
		var half := Vector2(row[2], row[3]) * .5 + Vector2.ONE * radius
		var angle: float = row[4]
		var axis := Vector2.from_angle(angle).abs()
		var bounds_half := half.x * axis + half.y * Vector2(axis.y, axis.x)
		graph_walls.append({"center": center, "half": half, "angle": angle,
			"bounds": Rect2(center - bounds_half, bounds_half * 2.0)})
	var index := 0
	var lane_inset: float = radius + world.field_env.FENCE_DEPTH * .5 + .035
	var lanes := Geometry2D.offset_polygon(fence, -lane_inset, Geometry2D.JOIN_MITER)
	for lane in lanes:
		for point in lane:
			if not graph_rects.any(func(rect): return rect.has_point(point)):
				graph.add_point(index, point)
				index += 1
	for rect:Rect2 in graph_rects:
		for p in corners(rect.grow(.035)):
			if floor.has_point(p) and inside(p) and not graph_rects.any(func(r):return r.has_point(p)):
				graph.add_point(index,p)
				index+=1
	for gate in world.gates:
		if not gate.active or gate.breached or gate.gate_id == "gate-west-civilian": continue
		var distance: float = gate.leaf_length + radius + 0.15
		var point := xz(gate.to_global(Vector3(0.0, 0.0, -distance)))
		if floor.has_point(point) and inside(point) and not graph_rects.any(func(rect: Rect2): return rect.has_point(point)):
			graph.add_point(index, point)
			index += 1
	for i in index:
		for j in i:
			if _clear(graph.get_point_position(i),graph.get_point_position(j)): graph.connect_points(i,j)

# A target can end inside a newly built structure. Use a reachable point
# along the occupied footprint so public routes do not lead into its collider.
func _public_route_goal(from: Vector2, at: Vector2) -> Vector2:
	for rect: Rect2 in graph_rects:
		if not rect.grow(-route_radius - 0.05).has_point(at): continue
		var sides := corners(rect.grow(0.035))
		var best := Vector2.INF
		var distance := INF
		var detour := Vector2.INF
		var detour_distance := INF
		for i in 4:
			for along: float in [0.25, 0.5, 0.75]:
				var candidate := sides[i].lerp(sides[(i + 1) % 4], along)
				var gap := at.distance_squared_to(candidate)
				if not inside(candidate): continue
				if graph_rects.any(func(blocked: Rect2): return blocked.has_point(candidate)): continue
				if gap < detour_distance and _clear(candidate, candidate):
					detour = candidate
					detour_distance = gap
				if gap < distance and _clear(from, candidate) and world.field_env.travel_clear(on_ground(from), on_ground(candidate), route_radius):
					best = candidate
					distance = gap
		return best if best.is_finite() else detour
	return at

func walking_path(from:Vector3, to:Vector3, radius:=.26, public_goal := false) -> PackedVector2Array:
	var a := xz(from)
	var b := xz(to)
	if not world or not world.camp_active or not bounds().grow(.55).has_point(a) or not bounds().grow(.55).has_point(b):return PackedVector2Array([a,b])
	var gate_mask := 0
	for index in world.gates.size():
		var gate = world.gates[index]
		if gate.active and not gate.breached: gate_mask |= 1 << index
	var stage: int = world.inventory.build_order.size()
	if stage != route_stage or gate_mask != route_gates:
		route_graphs.clear()
		route_radius = -1.0
		route_stage = stage
		route_gates = gate_mask
	if radius != route_radius:
		if route_graphs.has(radius):
			var cached: Array = route_graphs[radius]
			graph = cached[0]
			graph_rects = cached[1]
			graph_walls = cached[2]
			route_radius = radius
		else:
			# Players and workers query the same floor with different capsule
			# sizes. Keep their exact visibility graphs until the floor changes.
			if route_graphs.size() >= 4: route_graphs.clear()
			_prepare_graph(radius)
			route_graphs[radius] = [graph,graph_rects,graph_walls]
	if public_goal:
		b = _public_route_goal(a,b)
		if not b.is_finite(): return PackedVector2Array()
	if _clear(a,b):return PackedVector2Array([a,b])
	var start := graph.get_available_point_id()
	graph.add_point(start,a)
	var goal := graph.get_available_point_id()
	graph.add_point(goal,b)
	for i in graph.get_point_ids():
		if i==start or i==goal: continue
		var p := graph.get_point_position(i)
		if _clear(a,p): graph.connect_points(start,i)
		if _clear(b,p): graph.connect_points(goal,i)
	var path := graph.get_point_path(start,goal)
	graph.remove_point(start)
	graph.remove_point(goal)
	return path

func next_waypoint(from:Vector3, to:Vector3, radius:=.26) -> Vector3:
	var path:=walking_path(from,to,radius,true)
	return Vector3(path[1].x,to.y,path[1].y) if path.size()>=2 else from

func _fit_map() -> void:
	if not active or not is_inside_tree() or not map_camera.is_inside_tree() or not world.camera.is_inside_tree(): return
	var court := Catalog.overview_bounds(plan())
	var focus := on_ground(court.get_center()) + Vector3.UP * 0.65
	var facing: Vector3 = world.camera.global_basis.z.normalized()
	map_camera.global_position = focus + facing * 49.0
	map_camera.look_at(focus)
	var viewport := get_viewport().get_visible_rect()
	var safe: Rect2 = world.opening_hud._safe_rect().intersection(viewport)
	if not safe.has_area(): safe = viewport
	var envelope := Rect2()
	var first := true
	for corner in corners(court.grow(1.0)):
		for height: float in [0.0, 3.1]:
			var local := map_camera.to_local(on_ground(corner) + Vector3.UP * height)
			var p := Vector2(local.x, -local.y)
			envelope = Rect2(p, Vector2.ZERO) if first else envelope.expand(p)
			first = false
	var needed := maxf(envelope.size.x * viewport.size.y / safe.size.x,
		envelope.size.y * viewport.size.y / safe.size.y)
	var metrics = world.opening_hud.display_metrics
	var window := Vector2(get_window().size)
	var density: float = metrics.px_per_dp()
	var short_side := minf(window.x, window.y)
	var long_side := maxf(window.x, window.y)
	var compact_cover: bool = metrics.mobile and not metrics.foldable \
		and short_side / density < 600.0 and short_side / long_side > 0.72
	map_camera.size = needed
	if compact_cover:
		var walker_height := absf(map_camera.global_basis.y.dot(Vector3.UP * 1.90))
		var readable := walker_height * window.y / (48.0 * density)
		map_camera.size = minf(needed, readable)
	var metres_per_pixel := map_camera.size / viewport.size.y
	overview_pan_limit = ((envelope.size - safe.size * metres_per_pixel) * 0.5).max(Vector2.ZERO)
	overview_pan = overview_pan.clamp(-overview_pan_limit, overview_pan_limit)
	var safe_center := (safe.get_center() - viewport.get_center()) * metres_per_pixel
	var local_shift := envelope.get_center() - safe_center + overview_pan
	map_camera.global_position += map_camera.global_basis.x * local_shift.x - map_camera.global_basis.y * local_shift.y

func open() -> void:
	if active or not world.field_ready or not world.camp_active or world.persist_blocked or world.reset_time>0: return
	active=true
	overview_pan = Vector2.ZERO
	chosen=""
	preview_set=false
	candidate_reason=""
	world.clear_touch()
	world.actor.velocity = Vector3.ZERO
	world.opening_hud.hide()
	_fit_map()
	map_camera.make_current()
	overlay.sync()

func close() -> void:
	if not active: return
	ghost.hide()
	active=false
	chosen=""
	preview_set=false
	cancel_gesture()
	world.camera.make_current()
	world.opening_hud.show()
	world.clear_touch()
	overlay.sync()

func building_at_screen(at: Vector2) -> String:
	var ray := map_camera.project_ray_origin(at)
	var dir := map_camera.project_ray_normal(at)
	var picked := ""
	var nearest := INF
	for id:String in NAMES:
		if not owned(id): continue
		var rect := placement_footprint(id, center(id))
		var volume := AABB(on_ground(rect.position), Vector3(rect.size.x, building_height(id), rect.size.y))
		var hit:Variant = volume.intersects_ray(ray,dir)
		if hit!=null and ray.distance_squared_to(hit)<nearest:
			picked = id
			nearest = ray.distance_squared_to(hit)
	return picked

func select(at: Vector2) -> bool:
	var picked := building_at_screen(at)
	if picked.is_empty(): return false
	chosen = picked
	_prepare_ghost()
	candidate = center(chosen)
	candidate_reason = ""
	preview_set = false
	overlay.sync()
	return true

func _prepare_ghost() -> void:
	ghost.hide()
	for child in ghost.get_children():
		ghost.remove_child(child)
		child.queue_free()
	var original_node := building(chosen)
	var source:Node3D = world.counter.model if chosen==COUNTER else original_node
	var base := Transform3D(Basis.IDENTITY,on_ground(center(chosen))).affine_inverse()
	for piece:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
		if not piece.mesh or not piece.is_visible_in_tree(): continue
		var replica := MeshInstance3D.new()
		replica.mesh = piece.mesh
		replica.material_override = ghost_material
		replica.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ghost.add_child(replica)
		replica.transform = base * piece.global_transform

func _update_ghost() -> void:
	ghost.visible = active and not chosen.is_empty() and preview_set
	if not ghost.visible: return
	ghost.global_position = on_ground(candidate)
	ghost_material.set_shader_parameter("pigment",Color("#69dbaaaa") if candidate_reason.is_empty() else Color("#ff866c98"))

func preview(at:Vector2) -> void:
	if chosen.is_empty(): return
	var floor_point:Variant = Plane(Vector3.UP,0.).intersects_ray(map_camera.project_ray_origin(at),map_camera.project_ray_normal(at))
	if floor_point==null: return
	candidate = _snap(chosen,xz(floor_point))
	candidate_reason = reason(chosen,candidate)
	preview_set = not candidate.is_equal_approx(center(chosen))
	_update_ghost()
	overlay.sync()

func confirm() -> void:
	if not preview_set or not candidate_reason.is_empty(): return
	if not relocate(chosen,candidate):
		candidate_reason = world.persist_error if world.persist_blocked else reason(chosen,candidate)
		overlay.sync()
		return
	chosen=""
	ghost.hide()
	preview_set=false
	candidate_reason=""
	overlay.sync()

func cancel_gesture() -> void:
	pointer=-2
	dragging=false
	on_button=false

func handle_input(event:InputEvent) -> bool:
	if not overlay: return false
	if event is InputEventKey and event.pressed and not event.echo:
		if active and event.physical_keycode==KEY_ESCAPE:
			close()
			return true
		if active and event.physical_keycode==KEY_ENTER:
			confirm()
			return true
		if event.physical_keycode==KEY_M and world.camp_active:
			if active: close()
			else: open()
			return true
	if not active and world.opening_hud.camp_dock:return false
	if not (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventScreenDrag or event is InputEventMouseMotion): return active
	if event.device==InputEvent.DEVICE_ID_EMULATION: return active
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT: return active
	var idx:int = event.index if event is InputEventScreenTouch or event is InputEventScreenDrag else -1
	if event is InputEventScreenTouch and event.canceled:
		if idx==pointer: cancel_gesture()
		return active
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if active and idx == pointer and not on_button and event.position.distance_to(start_pointer) > 12.0:
			if chosen.is_empty() and overview_pan_limit != Vector2.ZERO:
				var scale := map_camera.size / get_viewport().get_visible_rect().size.y
				overview_pan -= event.relative * scale
				_fit_map()
			elif not chosen.is_empty():
				dragging = true
				preview(event.position)
		return active
	if not event.pressed:
		if idx!=pointer: return active
		if active and dragging and not on_button: preview(event.position)
		cancel_gesture()
		return true
	if pointer!=-2: return active
	var point:Vector2 = event.position
	if not active:
		if not overlay.launcher.visible or not overlay.launcher.get_global_rect().has_point(point): return false
		open()
		pointer=idx
		on_button=true
		return true
	pointer=idx
	start_pointer=point
	on_button=true
	if overlay.done.get_global_rect().has_point(point): close()
	elif overlay.place.visible and overlay.place.get_global_rect().has_point(point): confirm()
	elif overlay.back.visible and overlay.back.get_global_rect().has_point(point):
		chosen=""
		ghost.hide()
		preview_set=false
		candidate_reason=""
		overlay.sync()
	else:
		on_button=false
		if chosen.is_empty(): select(point)
		else: preview(point)
	return true
