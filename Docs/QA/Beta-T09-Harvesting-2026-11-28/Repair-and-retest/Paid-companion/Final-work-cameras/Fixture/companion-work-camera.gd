extends "res://tests/qa_worker_jobs.gd"
## Exercise the normal paid worker, its independent tools and the persistent
## appearance preference through actual travel and repeated harvest receipts.
const HERE := "res://tests/qa_t06_companion.gd"
const Companion := preload("res://field_companion_motion.gd")
const Motion := preload("res://field_character_motion.gd")
const C1 := "res://assets/characters/Character1Fresh.glb"

var movie_camera := Camera3D.new()
var movie_rows := {"chop":[],"mine":[]}
var movie_done := {"chop":false,"mine":false}
var movie_last := {"chop":-1.,"mine":-1.}
var movie_count := {"chop":0,"mine":0}
var movie_dir:=OS.get_environment("HLC_COMPANION_OUTPUT")
const DETAIL_LAYER := 1 << 19
var hidden_hud: Array = []
var review_floor := MeshInstance3D.new()
var review_key := DirectionalLight3D.new()
var mesh_faces := {}
var site_events := {}
var observer_route := {}
var observed_projections := {}
var mesh_nodes: Array = []
var raw_contacts := {}
func vec(p:Vector3)->Array: return [p.x,p.y,p.z]
func xy(p:Vector2)->Array: return [p.x,p.y]
func camera_rays(cam:Camera3D, end:Vector3, omit:Node)->Dictionary:
	var screen:=cam.unproject_position(end)
	var eye:=cam.project_ray_origin(screen)
	var layers: Array = []
	for candidate in mesh_nodes:
		var part:MeshInstance3D=candidate
		if not is_instance_valid(part) or not part.mesh or not part.is_visible_in_tree() or (part.layers & cam.cull_mask)==0 or omit.is_ancestor_of(part): continue
		# Skinned meshes use a rest-space AABB; omit the player and onlookers.
		if part.skin != null: continue
		var a:=part.to_local(eye)
		var b:=part.to_local(end)
		if part.get_aabb().intersects_segment(a,b)==null:continue
		if not mesh_faces.has(part.mesh): mesh_faces[part.mesh]=part.mesh.generate_triangle_mesh()
		var tri:TriangleMesh=mesh_faces[part.mesh]
		if not tri:continue
		var h:=tri.intersect_segment(a,b)
		if h.is_empty():continue
		var at:=part.to_global(h.position)
		layers.append({"path":String(game.get_path_to(part)),"range":eye.distance_to(at),"surface":vec(at)})
	layers.sort_custom(func(a,b): return a.range<b.range)
	return {"screen":xy(screen),"camera":vec(cam.get_camera_transform().origin),"hits":layers}
func pose_at(camera_node:Camera3D, observer:Vector3)->void:
	camera_node.global_position=observer+game.camera_follow_offset
	camera_node.force_update_transform()
func flush_field(display:Node3D, who:Node3D)->void:
	for member:Node3D in [who,display,review_floor,review_key]:
		member.force_update_transform()
	for part:Node3D in who.find_children("*","Node3D",true,false):
		part.force_update_transform()
		if part is Skeleton3D:part.force_update_all_bone_transforms()
	for part in mesh_nodes:
		if is_instance_valid(part) and part.is_visible_in_tree():part.force_update_transform()
func body_point(who:Node3D)->Vector3: return who.global_position+Vector3.UP*.82
func footprint_dist(p:Vector3,rect:Rect2)->float:
	var point:=Vector2(p.x,p.z)
	return point.distance_to(point.clamp(rect.position,rect.end))
func source_overlaps_rect(part:MeshInstance3D, rect:Rect2)->bool:
	var bounds:=part.global_transform*part.get_aabb()
	var broad:=Rect2(bounds.position.x,bounds.position.z,bounds.size.x,bounds.size.z)
	if not broad.intersects(rect,true):return false
	var outline:=PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
	var points:PackedVector3Array=part.mesh.get_faces()
	for i in range(0,points.size(),3):
		var projected:=PackedVector2Array()
		for j in 3:
			var wp:=part.to_global(points[i+j])
			var xz:=Vector2(wp.x,wp.z)
			if rect.has_point(xz):return true
			projected.append(xz)
		for pt in outline:
			if Geometry2D.is_point_in_polygon(pt,projected):return true
		for edge in 3:
			for k in 4:
				if Geometry2D.segment_intersects_segment(projected[edge],projected[(edge+1)%3],outline[k],outline[(k+1)%4])!=null:return true
	return false
