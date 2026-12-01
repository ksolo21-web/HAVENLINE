extends Node3D
const Finish = preload("res://field_finishes.gd")
## Player-owned building positions are absolute XZ coordinates in the level.
## The original building nodes continue owning their receivers, stock and state.
signal layout_changed

const Rules = preload("res://field_progression.gd")
const LayoutHUD = preload("res://field_layout_hud.gd")
const NAMES := {"center_hearth":"Furnace","storage_wood":"Storehouse","camp_cooker":"Cooker",
	"saw_bench":"Saw bench","quarry_drill":"Quarry drill","watchtower":"Watchtower","north_counter":"Customer counter"}
const HEIGHT := {"center_hearth":1.70,"storage_wood":3.20,"camp_cooker":1.85,
	"saw_bench":1.65,"quarry_drill":2.55,"watchtower":3.25,"north_counter":1.44}
const CLEARANCE := .33
const VEHICLE_WALK_STEP := .32
const COUNTER := "north_counter"
# Build 11 reserved a different floor for the cooker. Keep its site only for
# older custom camps where the new kitchen would cover an existing purchase.
const BUILD11_KITCHEN := Vector2(-.10,-7.22)
const BUILD11_KITCHEN_PLOT := Vector2(-.10,-6.24)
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
var ghost := Node3D.new()
var ghost_material := Finish.tinted(Finish.PREVIEW,Color.WHITE)
var pointer := -2
var start_pointer := Vector2.ZERO
var dragging := false
var on_button := false
var pending_place := false
var keyboard_layout := false
# A paid site's original placement remains in use until native storage replies.
var placement := {}
var placement_submitted := false

var graph_rects: Array[Rect2] = []
var graph := AStar2D.new()
var route_radius := -1.
var route_stage := -1
var route_revision := 0
var access_cache := {}

func placement_pending() -> bool:
	return not placement.is_empty()

func projected_placement() -> Dictionary:
	var result := snapshot()
	var id: String = placement.id
	var dest: Vector2 = placement.dest
	if dest.is_equal_approx(original[id]): result.erase(id)
	else: result[id] = [dest.x, dest.y]
	return result

func finish_placement(outcome: Dictionary) -> void:
	var projection: Dictionary = outcome.get("state", {}).get("world", {}).get("layout", {})
	var success: bool = placement_submitted and outcome.get("result", FAILED) == OK and projection == projected_placement()
	if success:
		_apply(placement.id, placement.dest)
		_invalidate_routes()
		layout_changed.emit()
		chosen = ""
		preview_set = false
		candidate_reason = ""
		ghost.hide()
	else:
		chosen = ""
		preview_set = false
		ghost.hide()
		candidate_reason = world.persist_error if world.persist_blocked else "Move was not saved"
	placement.clear()
	placement_submitted = false
	overlay.sync()

# T11-BASIC: drain previous writes before projecting placement. During our
# write, prevent poll/flush from starting a second unacknowledged snapshot.
func service_placement_save(sync: bool) -> void:
	var scheduler = world.save_scheduler
	var method := Callable(scheduler, "flush" if sync else "poll")
	if not placement_submitted:
		scheduler.hold(false)
		if scheduler.busy() or scheduler.dirty:
			var prior: Dictionary = method.call(world._capture_save)
			world._save_outcome(prior)
			if world.persist_blocked:
				finish_placement(prior)
				return
			if scheduler.busy() or scheduler.dirty: return
		placement_submitted = true
		scheduler.request()
	var defer_dirty: bool = scheduler.busy() and scheduler.dirty
	if defer_dirty: scheduler.dirty = false
	var result: Dictionary = method.call(_capture_placement)
	if defer_dirty: scheduler.dirty = true
	if result.is_empty(): return
	world._save_outcome(result)
	finish_placement(result)

func _capture_placement() -> Dictionary:
	world.inventory.world_state = world.lifecycle.snapshot()
	var state: Dictionary = world.inventory.snapshot()
	state.world.layout = projected_placement()
	return {"costs":world.inventory.configured_costs.duplicate(true), "state":state}

