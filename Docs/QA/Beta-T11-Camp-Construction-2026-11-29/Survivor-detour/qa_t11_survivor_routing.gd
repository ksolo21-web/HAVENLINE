extends "res://tests/qa_t11_reinforced_door_view.gd"
## QA-only closed shell: demonstrates collision feasibility, not an entering door.
var measured := {}

func sweep(start: Vector2, finish: Vector2) -> Dictionary:
	var act: CharacterBody3D = field.actor
	var t := act.global_transform
	t.origin = Vector3(start.x, act.global_position.y, start.y)
	var d := finish - start
	var collision := KinematicCollision3D.new()
	var hit := act.test_move(t, Vector3(d.x, 0., d.y), collision, act.safe_margin)
	if not hit: return {"hit": false}
	var collider := collision.get_collider()
	return {"hit": true, "collider": str(collider.name) if collider is Node else str(collider), "travel": collision.get_travel().length()}

func read_frame(zoom:float,save:bool) -> void:
	await super(zoom,save)
	if selected_kind != "candidate" or zoom != 1.: return
	var site := selected_site
	var outcomes := [
		["closed_leaf_center", site + Vector2(0.,2.02), site + Vector2(0.,.55), true],
		["closed_leaf_left", site + Vector2(-.36,2.02), site + Vector2(-.36,.55), true],
		["closed_leaf_right", site + Vector2(.36,2.02), site + Vector2(.36,.55), true],
		["front_tread_approach", site + Vector2(0.,2.15), site + Vector2(0.,1.91), false],
		["lateral_tread_bypass", site + Vector2(-1.30,2.21), site + Vector2(.55,2.21), false],
	]
	var hull := StaticBody3D.new()
	hull.name = "QAClosedShelterHull"
	hull.collision_layer = 1
	hull.collision_mask = 0
	# Rectangular building shell only; keep the exterior stone tread outside.
	var volume := BoxShape3D.new()
	volume.size = Vector3(2.78, 1.7, 2.54)
	var collider := CollisionShape3D.new()
	collider.shape = volume
	hull.add_child(collider)
	field.add_child(hull)
	hull.global_position = Vector3(site.x,.85,site.y)
	hull.collision_layer = 0
	for i in 4: await physics_frame
	for row: Array in outcomes:
		measured[row[0]] = {"without_hull": sweep(row[1],row[2]), "expected_blocked": row[3]}
	hull.collision_layer = 1
	for i in 4: await physics_frame
	for row: Array in outcomes:
		var hit := sweep(row[1], row[2])
		measured[row[0]]["with_hull"] = hit
		var base: Dictionary = measured[row[0]].without_hull
		verify("closed-shell %s clear in art-only fixture"%row[0], not base.hit)
		verify("closed-shell %s exact physical result"%row[0], (hit.hit and hit.get("collider") == hull.name and hit.travel > .05) if row[3] else not hit.hit)
	await route_probe(site,hull)
	hull.queue_free()
	for i in 4: await physics_frame
	var released := sweep(outcomes[0][1],outcomes[0][2])
	verify("closed-shell preview removal restores clear route",not released.hit)
	print("T11_CLOSED_SHELL_PHYSICS "+JSON.stringify({"sweeps":measured,"removed":released,"hull_m":str(volume.size),"actor_mask":field.actor.collision_mask,"site_xz":str(site)}))

# Rebuild a separate native aisle graph; do not replace the active network or
# mutate its service map, roads, visuals or player/worker runtime.
class ShelterAisles extends "res://field_conveyor_aisles.gd":
	var shell := Rect2()
	func _paint_solid_shapes(segments:Array[Array]) -> void:
		buildings.append(shell)
		super(segments)

func flat3(p:Vector2) -> Vector3:
	return Vector3(p.x,0.,p.y)

