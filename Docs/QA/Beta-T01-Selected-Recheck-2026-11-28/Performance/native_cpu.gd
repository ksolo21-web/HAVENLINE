extends "res://tests/qa_snow_truck.gd"

var samples := maxi(3, int(OS.get_environment("C6_SAMPLES")))
var profile := int(OS.get_environment("C6_PRESET"))
var measuring := false
var edges: Array = []
var routes := {
	"founding_clearing": Vector3(0,.008,2.4),
	"west_forest": Vector3(-12.6,.008,12.0),
	"east_crowd": Vector3(13.9,.008,10.5),
	"south_gate": Vector3(-1.,.008,5.8)
}

func first_line(path: String) -> String:
	var handle := FileAccess.open(path, FileAccess.READ)
	return handle.get_line() if handle else ""

func submit_edge(label:String)->void:
	if not measuring:return
	var cpu:=int(first_line("/proc/thread-self/schedstat").get_slice(" ",0))
	var tid:=int(first_line("/proc/thread-self/stat").get_slice(" ",0))
	edges.append([label,cpu,tid])

func task_cpu() -> Dictionary:
	var ids := DirAccess.get_directories_at("/proc/self/task")
	var output := {}
	for id in ids:
		var base := "/proc/self/task/"+id+"/"
		var raw := first_line(base+"schedstat")
		if raw.is_empty(): continue
		output[id] = [int(raw.get_slice(" ",0)),first_line(base+"comm")]
	return output

func status_kib() -> Dictionary:
	var handle := FileAccess.open("/proc/self/status",FileAccess.READ)
	var values := {}
	if handle:
		for i in 160:
			var line := handle.get_line()
			if line.begins_with("VmRSS:") or line.begins_with("VmHWM:"):
				values[line.get_slice(":",0)] = int(line.get_slice(":",1).strip_edges().get_slice(" ",0))
			if values.size()==2: break
	return values

func difference(before: Dictionary, after: Dictionary) -> Dictionary:
	var caller := OS.get_process_id()
	var main_ns := 0
	var driver_ns := 0
	var non_raster_ns := 0
	var names := {}
	for id: String in before:
		if not after.has(id):continue
		var ns: int = int(after[id][0])-int(before[id][0])
		var name: String = before[id][1]
		names[name] = int(names.get(name,0)) + ns
		if int(id)==caller:main_ns=ns
		if name.begins_with("llvmpipe-"):
			driver_ns+=ns
		else:
			non_raster_ns+=ns
	return {"main_ms":main_ns/1e6,"all_non_llvmpipe_ms":non_raster_ns/1e6,
		"llvmpipe_workers_ms":driver_ns/1e6,"all_threads_ms":(non_raster_ns+driver_ns)/1e6,
		"cpu_ns_by_thread_name":names}

func wave() -> void:
	for enemy in field.enemies.duplicate():field.encounters._remove(enemy)
	for i in 4:
		var at:=Vector3(13.4+float(i%2)*2.,.008,2.+float(i/2)*2.)
		field.encounters.serial+=1
		field.encounters._add(at,i==3,field.encounters.serial,at)

func tree_counts() -> Dictionary:
	var materials := {}
	var rigs := 0
	var bodies := 0
	var npcs := 0
	for node: Node in field.find_children("*","Node3D",true,false):
		if node is Skeleton3D and node.is_visible_in_tree(): rigs+=1
		if node is PhysicsBody3D: bodies+=1
		if node is CharacterBody3D and node.is_visible_in_tree() and node!=field.actor: npcs+=1
		if not node.is_visible_in_tree(): continue
		var mesh: Mesh
		if node is MeshInstance3D: mesh=node.mesh
		if node is MultiMeshInstance3D and node.multimesh: mesh=node.multimesh.mesh
		if not mesh: continue
		for surface in mesh.get_surface_count():
			var material: Material=mesh.surface_get_material(surface)
			if node is MeshInstance3D: material=node.get_active_material(surface)
			if node.material_override: material=node.material_override
			if material: materials[material.get_instance_id()]=true
	return {"unoccluded_tree_material_upper_bound":materials.size(),"active_character_bodies_upper_bound":npcs,
		"visible_tree_rigs_upper_bound":rigs,"all_physics_bodies_upper_bound":bodies,
		"active_3d_physics_bodies":Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)}