func install(host) -> void:
	world = host
	if not get_parent(): world.add_child(self)
	name = "CampLayout"
	for id: String in NAMES:
		original[id] = xz(building(id).global_position)
	original[COUNTER] = Vector2(world.counter.CENTER_X,world.field_env.COURTS.back().y)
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
	var r: Array = world.layout.camp_rect_xz
	return Rect2(r[0],r[1],r[2]-r[0],r[3]-r[1])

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
		"north_counter": size = Rect2(-world.counter.HALF_BAY,-.955,world.counter.HALF_BAY*2.,1.91)
	return Rect2(size.position+at,size.size)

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
			result.append(Rect2(at+Vector2(-.10,.85),Vector2(1.10,.96)))
		"quarry_drill":
			result.append(Rect2(at+Vector2(-.45,1.10),Vector2(1.40,.98)))
		"north_counter":
			result.append(Rect2(at+Vector2(-1.61,.955),Vector2(3.22,1.03)))
		"storage_wood":
			var delta := at-xz(world.depot.SITE)
			for mark in [world.depot.apron,world.depot.upgrade_mark]:
				if mark==world.depot.upgrade_mark and Rules.next_storage(world.inventory).is_empty(): continue
				var p:Vector2 = xz(world.depot.APRON if mark==world.depot.apron else world.depot.UPGRADE_AT)
				result.append(_plot_rect(mark,delta+p))
	return result

func _plot_rect(mark:Node3D, at:Vector2) -> Rect2:
	var edges: MeshInstance3D = mark.get_node("Brackets")
	var box := Transform3D(mark.global_basis * edges.transform.basis,Vector3.ZERO) * edges.get_aabb()
	return Rect2(at+Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))

func _fixed_clearance() -> Array[Rect2]:
	var r := bounds()
	var gap:float = world.gates[0].HALF_SPAN+.20
	var list:Array[Rect2] = [
		Rect2(-gap,r.end.y-2.65,gap*2.,2.65),
		Rect2(r.end.x-2.65,-gap,2.65,gap*2.),
		Rect2(1.72-.47,1.8-.47,.94,.94)
	]
	if world.inventory.complete(Rules.GARAGE):
		list.append(world.snow_truck.garage_footprint(world.field_env.COURTS[2].w))
	for id:String in world.offer_floors:
		if id in [Rules.GARAGE,Rules.TRUCK] or world.inventory.complete(id): continue
		var plot:Node3D = world.offer_floors[id]
		list.append(_plot_rect(plot,xz(plot.global_position)))
	return list

# Find clear floor connected to the same south-gate entry that a walking
# purchaser uses. Include the installed vehicle bay and conveyor collision.
func _vehicle_walkable_floor(floor: Rect2, solids: Array[Rect2]) -> Dictionary:
	var free := {}
	var radius := float(world.layout.actor_radius)+.045
	var network = world.settlement_loop.conveyors.network if world.settlement_loop and world.settlement_loop.conveyors else null
	var grown_solids:Array[Rect2]=[]
	for rect in solids: grown_solids.append(rect.grow(radius))
	var entry := Vector2(0.,floor.end.y-.32)
	var nearest := INF
	var seed := Vector2i.ZERO
	for x in range(ceili(floor.size.x/VEHICLE_WALK_STEP)):
		for y in range(ceili(floor.size.y/VEHICLE_WALK_STEP)):
			var cell := Vector2i(x,y)
			var at := floor.position+Vector2(cell)*VEHICLE_WALK_STEP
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
		solids.append(world.snow_truck.garage_footprint(world.field_env.COURTS[2].w))
	var reached:=_vehicle_walkable_floor(floor,solids)
	for building_id: String in NAMES:
		var at := center(building_id)
		occupied.append(footprint(building_id,at))
		occupied.append_array(service_areas(building_id,at))
	# 0.10.8 (spec e.8): the built garage and its door court are never a plot site.
	if world.inventory.complete(Rules.GARAGE):
		occupied.append(world.snow_truck.garage_footprint(world.field_env.COURTS[2].w).grow(preload("res://field_progression.gd").VEHICLE_PLOT_GARAGE_MARGIN))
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

