extends "res://tests/qa_t11_paid_compact_visual.gd"
## Pins both starter scene and reinforced art inputs; no availability or buy route.
const GROUP = preload("res://tests/t11_combined_reinforced_group_camera.gd")
const REINFORCED_SHA := "3321c9829bd4b4acf1425b36abdc3415295136c6a497c3bcb0a4125ff44620d8"
const FIXTURE_SHA := "dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e"
const GAME_SITE := Vector3(-3.5,0.,2.5)
const APPROACH := Vector2(-1.260,3.829057)
var parts: Array[MeshInstance3D] = []
var geometry := {}
var inspection := {}
var envelope := Rect2()
var stage_profile: String
var draw_raster := Vector2i(2184,1968)
var starter_footprint := Rect2()
var selected_site := Vector2(GAME_SITE.x,GAME_SITE.z)
var selected_stand := APPROACH
var search_attempts := []
var chosen_placement: Dictionary = {} 
var selected_kind := "original"
var force_original := false

func imported_scene(path: String, sha: String) -> Node3D:
	var gltf := GLTFDocument.new()
	var parsed := GLTFState.new()
	if FileAccess.get_sha256(path) != sha or gltf.append_from_file(path,parsed) != OK:
		return null
	return gltf.generate_scene(parsed) as Node3D

func all_bounds(imported: Node3D) -> AABB:
	var merged := AABB()
	var first := true
	for item in imported.find_children("*","MeshInstance3D",true,false):
		var part: MeshInstance3D = item
		var local := imported.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		merged = local if first else merged.merge(local)
		first = false
	return merged

func mesh_screen(mesh: MeshInstance3D) -> Rect2:
	if parts.is_empty():
		return super(mesh)
	var camera: Camera3D = field.camera
	var basis := camera.global_basis
	var raw: Rect2 = combined._mesh_projection(basis)
	var zero := camera.unproject_position(Vector3.ZERO)
	var per_unit := Vector2((camera.unproject_position(basis.x)-zero).x,(camera.unproject_position(-basis.y)-zero).y)
	return Rect2(zero+raw.position*per_unit,raw.size*per_unit)

func screen_oracle() -> Rect2:
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for part in parts:
		for i in part.mesh.get_surface_count():
			var vertices: PackedVector3Array = part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for vertex in vertices:
				var px: Vector2 = field.camera.unproject_position(part.global_transform*vertex)
				lo = lo.min(px)
				hi = hi.max(px)
	return Rect2(lo,hi-lo)

func _suppress_objective(_old: Control) -> void:
	# Preserve native visibility and let the actual compact Objective controller hide/reveal.
	pass

func install_cue() -> void:
	tight_card = true
	super()
	combined.detach()
	combined.local_panels = Callable()
	combined = GROUP.new()
	combined.observed_nodes = parts
	combined.card = cue
	combined.local_panels = visible_hud_rects
	combined.probe_card_size = Vector2(168.,126.)
	combined.attach(field,authored,APPROACH)
	field.field_camera = combined
	cue_title.text = "REINFORCED\nSHELTER"
	cue_text.text = "Placement\nreview"
	cue.accessibility_name = "Reinforced shelter placement review."
	cue.accessibility_description = "No purchase is available in this rehearsal."

func status_card_size() -> Vector2:
	return Vector2(168.,126.)

func visible_hud_rects() -> Array[Rect2]:
	var boxes := super()
	var hud = field.opening_hud
	for panel: Control in [hud.objective,hud.prompt,hud.payment_track]:
		if panel.is_visible_in_tree() and panel.get_global_rect().has_area():
			boxes.append(panel.get_global_rect().grow(7.))
	return boxes

func tread_scan(imported: Node3D, additions: MeshInstance3D) -> Dictionary:
	# Model-space witness from independently reviewed artist scan. Coordinates
	# were reprojected from Blender (x,y,z) to Godot (x,z,-y) before testing.
	var door := AABB(Vector3(-.30,-.702,.70),Vector3(.60,.733,.34))
	var native := imported.global_transform.affine_inverse()*additions.global_transform
	var tested := 0
	var hits := 0
	for i in additions.mesh.get_surface_count():
		var a: Array = additions.mesh.surface_get_arrays(i)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var count := ids.size() if not ids.is_empty() else vs.size()
		for triangle in range(0,count,3):
			var p := native*vs[ids[triangle] if not ids.is_empty() else triangle]
			var q := native*vs[ids[triangle+1] if not ids.is_empty() else triangle+1]
			var r := native*vs[ids[triangle+2] if not ids.is_empty() else triangle+2]
			var lo := p.min(q).min(r)
			var hi := p.max(q).max(r)
			if lo.x < door.end.x and hi.x > door.position.x and lo.y < door.end.y and hi.y > door.position.y and lo.z < door.end.z and hi.z > door.position.z:
				hits += 1
			tested += 1
	return {"reinforcement_triangles":tested,"door_box":str(door),"conservative_triangle_bounds_crossing":hits}