func _initialize()->void:
	run.call_deferred()

func run()->void:
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	camera=field.camera
	truck=field.snow_truck
	RenderingServer.frame_pre_draw.connect(submit_edge.bind("before_viewports"))
	RenderingServer.frame_post_draw.connect(submit_edge.bind("after_viewports"))
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	origin=Vector2(root.get_visible_rect().size)*Vector2(.28,.71)
	for i in 12: await physics_frame
	field.graphics.set_preset(profile)
	var result:={}
	var populations:={}
	for route: String in routes:
		var only:=OS.get_environment("C6_ROUTE")
		if not only.is_empty() and route!=only:continue
		field.actor.global_position=routes[route]
		field.previous_dry_position=routes[route]
		if route=="south_gate":_assert("found and first expand",_fund("center_hearth") and _fund("expansion_1"))
		if route in ["east_crowd","south_gate"]:wave()
		for i in 90:await physics_frame
		RenderingServer.render_loop_enabled=true
		for i in 2:await process_frame
		var measurements:=[]
		for i in samples:
			var steps:=Engine.get_physics_frames()
			var frames:=Engine.get_process_frames()
			var before:=task_cpu()
			var start:=Time.get_ticks_usec()
			edges=[]
			measuring=true
			steer(_heading(Vector3.RIGHT) if i < samples-1 else Vector2.ZERO)
			await process_frame
			var end:=Time.get_ticks_usec()
			measuring=false
			var after:=task_cpu()
			var sample:=difference(before,after)
			if edges.size()==2 and edges[0][0]=="before_viewports" and edges[1][0]=="after_viewports" and edges[0][2]==OS.get_process_id() and edges[1][2]==OS.get_process_id():
				var render_ns: int=edges[1][1]-edges[0][1]
				sample["main_viewport_submission_ms"]=render_ns/1e6
				sample["main_outside_viewport_submission_ms"]=float(sample.main_ms)-render_ns/1e6
			sample["renderer_edges"]=edges.duplicate(true)
			sample.merge({"wall_ms":(end-start)/1000.,"physics_ticks":Engine.get_physics_frames()-steps,
				"process_ticks":Engine.get_process_frames()-frames,
				"viewport_cpu_ms":RenderingServer.viewport_get_measured_render_time_cpu(viewport),
				"viewport_gpu_ms":RenderingServer.viewport_get_measured_render_time_gpu(viewport),
				"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
				"texture_mib":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)/1048576.0,
				"memory_kib":status_kib()})
			measurements.append(sample)
		RenderingServer.render_loop_enabled=false
		result[route]=measurements
		populations[route]=tree_counts()
		populations[route].merge({"wolves":field.enemies.size(),"active_worker":int(field.survivor.can_defend()),
			"visible_owl":int(is_instance_valid(field.owl) and field.owl.is_visible_in_tree()),
			"customers":field.counter.queue.size()})
		print("C6_LAB_ROUTE ",route," ",JSON.stringify(measurements))
	print("C6_LAB ",JSON.stringify({"routes":result,"populations":populations,"renderer":RenderingServer.get_video_adapter_name(),
		"raster":[root.size.x,root.size.y],"preset":field.graphics.preset_name(),"scale_3d":root.scaling_3d_scale,
		"msaa":root.msaa_3d,"checks":checks,"view_source":FileAccess.get_sha256("res://field_resource_sightline.gd"),
		"geometry_source":FileAccess.get_sha256("res://assets/reference_forest/bank_pine_2.glb")}))
	await _close_field()
	quit(int(checks.values().has(false)))