func footprint_rows(who:Vector3,bank:Vector3,mesh:MeshInstance3D)->Dictionary:
	var rows:={}
	for id in game.camp_layout.original:
		if not game.camp_layout.owned(id):continue
		var center:Vector2=game.camp_layout.center(id)
		var rect:Rect2=game.camp_layout.footprint(id,center)
		rows[id]={"center":xy(center),"size":xy(rect.size),"worker_clearance_m":footprint_dist(who,rect),"source_clearance_m":footprint_dist(bank,rect),"source_surface_intersects_building_xz":source_overlaps_rect(mesh,rect)}
	return rows
func projection_test(cam:Camera3D, point:Vector3, name_tag:String)->Dictionary:
	cam.current=true
	cam.force_update_transform()
	RenderingServer.force_draw(false,1./60.)
	var unmarked:=root.get_texture().get_image()
	unmarked.convert(Image.FORMAT_RGB8)
	var probe:=MeshInstance3D.new()
	var flag:=QuadMesh.new()
	flag.size=Vector2(.12,.12)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test=true
	mat.render_priority=120
	mat.albedo_color=Color.MAGENTA
	flag.material=mat
	probe.mesh=flag
	probe.layers=cam.cull_mask
	root.add_child(probe)
	probe.global_transform=Transform3D(cam.global_basis,point)
	probe.force_update_transform()
	cam.current=true
	cam.force_update_transform()
	var u:=cam.unproject_position(point)
	RenderingServer.force_draw(false,1./60.)
	var im=root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var sx:float=im.get_width()/root.get_visible_rect().size.x
	var sy:float=im.get_height()/root.get_visible_rect().size.y
	var ex:=Vector2(u.x*sx,u.y*sy)
	var mean:=Vector2.ZERO
	var n:=0
	for y in im.get_height():
		for x in im.get_width():
			var c:Color=im.get_pixel(x,y)
			var previous:Color=unmarked.get_pixel(x,y)
			if c.r>.70 and c.b>.68 and c.g<.42 and (absf(previous.r-c.r)+absf(previous.g-c.g)+absf(previous.b-c.b))>.36:
				mean+=Vector2(x+.5,y+.5);n+=1
	probe.hide()
	probe.queue_free()
	var d:float=-1. if n==0 else (mean/n).distance_to(ex)
	var result:={"expected_pixel":xy(ex),"observed_pixel":xy(mean/maxi(1,n)),"marked_pixels":n,"projection_error_px":d,"cam_pos":vec(cam.get_camera_transform().origin),"cam_right":vec(cam.global_basis.x),"cam_up":vec(cam.global_basis.y),"cam_back":vec(cam.global_basis.z),"raster":[im.get_width(),im.get_height()]}
	print("PROJECTION ",name_tag," ",JSON.stringify(result))
	return result