func adjacent_report(shell: Rect2, site: Vector2, stand: Vector2) -> Dictionary:
	var floor: Rect2 = layout.bounds()
	var count := load_network_clearance(floor)
	var actual_rect := Rect2(site+shell.position,shell.size)
	var nearest := INF
	var overlaps := 0
	for r: Rect2 in rail_reserve:
		var gap := Vector2(maxf(r.position.x-actual_rect.end.x,actual_rect.position.x-r.end.x),maxf(r.position.y-actual_rect.end.y,actual_rect.position.y-r.end.y))
		nearest = minf(nearest,gap.max(Vector2.ZERO).length())
		if r.intersects(actual_rect): overlaps += 1
	var approach_gap := stand.distance_to(stand.clamp(actual_rect.position,actual_rect.end))
	var door := doorstep(site,shell)
	var front := Rect2(door-Vector2(.54,.54),Vector2(1.08,1.08))
	var clear_base: bool = field.settlement_loop.conveyors.network.pedestrian_clear(Vector3(door.x,0.,door.y+.25),Vector3(door.x,0.,door.y))
	var goal := routes(site,shell,layout.obstacles(),{"external_threshold":door,"external_view":stand})
	return {"routes":count,"broad_phase_body":str(actual_rect),"nearest_rail_reserved_gap":nearest,"rail_overlaps":overlaps,
		"floor_with_32cm_clearance":floor.encloses(actual_rect.grow(.32)),"floor":str(floor),"full_door_approach_floor_fit":floor.encloses(front),"door_approach":str(front),"south_floor_overrun":maxf(0.,front.end.y-floor.end.y),"stand_to_body_gap":approach_gap,
		"external_grid_route_found":not goal.is_empty(),"path_point_count":goal.get("external_threshold",0), "view_path_points":goal.get("external_view",0),
		"existing_network_local_external_segment_clear":clear_base,"external_threshold":str(door)}

func reserve_conflicts(site:Vector2,shell:Rect2) -> Array:
	var body := Rect2(site+shell.position,shell.size)
	var front := Rect2(doorstep(site,shell)-Vector2(.54,.54),Vector2(1.08,1.08))
	var reserve := {}
	var idx := 0
	for rect: Rect2 in layout._fixed_clearance():
		var names := ["south gate apron","east gate apron","native central access","snow garage"]
		reserve[names[idx] if idx<names.size() else "fixed reserve "+str(idx)] = rect
		idx += 1
	for id:String in layout.NAMES:
		var at: Vector2 = layout.center(id)
		reserve[id+" footprint"] = layout.footprint(id,at)
		var serv:Array[Rect2] = layout.service_areas(id,at)
		for j in serv.size(): reserve[id+" service "+str(j)] = serv[j]
	for r in rail_reserve.size(): reserve["rail reserve "+str(r)] = rail_reserve[r]
	var conflicts := []
	for name:String in reserve:
		var r:Rect2 = reserve[name]
		if body.grow(.33).intersects(r) or front.intersects(r):
			conflicts.append({"reserve":name,"bounds":str(r),"infringes_padded_body":body.grow(.33).intersects(r),"infringes_door_approach":front.intersects(r)})
	return conflicts

func goal_access(shell:Rect2,site:Vector2) -> Dictionary:
	var floor:Rect2 = layout.bounds()
	var goals := {"south_gate_inside":Vector2(0,floor.end.y-.85),"east_gate_inside":Vector2(floor.end.x-.85,0)}
	for id:String in field.offer_floors:
		if not field.inventory.offer_open(id): continue
		var pad:Vector2 = layout.xz(field.offer_floors[id].global_position)
		if floor.grow(-.5).has_point(pad): goals[id+"_plot"] = pad
	var net=field.settlement_loop.conveyors.network
	for key:String in net.aisles.services:
		var point:Vector3 = net.aisles.services[key]
		if point.is_finite(): goals["native_"+key] = Vector2(point.x,point.z)
	var misses := []
	var readback := {}
	for key:String in goals:
		var before := routes(Vector2.INF,shell,layout.obstacles(),{key:goals[key]})
		var after := routes(site,shell,layout.obstacles(),{key:goals[key]})
		if not before.is_empty() and after.is_empty(): misses.append(key)
		readback[key] = {"position":str(goals[key]),"before":before.get(key,0),"with_shell":after.get(key,0)}
	return {"reachable_goals":readback,"regressed_goals":misses}

