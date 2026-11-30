extends SceneTree
const QA=preload("res://tests/lifecycle_test_profile.gd")
const SHELL:=Rect2(-4.89,1.055,2.78,2.54)
const LANES:=["wood","stone","meat","planks","blocks","meal","meal_to_store","stored_meal"]
var f
var checks:={}

func _initialize() -> void:call_deferred("run")

func overlap(a:Vector2,b:Vector2,r:Rect2) -> bool:
	if r.has_point(a) or r.has_point(b):return true
	var c:=[r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]
	for k in 4:
		if Geometry2D.segment_intersects_segment(a,b,c[k],c[(k+1)%4])!=null:return true
	return false

func hits(net,r:Rect2, margin:float) -> Array:
	var out:=[]
	for lane:String in net.routes:
		var route:PackedVector3Array=net.routes[lane]
		for i in range(1,route.size()):
			var a:=route[i-1]
			var b:=route[i]
			if overlap(Vector2(a.x,a.z),Vector2(b.x,b.z),r.grow(margin)):
				out.append(lane)
				break
	return out

func run() -> void:
	var q=QA.Profile.new()
	if not q.configure(OS.get_cmdline_user_args()) or change_scene_to_file("res://field_opening.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	f=current_scene
	f.set_physics_process(false)
	var net=f.settlement_loop.conveyors.network
	var path:String=q._dir.path_join(f.FieldSave.PRIMARY)
	var pin:=FileAccess.get_sha256(path)
	var inv:=JSON.stringify(f.inventory.snapshot())
	var prior:Dictionary=net.routes.duplicate(true)
	var services:Dictionary=net.aisles.services.duplicate() if net.aisles else {}
	var base_key:String=net._signature(LANES)
	checks["native paid fixture has eight working lanes and six services"] = not f.persist_blocked and prior.size()==8 and services.size()==6
	var old_aisles=net.aisles
	net.owned_shelter_footprint=SHELL
	var box:Rect2=SHELL.grow(net.Planner.PAD)
	checks["same approved footprint participates in planner and cache inputs"] = net._signature(LANES)!=base_key and net._boxes().has(box)
	net.rebuild(LANES)
	var lane_keys:Array=net.routes.keys()
	var belt_hits:=hits(net,SHELL,0.20)
	var unchanged_count:=lane_keys.filter(func(k):return prior.get(k)==net.routes.get(k)).size()
	var center_cell:Vector2i=net.aisles._key(SHELL.get_center())
	checks["installed route grid treats the same footprint as not public"] = net.aisles!=old_aisles and net.aisles.grid.is_point_solid(center_cell) and not net.aisles.public_cells.has(center_cell)
	checks["eight connections stay available and every line clears shell plus .20m"] = LANES.all(func(k):return net.routes.has(k)) and belt_hits.is_empty()
	checks["all six original service targets survive at the same public cell"] = net.aisles.services==services and services.size()==6
	var after=net.aisles
	net.rebuild(LANES)
	checks["same keyed footprint skips rebuilding"] = net.aisles==after
	# The footprint is deliberately changed to an unacceptable geometry for a
	# separate admissibility witness. Never publish this as a shelter layout.
	var awful:=Rect2(-8.,-8.,16.,16.)
	net.owned_shelter_footprint=awful
	net.rebuild(LANES)
	var fail_lanes:int=net.routes.size()
	var fail_hits:=hits(net,awful,.20)
	checks["blocking candidate would be rejected by lane and clearance gate"] = fail_lanes<8 or not fail_hits.is_empty() or net.aisles.services.size()<6
	net.owned_shelter_footprint=Rect2()
	net.rebuild(LANES)
	checks["clearing the test registration restores original paths services and key"] = net.routes==prior and net.aisles.services==services and net._signature(LANES)==base_key
	checks["inventory journal and fixture bytes untouched"] = inv==JSON.stringify(f.inventory.snapshot()) and pin==FileAccess.get_sha256(path)
	print("T11_BELT_SHELL ",JSON.stringify({"checks":checks,"paid_lanes":lane_keys,"shell_hits":belt_hits,"invalid_lane_count":fail_lanes,"invalid_hits":fail_hits,"fixture_sha":pin,"unchanged_route_shapes_at_shell":unchanged_count}))
	await QA.drain_field_audio(self,f)
	f.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
