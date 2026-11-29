extends "res://tests/qa_t11_reinforced_ingame_readback.gd"
## Same exact source + scale. A new common placement would be decided before
## initial purchase; this test does not move any paid shelter.

func yaw_box(shell:Rect2,rad:float) -> Rect2:
	var start := shell.position.rotated(-rad)
	var box := Rect2(start,Vector2.ZERO)
	for corner:Vector2 in [Vector2(shell.position.x,shell.end.y),Vector2(shell.end.x,shell.position.y),shell.end]:
		box = box.expand(corner.rotated(-rad))
	return box

func shallow_audit(site:Vector2,base_shell:Rect2,yaw:float) -> Dictionary:
	var floor:Rect2 = layout.bounds()
	var r := yaw_box(base_shell,yaw)
	var body := Rect2(site+r.position,r.size)
	var door := site + Vector2(0.,base_shell.end.y+.74).rotated(-yaw)
	var approach := Rect2(door-Vector2(.54,.54),Vector2(1.08,1.08))
	var reserve:Array[Rect2] = layout._fixed_clearance()
	reserve.append_array(rail_reserve)
	for id:String in layout.NAMES:
		var point:Vector2=layout.center(id)
		reserve.append(layout.footprint(id,point))
		reserve.append_array(layout.service_areas(id,point))
	for id:String in field.offer_floors:
		if not field.inventory.offer_open(id):continue
		var marker:Node3D = field.offer_floors[id]
		var p:Vector2 = layout.xz(marker.global_position)
		if floor.grow(-.5).has_point(p):reserve.append(layout._plot_rect(marker,p))
	var blocked := reserve.any(func(rect:Rect2):return body.grow(.33).intersects(rect) or approach.intersects(rect))
	var gate := floor.encloses(body.grow(.32)) and floor.encloses(approach) and not blocked
	return {"body":body,"geometry":r,"door":door,"door_pad":approach,
		"door_margin":minf(minf(approach.position.x-floor.position.x,approach.position.y-floor.position.y),minf(floor.end.x-approach.end.x,floor.end.y-approach.end.y)),
		"direct_reserve_overlap":blocked,"valid":gate}

func find_candidate(shell:Rect2,_area:Dictionary) -> bool:
	var origin := selected_site
	var radius := float(field.layout.actor_radius)
	var floor: Rect2 = layout.bounds()
	var trial: Array[Dictionary] = []
	var margin_required := .10
	for angle:float in [0.,90.,-90.,180.]: trial.append({"offset":Vector2.ZERO,"yaw":angle})
	# Search plain same-facing offsets in increasing distance before requiring
	# a drastic relocation or relying on more than 1 cm boundary tolerance.
	for shift:float in [.05,.075,.085,.09,.1,.125,.15,.17,.175,.18,.2,.25,.35,.50]:
		for offset:Vector2 in [Vector2(0.,-shift),Vector2(-shift,0.),Vector2(shift,0.),Vector2(0.,shift)]:
			trial.append({"offset":offset,"yaw":0.})
	for entry:Dictionary in trial:
		var site := origin + Vector2(entry.offset)
		var yaw := deg_to_rad(float(entry.yaw))
		var starter := shallow_audit(site,starter_footprint,yaw)
		var reinforced := shallow_audit(site,shell,yaw)
		var camera_view: Vector3 = field.camera.global_basis.z
		var outward_xz := Vector2(0.,1.).rotated(-yaw)
		var door_facing_camera := outward_xz.dot(Vector2(camera_view.x,camera_view.z))
		var row := {"front_visible_hint":door_facing_camera>.15,"door_camera_dot":door_facing_camera,"offset":str(entry.offset),"yaw":entry.yaw,"site":str(site),"starter_valid":starter.valid,"reinforced_valid":reinforced.valid,"starter_door_margin_m":starter.door_margin,"reinforced_door_margin_m":reinforced.door_margin,"reinforced_direct_reserve_overlap":reinforced.direct_reserve_overlap,"camera_points":[]}
		search_attempts.append(row)
		if door_facing_camera<=.15 or not starter.valid or not reinforced.valid or minf(starter.door_margin,reinforced.door_margin)<margin_required: continue
		selected_site = site
		shelter.global_position = Vector3(site.x,0.,site.y)
		shelter.rotation.y = yaw
		var door:Vector2 = reinforced.door
		var starter_access := goal_access(starter.geometry,site)
		var upgraded_access := goal_access(reinforced.geometry,site)
		if not starter_access.regressed_goals.is_empty() or not upgraded_access.regressed_goals.is_empty(): continue
		var start_door_route := routes(site,starter.geometry,layout.obstacles(),{"external":starter.door})
		var door_route := routes(site,reinforced.geometry,layout.obstacles(),{"external":door})
		var door_from := door + Vector2(0.,.25).rotated(-yaw)
		var network_segment:bool = field.settlement_loop.conveyors.network.pedestrian_clear(Vector3(door_from.x,0.,door_from.y),Vector3(door.x,0.,door.y))
		if start_door_route.is_empty() or door_route.is_empty() or not network_segment: continue
		var body:Rect2 = reinforced.body
		for lateral:float in [0.,.5,-.5,1.,-1.,-1.05,-1.1,-1.15,-1.2,-1.25,-1.30,-1.35,-1.40,-1.45,-1.50,-1.55,1.6,-1.6,2.25,-2.25,2.55,-2.55,2.8,-2.8,3.05,-3.05]:
			for outward:float in [0.,.25,-.22,-.24,-.26,-.28,-.30,-.32,.42,-.42,-.60,-.80,-1.0,-1.20]:
				var stand := door + Vector2(lateral,outward).rotated(-yaw)
				if not floor.grow(-radius-.50).has_point(stand) or body.grow(radius+.10).has_point(stand):continue
				var stand_3d := Vector3(stand.x,0.,stand.y)
				if not field.settlement_loop.conveyors.network.pedestrian_clear(stand_3d,stand_3d) or not field.field_env.travel_clear(stand_3d,stand_3d,radius+.16):continue
				var path := routes(site,reinforced.geometry,layout.obstacles(),{"stand":stand})
				if path.is_empty():continue
				var two := probe_fit(stand,2.)
				var one := probe_fit(stand,1.) if two else false
				row.camera_points.append({"stand":str(stand),"fit_1x":one,"fit_2x":two})
				if not one or not two:continue
				chosen_placement = {"site":str(site),"yaw":entry.yaw,"stand":str(stand),"candidate_offset":str(entry.offset),"distance_from_original_anchor":origin.distance_to(site),"same_site_both_tiers":true,"minimum_tread_margin_met_m":margin_required,
					"starter_door_margin_m":starter.door_margin,"reinforced_door_margin_m":reinforced.door_margin,"starter_door_pad":str(starter.door_pad),"reinforced_door_pad":str(reinforced.door_pad),
					"starter_goal_access":starter_access,"reinforced_goal_access":upgraded_access,"starter_body":str(starter.body),"reinforced_body":str(reinforced.body),
					"external_door_points":door_route.get("external",0),"external_stand_points":path.get("stand",0),
					"native_padded_perimeter_clearance":true,"standing_floor_edge_margin_m":minf(minf(stand.x-floor.position.x,stand.y-floor.position.y),minf(floor.end.x-stand.x,floor.end.y-stand.y)),"closed_entry_geometry_only":true,"door_camera_dot":door_facing_camera}
				return true
	selected_site = origin
	return false
