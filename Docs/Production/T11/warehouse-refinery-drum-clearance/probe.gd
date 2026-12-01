extends "res://tests/qa_t11_basic_placement.gd"
const P := preload("res://field_progression.gd")

func coords(p: Vector3) -> Array:
	return [snappedf(p.x,.001),snappedf(p.y,.001),snappedf(p.z,.001)]

const Art := preload("res://field_art.gd")

func enclosure_boxes(node: Node3D) -> Array[AABB]:
	var boxes:Array[AABB]=[]
	for part in node.get_children():
		if part is MeshInstance3D and part.mesh:
			boxes.append(part.global_transform*part.get_aabb())
	return boxes

func cargo_positions(belts, lane:String, path:PackedVector3Array) -> Array[AABB]:
	var native:Node3D=belts.goods[lane]
	var boxes:Array[AABB]=[]
	Art._bounds(native,BasisTransform(native.transform),boxes)
	var local:=boxes[0]
	for box in boxes:local=local.merge(box)
	var out:Array[AABB]=[]
	var length:float=belts.lengths[lane]
	# Call native placement over the real full route to preserve its corner
	# tangent. Only retain samples in the last/first local warehouse leg.
	var local_len:=0.
	for i in range(1,path.size()):local_len+=path[i-1].distance_to(path[i])
	var outbound:=lane in ["wood","stone","meat","stored_meal"]
	var lo:=0. if outbound else maxf(0.,1.-local_len/length)
	var hi:=minf(1.,local_len/length) if outbound else 1.
	var count:=ceili((hi-lo)*length/.01)
	for i in range(count+1):
		var t:=lerpf(lo,hi,i/float(maxi(1,count)))
		belts._place_cargo(lane,native,t)
		out.append(native.global_transform*local)
	return out

func BasisTransform(_unused:Transform3D) -> Transform3D:
	# _bounds includes the root's transform. Reset the cargo anchor before
	# measuring; it will be placed along the genuine route right afterwards.
	return _unused.affine_inverse()

func intersects(cargo:Array, parts:Array[AABB], shift:Vector3, envelope:=0.) -> int:
	var hits:=0
	for pose in cargo:
		for part in parts:
			if pose.intersects(AABB(part.position+shift,part.size).grow(envelope)):
				hits+=1
				break
	return hits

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

	var boxes:=enclosure_boxes(field.depot.refinery)
	var positions:Dictionary={}
	var baseline:Dictionary={}
	var candidates:Dictionary={}
	for lane:String in ports_used.utility_in+ports_used.utility_out+ports_used.raw_meat_out+ports_used.prepared_in+ports_used.prepared_out:
		positions[lane]=cargo_positions(conveyors,lane,net.local_transfer(lane))
		var current:=intersects(positions[lane],boxes,Vector3.ZERO)
		baseline[lane]={"samples":positions[lane].size(),"colliding":current,"touches_first_sample":intersects([positions[lane][0]],boxes,Vector3.ZERO)>0,"touches_last_sample":intersects([positions[lane].back()],boxes,Vector3.ZERO)>0}

	var house:Node3D=field.depot.house
	var refinery:Node3D=field.depot.refinery
	var door_boxes:Array[AABB]=[]
	var saved_slide:float=house.open_amount
	for i in range(41):
		house.open_amount=i/40.
		house._apply()
		for key in ["DoorLeft","DoorRight","DoorLeftArmor","DoorRightArmor","CutDoorLeft","CutDoorRight"]:
			var mesh:MeshInstance3D=house.parts[key]
			door_boxes.append(mesh.global_transform*mesh.get_aabb())
	house.open_amount=saved_slide
	house._apply()
	verify("both ordinary and cutaway leaves are sampled over their full native slide",door_boxes.size()==246)
	var approach:Vector3=field.depot.APRON+Vector3(0,0,2.07)
	field.actor.global_position=approach
	field.previous_dry_position=approach
	supply("crude_oil",1)
	field.carry.sync(true)
	field._persist_world()
	field.set_physics_process(true)
	field.carry.set_physics_process(true)
	var flight_boxes:Array[AABB]=[]
	var flight_id:=-1
	var tile:Vector3=field.depot.SITE+Vector3(.03,0,.43)
	var stocked:AABB
	for tick in 280:
		move_to([tile.x,tile.z],.18)
		for f:Dictionary in field.carry.flights:
			if f.kind=="crude_oil" and f.to==field.carry.STOCK:
				flight_id=f.sequence
				flight_boxes.append(model_box(f.mesh))
		if field.inventory.stored.crude_oil==1:
			for unit:Node3D in field.carry.pieces["storage/crude_oil"]:
				if unit.is_visible_in_tree():
					stocked=model_box(unit)
					break
			if stocked.has_volume():break
		await physics_frame
	steer(Vector2.ZERO)
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var resting_model:Node3D=Art.make("crude_oil")
	refinery.add_child(resting_model)
	resting_model.global_transform=Transform3D(Basis.IDENTITY,field.carry._place(field.carry.STOCK,"crude_oil",0))
	var shelf_box:=model_box(resting_model)
	refinery.remove_child(resting_model)
	resting_model.free()
	verify("native transfer arrives at the oil bay, with many actual flight poses logged",flight_id>=0 and flight_boxes.size()>6 and field.inventory.stored.crude_oil==1 and shelf_box.has_volume())
	for dz:float in [.60,.63,.66,.69]:
		var shift:=Vector3(0,0,dz)
		var affected:Array=[]
		for lane in positions:
			if intersects(positions[lane],boxes,shift,.02)>0:affected.append(lane)
		candidates[str(dz)]={"affected_belts":affected,"door_sweep_overlaps":intersects(door_boxes,boxes,shift,.02),"native_drum_flight_overlaps":intersects(flight_boxes,boxes,shift,.02),"resting_crude_target_overlaps":intersects([shelf_box],boxes,shift,.02),"rendered_stock_overlaps":intersects([stocked],boxes,shift,.02) if stocked.has_volume() else null}
	report={"candidates":candidates,"flight_samples":flight_boxes.size(),"shelf_target_center":coords(shelf_box.get_center()),"actual_visible_stock_sample":stocked.has_volume(),"door_samples":door_boxes.size(),"tier":house.tier,"current_tree":"98452ed03810338e1c18132a50ea97e09cb99bc2"}

func model_box(model:Node3D)->AABB:
	var packed:Array[AABB]=[]
	var before:Transform3D=model.transform
	Art._bounds(model,model.global_transform*before.affine_inverse(),packed)
	var combined:=packed[0]
	for box in packed:combined=combined.merge(box)
	return combined
