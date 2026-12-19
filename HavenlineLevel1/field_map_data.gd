extends RefCounted

const WORLD_ID: = "world_01"
const Progress = preload("res://field_progression.gd")
const PackRoute = preload("res://field_pack_route.gd")
const HomeRoute = preload("res://field_home_route.gd")
const CATEGORIES: = ["All", "Camp", "Build", "Resources", "Crew", "Prey", "Danger", "Cargo"]
const GLYPHS: = {"Camp": "◆", "Build": "■", "Resources": "▲", "Crew": "●", "Prey": "◇", "Danger": "!", "Cargo": "+"}
const DISCOVERY_RANGE: = 18.0

var world
var markers: = {}
var resources: = {}
var selected: = ""
var waypoint: = ""
var category: = "All"
var guide: = {}
var arrival: = ""
var notice_left: = 0.0
var seen_dynamic: = {}
var exterior: = PackRoute.new()
var garage: = HomeRoute.new()

static func flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

static func ground(at: Vector2) -> Vector3:
	return Vector3(at.x, 0, at.y)

func feet() -> Vector3:
	return world.snow_truck.body.global_position if world.snow_truck.mounted else world.actor.global_position

func _put(id: String, title: String, group: String, at: Vector3, status: = "", approach: = Vector3.INF) -> void :
	markers[id] = {"name": title, "group": group, "at": flat(at), "status": status, "goal": approach if approach.is_finite() else at}

func _known(at: Vector3, here: Vector3, node: Node3D) -> bool:
	if here.distance_squared_to(at) > DISCOVERY_RANGE * DISCOVERY_RANGE: return false
	var camera: Camera3D = world.camera
	if camera.is_position_behind(at) or not camera.get_viewport().get_visible_rect().has_point(camera.unproject_position(at)):
		return false
	var eye: = camera.project_ray_origin(camera.unproject_position(at))
	var query: = PhysicsRayQueryParameters3D.create(eye, at)
	query.exclude = [world.actor.get_rid()]
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): return true
	var obstruction = hit.collider
	return obstruction == node or node.is_ancestor_of(obstruction)

func _discover(here: Vector3) -> void :
	for id: String in world.lifecycle.loaded:
		var node = world.lifecycle.loaded[id]
		if not is_instance_valid(node): continue
		var kind: String = node.get_meta("resource_kind", "")
		if kind.is_empty() or not _known(node.global_position + Vector3.UP * 0.4, here, node): continue

		var at: = flat(node.global_position)
		var cell: = Vector2i(floori(at.x / 8.0), floori(at.y / 8.0))
		var area: = "%s:%d:%d" % [kind, cell.x, cell.y]
		if not resources.has(area) and resources.size() < 1024 and not resources.values().any( func(row): return row[0] == id):
			resources[area] = [id, kind, at]

func _aisles():
	var network = world.settlement_loop.conveyors.network
	return network.aisles if network else null

func _service(id: String, fallback: Vector3) -> Vector3:
	var aisles = _aisles()
	return aisles.services.get(id, fallback) if aisles else fallback

func _gate_name(gate: Node3D) -> String:
	return {"gate-south": "South gate", "gate-east": "East gate",
		"gate-west-civilian": "Civilian gate"}.get(gate.get("gate_id"), "Camp gate")

func _gate_outward(gate: Node3D) -> Vector3:
	var direction := gate.global_basis.z
	return -direction if world.field_env.is_inside_camp(gate.global_position + direction) else direction