func _snap(id:String, raw:Vector2) -> Vector2:
	if id!=COUNTER: return raw.snapped(Vector2(.25,.25))
	var r := bounds()
	var offset:float = world.counter.HALF_BAY+.50
	var x := snappedf(raw.x,.5)
	if absf(raw.y-r.position.y)>1.55 or x<r.position.x+offset or x>r.end.x-offset: return raw.snapped(Vector2(.25,.25))
	return Vector2(x,r.position.y)

func reason(id:String, at:Vector2, proposed:Dictionary = {}, people:=true) -> String:
	if not owned(id): return "Purchase this building first"
	var body := footprint(id,at)
	var aisle := service_areas(id,at)
	var floor := bounds().grow(-.32)
	if id == COUNTER:
		if absf(at.y-bounds().position.y)>.001 or body.position.x<floor.position.x or body.end.x>floor.end.x:
			return "Use the north fence"
		if people and world.counter.sale_order!=0: return "Finish the current sale first"
	elif not floor.encloses(body): return "Keep the building inside the fence"
	if id=="watchtower" and at.x < bounds().end.x-4.: return "Keep the tower on the threat side"
	for use:Rect2 in aisle:
		if not floor.encloses(use): return "Leave space for loading"
	for other:String in NAMES:
		if other==id: continue
		var other_at:Vector2 = proposed.get(other,center(other))
		var their_body := footprint(other,other_at)
		# An unpaid pad can become a real machine later. Preserve its landing footprint.
		var collision:bool = _intersects(their_body,true,body,CLEARANCE) if other==Rules.HEARTH else _intersects(body,id==Rules.HEARTH,their_body,CLEARANCE)
		if collision: return "Leave room for the "+NAMES[other].to_lower()
		for use:Rect2 in aisle:
			if _intersects(their_body,other==Rules.HEARTH,use,.08): return "Clear the loading side"
		for other_use:Rect2 in service_areas(other,other_at):
			if _intersects(body,id==Rules.HEARTH,other_use,.08): return "Keep the "+NAMES[other].to_lower()+" accessible"
	for blocked:Rect2 in _fixed_clearance():
		if _intersects(body,id==Rules.HEARTH,blocked,.10): return "Keep the gate, plot and rescue lanes clear"
		for use:Rect2 in aisle:
			if use.intersects(blocked): return "Keep the working aisle clear"
	var key: Array = [id,at,world.inventory.build_order.size(),proposed.hash()]
	if not access_cache.has(key):
		if access_cache.size()>=128: access_cache.clear()
		access_cache[key]=_can_reach_working_sides(id,at,proposed)
	if not access_cache[key]: return "Keep a walking route to every station"
	if people:
		var walkers:Array = [world.actor]
		if world.survivor and world.survivor.actor.visible: walkers.append(world.survivor.actor)
		walkers.append_array(world.enemies)
		for walker in walkers:
			if not is_instance_valid(walker) or not walker.is_visible_in_tree(): continue
			var feet := Rect2(xz(walker.global_position),Vector2(.001,.001))
			if _intersects(body,id==Rules.HEARTH,feet,float(world.layout.actor_radius)+.07): return "Someone is standing here"
	return ""

