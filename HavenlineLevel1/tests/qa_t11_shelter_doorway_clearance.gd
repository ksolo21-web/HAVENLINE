extends "res://tests/qa_t11_live_shelter_inspection.gd"
## Front opening proxies are deliberately generous and tied to the authored
## fixture origin. This only measures projected separation, not scene occlusion.
var door_site := Vector2(-3.5,2.5)
var authored_shell := Rect2()
var current_door := Rect2()

func make_pin(mesh:MeshInstance3D) -> void:
	var aabb:=mesh.global_transform*mesh.mesh.get_aabb()
	authored_shell=Rect2(Vector2(aabb.position.x,aabb.position.z)-door_site,Vector2(aabb.size.x,aabb.size.z))

func door_at_project(cam: Camera3D) -> Rect2:
	var stem:=door_site.y+authored_shell.end.y-.09
	var p:=cam.unproject_position(Vector3(door_site.x-.72,.12,stem))
	var r:=Rect2(p,Vector2.ZERO)
	for dx in [-.72,.72]:
		for y in [.12,1.48]:
			for z in [stem-.20,stem+.13]:
				r=r.expand(cam.unproject_position(Vector3(door_site.x+dx,y,z)))
	return r

func center_separation(at: Vector2, hud) -> Dictionary:
	var cam:Camera3D=field.camera
	var canvas:=root.get_visible_rect()
	var scale:=canvas.size/CampCamera.view_span(cam.size,canvas.size)
	var p:=cam.unproject_position(Vector3(at.x,0.,at.y))
	var head:=float(field.layout.actor_height)*cam.global_basis.y.y
	var actor:=Rect2(p+Vector2(-.51,-head-.105)*scale,Vector2(1.02,head+.205)*scale)
	var portal:=door_at_project(cam)
	var gap:=maxf(actor.position.x-portal.end.x,portal.position.x-actor.end.x)
	var vertical_gap:=maxf(actor.position.y-portal.end.y,portal.position.y-actor.end.y)
	return {"gap_px":gap,"normal_separation_world":gap/scale.x,"vertical_gap_px":vertical_gap,"actor_px":str(actor),"door_proxy_px":str(portal),"overlap":actor.intersects(portal)}

func search_offset(mesh:MeshInstance3D) -> Array[Dictionary]:
	var old:=field_position()
	var body:=Rect2(door_site+authored_shell.position,authored_shell.size)
	var keep_out:=body.grow(float(field.layout.actor_radius)+.17)
	var camp:Rect2=layout.bounds().grow(float(-field.layout.actor_radius)-.20)
	var walls: Array[Rect2] = layout.obstacles()
	var candidates:Array[Dictionary]=[]
	var radius:float=field.layout.actor_radius
	for dx in range(-18,20):
		for dz in range(-8,8):
			var pt:=Vector2(door_site.x+float(dx)*.14,old.y+float(dz)*.12)
			if not camp.has_point(pt) or keep_out.has_point(pt):continue
			var goal:=Vector3(pt.x,0,pt.y)
			if walls.any(func(r:Rect2):return r.grow(radius+.10).has_point(pt)):continue
			if not field.field_env.travel_clear(goal,goal,radius):continue
			if pt.distance_to(old)>2.45:continue
			var gap:Dictionary=center_separation(pt,field.opening_hud)
			if gap.normal_separation_world<.08 or gap.overlap:continue
			var path:Dictionary=routes(door_site,authored_shell,walls,{"door_zone":old,"offset_zone":pt})
			if path.is_empty():continue
			var right:=Vector2(field.camera.global_basis.x.x,field.camera.global_basis.x.z)
			var fixture:=pt+right*1.60
			var spawn:=Vector3(fixture.x,0,fixture.y)
			if not camp.has_point(fixture) or keep_out.has_point(fixture) or walls.any(func(r:Rect2):return r.grow(radius+.10).has_point(fixture)):continue
			if not field.field_env.travel_clear(spawn,goal,radius):continue
			var crosses:Variant=Geometry2D.segment_intersects_segment(fixture,pt,Vector2(keep_out.end.x,keep_out.position.y),keep_out.end)
			if crosses!=null:continue
			candidates.append({"at":pt,"score":gap.normal_separation_world+.19*(old.y-pt.y)-.041*pt.distance_to(old),"door":gap,"path_cells":path,"keyboard_start":str(fixture)})
	candidates.sort_custom(func(a:Dictionary,b:Dictionary):return a.score>b.score)
	return candidates

func inspect_projection(asset:MeshInstance3D) -> Dictionary:
	var result:=super(asset)
	result["doorway"]=center_separation(field_position(),field.opening_hud)
	return result

func extra_projection_trials(mesh:MeshInstance3D) -> void:
	make_pin(mesh)
	var old:=field_position()
	var baseline:=center_separation(old,field.opening_hud)
	var eligible:=search_offset(mesh)
	verify("centered entrance overlap reproduced geometrically",baseline.overlap)
	verify("nearby unblocked alternate camera-facing approach exists",not eligible.is_empty())
	if eligible.is_empty():return
	var picked:Vector2=eligible[0].at
	var first_five:Array[Dictionary]=eligible.slice(0,5)
	scenes["doorway_candidate"]={"old":str(old),"baseline":baseline,"choice":str(picked),"candidates_count":eligible.size(),"top5":first_five,"entrance_proxy_caveat":"broad front opening projection; graphical proof required, does not measure trees/fence"}
	field.actor.global_position=Vector3(picked.x,0.,picked.y)
	await super(mesh)
	for tag:String in results:
		var r:Dictionary=results[tag].applied.doorway
		verify(tag+" actor clears authored-front proxy when entering on normal controls",not r.overlap and r.normal_separation_world>.06)