func _camp() -> void :
	var env = world.field_env
	var book = world.inventory
	var layout = world.camp_layout
	if world.camp_active:
		_put("hearth", "Camp furnace", "Camp", env.hearth_footprint.global_position, "", Vector3(1.72, 0, 1.8))
	else:
		_put("offer:" + Progress.HEARTH, "Hearth plot", "Build", env.buy_anchor.global_position)
	for i in world.gates.size():
		var gate = world.gates[i]
		if env.perimeter_stage <= 0 or not (gate.active or gate.breached): continue
		var at: Vector3 = gate.global_position
		var outward := _gate_outward(gate)
		var approach := at + outward * (1.35 if not env.is_inside_camp(feet()) else -1.35)
		_put("gate:%d" % i, _gate_name(gate), "Camp", at, "", approach)
	if world.camp_active:
		_put("store", "Storehouse" if world.depot.house.tier > 0 else "Storehouse plot", "Camp", 
			world.depot.house.global_position, "" if world.depot.house.tier > 0 else "Locked", _service("store", world.depot.apron.global_position))
	for kind: String in Progress.MACHINES:
		if not book.is_machine_owned(kind): continue
		var at: Vector3 = layout.building(Progress.MACHINES[kind]).global_position
		var approach: Vector3 = world.lakeshore.apron_position() if kind == "meat" else world.processors.apron_position(kind)
		_put("machine:" + kind, {"meat": "Cooker", "wood": "Saw bench", "stone": "Quarry drill"}[kind], "Camp", at, "", _service(kind, approach))
	if book.settlement.level >= 11 and world.smokehouse:
		var site: Vector3 = world.smokehouse.global_position
		var progress := "Jerky" if world.smokehouse.stage == 3 else "Stage %d / 3" % world.smokehouse.stage
		_put("smokehouse","Smokehouse","Camp",site,progress,site+Vector3.BACK*1.8)
	if layout.owned(layout.COUNTER):
		var service: = _service("counter", world.counter.service_point.global_position)
		_put("counter", "Meal counter", "Camp", world.counter.global_position, "", service)
	if layout.owned(Progress.TOWER):
		var at: Vector2 = layout.center(Progress.TOWER)
		var tower: Rect2 = layout.footprint(Progress.TOWER, at)
		var direction: = - tower.get_center().normalized()
		var clearance: = maxf(tower.size.x, tower.size.y) * 0.71 + 0.64
		_put("watchtower", "Watchtower", "Camp", world.defense_tower.global_position, "", ground(tower.get_center() + direction * clearance))
	if world.snow_truck.initialized and world.snow_truck.ready_garage():
		_put("garage", "Snow garage", "Camp", world.snow_truck.garage.global_position, "", world.snow_truck.garage_return_approach())
	if world.snow_truck.initialized and world.snow_truck.owned():
		var truck: Node3D = world.snow_truck.body
		var stand: Vector3 = world.snow_truck._exit_position()
		var status: = "" if stand.distance_to(truck.global_position) <= 3.0 else "Approach blocked"
		_put("truck", "Snow truck", "Camp", truck.global_position, status, stand)
	for id: String in world.carry.receivers:
		if id == Progress.HEARTH or not book.offer_open(id): continue
		var plot = world.carry.receivers[id]
		if is_instance_valid(plot):
			_put("offer:" + id, Progress.TITLES.get(id, "Camp project"), "Build", plot.global_position)
	if world.survivor.actor.is_visible_in_tree():
		var crew: Dictionary = book.settlement
		if crew.rescued:
			_put("survivor", "Survivor", "Crew", world.survivor.actor.global_position)
		else:
			var plot: Node3D = world.settlement_loop.works.plot
			if plot.visible: _put("rescue", "Rescue plot", "Crew", plot.global_position)
	if world.owl.is_visible_in_tree() and world.owl.state not in ["locked", "recalled"]:
		_put("owl", "Expedition owl", "Crew", world.owl.global_position, "Down" if world.owl.state == "fallen" else "")

