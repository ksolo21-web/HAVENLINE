extends "res://tests/qa_t11_live_shelter_inspection.gd"
const Baked=preload("res://tests/t11_baked_shelter_camera.gd")
var verified_mesh:Mesh
var linked:Array=[]
const EPS:=.00001

func inspection_instance():
	var opt:=Baked.new()
	verify("bind exact source-approved starter",opt.bind_verified_starter(verified_mesh,ASSET_SHA))
	linked.append(opt)
	return opt

func oracle(node:MeshInstance3D,basis:Basis)->Rect2:
	var lo:=Vector2.INF
	var hi:=-Vector2.INF
	for surface in node.mesh.get_surface_count():
		var vertices:PackedVector3Array=node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for p in vertices:
			var v:=CampCamera.screen_offset(node.global_transform*p,basis)
			lo=lo.min(v)
			hi=hi.max(v)
	return Rect2(lo,hi-lo)

func close_rect(a:Rect2,b:Rect2)->bool:
	return a.position.distance_to(b.position)<EPS and a.end.distance_to(b.end)<EPS

func extra_projection_trials(mesh:MeshInstance3D)->void:
	# The base scene script verified the file digest and imported this scene's
	# only authored mesh, before calling this read-only rehearsal hook.
	verified_mesh=mesh.mesh
	await super(mesh)
	verify("all four whole-scene 2x demonstrations use four baked support points",linked.size()==4 and linked.all(func(item):return item.baked_builds==1 and item.full_scan_builds==0 and item.visited_vertices==4))
	linked.clear()
	var probe:=Baked.new()
	probe.target=mesh
	var original_pose:=mesh.global_transform
	var original_mesh:=mesh.mesh
	var basis:Basis=field.camera.global_basis
	verify("unknown digest never binds the starter manifest",not probe.bind_verified_starter(original_mesh,""))
	verify("exact imported starter binds",probe.bind_verified_starter(original_mesh,ASSET_SHA))
	var started:=Time.get_ticks_usec()
	var actual:=probe._mesh_projection(basis)
	var baked_us:=Time.get_ticks_usec()-started
	started=Time.get_ticks_usec()
	var expected:=oracle(mesh,basis)
	var oracle_us:=Time.get_ticks_usec()-started
	verify("baked rectangle matches independent 83,571-vertex oracle",close_rect(actual,expected) and probe.visited_vertices==4 and probe.full_scan_builds==0)
	var moves:=[Vector3(.31,.22,.48),Vector3(-4.5,0.,3.2),Vector3(18.5,-2.,-4.)]
	for delta:Vector3 in moves:
		mesh.global_transform.origin=original_pose.origin+delta
		actual=probe._mesh_projection(basis)
		verify("translated authored rectangle "+str(delta),close_rect(actual,oracle(mesh,basis)))
	verify("arbitrary translations never rescan starter vertices",probe.baked_builds+probe.hull_builds==4 and probe.visited_vertices<=4*326 and probe.full_scan_builds==0)
	var count:=probe.projection_builds
	probe._mesh_projection(basis)
	verify("unchanged instance, basis and pose reuses cache",probe.projection_builds==count)
	mesh.global_transform=original_pose
	var alternative:=basis.rotated(Vector3.UP,.125)
	actual=probe._mesh_projection(alternative)
	verify("alternate camera basis uses the exact offline convex hull",close_rect(actual,oracle(mesh,alternative)) and probe.hull_builds>0 and probe.full_scan_builds==0)
	mesh.global_transform.basis=original_pose.basis.scaled(Vector3.ONE*1.12)
	actual=probe._mesh_projection(basis)
	verify("alternate mesh scale keeps oracle parity without full scan",close_rect(actual,oracle(mesh,basis)) and probe.full_scan_builds==0)
	mesh.global_transform=original_pose
	var before_swap:=probe._mesh_projection(basis)
	var pose_before_swap:=mesh.global_transform
	var witness:=BoxMesh.new()
	witness.size=Vector3(3.2,1.2,.7)
	mesh.mesh=witness
	actual=probe._mesh_projection(basis)
	verify("distinct same-position mesh invalidates and uses exact witness bounds",not close_rect(before_swap,actual) and close_rect(actual,oracle(mesh,basis)) and probe.full_scan_builds==1 and mesh.global_transform==pose_before_swap)
	var witness_first:=actual
	witness.size=Vector3(4.1,.7,1.3)
	actual=probe._mesh_projection(basis)
	verify("in-place witness change invalidates current mesh cache",not close_rect(witness_first,actual) and close_rect(actual,oracle(mesh,basis)) and probe.full_scan_builds==2)
	mesh.mesh=original_mesh
	actual=probe._mesh_projection(basis)
	verify("original resource rebound after witness restores authored bounds",close_rect(actual,before_swap) and probe.baked_builds+probe.hull_builds==8)
	original_mesh.emit_changed()
	actual=probe._mesh_projection(basis)
	verify("resource mutation notification discards staged bake",close_rect(actual,oracle(mesh,basis)) and probe.full_scan_builds==3)
	probe.detach()
	print("T11_BAKED_PROJECTION_QA "+JSON.stringify({"source_sha":ASSET_SHA,"single_call_us":{"supports":baked_us,"oracle":oracle_us},"scope":"headless test only; not player-frame performance","fixed_support_builds":probe.baked_builds,"hull_support_builds":probe.hull_builds,"fallback_builds":probe.full_scan_builds,"vertices_visited":probe.visited_vertices}))