func probe_fit(stand:Vector2, zoom:float) -> bool:
	combined._leave()
	combined.about_to_reenter = false
	combined.approach = stand
	combined.last = Vector2.INF
	selected_stand = stand
	field.actor.global_position = Vector3(stand.x,field.actor.global_position.y,stand.y)
	field.trial_camera.set_ratio(field.camera,zoom)
	for _i in 24: field.follow_camera(1./60.)
	if not combined.active or not combined.framed: return false
	var cue_clear := reflow_cue()
	var box := mesh_screen(authored)
	return cue_clear and field.opening_hud._safe_rect().encloses(box) and not cue.get_global_rect().intersects(box)

func find_candidate(shell:Rect2,area:Dictionary) -> bool:
	var origin := selected_site
	var slots:Array[Vector2] = []
	var floor: Rect2 = layout.bounds()
	# Reconstruct the exact prechecked half-metre points; no scaling change.
	for x in range(ceili(floor.position.x*2),floori(floor.end.x*2)+1):
		for z in range(ceili(floor.position.y*2),floori(floor.end.y*2)+1):
			var at := Vector2(x,z)*.5
			if str(at) in area.passing_locations: slots.append(at)
	slots.sort_custom(func(a,b):return origin.distance_squared_to(a)<origin.distance_squared_to(b))
	var radius := float(field.layout.actor_radius)
	for site in slots:
		selected_site = site
		shelter.global_position = Vector3(site.x,0.,site.y)
		var door := doorstep(site,shell)
		var body := Rect2(site + shell.position,shell.size)
		for lateral:float in [2.25,1.9,2.7,-2.25,-1.9,-2.7,1.25,0.]:
			for depth:float in [-.8,-.45,0.,.45,.8]:
				var stand := door + Vector2(lateral,depth)
				if not floor.grow(-radius-.10).has_point(stand) or body.grow(radius+.10).has_point(stand): continue
				var point := Vector3(stand.x,0.,stand.y)
				if not field.settlement_loop.conveyors.network.pedestrian_clear(point,point): continue
				var two := probe_fit(stand,2.)
				var one := probe_fit(stand,1.) if two else false
				search_attempts.append({"site":str(site),"stand":str(stand),"fit_2x":two,"fit_1x":one})
				if not two or not one: continue
				var found := adjacent_report(shell,site,stand)
				if not found.external_grid_route_found or not found.existing_network_local_external_segment_clear or not found.full_door_approach_floor_fit: continue
				chosen_placement = {"site":str(site),"stand":str(stand),"distance_from_original_anchor":origin.distance_to(site),"paid_audit":found,"paid_goals":goal_access(shell,site),"conflicts":reserve_conflicts(site,shell)}
				return true
	selected_site=origin
	return false

func name_for_check(zoom:float) -> String:
	return "%s-zoom-%.1f"%[selected_kind,zoom]