func refresh(discover: = false) -> void :
	if not world.field_ready: return
	var here: = feet()
	markers.clear()
	_camp()
	if discover: _discover(here)
	for key: String in resources.keys():
		var row: Array = resources[key]
		if world.forest.occupied_sources.has(row[0]) or (world.camp_active and world.field_env.seasonal_source_ids.has(row[0])):
			resources.erase(key)
			continue
		var live = world.lifecycle.loaded.get(row[0])
		if is_instance_valid(live): row[2] = flat(live.global_position)
		var at: = ground(row[2])
		var available: bool = world.is_source_available(row[0])
		_put("resource:" + key, world.inventory.TITLES.get(row[1], row[1]) + " source", "Resources", at, "" if available else "Depleted")
	var visible_dynamic: = {}
	var stag = world.survivor.wildlife
	if is_instance_valid(stag) and stag.is_huntable():
		var key: String = "wildlife:" + stag.SOURCE_ID
		var at: Vector3 = stag.global_position
		if (discover or seen_dynamic.has(key)) and _known(at + Vector3.UP * 0.75, here, stag):
			visible_dynamic[key] = true
			_put(key, "Tundra stag", "Prey", at, "", stag.approach_from(here))
	for enemy in world.enemies:
		if not is_instance_valid(enemy) or not enemy.active or enemy.hp <= 0 or not enemy.is_visible_in_tree(): continue
		var at: Vector3 = enemy.global_position
		var key: = "threat:%s:%d" % ["raid" if enemy.raid_member else "pack", enemy.spawn_id]
		if (discover or seen_dynamic.has(key)) and _known(at + Vector3.UP * 0.45, here, enemy):
			visible_dynamic[key] = true
			_put(key, "Wolf", "Danger", at, "Danger")
	for id: String in world.drops:
		var drop = world.drops[id].mesh
		var key: = "drop:" + id
		if is_instance_valid(drop) and (discover or seen_dynamic.has(key)) and _known(drop.global_position, here, drop):
			visible_dynamic[key] = true
			var kind: String = world.drops[id].kind
			_put(key, world.inventory.TITLES.get(kind, kind) + " cargo", "Cargo", drop.global_position)
	seen_dynamic = visible_dynamic
	var known: Variant = markers.get(selected)
	if not selected.is_empty() and known == null:
		selected = ""
	if waypoint.is_empty(): return
	var mark: Variant = markers.get(waypoint)
	if mark == null:
		waypoint = ""
		guide.clear()
		notice("Destination no longer available")
		return
	guide = _guide(here, mark)
	if guide.get("arrived", false):
		notice("Arrived at " + mark.name)
		waypoint = ""
		guide.clear()

func notice(message: String) -> void :
	arrival = message
	notice_left = 4.0

func advance_notice(dt: float) -> void :
	if arrival.is_empty(): return
	notice_left = maxf(0.0, notice_left - dt)
	if is_zero_approx(notice_left): arrival = ""

func heading() -> Vector2:
	var direction: Vector3 = world.actor.global_basis.z if not world.snow_truck.mounted else - world.snow_truck.body.global_basis.z
	return flat(direction).normalized()

func _safe_segment(a: Vector3, b: Vector3) -> bool:
	var radius: float = world.layout.actor_radius
	if not world.field_env.travel_clear(a, b, radius): return false
	if world.lakeshore:
		var allowed: Vector3 = world.lakeshore.constrain_motion(a, b, radius)
		if not allowed.is_equal_approx(b): return false
	return true

func _inside(a: Vector3, b: Vector3) -> Vector3:
	var aisles = _aisles()
	var next: Vector3 = aisles.waypoint(a, b) if aisles else world.camp_layout.next_waypoint(a, b, float(world.layout.actor_radius))
	return next if _safe_segment(a, next) else a

func _outside(a: Vector3, b: Vector3) -> PackedVector2Array:
	exterior.configure(world, float(world.layout.actor_radius))
	var path: = exterior.route(flat(a), flat(b))
	if not path.is_empty() and not _safe_segment(a, ground(path[0])): path.clear()
	return path

