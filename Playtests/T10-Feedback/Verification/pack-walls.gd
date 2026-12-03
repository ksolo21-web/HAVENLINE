extends SceneTree
var w
func _initialize():call_deferred("run")
func xyz(p:Vector2)->Vector3:return Vector3(p.x,0.,p.y)
func run():
	w=load("res://field_opening.tscn").instantiate()
	root.add_child(w);current_scene=w;w.set_physics_process(false)
	var b=w.settlement_loop.conveyors;b.refresh_paths()
	var span:Dictionary={}
	var mark=w.field_env.buy_anchor
	for tag in ["Platform","Brackets"]:
		var mesh:MeshInstance3D=mark.get_node(tag)
		var box:=mesh.global_transform*mesh.get_aabb();span[tag]=str(box)
	var a=b.network.aisles
	print("PLOT ",span)
	if not a:quit();return
	var r:Rect2=w.camp_layout.bounds()
	var near_wall:=0
	var grid_walls:=0
	var broken_rest:=[]
	var exact_steps:=[]
	var service_points:={}
	for id in ["wood","stone","store","counter","meat","cooker_output"]:
		service_points[id]=str(b.network.accessible_service(id))
	for v:Vector2 in [Vector2(-6.1,-7.9),Vector2(-6.160095,-7.9)]:
		var out:Vector3=a.constrain(xyz(v),xyz(v)+Vector3(-.060095,0.,.060095),.31)
		exact_steps.append([str(v),str(out)])
	var invalid_correction:=[]
	var stalls:=[]
	var largest_jump:=0.
	var worst_pair:=[]
	for pos:Vector2 in a.public_cells:
		var v:Vector2=a._at(Vector2i(pos));var p:=xyz(v)
		if not w.field_env.travel_clear(p,p,.31):
			grid_walls+=1
	var ds:=[Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN,Vector2(.707,.707),Vector2(-.707,.707),Vector2(.707,-.707),Vector2(-.707,-.707)]
	for xx in range(roundi(r.position.x*10),roundi(r.end.x*10)+1,1):
		for zz in range(roundi(r.position.y*10),roundi(r.end.y*10)+1,1):
			var v:=Vector2(xx,zz)/10.;var p:=xyz(v)
			if minf(minf(v.x-r.position.x,r.end.x-v.x),minf(v.y-r.position.y,r.end.y-v.y))>1.60:continue
			if not w.field_env.travel_clear(p,p,.31):
				if xx%5!=0 or zz%5!=0:continue
				var recovered:Vector3=a.resume_position(p,.31)
				if not w.field_env.travel_clear(recovered,recovered,.31) and broken_rest.size()<8:broken_rest.append([str(p),str(recovered)])
				continue
			if not a._body_clear(v,.31) or not a.disc_clear(v,.31):continue
			near_wall+=1
			for dir in ds:
				var next:Vector3=p+xyz(dir)*.085
				if not w.field_env.travel_clear(p,next,.31):continue
				var adjusted:Vector3=a.constrain(p,next,.31)
				if not w.field_env.travel_clear(p,adjusted,.31) and invalid_correction.size()<8:invalid_correction.append([str(p),str(next),str(adjusted)])
				if adjusted.distance_to(p)<.00001 and dir.x!=0 and dir.y!=0 and stalls.size()<12:
					for alternative:Vector2 in [Vector2(dir.x,0),Vector2(0,dir.y)]:
						var along:Vector3=p+xyz(alternative)*.085
						if a.disc_clear(Vector2(along.x,along.z),.31) and a._body_clear(Vector2(along.x,along.z),.31) and w.field_env.travel_clear(p,along,.31):
							stalls.append([str(p),str(next),str(along)])
							break
				largest_jump=maxf(largest_jump,p.distance_to(adjusted))
	print("WALL ",JSON.stringify({"boundary":str(r),"services":service_points,"diagonal_input":exact_steps,"clear_near_fence":near_wall,"false_public_grid":grid_walls,"bad_recovered":broken_rest,"collisions_pushed_across_wall":invalid_correction,"largest_step":largest_jump,"dead_end_stick":stalls}))
	w.sound.stop_playback()
	for frame in 12:
		OS.delay_msec(20)
		await process_frame
	w.queue_free()
	for i in 3:await process_frame
	quit()