# A legal-looking gap can still trap a worker if two buildings pinch the
# only path to a loading face. Check the paid layout with a player-sized disc.
func _can_reach_working_sides(moving:String, at:Vector2, proposed:Dictionary) -> bool:
	var floor:=bounds().grow(-float(world.layout.actor_radius)-.19)
	const CELL:=.25
	var grid:=AStarGrid2D.new()
	var count:=Vector2i((floor.size/CELL).floor())+Vector2i.ONE
	grid.region=Rect2i(Vector2i.ZERO,count)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var goals:Array[Vector2]=[Vector2(0.,floor.end.y-.55),Vector2(floor.end.x-.55,0.)]
	for offer:String in world.offer_floors:
		if offer in [Rules.GARAGE,Rules.TRUCK]: continue
		var pad:Vector2=xz(world.offer_floors[offer].global_position)
		if world.inventory.offer_open(offer) and floor.has_point(pad): goals.append(pad)
	for other:String in NAMES:
		if not owned(other): continue
		var pos:Vector2=at if other==moving else proposed.get(other,center(other))
		var body:=footprint(other,pos).grow(float(world.layout.actor_radius)+.04)
		var begin:=Vector2i(((body.position-floor.position)/CELL).ceil()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		var end:=Vector2i(((body.end-floor.position)/CELL).floor()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		if begin.x<=end.x and begin.y<=end.y: grid.fill_solid_region(Rect2i(begin,end-begin+Vector2i.ONE))
		for use:Rect2 in service_areas(other,pos): goals.append(use.get_center())
	var start:=Vector2i(((Vector2(1.72,1.8)-floor.position)/CELL).round()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
	if grid.is_point_solid(start): return false
	for goal:Vector2 in goals:
		var end:=Vector2i(((goal-floor.position)/CELL).round()).clamp(Vector2i.ZERO,count-Vector2i.ONE)
		if grid.is_point_solid(end) or grid.get_id_path(start,end).is_empty(): return false
	return true

func _apply(id:String, at:Vector2) -> void:
	var node := building(id)
	match id:
		"storage_wood": world.depot.position = on_ground(at-xz(world.depot.SITE))
		"camp_cooker": world.lakeshore.move_cooker(on_ground(at))
		"north_counter": world.counter.move_to_bay(at.x)
		_: node.global_position = Vector3(at.x,node.global_position.y,at.y)
	if at.is_equal_approx(original[id]): positions.erase(id)
	else: positions[id]=at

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
	var result := {}
	for id:String in positions:
		var p:Vector2 = positions[id]
		result[id] = [p.x,p.y]
	return result

func _valid_custom_sites(data: Dictionary, proposed: Dictionary) -> bool:
	for id: String in data:
		if not reason(id, proposed[id], proposed, false).is_empty():
			return false
	return true

func restore(data:Variant, saved_kitchen_site:Variant = null) -> bool:
	if saved_kitchen_site != null and not saved_kitchen_site is bool: return false
	if not data is Dictionary or data.size()>NAMES.size(): return false
	var proposed := original.duplicate()
	for id in data:
		if not id is String or not NAMES.has(id) or not owned(id): return false
		var raw: Variant = data[id]
		if not raw is Array or raw.size()!=2: return false
		for n in raw:
			if not (n is int or n is float) or not is_finite(float(n)): return false
		proposed[id] = Vector2(raw[0],raw[1])
	var kitchen: String = Rules.MACHINES.meat
	var kitchen_plot: Node3D = world.offer_floors[kitchen]
	# A normal incoming journal has no directive. An explicit true records a
	# required legacy default, even when that workshop hasn't been bought yet.
	if saved_kitchen_site == true or not _valid_custom_sites(data, proposed):
		if saved_kitchen_site == false or data.has(kitchen) and saved_kitchen_site != true:
			return false
		var old_plot := kitchen_plot.global_position
		var prev := original[kitchen] as Vector2
		kitchen_plot.global_position = Vector3(BUILD11_KITCHEN_PLOT.x, old_plot.y, BUILD11_KITCHEN_PLOT.y)
		original[kitchen] = BUILD11_KITCHEN
		if not data.has(kitchen): proposed[kitchen] = BUILD11_KITCHEN
		access_cache.clear()
		if not _valid_custom_sites(data, proposed):
			kitchen_plot.global_position = old_plot
			original[kitchen] = prev
			access_cache.clear()
			return false
		previous_kitchen_site = true
		if not data.has(kitchen): world.lakeshore.move_cooker(on_ground(BUILD11_KITCHEN))
	for id:String in NAMES:
		if not center(id).is_equal_approx(proposed[id]): _apply(id,proposed[id])
	_invalidate_routes()
	layout_changed.emit()
	return true

func obstacles() -> Array[Rect2]:
	var bodies:Array[Rect2] = []
	for id:String in NAMES:
		if owned(id): bodies.append(footprint(id,center(id)))
	return bodies

func _invalidate_routes() -> void:
	route_revision += 1
	access_cache.clear()
	route_radius = -1.

static func corners(rect:Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])

func _clear(a:Vector2,b:Vector2) -> bool:
	var span := Rect2(a,Vector2.ZERO).expand(b).grow(.001)
	for rect:Rect2 in graph_rects:
		if not span.intersects(rect) or rect.has_point(a) or rect.has_point(b): continue
		var poly := corners(rect)
		for index in 4:
			if Geometry2D.segment_intersects_segment(a,b,poly[index],poly[(index+1)%4])!=null:
				return false
	return true

func _prepare_graph(radius:float) -> void:
	graph.clear()
	graph_rects.clear()
	route_radius = radius
	route_stage = world.inventory.build_order.size()
	var floor := bounds().grow(-.19-radius)
	for solid in obstacles(): graph_rects.append(solid.grow(radius+.05))
	var index := 0
	for rect:Rect2 in graph_rects:
		for p in corners(rect.grow(.035)):
			if floor.has_point(p) and not graph_rects.any(func(r):return r.has_point(p)):
				graph.add_point(index,p)
				index+=1
	for i in index:
		for j in i:
			if _clear(graph.get_point_position(i),graph.get_point_position(j)): graph.connect_points(i,j)

func walking_path(from:Vector3, to:Vector3, radius:=.26) -> PackedVector2Array:
	var a := xz(from)
	var b := xz(to)
	if not world or not world.camp_active or not bounds().grow(.55).has_point(a) or not bounds().grow(.55).has_point(b):return PackedVector2Array([a,b])
	if radius!=route_radius or route_stage!=world.inventory.build_order.size(): _prepare_graph(radius)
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
	var path:=walking_path(from,to,radius)
	return Vector3(path[1].x,to.y,path[1].y) if path.size()>=2 else from

func _fit_map() -> void:
	if not active or not is_inside_tree() or not map_camera.is_inside_tree() or not world.camera.is_inside_tree(): return
	var court := bounds()
	var focus := on_ground(court.get_center()) + Vector3.UP*.65
	var facing:Vector3 = world.camera.global_basis.z.normalized()
	map_camera.global_position = focus + facing*49.
	map_camera.look_at(focus)
	var screen := get_viewport().get_visible_rect().size
	var envelope := Rect2()
	var first := true
	for corner in corners(court.grow(.70)):
		for height:float in [0.,3.1]:
			var point := map_camera.to_local(on_ground(corner)+Vector3.UP*height)
			var p := Vector2(point.x,-point.y)
			envelope = Rect2(p,Vector2.ZERO) if first else envelope.expand(p)
			first=false
	var aspect := screen.aspect()
	map_camera.size = maxf(envelope.size.x/aspect,envelope.size.y)*1.08

func open() -> void:
	if active or not world.field_ready or not world.camp_active or world.persist_blocked or world.reset_time>0: return
	world._release_field_gestures()
	active=true
	keyboard_layout=false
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
	if not active or placement_pending(): return
	ghost.hide()
	active=false
	chosen=""
	preview_set=false
	cancel_gesture()
	world.camera.make_current()
	world.opening_hud.show()
	# Restore the Map hitbox now, not after the next presentation tick.
	world.world_map.mini.visible = not world.world_map.expanded and world.reset_time <= 0.0
	world.clear_touch()
	overlay.sync()

func select(at:Vector2) -> bool:
	var ray := map_camera.project_ray_origin(at)
	var dir := map_camera.project_ray_normal(at)
	var picked := ""
	var nearest := INF
	for id:String in NAMES:
		if not owned(id): continue
		var rect := footprint(id,center(id))
		var volume := AABB(on_ground(rect.position),Vector3(rect.size.x,HEIGHT[id],rect.size.y))
		var hit:Variant = volume.intersects_ray(ray,dir)
		if hit!=null and ray.distance_squared_to(hit)<nearest:
			picked = id
			nearest = ray.distance_squared_to(hit)
	if picked.is_empty(): return false
	_select_building(picked)
	return true

func _select_building(id:String) -> void:
	chosen = id
	_prepare_ghost()
	candidate = center(chosen)
	candidate_reason = ""
	preview_set = false
	overlay.sync()

func _cycle_building(forward:bool) -> void:
	var eligible: Array[String] = []
	for id: String in NAMES:
		if owned(id): eligible.append(id)
	if eligible.is_empty(): return
	var index := eligible.find(chosen)
	var next := (0 if forward else eligible.size()-1) if index<0 else posmod(index+(1 if forward else -1),eligible.size())
	_select_building(eligible[next])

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
	_preview_position(xz(floor_point))

func _preview_position(at:Vector2) -> void:
	candidate = _snap(chosen,at)
	candidate_reason = reason(chosen,candidate)
	preview_set = not candidate.is_equal_approx(center(chosen))
	_update_ghost()
	overlay.sync()

func confirm() -> void:
	if placement_pending() or not preview_set or not candidate_reason.is_empty(): return
	if world.persist_requested and world.is_physics_processing():
		if not world.carry.flights.is_empty():
			overlay.sync()
			return
		if not owned(chosen) or not reason(chosen,candidate).is_empty() or world.persist_blocked: return
		placement = {"id":chosen, "dest":candidate}
		cancel_gesture()
		overlay.sync()
		return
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
	pending_place=false

func interrupt_gesture() -> void:
	cancel_gesture()
	if not active or not preview_set or placement_pending() or world.persist_blocked: return
	preview_set=false
	candidate_reason=""
	if not chosen.is_empty(): candidate=center(chosen)
	_update_ghost()
	overlay.sync()

func handle_input(event:InputEvent) -> bool:
	if not overlay: return false
	if placement_pending(): return true
	if event is InputEventKey and event.pressed:
		if active and event.physical_keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			if pointer==-2 and not chosen.is_empty():
				keyboard_layout=true
				var offset:Vector2 = {KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT,KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN}[event.physical_keycode]
				var at:=candidate if preview_set else center(chosen)
				var step:=.5 if chosen==COUNTER else .25
				_preview_position(at+offset*step)
			return true
		if not event.echo:
			if active and event.physical_keycode==KEY_ESCAPE:
				close()
				return true
			if active and event.physical_keycode==KEY_TAB:
				if pointer==-2:
					keyboard_layout=true
					_cycle_building(not event.shift_pressed)
				return true
			if active and event.physical_keycode==KEY_ENTER:
				if pointer==-2: confirm()
				return true
			if event.physical_keycode==KEY_L and world.camp_active:
				if active: close()
				else: open()
				return true
	if not active and world.opening_hud.camp_dock:return false
	if not (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventScreenDrag or event is InputEventMouseMotion): return active
	if event.device==InputEvent.DEVICE_ID_EMULATION: return active
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT: return active
	var idx:int = event.index if event is InputEventScreenTouch or event is InputEventScreenDrag else -1
	if event is InputEventScreenTouch and event.canceled:
		if idx==pointer: interrupt_gesture()
		return active
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if active and idx==pointer and not on_button and not chosen.is_empty() and event.position.distance_to(start_pointer)>12.:
			dragging=true
			preview(event.position)
		return active
	if not event.pressed:
		if idx!=pointer: return active
		if active and dragging and not on_button: preview(event.position)
		var place: bool = active and pending_place and overlay.place.visible and not overlay.place.disabled and overlay.place.get_global_rect().has_point(event.position)
		cancel_gesture()
		if place: confirm()
		return true
	if pointer!=-2: return active
	var point:Vector2 = event.position
	if not active:
		if not overlay.launcher.visible or not overlay.launcher.get_global_rect().has_point(point): return false
		open()
		pointer=idx
		on_button=true
		return true
	keyboard_layout=false
	pointer=idx
	start_pointer=point
	on_button=true
	if overlay.done.get_global_rect().has_point(point): close()
	elif overlay.place.visible and overlay.place.get_global_rect().has_point(point):
		pending_place=not overlay.place.disabled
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