func _path(from: Vector3, to: Vector3) -> Dictionary:
	var in_camp: bool = world.field_env.is_inside_camp(from)
	var to_camp: bool = world.field_env.is_inside_camp(to)
	if in_camp and to_camp:
		var next: = _inside(from, to)
		return {} if next.is_equal_approx(from) else {"aim": next, "distance": from.distance_to(next) + next.distance_to(to)}
	if not in_camp and not to_camp:
		var path: = _outside(from, to)
		if path.is_empty(): return {}
		var distance: = flat(from).distance_to(path[0])
		for i in range(1, path.size()): distance += path[i - 1].distance_to(path[i])
		return {"aim": ground(path[0]), "distance": distance}
	var best: = {}
	for i in world.gates.size():
		var gate = world.gates[i]
		if not gate.active and not gate.breached: continue
		var at: Vector3 = gate.global_position
		var direction := _gate_outward(gate)
		var inside: = at - direction * 1.15
		var outside: = at + direction * 1.3
		var outside_route: = _outside(outside, to) if in_camp else _outside(from, outside)
		if outside_route.is_empty(): continue
		var inside_step: = _inside(from, inside) if in_camp else _inside(inside, to)
		if inside_step.is_equal_approx(from if in_camp else inside) and from.distance_to(inside) > 0.4: continue
		var first: = inside_step if in_camp else ground(outside_route[0])
		var staging: = inside if in_camp else outside
		var across: = outside if in_camp else inside
		var near: = from.distance_to(staging) < 0.85
		var gate_name := _gate_name(gate)
		if near and _safe_segment(from, across): first = across
		var length: = from.distance_to(staging) + staging.distance_to(across) + across.distance_to(to)
		if best.is_empty() or length < best.distance:
			best = {"aim": first, "distance": length, "via": gate_name, "waiting": near and first != across}
	return best

func _guide(from: Vector3, mark: Dictionary) -> Dictionary:
	if mark.status in ["Locked", "Depleted", "Down", "Danger", "Approach blocked"]:
		return {"reason": mark.status}
	var to: Vector3 = mark.goal
	var reached_service: bool = waypoint != "counter" or world.counter.at_service(from)
	if reached_service and from.distance_to(to) < 1.4 and _safe_segment(from, to):
		var inside: bool = world.field_env.is_inside_camp(from) and world.field_env.is_inside_camp(to)
		if not inside or _inside(from, to).distance_to(to) < 0.13:
			return {"arrived": true}
	if world.snow_truck.mounted:
		if waypoint == "garage" and garage.update(world, flat(from), true):
			return {"name": mark.name, "aim": ground(garage.direction_target), "distance": garage.distance}
		return {"reason": "Exit the truck to follow this waypoint"}
	var result: = _path(from, to)
	if result.is_empty(): return {"reason": "No open route"}
	result.name = mark.name
	return result

func save_state() -> Dictionary:
	var sightings: = {}
	for key: String in resources:
		var row: Array = resources[key]
		sightings[key] = [row[0], row[1], row[2].x, row[2].y]
	return {"world": WORLD_ID, "selection": selected, "filter": category, "waypoint": waypoint, "resources": sightings}

func restore(state: Variant) -> void :
	if not state is Dictionary or state.get("world") != WORLD_ID: return
	var saved_filter: Variant = state.get("filter")
	if saved_filter in CATEGORIES: category = saved_filter
	var selection: Variant = state.get("selection")
	if selection is String and selection.length() < 140: selected = selection
	var target: Variant = state.get("waypoint")
	if target is String and target.length() < 140: waypoint = target
	var saved_resources: Variant = state.get("resources")
	if not saved_resources is Dictionary or saved_resources.size() > 1024: return
	for key in saved_resources:
		var row: Variant = saved_resources[key]
		if key is String and key.length() < 60 and row is Array and row.size() == 4 and row[0] is String and row[0].length() < 140 and row[1] in world.inventory.KINDS and (row[2] is float or row[2] is int) and (row[3] is float or row[3] is int):
			var at: = Vector2(row[2], row[3])
			if at.is_finite() and absf(at.x) <= 512.0 and absf(at.y) <= 512.0:
				resources[key] = [row[0], row[1], at]