func review_site(i:int, event:Dictionary, mode:String, display:Node3D)->void:
	if site_events.has(mode):return
	var who:Node3D=worker.actor
	var source:Node3D=worker.assigned_bank if mode=="mine" else worker.tree
	var part:MeshInstance3D=game.surfaces[source][0]
	var before:PackedVector3Array=raw_contacts.get("earlier",PackedVector3Array())
	var after:PackedVector3Array=who.blade_points()
	var h:Dictionary={}
	if before.size()==after.size():h=worker._swept_contact(source,before,after)
	var point:Vector3=h.get("position",who.work_strike_point)
	flush_field(display,who)
	var camp_camera:Camera3D=game.camera
	var standard_vantage:Vector3=who.global_position+Vector3(0,0,2.4)
	var route_points:Array=worker._camp_route(game.actor.global_position,standard_vantage)
	var route_vec:Array=[]
	for r:Vector3 in route_points: route_vec.append(vec(r))
	observer_route[mode]=vec(standard_vantage)
	pose_at(camp_camera,standard_vantage)
	camp_camera.current=true
	RenderingServer.force_draw(false,1./60.)
	var raw=root.get_texture().get_image()
	raw.save_jpg(movie_dir.path_join(mode+"-event-gameplay.jpg"),.94)
	var chest:Vector3=body_point(who)
	var sensor:={"worker":camera_rays(camp_camera,chest,who),"head":camera_rays(camp_camera,who.global_position+Vector3.UP*1.38,who),"tip":camera_rays(camp_camera,point,who)}
	var matching:={}
	for label:String in ["worker_chest","blade_hit"]:
		matching[label]=projection_test(camp_camera,chest if label=="worker_chest" else point,mode+"/"+label)
	var detail_old:=Camera3D.new()
	root.add_child(detail_old)
	detail_old.projection=Camera3D.PROJECTION_ORTHOGONAL
	detail_old.size=1.95
	var aim:=who.global_position+Vector3.UP*.74+who.global_basis.z*.12
	detail_old.global_position=aim+who.global_basis.x*3.1-who.global_basis.z*1.05+Vector3.UP*1.05
	detail_old.look_at(aim);detail_old.force_update_transform()
	var legacy:Dictionary=camera_rays(detail_old,chest,who)
	detail_old.queue_free()
	site_events[mode]={"simulation_tick":i,"swing":who.pose_progress,"phase":worker.phase,"event":event,"worker_xyz":vec(who.global_position),"work_source":String(source.get_meta("field_source_id",source.name)),"source_xyz":vec(source.global_position),"worker_to_bank_center_m":who.global_position.distance_to(source.global_position),"work_mesh":String(game.get_path_to(part)),"triangle_contact_repeated":not h.is_empty(),"triangle_contact_xyz":vec(point),"blade_to_bank_contact_m":point.distance_to(who.global_position),"ordinary_worksite_observer_xyz":vec(standard_vantage),"observer_pedestrian_route":route_vec,"ordinary_camera_rays":sensor,"old_detail_pose_ray":legacy,"camera_registered_pixels":matching,"built_footprints":footprint_rows(who.global_position,source.global_position,part)}
	print("SITE ",mode," ",JSON.stringify(site_events[mode]))
func walk_observer(mode:String)->void:
	if not site_events.has(mode):return
	var end:Array=site_events[mode].ordinary_worksite_observer_xyz
	var pos:=Vector3(end[0],end[1],end[2])
	var route:Array=worker._camp_route(game.actor.global_position,pos)
	var start:Vector3=game.actor.global_position
	var waypoint_results:Array=[]
	var ticks:=0
	for waypoint:Vector3 in route:
		var waited:=0
		var previous_distance:=INF
		var blocked:=0
		while waited<420:
			var direction:Vector3=waypoint-game.actor.global_position
			direction.y=0.
			var radius:=.26 if waypoint==pos else .30
			if direction.length()<=radius:break
			var right:Vector3=game.camera.global_basis.x.normalized()
			var near:Vector3=right.cross(Vector3.UP).normalized()
			var input:=Vector2(direction.dot(right),direction.dot(near)).normalized()
			game.move_actor(input,1./60.)
			game.step_technical_gates(1./60.)
			await physics_frame
			waited+=1
			ticks+=1
			if previous_distance-direction.length()<.0001:blocked+=1
			else:blocked=0
			previous_distance=direction.length()
			if blocked>70:break
		var at:Vector3=game.actor.global_position
		waypoint_results.append({"goal":vec(waypoint),"actual":vec(at),"distance_m":at.slide(Vector3.UP).distance_to(waypoint.slide(Vector3.UP)),"ticks":waited})
		if at.slide(Vector3.UP).distance_to(waypoint.slide(Vector3.UP))>.40:break
	for step in 18:
		game.move_actor(Vector2.ZERO,1./60.)
		game.step_technical_gates(1./60.)
		await physics_frame
	var remaining:float=game.actor.global_position.slide(Vector3.UP).distance_to(pos.slide(Vector3.UP))
	site_events[mode]["observer_travel"]={"start":vec(start),"end":vec(game.actor.global_position),"requested":vec(pos),"remaining_m":remaining,"actual_motion_input_ticks":ticks,"within_0_5_m":remaining<.50,"waypoints":waypoint_results}
	print("OBSERVER_ROUTE ",mode," ",JSON.stringify(site_events[mode].observer_travel))