func route_probe(site:Vector2,hull:StaticBody3D) -> void:
	var net = field.settlement_loop.conveyors.network
	var stock = net.aisles
	var route_ids: Array = net.routes.keys().duplicate()
	var prior_services: Dictionary = stock.services.duplicate()
	var prior_occupancy: int = stock.public_cells.size()
	var before: Vector2 = site+Vector2(0.,2.02)
	var inside: Vector2 = site+Vector2(0.,.55)
	var prototype := ShelterAisles.new()
	prototype.shell=Rect2(site-Vector2(1.39,1.27),Vector2(2.78,2.54))
	prototype.install(field,net.routes,net.gauge)
	var baseline_forward: bool = stock.line_clear(before,inside,.31,true)
	var world_forward: bool = field.field_env.travel_clear(flat3(before),flat3(inside),.31)
	var prototype_forward := prototype.line_clear(before,inside,.31,true)
	verify("hull alone leaves old survivor heading unblocked in both live logical guards",baseline_forward and world_forward and sweep(before,inside).get("collider")==str(hull.name))
	verify("prototype logical graph refuses the known crossing both directions",not prototype_forward and not prototype.line_clear(inside,before,.31,true))
	var marked := prototype._key(inside)
	verify("same solid footprint is painted into the route grid and not public floor",prototype.grid.region.has_point(marked) and prototype.grid.is_point_solid(marked) and not prototype.public_cells.has(marked))
	var samples := []
	for offset:float in [1.78,1.88,1.98,2.08,2.18,2.28,2.38,2.48,2.58]:
		var a := site+Vector2(-1.30,offset)
		var b := site+Vector2(.55,offset)
		var raw:=sweep(a,b)
		var backwards:=sweep(b,a)
		var logical:=prototype.line_clear(a,b,.31,true) and prototype.line_clear(b,a,.31,true)
		var perimeter: bool = field.field_env.travel_clear(flat3(a),flat3(b),.31) and field.field_env.travel_clear(flat3(b),flat3(a),.31)
		samples.append({"offset":offset,"z":a.y,"clear":not raw.hit and not backwards.hit and logical and perimeter,"physics_forward":raw,"physics_backward":backwards,"logical":logical,"perimeter":perimeter})
	var clear_run:=0
	var best_run:=0
	for row in samples:
		clear_run=clear_run+1 if row.clear else 0
		best_run=maxi(best_run,clear_run)
	verify("at least three adjacent lateral samples clear both physical and logical guards",best_run>=3)
	var lost_by_mark := 0
	var lost_by_access := 0
	for id:Vector2i in stock.public_cells:
		if prototype.public_cells.has(id): continue
		if prototype.grid.is_point_solid(id): lost_by_mark += 1
		else: lost_by_access += 1
	var new_public := 0
	for id:Vector2i in prototype.public_cells:
		if not stock.public_cells.has(id): new_public += 1
	verify("public cell delta is fully partitioned and gains no cells",new_public==0 and lost_by_mark+lost_by_access==prior_occupancy-prototype.public_cells.size())
	var service_checks := {}
	for key:String in prior_services:
		var p:Vector3=prototype.services.get(key,Vector3.INF)
		var old:Vector3=prior_services[key]
		var public_cell := prototype._key(Vector2(p.x,p.z)) if p.is_finite() else Vector2i(-999,-999)
		service_checks[key]={"old":str(old),"candidate":str(p),"same":p.is_equal_approx(old),"public":prototype.public_cells.has(public_cell)}
	verify("physical shell candidate retained all six unchanged public service targets",prior_services.size()==6 and service_checks.values().all(func(v:Dictionary):return v.same and v.public))
	verify("the actual eight routes and live aisle object were never replaced",net.routes.keys()==route_ids and route_ids.size()==8 and net.aisles==stock and stock.services==prior_services and stock.public_cells.size()==prior_occupancy)
	await worker_pair(site,net,stock,prototype)
	print("T11_SHELTER_ROUTING "+JSON.stringify({"prototype_shell":str(prototype.shell),"native_aisles_originally_allow_direct":baseline_forward,"native_perimeter_originally_allows_direct":world_forward,"prototype_allows_direct":prototype_forward,"solid_public_delta":prior_occupancy-prototype.public_cells.size(),"prior_public_cells":prior_occupancy,"prototype_public_cells":prototype.public_cells.size(),"new_public":new_public,"removed_as_solid":lost_by_mark,"removed_as_disconnected":lost_by_access,"service_checks":service_checks,"clear_samples":samples,"best_adjacent_count":best_run,"native_route_ids":route_ids}))

func walk_with_worker(worker, start:Vector3, finish:Vector3, carrying:bool, obstacle:Rect2) -> Dictionary:
	var actor:Node3D = worker.actor
	actor.global_position=start
	var bearing:=start.direction_to(finish)
	actor.rotation.y=atan2(bearing.x,bearing.z)
	worker.travel_speed=0.
	var reached:=false
	var nearest:=INF
	var traveled:=0.
	var count:=0
	var recorded: Array[String] = []
	for i in 720:
		var prior:=actor.global_position
		var done:bool=worker._walk(finish,1./60.,carrying)
		var after:=actor.global_position
		traveled+=prior.distance_to(after)
		var p:=Vector2(after.x,after.z)
		var margin:float=p.distance_to(p.clamp(obstacle.position,obstacle.end))
		nearest=minf(nearest,margin)
		if obstacle.has_point(p):count+=1
		if i%60==0 or done:recorded.append(str(after))
		if done:
			reached=true
			break
	return {"start":str(start),"goal":str(finish),"final":str(actor.global_position),"remaining":actor.global_position.distance_to(finish),"reached":reached,"minimum_shell_margin_m":nearest,"inside_shell_steps":count,"traveled_m":traveled,"samples":recorded,"carrying_motion":carrying}

func worker_pair(site:Vector2,net,stock,prototype:ShelterAisles) -> void:
	var worker=field.survivor
	var actor:Node3D=worker.actor
	var original:=actor.global_transform
	var speed:float=worker.travel_speed
	var start:=flat3(site+Vector2(-1.82,0.))
	var end:=flat3(site+Vector2(1.83,0.))
	var old:=walk_with_worker(worker,start,end,false,prototype.shell)
	net.aisles=prototype
	var outward:=walk_with_worker(worker,start,end,false,prototype.shell)
	var homeward:=walk_with_worker(worker,end,start,true,prototype.shell)
	var kept_graph:bool=net.aisles==prototype
	net.aisles=stock
	actor.global_transform=original
	worker.travel_speed=speed
	await physics_frame
	verify("the actual unregistered worker motor can cut through the closed shelter",old.reached and old.inside_shell_steps>0)
	verify("native empty worker reached its goal without crossing the registered shell",outward.reached and outward.inside_shell_steps==0 and outward.minimum_shell_margin_m>=.30)
	verify("native worker using its laden motion also reached its goal outside the shell",homeward.reached and homeward.inside_shell_steps==0 and homeward.minimum_shell_margin_m>=.30)
	verify("temporary graph was actually used and original graph and actor position restored",kept_graph and net.aisles==stock and actor.global_transform.is_equal_approx(original))
	print("T11_ACTUAL_SURVIVOR_WALK "+JSON.stringify({"unregistered":old,"candidate_empty":outward,"candidate_laden":homeward,"scope":"native worker controller, fixed QA start and destination, not an autonomous task or a real cargo transaction"}))