func read_frame(zoom:float, save:bool) -> void:
	field.actor.global_position = Vector3(selected_stand.x,field.actor.global_position.y,selected_stand.y)
	field.trial_camera.set_ratio(field.camera,zoom)
	for _i in 45: field.follow_camera(1./60.)
	var canvas := root.get_visible_rect()
	var hud = field.opening_hud
	var safe: Rect2 = canvas.intersection(hud._safe_rect())
	var box := mesh_screen(authored)
	var oracle := screen_oracle()
	var camera: Camera3D = field.camera
	var basis := camera.global_basis
	var span := CampCamera.view_span(camera.size,canvas.size)
	var head := float(field.layout.actor_height)*basis.y.y
	var actor: Vector2 = camera.unproject_position(field.actor.global_position)
	var player := Rect2(actor + Vector2(-.51,-head-.105)/span*canvas.size,Vector2(1.02,head+.205)/span*canvas.size)
	var cue_fits := reflow_cue()
	var printed := cue_title.get_global_rect()
	var explanation := cue_text.get_global_rect()
	verify(name_for_check(zoom)+" native-sized caption and review labels do not overlap",cue_fits and cue.get_global_rect().encloses(printed) and cue.get_global_rect().encloses(explanation) and not printed.intersects(explanation))
	var cue_overlap := cue_fits and (cue.get_global_rect().intersects(box) or cue.get_global_rect().intersects(player))
	var overlap := visible_hud_rects().any(func(r:Rect2):return r.intersects(box) or r.intersects(player))
	var error := maxf(box.position.distance_to(oracle.position),box.end.distance_to(oracle.end))
	var name := "%s-zoom-%.1f"%[selected_kind,zoom]
	var framed: bool = combined.active and combined.framed and safe.encloses(box) and safe.encloses(player) and not overlap and cue_fits and not cue_overlap
	verify(name+" exact two-mesh camera bounds agree with independent vertex unprojection",error<.025)
	inspection[name] = {"canvas":str(canvas),"window":str(root.size),"mesh":str(box),"player":str(player),"cue":str(cue.get_global_rect()),"native_objective":str(hud.objective_screen_bounds()),"mesh_in_safe_canvas":safe.encloses(box),"player_in_safe_canvas":safe.encloses(player),"cue_fits":cue_fits,"native_mask_overlap":overlap,"cue_overlap":cue_overlap,"framed":framed,"native_unproject_error_px":error,"rendered":false}
	if not save: return
	await process_frame
	await process_frame
	root.scaling_3d_scale = 364. / float(draw_raster.x)
	RenderingServer.force_draw()
	var img := root.get_texture().get_image()
	var output := stage_profile.path_join(name+".jpg")
	var original_ok := img != null and not img.is_empty() and img.get_size() == draw_raster
	if original_ok and draw_raster != Vector2i(1092,984):
		img.resize(1092,984,Image.INTERPOLATE_BILINEAR)
	var resized_ok := original_ok and img.get_size() == Vector2i(1092,984)
	var ok := resized_ok and not FileAccess.file_exists(output) and img.save_jpg(output,.91)==OK
	verify(name+" saves downsampled exact-HUD frame without replacing prior capture",ok)
	inspection[name]["draw_source_resolution"] = str(draw_raster)
	inspection[name]["hud_content_scale_size"] = str(root.content_scale_size)
	inspection[name]["hud_final_transform"] = str(root.get_final_transform())
	inspection[name]["hud_touch_rects_logical"] = visible_hud_rects().map(func(b:Rect2):return str(b))
	inspection[name]["scale3d"] = root.scaling_3d_scale
	inspection[name]["encoded_still_resolution"] = "(1092, 984)"
	inspection[name].rendered = ok

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var profile := Profile.new()
	var reinforced_path := ""
	var starter_path := ""
	var chosen := 0.
	for a:String in args:
		if a.begins_with("--t11-rf="): reinforced_path = a.trim_prefix("--t11-rf=")
		if a.begins_with("--t11-starter="): starter_path = a.trim_prefix("--t11-starter=")
		if a.begins_with("--t11-rf-zoom="): chosen = float(a.trim_prefix("--t11-rf-zoom="))
		if a=="--t11-rf-original": force_original=true
		if a=="--t11-rf-low-raster": draw_raster=Vector2i(1092,984)
	if not profile.configure(args) or FileAccess.get_sha256(profile._dir.path_join(FIELD_SAVE.PRIMARY)) != FIXTURE_SHA or (chosen != 0. and (DisplayServer.get_name() == "headless" or chosen not in [1.,2.])):
		push_error("Exact isolated synthetic fixture and valid capture switch required.")
		quit(2)
		return
	stage_profile = profile._dir
	if FileAccess.get_sha256(starter_path) != ASSET_SHA:
		push_error("Pinned starter GLB required for geometry registration.")
		quit(2)
		return
	# This box was independently measured in Godot from this exact pinned
	# starter. In the full software renderer avoid loading its decoded texture
	# resources just to re-derive a scale, before loading the reinforced mesh.
	var start_box := AABB(Vector3(-0.92109352350235,-0.865915417671204,-0.927491009235382),
		Vector3(1.84913742542267,1.73772335052490,1.87774372100830))
	if DisplayServer.get_name()=="headless":
		var starter := imported_scene(starter_path,ASSET_SHA)
		if starter==null:
			quit(2)
			return
		root.add_child(starter)
		var oracle := all_bounds(starter)
		root.remove_child(starter)
		starter.free()
		if not oracle.is_equal_approx(start_box):
			push_error("Starter geometry oracle changed: "+str(oracle))
			quit(2)
			return
		start_box = oracle
	var upgrade := imported_scene(reinforced_path,REINFORCED_SHA)
	if upgrade==null:
		push_error("Pinned reinforced GLB required.")
		quit(2)
		return
	root.size = draw_raster
	RenderingServer.directional_shadow_atlas_set_size(1024,true)
	field = Scene.instantiate()
	root.add_child(field)
	current_scene = field
	layout = field.camp_layout
	for _i in 10: await physics_frame
	field.set_physics_process(false)
	field.access.values.large_ui = true
	field._apply_hud_scale()
	shelter = Node3D.new()
	shelter.name = "QAReinforcedPlacement"
	field.add_child(shelter)
	shelter.add_child(upgrade)
	var upgraded_box := all_bounds(upgrade)
	var model_scale := PREVIEW_HEIGHT / start_box.size.y
	var registration := Vector3(start_box.get_center().x,start_box.position.y,start_box.get_center().z)
	starter_footprint = Rect2(Vector2(start_box.position.x-registration.x,start_box.position.z-registration.z)*model_scale,Vector2(start_box.size.x,start_box.size.z)*model_scale)
	upgrade.scale = Vector3.ONE*model_scale
	upgrade.position = -registration * model_scale
	shelter.global_position = GAME_SITE
	var added:MeshInstance3D
	var most := 0
	for item in upgrade.find_children("*","MeshInstance3D",true,false):
		var part:MeshInstance3D = item
		parts.append(part)
		var count := 0
		for s in part.mesh.get_surface_count(): count += part.mesh.surface_get_array_len(s)
		if count > most:
			most = count
			authored = part
	if parts.size()!=2 or authored==null:
		push_error("Renderer imported something other than the exact two-node asset.")
		quit(3)
		return
	for node in parts:
		if node != authored: added = node
	var upgraded_local := (upgraded_box.position-registration)*model_scale
	var adjusted_size := upgraded_box.size*model_scale
	envelope = Rect2(Vector2(upgraded_local.x,upgraded_local.z),Vector2(adjusted_size.x,adjusted_size.z))
	var native_before: Dictionary = field.inventory.snapshot()
	var inspect := adjacent_report(envelope,selected_site,selected_stand)
	var area:Dictionary = choose(envelope)
	geometry = {"fixed_starter_scale":model_scale,"starter_local":str(start_box),"reinforced_local":str(upgraded_box),"scaled_footprint":str(envelope),
		"ground_delta":upgraded_local.y,"same_site":str(GAME_SITE),"door":tread_scan(upgrade,added),"paid_neighbor_audit":inspect,
		"passes_conservative_site_gate":str(Vector2(GAME_SITE.x,GAME_SITE.z)) in area.passing_locations,"alternate_location_count":area.passing,"original_conflicts":reserve_conflicts(selected_site,envelope),"original_paid_goals":goal_access(envelope,selected_site),"candidate_site_strings":area.passing_locations}
	verify("grounded without shrinking the reinforced footprint",absf(upgraded_local.y)<.06 and adjusted_size.x>=start_box.size.x*model_scale and adjusted_size.z>=start_box.size.z*model_scale)
	verify("readback confirms real cold paid conveyor network",inspect.routes==8 and area.observed_paid_conveyor_routes==8)
	verify("reinforcement triangles leave the closed-leaf external tread witness untouched",geometry.door.reinforcement_triangles>1000 and geometry.door.conservative_triangle_bounds_crossing==0)
	# Native actor location is temporarily moved for viewing. This is not touch traversal.
	install_cue()
	if chosen==0. or force_original:
		await read_frame(1.,chosen==1. and force_original)
		await read_frame(2.,chosen==2. and force_original)
	if not force_original:
		var found := find_candidate(envelope,area)
		if found:
			selected_kind = "candidate"
			if chosen==0.:
				await read_frame(1.,false)
				await read_frame(2.,false)
				verify("alternative independently retains both zooms and real native masks",inspection["candidate-zoom-1.0"].framed and inspection["candidate-zoom-2.0"].framed)
			else:
				await read_frame(chosen,true)
				verify("target zoom independently retains real native HUD masks",inspection["candidate-zoom-%.1f"%chosen].framed)
		elif chosen != 0.:
			verify("graphical case requires a verified shared placement",false)
	verify("native world and exact synthetic journal remain unchanged",native_before==field.inventory.snapshot() and FileAccess.get_sha256(stage_profile.path_join(FIELD_SAVE.PRIMARY))==FIXTURE_SHA)
	print("T11_REINFORCED_GAME_READBACK "+JSON.stringify({"asset_sha":REINFORCED_SHA,"starter_sha":ASSET_SHA,"profile_sha":FIXTURE_SHA,"geometry":geometry,"proposed_placement":chosen_placement,"search_attempts":search_attempts,"views":inspection,"checks":checks,"scope":"unpriced closed-leaf QA only, no shelter collision binding, doorway traversal, purchase, device or gameplay release proof"}))
	await Session.drain_field_audio(self,field)
	root.size_changed.disconnect(reflow_cue)
	field.field_camera = original_camera
	combined.detach()
	combined.local_panels = Callable()
	combined = null
	field.queue_free()
	await process_frame
	quit(1 if checks.values().has(false) else 0)