var skin_delivery := {"chop":[],"mine":[]}
func rendered_skin(display:Node3D)->Dictionary:
	var report:={}
	for part:MeshInstance3D in display.model.find_children("*","MeshInstance3D",true,false):
		var link=part.get_skin_reference()
		var skel:=part.get_node_or_null(part.skeleton) as Skeleton3D
		if not link or not skel or not part.skin:continue
		var rid:RID=link.get_skeleton()
		for slot in part.skin.get_bind_count():
			var bone:=part.skin.get_bind_bone(slot)
			if bone<0:bone=skel.find_bone(part.skin.get_bind_name(slot))
			if bone<0:continue
			var unique:=String(skel.get_bone_name(bone))
			if not unique in ["Hand.R","Hand.L","Foot.R","Foot.L","Forearm.R","Forearm.L"]:continue
			var actual:Transform3D=RenderingServer.skeleton_bone_get_transform(rid,slot)
			var expected:Transform3D=skel.get_bone_global_pose(bone) * part.skin.get_bind_pose(slot)
			var diff:=actual.origin.distance_to(expected.origin)
			var angle:=rad_to_deg(actual.basis.orthonormalized().get_rotation_quaternion().angle_to(expected.basis.orthonormalized().get_rotation_quaternion()))
			report[unique]={"gpu_skin_offset_m":vec(actual.origin),"cpu_gpu_translation_error_m":diff,"cpu_gpu_rotation_error_deg":angle}
	return report
func mark_family(node:Node3D)->void:
	if node is GeometryInstance3D:node.layers |= DETAIL_LAYER
	for part:GeometryInstance3D in node.find_children("*","GeometryInstance3D",true,false):
		part.layers |= DETAIL_LAYER
func prepare_pose_view()->void:
	var light:=Environment.new()
	light.background_mode=Environment.BG_COLOR
	light.background_color=Color("#94a9b8")
	light.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	light.ambient_light_color=Color("#f2f5ff")
	light.ambient_light_energy=.8
	movie_camera.environment=light
	movie_camera.cull_mask=DETAIL_LAYER
	root.add_child(review_key)
	review_key.hide()
	game.camera.cull_mask &= ~DETAIL_LAYER
	review_key.rotation_degrees=Vector3(-52.,-35.,0.)
	review_key.light_cull_mask=DETAIL_LAYER
	var floor_plane:=PlaneMesh.new()
	floor_plane.size=Vector2(20,20)
	var mat:=StandardMaterial3D.new()
	var tile:=Image.create_empty(128,128,false,Image.FORMAT_RGB8)
	tile.fill(Color("#b9cfda"))
	tile.fill_rect(Rect2i(0,0,2,128),Color("#889ca7"))
	tile.fill_rect(Rect2i(0,0,128,2),Color("#889ca7"))
	tile.generate_mipmaps()
	mat.albedo_texture=ImageTexture.create_from_image(tile)
	mat.uv1_scale=Vector3(80,80,1)
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.roughness=1.
	floor_plane.material=mat
	review_floor.mesh=floor_plane
	review_floor.layers=DETAIL_LAYER
	root.add_child(review_floor)
	for h:CanvasLayer in game.find_children("*","CanvasLayer",true,false):
		if h.visible:hidden_hud.append(h)

