extends SceneTree
const Hit = preload("res://field_hit_point.gd")

func _initialize() -> void:
	var checks := {}
	var mesh := BoxMesh.new()
	mesh.size = Vector3(.5,2.,.5)
	var shape := {"faces":mesh.generate_triangle_mesh(),"bounds":mesh.get_aabb(),"transform":Transform3D(Basis.IDENTITY,Vector3(0,1.,1.))}
	var body := Hit.profile(1.90)
	var cut := Hit.solve(body,Vector3.ZERO,Vector3.BACK,shape,false)
	checks.deterministic = cut.ok and cut == Hit.solve(body,Vector3.ZERO,Vector3.BACK,shape,false)
	checks.surface = cut.ok and is_equal_approx(cut.point.z,.75) and cut.normal.dot(Vector3.FORWARD) > .99
	var short_actor := Hit.solve(Hit.profile(1.55),Vector3.ZERO,Vector3.BACK,shape,false)
	checks.height_adapts = short_actor.ok and short_actor.height < cut.height
	var pick := Hit.solve(body,Vector3.ZERO,Vector3.BACK,shape,true)
	checks.mining_band = pick.ok and pick.height < cut.height
	var behind := Hit.solve(body,Vector3.ZERO,Vector3.FORWARD,shape,true)
	checks.facing = not behind.ok and behind.reason == "target outside facing gate"
	shape.transform.origin.z = 4.
	var far := Hit.solve(body,Vector3.ZERO,Vector3.BACK,shape,false)
	checks.unreachable = not far.ok and far.reason == "target outside strike reach" and not far.point.is_finite()
	shape.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(1.,.15,1.)),Vector3(0,.15,.58))
	var low := Hit.solve(body,Vector3.ZERO,Vector3.BACK,shape,false)
	checks.low = low.ok and low.height < .30 and low.height > .27
	print("HIT_SOLVER ",JSON.stringify(checks))
	quit(int(false in checks.values()))
