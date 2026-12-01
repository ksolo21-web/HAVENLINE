extends "res://tests/qa_t11_basic_placement.gd"
const P := preload("res://field_progression.gd")

func coords(p: Vector3) -> Array:
	return [snappedf(p.x,.001),snappedf(p.y,.001),snappedf(p.z,.001)]

func refinery_intersections(path: PackedVector3Array, refinery: Node3D) -> Array:
	var result: Array=[]
	for node in refinery.get_children():
		if not node is MeshInstance3D or node.mesh == null:continue
		var box: AABB = node.global_transform * node.get_aabb()
		for i in range(1,path.size()):
			var contact: Variant=box.intersects_segment(path[i-1],path[i])
			if contact!=null:
				result.append({"segment":i-1,"point":coords(contact),"part_bounds_center":coords(box.get_center()),"part_bounds_size":coords(box.size)})
	return result

func writer(_profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker","saw_bench","quarry_drill",P.SUPPLY_LINE,P.FOOD_LINE]:
		open_site(id)
	var conveyors=field.settlement_loop.conveyors
	conveyors._layout_changed()
	conveyors.refresh_paths()
	var net=conveyors.network
	var ports := {
		"utility_in":net.storage_port("wood",true),
		"utility_out":net.storage_port("wood",false),
		"prepared_in":net.storage_port("meal",true),
		"prepared_out":net.storage_port("meal",false),
		"raw_meat_out":net.storage_port("meat",false),
	}
	var origin: Vector3=field.depot.house.global_position
	verify("paid native camp builds all eight conveyor routes",net.routes.size()==8 and not field.persist_blocked)
	verify("five actual model-space ports are distinct on three warehouse faces",ports.values().all(func(v):return ports.values().count(v)==1) and ports.raw_meat_out.x>origin.x and ports.utility_in.x<origin.x and ports.prepared_in.z<origin.z)
	if checks.values().has(false):return
	var ports_used:Dictionary={}
	for key in ports:
		var found: Array=[]
		var mark:Vector3=ports[key]
		for lane in net.routes:
			var route:PackedVector3Array=net.routes[lane]
			if route[0].distance_to(mark)<.001 or route[-1].distance_to(mark)<.001:found.append(lane)
		ports_used[key]=found
	verify("raw-meat dock is a separate routed mouth, not a label on the utility port",ports_used.raw_meat_out==["meat"] and ports_used.utility_out.has("wood") and ports_used.utility_out.has("stone") and ports_used.utility_in.has("planks") and ports_used.utility_in.has("blocks"))
	var hits:Dictionary={}
	for lane in ["wood","stone","meat","planks","blocks","stored_meal","meal_to_store"]:
		var path:PackedVector3Array=net.local_transfer(lane)
		hits[lane]=refinery_intersections(path,field.depot.refinery)
	verify("refinery fixture has its native warehouse model",field.depot.refinery.get_child_count()==4 and field.depot.refinery.get_parent()==field.depot.house)
	var port_rows:Dictionary={}
	for key in ports: port_rows[key]={"local_xyz_m":coords(ports[key]-origin),"live_routes":ports_used[key]}
	report={"ports":port_rows,"refinery_local_xyz_m":coords(field.depot.refinery.global_position-origin),"route_vs_refinery_mesh_bbox_hits":hits}
