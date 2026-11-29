extends "res://tests/qa_worker_jobs.gd"
var outdir := OS.get_environment("HLC_FORESTER_DIR")
var photos := OS.get_environment("HLC_FORESTER_PHOTOS") == "1"
var counts := {"chop":0, "mine":0}
var complete := {"chop":false,"mine":false}
var marks := {"chop":[], "mine":[]}
var emitted := {"chop":[], "mine":[]}
var metad := {"chop":[], "mine":[]}
var order := []
var streams := {}
var layers: Array = []

func coords(t: Transform3D, vals: PackedFloat32Array) -> void:
	for v in [t.basis.x,t.basis.y,t.basis.z,t.origin]:
		vals.append_array([v.x,v.y,v.z])

func remember_sample(job:String, tool: Node3D, rig: Skeleton3D, elapsed: float) -> void:
	var vals:=PackedFloat32Array([float(counts[job]),elapsed])
	var relative := tool.global_transform.affine_inverse()*rig.global_transform
	for b in rig.get_bone_count():
		coords(relative * rig.get_bone_global_pose(b),vals)
	streams[job].store_buffer(vals.to_byte_array())
	counts[job]+=1

func still(at: String) -> void:
	await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg(outdir.path_join(at+".jpg"), .89)

func observer(job:String, phase:float) -> void:
	var vis: Node3D = worker.actor
	var rig: Skeleton3D=vis.skeleton
	var camera: Camera3D=game.camera
	var snap:=camera.global_transform
	var zoom:float=game.get_zoom_ratio()
	var lens:=camera.size
	var mask:=camera.cull_mask
	var label:=job+"-"+str(roundi(phase*100.))
	var focus:=vis.global_position
	camera.global_position=focus + game.camera_follow_offset
	for ratio in [1.,2.]:
		game.set_zoom_ratio(ratio)
		camera.force_update_transform()
		RenderingServer.camera_set_transform(camera.get_camera_rid(),camera.global_transform)
		await still(label+"-game-"+str(int(ratio))+"x")
	if phase==.61:
		var center:=vis.global_position+Vector3.UP*.78
		var h:Vector3=vis.global_basis.z.slide(Vector3.UP).normalized()
		var vertical := deg_to_rad(12.)
		game.set_zoom_ratio(2.)
		camera.size=1.55
		camera.cull_mask=1<<17
		for canvas: CanvasLayer in game.find_children("*","CanvasLayer",true,false):
			if canvas.visible: layers.append(canvas);canvas.visible=false
		for d:int in [0,45,90,135,180,270]:
			var axis:=h.rotated(Vector3.UP,deg_to_rad(d))
			camera.global_position=center+(axis*cos(vertical)+Vector3.UP*sin(vertical))*3.25
			camera.look_at(center,Vector3.UP)
			camera.force_update_transform()
			RenderingServer.camera_set_transform(camera.get_camera_rid(),camera.global_transform)
			await still(label+"-inspection-%03d"%d)
		for canvas:CanvasLayer in layers: canvas.visible=true
		layers.clear()
	camera.cull_mask=mask
	game.set_zoom_ratio(zoom)
	camera.global_transform=snap
	camera.size=lens
	camera.force_update_transform()
	RenderingServer.camera_set_transform(camera.get_camera_rid(),snap)

func run() -> void:
	root.size=Vector2i(720,450)
	root.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	game=load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	for i in 4: await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	worker=game.survivor
	setup_camp()
	game.actor.position=Vector3(-3.1,0.,-3.9)
	var actor: Node3D=worker.actor
	var rig: Skeleton3D=actor.skeleton
	check(worker.core_motion==null and actor.identity=="survivor_male_01","default paid forester visibly working")
	for b in rig.get_bone_count(): order.append(rig.get_bone_name(b))
	for mesh: GeometryInstance3D in actor.find_children("*","GeometryInstance3D",true,false):
		mesh.layers|=1<<17
	for job:String in counts: streams[job]=FileAccess.open(outdir.path_join(job+".bin"),FileAccess.WRITE)
	for frame in 120*170:
		tick(1./120.)
		var job:String=actor.mode
		if job not in counts or complete.get(job,false):continue
		if worker.phase != ("chopping" if job=="chop" else "mining"):continue
		if (worker.swing_time if job=="chop" else worker.bank_swing) < 0.: continue
		if counts[job]==0 and actor.pose_progress>.015:continue
		if counts[job]>0 and actor.pose_progress<metad[job].back()-.05:
			complete[job]=true
			if complete.chop and complete.mine:break
			continue
		if counts[job]>0 and actor.pose_progress<=metad[job].back():continue
		var held:Node3D=actor.tool if job=="chop" else actor.mining_tool
		if counts[job]==0: check(held.is_visible_in_tree(),job+" visible harvesting tool")
		remember_sample(job,held,rig,actor.pose_progress)
		metad[job].append(actor.pose_progress)
		if photos:
			for target:float in [.32,.61,.86]:
				if actor.pose_progress>=target and target not in marks[job]:
					marks[job].append(target)
					await observer(job,target)
		if complete.chop and complete.mine:break
	for job:String in counts:streams[job].close()
	for event:Dictionary in game.events:
		if event.event=="survivor_chop_contact": emitted.chop.append(event)
		if event.event=="survivor_mine_contact": emitted.mine.append(event)
	check(emitted.chop.size()>0 and emitted.mine.size()>0,"both authored tool heads actually hit assigned sources")
	check(counts.chop>=170 and counts.mine>=170,"120 Hz near-complete swing sampled both jobs")
	var receipt={"checks":checks,"failures":errors,"bones":order,"samples":counts,"phase_spans":[[metad.chop.front(),metad.chop.back()],[metad.mine.front(),metad.mine.back()]],"tool_sources":{"chop":actor.tool.scene_file_path,"mine":actor.mining_tool.scene_file_path},"contact_events":emitted,"photos":photos,"viewport":str(root.size),"renderer":RenderingServer.get_video_adapter_name(),"game_scene":game.scene_file_path,"body":actor.body_model.scene_file_path}
	var f:=FileAccess.open(outdir.path_join("Native.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(receipt,"  "));f.close()
	print("FORESTER ",JSON.stringify(receipt))
	await Session.drain_field_audio(self,game)
	game.queue_free()
	for i in 4:await process_frame
	quit(int(not errors.is_empty()))