func write_work_frame(worker_actor: Node3D, display: Node3D, i: int) -> void:
	var mode:String=worker_actor.mode
	if not movie_done.has(mode) or movie_done[mode]:return
	var p:float=worker_actor.pose_progress
	if p+.01<float(movie_last[mode]):
		movie_done[mode]=true
		return
	movie_last[mode]=p
	if int(movie_count[mode])%4==0:
		await physics_frame
		await process_frame
		var pic:=Image.create_empty(896,252,false,Image.FORMAT_RGB8)
		var pos:Vector3=worker_actor.global_position
		flush_field(display,worker_actor)
		var witness:=pos+Vector3(0,0,2.4)
		pose_at(game.camera,witness)
		game.camera.current=true
		RenderingServer.force_draw(false,1./60.)
		var im:=root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		pic.blit_rect(im,Rect2i(0,0,448,252),Vector2i.ZERO)
		for h in hidden_hud:h.hide()
		review_key.show()
		mark_family(display.model)
		mark_family(worker_actor.tool)
		mark_family(worker_actor.mining_tool)
		review_floor.global_position=pos-Vector3.UP*.014
		review_floor.force_update_transform()
		var up:=Vector3.UP
		var aim:=pos+Vector3.UP*.74+worker_actor.global_basis.z*.12
		movie_camera.global_position=aim+worker_actor.global_basis.x.normalized()*2.32+worker_actor.global_basis.z.normalized()*1.75+up*.68
		movie_camera.look_at(aim)
		movie_camera.force_update_transform()
		movie_camera.current=true
		RenderingServer.force_draw(false,1./60.)
		im=root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		pic.blit_rect(im,Rect2i(0,0,448,252),Vector2i(448,0))
		skin_delivery[mode].append(rendered_skin(display))
		review_key.hide()
		for h in hidden_hud:h.show()
		var f:int=movie_rows[mode].size()
		assert(pic.save_jpg(movie_dir.path_join("%s-%03d.jpg"%[mode,f]),.91)==OK)
		var soles:Vector2=display.gait._heights()
		movie_rows[mode].append({"frame":f,"simulation_tick":i,"work_phase":p,"soles_above_local_ground_m":[soles.x-pos.y,soles.y-pos.y]})
		game.camera.current=true
	movie_count[mode]+=1

