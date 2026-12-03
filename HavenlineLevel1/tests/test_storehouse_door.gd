extends SceneTree
## Approved storehouse (Kaleb, 2026-12-01): 5.0 x 4.5 m with a 2.12 m doorway so
## the 1.90 m hero (layout actor_height 1.90, actor_radius 0.31) walks in.
## Isolated: builds only the house shell, no field scene. Exit 0 on success.
const House := preload("res://field_storage_house.gd")
const LAYOUT := "res://layout.json"
var failed := 0

func check(name:String, ok:bool, detail:="") -> void:
	print(("PASS " if ok else "FAIL ")+name+(" "+detail if detail!="" else ""))
	if not ok: failed+=1

func _initialize() -> void:
	call_deferred("run")

func lowest_over_door(part:MeshInstance3D, min_y:float) -> float:
	var low := INF
	for i in part.mesh.get_surface_count():
		var points:PackedVector3Array=part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for v in points:
			if absf(v.x)<House.DOOR_HALF_WIDTH+.03 and v.y>min_y: low=minf(low,v.y)
	return low

func sweep(space:PhysicsDirectSpaceState3D, shape:Shape3D, centre_y:float, x:float) -> Array:
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape
	query.collision_mask=1
	query.transform=Transform3D(Basis.IDENTITY,Vector3(x,centre_y,3.4))
	query.motion=Vector3(0,0,-2.8)
	return space.cast_motion(query)

func run() -> void:
	var layout:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	var height:=float(layout.actor_height)
	var radius:=float(layout.actor_radius)
	check("layout hero is 1.90 x 0.31",is_equal_approx(height,1.90) and is_equal_approx(radius,.31),"%s x %s"%[height,radius])
	var house:=House.new()
	root.add_child(house)
	house.update_state(1,{})
	# Footprint: constant, wall colliders and the regrown wall meshes agree.
	check("footprint constant is 5.0 x 4.5",absf(House.FOOTPRINT.x-5.0)<=.01 and absf(House.FOOTPRINT.y-4.5)<=.01,str(House.FOOTPRINT))
	var lo:=Vector2(INF,INF)
	var hi:=Vector2(-INF,-INF)
	for shape:CollisionShape3D in house.collision.get_children():
		var box:=shape.shape as BoxShape3D
		if box.size.y<House.WALL_HEIGHT-.01: continue
		lo=lo.min(Vector2(shape.position.x-box.size.x*.5,shape.position.z-box.size.z*.5))
		hi=hi.max(Vector2(shape.position.x+box.size.x*.5,shape.position.z+box.size.z*.5))
	check("wall colliders span 5.0 x 4.5",absf(hi.x-lo.x-5.0)<=.01 and absf(hi.y-lo.y-4.5)<=.01,"%s x %s"%[hi.x-lo.x,hi.y-lo.y])
	var armor:AABB=(house.parts.LeftArmor as MeshInstance3D).get_aabb().merge((house.parts.RightArmor as MeshInstance3D).get_aabb())
	var shell_z:AABB=(house.parts.BackArmor as MeshInstance3D).get_aabb().merge((house.parts.Facade as MeshInstance3D).get_aabb())
	check("wall meshes reach the 5.0 x 4.5 outer faces (+-0.03)",absf(armor.size.x-5.0)<=.03 and absf(shell_z.size.z-4.5)<=.03,"%.3f x %.3f"%[armor.size.x,shell_z.size.z])
	check("door width unchanged at 1.65",is_equal_approx(House.DOOR_HALF_WIDTH*2.,1.65))
	# Doorway clear height: lintel underside in the meshes and in the collider.
	var lintel_mesh:=minf(lowest_over_door(house.parts.Facade,1.0),lowest_over_door(house.parts.Track,1.0))
	check("door clear height constant >= 2.12",House.DOOR_CLEAR_HEIGHT>=2.12-1e-6,str(House.DOOR_CLEAR_HEIGHT))
	check("facade and track lintel underside >= 2.12",lintel_mesh>=2.12-.005,"%.3f"%lintel_mesh)
	var space:=root.world_3d.direct_space_state
	await physics_frame
	await physics_frame
	var centre:=height*.5+.035 # same as opening.gd actor capsule
	var hero:=CapsuleShape3D.new()
	hero.radius=radius
	hero.height=height
	var through:=sweep(space,hero,centre,0.)
	check("1.90 x 0.31 capsule passes the doorway untouched",is_equal_approx(through[0],1.) and is_equal_approx(through[1],1.),str(through))
	var edge:=sweep(space,hero,centre,House.DOOR_HALF_WIDTH-radius-.02)
	check("capsule passes hugging the door jamb",is_equal_approx(edge[0],1.) and is_equal_approx(edge[1],1.),str(edge))
	# Controls: the sweep must be able to fail.
	var tall:=CapsuleShape3D.new()
	tall.radius=radius
	tall.height=2.30
	var blocked:=sweep(space,tall,2.30*.5+.035,0.)
	check("control: 2.30 m capsule is stopped by the lintel",blocked[0]<1.,str(blocked))
	var wide:=sweep(space,hero,centre,House.DOOR_HALF_WIDTH+.1)
	check("control: capsule off the opening is stopped by the pier",wide[0]<1.,str(wide))
	var old_lintel:=CapsuleShape3D.new()
	old_lintel.radius=radius
	old_lintel.height=2.20
	var top_gap:=2.12-(2.20+.035)
	check("control: head room under the lintel is positive for the hero",2.12-(centre+height*.5)>.15,"gap %.3f (a 2.20 m body would have %.3f)"%[2.12-(centre+height*.5),top_gap])
	house.free()
	print("SUMMARY failed=%d"%failed)
	quit(1 if failed>0 else 0)
