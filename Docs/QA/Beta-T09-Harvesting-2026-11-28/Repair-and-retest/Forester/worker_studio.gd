extends SceneTree
const NPC=preload("res://field_human.gd")
var dst:=OS.get_environment("HLC_FORESTER_DIR")
func _initialize()->void:call_deferred("run")
func light(holder:Node3D, at:Vector3,c:Color,energy:float):
	var l:=DirectionalLight3D.new()
	holder.add_child(l)
	l.global_position=at
	l.look_at(Vector3(0.,.7,0.),Vector3.UP)
	l.light_color=c
	l.light_energy=energy
func run():
	var rig_scene:=Node3D.new();root.add_child(rig_scene)
	var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color("#304457");e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("#faf5ed");e.ambient_light_energy=.93
	var world:=WorldEnvironment.new();world.environment=e;rig_scene.add_child(world)
	light(rig_scene,Vector3(-2,4,2.7),Color("#fff4d8"),1.45)
	light(rig_scene,Vector3(2.7,3.,-3.5),Color("#cfe6ff"),1.2)
	light(rig_scene,Vector3(1.7,1.2,2.),Color("#e4f4ff"),.55)
	var actor:=NPC.new();rig_scene.add_child(actor);actor.configure("survivor_male_01")
	var cam:=Camera3D.new();rig_scene.add_child(cam);cam.current=true;cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=1.83
	var meta=JSON.parse_string(FileAccess.get_file_as_string(dst.path_join("../dense2/Native.json")));var diff={}
	for action:String in ["chop","mine"]:
		var file=FileAccess.open(dst.path_join("../dense2/"+action+".bin"),FileAccess.READ)
		var block:=2+12*actor.skeleton.get_bone_count()
		var data:PackedFloat32Array=file.get_buffer(file.get_length()).to_float32_array();file.close()
		for phase:float in [.32,.61,.86]:
			var k:=0
			while k+1 < data.size()/block and data[k*block+1]<phase:k+=1
			var measured:float=data[k*block+1]
			actor.pose(action,measured,true)
			var held:Node3D = actor.tool if action=="chop" else actor.mining_tool
			var rig:Skeleton3D=actor.skeleton
			var to_actor:Transform3D=rig.global_transform.affine_inverse()*held.global_transform
			var max_author_difference:=0.
			for bone in rig.get_bone_count():
				var start:=k*block+2+bone*12
				var parts: Array[Vector3]=[]
				for axis in 4:
					var i:=start+axis*3
					parts.append(Vector3(data[i],data[i+1],data[i+2]))
				var snapshot:=Transform3D(Basis(parts[0],parts[1],parts[2]),parts[3])
				var target:=to_actor*snapshot
				var n:=rig.get_bone_global_pose(bone)
				max_author_difference=maxf(max_author_difference,n.origin.distance_to(target.origin))
				rig.set_bone_global_pose(bone,target)
			rig.force_update_all_bone_transforms()
			var foc:=Vector3(0.,.73,.06)
			var angles: Array=[0,45,90,135,180,270,900,904,905] if phase==.61 else [34]
			for angle:int in angles:
				var center:=foc
				var orbit:=Vector3(0.,.65,3.7).rotated(Vector3.UP,deg_to_rad(angle))
				cam.size=1.83
				if angle==900: orbit=Vector3(0.,3.7,.7)
				if angle in [904,905]:
					var left:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("Palm.L")).origin)
					var right:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("Palm.R")).origin)
					center=(left+right)*.5+Vector3.UP*.035
					cam.size=.91
					orbit=Vector3(0.,.55,3.7).rotated(Vector3.UP,deg_to_rad(-22. if angle==904 else 142.))
				cam.global_position=center+orbit
				cam.look_at(center,Vector3.UP);cam.force_update_transform()
				RenderingServer.camera_set_transform(cam.get_camera_rid(),cam.global_transform)
				await process_frame
				RenderingServer.force_draw(false)
				var img:=root.get_texture().get_image();img.save_jpg(dst.path_join("%s-%02d-%03d.jpg"%[action,roundi(phase*100),angle]),.94)
			diff[action+str(phase)]={"max_reconstructed_origin_difference_m_before_applying_measured_matrices":max_author_difference,"source_phase":measured,"recorded_bone_count":rig.get_bone_count()}
	var out:=FileAccess.open(dst.path_join("Pose-replay.json"),FileAccess.WRITE);out.store_string(JSON.stringify({"native_route_body":meta.body,"renderer":RenderingServer.get_video_adapter_name(),"recorded_to_native_replay":diff} ,"  "));out.close()
	quit()