func run() -> void:
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.size=Vector2i(448,252)
	root.add_child(movie_camera)
	movie_camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	movie_camera.size=2.15
	prepare_pose_view()
	for i in 4: await physics_frame
	game.set_physics_process(false)
	worker = game.survivor
	setup_camp()
	var worker_actor: Node3D = worker.actor
	check(worker.core_motion == null and worker_actor.body_model.visible, "old saves keep the original forester")
	check(not game.set_companion_character(true), "Character 1 cannot occupy both roles")
	check(game.set_player_character(2), "alternate player character is available")
	var before: Dictionary = game.inventory.snapshot()
	check(game.set_companion_character(true), "Character 1 can join the paid survivor slot")
	if not worker.core_motion:
		quit(1)
		return
	var display: Node3D = worker.core_motion
	check(display.model.scene_file_path == C1 and FileAccess.get_sha256(C1) == Motion.MODEL_SHA256 and not worker_actor.body_model.visible, "companion uses the immutable Character 1 mesh")
	check(worker.actor == worker_actor and before == game.inventory.snapshot(), "appearance changes no actor, cargo, payment or work records")
	var tally := {"survivor_chop_contact": 0, "survivor_mine_contact": 0}
	var previous_id := 0
	var grip_error := {"chop": 0., "mine": 0.}
	var peak_sole_penetration := 0.
	var pivot_samples := 0
	var pivot_support_gap := 0.
	var pivot_support_slip := 0.
	var previous_pivot := {}
	var saw_run := false
	var saw_deposit := false
	mesh_nodes=game.find_children("*","MeshInstance3D",true,false)
	for i in 18000:
		raw_contacts["earlier"]=worker_actor.blade_points()
		tick(1. / 60.)
		await write_work_frame(worker_actor,display,i)
		saw_run = saw_run or display.speed > 2. and display.locomotion.current == "run"
		saw_deposit = saw_deposit or display.cue == &"deposit"
		var steering = worker_actor.forester_gait
		if steering.pivot_frame:
			pivot_samples += 1
			var step: float = steering.pivot_elapsed if steering.pivot_elapsed >= 0. else 2. * steering.PIVOT_STEP
			var index: int = 1 - steering.pivot_first if step < steering.PIVOT_STEP else steering.pivot_first
			var ankle: Vector3 = display.gait._boot_world(index).origin
			var heights: Vector2 = display.gait._heights()
			pivot_support_gap = maxf(pivot_support_gap, heights[index] - worker_actor.global_position.y)
			if previous_pivot.get("side", -1) == index and float(previous_pivot.step) < step:
				pivot_support_slip = maxf(pivot_support_slip, (ankle - Vector3(previous_pivot.ankle)).slide(Vector3.UP).length())
			previous_pivot = {"step": step, "side": index, "ankle": ankle}
		else:
			previous_pivot.clear()
		if worker_actor.mode in ["chop", "mine"]:
			var mining: bool = worker_actor.mode == "mine"
			var grips: Array = Companion.PICK_GRIPS if mining else Companion.AXE_GRIPS
			var tool: Node3D = worker_actor.mining_tool if mining else worker_actor.tool
			if tool.visible:
				var palms: Dictionary = display.motion.sockets()
				for index in 2:
					var gap: float = tool.to_global(grips[index]).distance_to(palms["left_hand" if index == 0 else "right_hand"])
					grip_error[worker_actor.mode] = maxf(grip_error[worker_actor.mode], gap)
				var heights: Vector2 = display.gait._heights()
				if worker_actor.global_position.y - minf(heights.x, heights.y) > peak_sole_penetration+.0001:
					print("WORK_FLOOR ", JSON.stringify([i,worker.phase,worker_actor.mode,worker_actor.pose_progress,display.speed,display.locomotion.moving_weight,display.gait.floor_pending,display.gait.procedural_steps_active,heights.x,heights.y,display.motion.support_base.size()]))
				peak_sole_penetration = maxf(peak_sole_penetration, worker_actor.global_position.y - minf(heights.x, heights.y))
		for entry: Dictionary in game.events.slice(previous_id):
			if tally.has(entry.event):
				tally[entry.event] += 1
				review_site(i,entry,"mine" if entry.event=="survivor_mine_contact" else "chop",display)
		previous_id = game.events.size()
		if tally.survivor_chop_contact >= 3 and tally.survivor_mine_contact >= 3 and saw_deposit: break
	check(saw_run and saw_deposit and tally.survivor_chop_contact >= 3 and tally.survivor_mine_contact >= 3, "visible companion runs, works both real tools and deposits")
	check(maxf(grip_error.chop, grip_error.mine) <= .035 and peak_sole_penetration < .004, "companion gloves stay on approved tools with planted boots")
	check(pivot_samples >= 16 and pivot_support_gap < .004 and pivot_support_slip < .015, "live pivots preserve one planted boot")
	check(game.set_player_character(1) and worker.core_motion == null and worker_actor.body_model.visible and game.player_wardrobe.companion_selected, "lead switch restores forester while remembering choice")
	check(game.set_player_character(3) and worker.core_motion != null and worker.actor == worker_actor, "returning to a different lead restores the same hire")
	for key in movie_rows:
		assert(movie_rows[key].size()>=18)
	for mode:String in ["chop","mine"]:
		await walk_observer(mode)
	var skin_f:=FileAccess.open(movie_dir.path_join("Rendered-skin.json"),FileAccess.WRITE)
	skin_f.store_string(JSON.stringify(skin_delivery))
	skin_f.close()
	var log_f:=FileAccess.open(movie_dir.path_join("Site-events.json"),FileAccess.WRITE)
	log_f.store_string(JSON.stringify(site_events))
	log_f.close()
	var f:=FileAccess.open(movie_dir.path_join("Frames.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(movie_rows))
	f.close()
	movie_camera.queue_free()
	review_floor.queue_free()
	review_key.queue_free()
	var expected: Dictionary = game.inventory.snapshot()
	game._persist_world()
	await Session.drain_field_audio(self, game)
	game.queue_free()
	await process_frame
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_physics_process(false)
	worker = game.survivor
	var restored: Dictionary = game.inventory.snapshot()
	check(game.player_character() == 3 and worker.core_motion != null and not worker.actor.body_model.visible, "cold reload restores the chosen lead and companion")
	check(expected.settlement.worker_load == restored.settlement.worker_load and expected.stored == restored.stored and expected.settlement.worker_deliveries == restored.settlement.worker_deliveries, "reload conserves paid companion cargo and receipts")
	check(game.set_companion_character(false) and worker.core_motion == null and worker.actor.body_model.visible, "forester can be explicitly reselected")
	print("T06_COMPANION ", JSON.stringify({"checks": checks, "failures": errors, "work_contacts": tally, "grip_error_m": grip_error, "sole_penetration_m": peak_sole_penetration, "pivot_samples": pivot_samples, "pivot_gap_m": pivot_support_gap, "pivot_slip_m": pivot_support_slip}))
	await Session.drain_field_audio(self, game)
	game.queue_free()
	await process_frame
	quit(int(not errors.is_empty()))
