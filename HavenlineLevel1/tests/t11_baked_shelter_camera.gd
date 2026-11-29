extends "res://tests/t11_shelter_inspection_camera.gd"
## Test-only orthographic projection viability. No live placement/purchase.
## The checked-in support points belong to the exact, source-verified GLB only.
const BAKE_FILE := "res://tests/fixtures/t11_shelter/starter_projection_supports.json"
const STARTER_SHA := "78e8483453aabff0a2321a85bf27c00106268133cbc82642f993fb0259c17151"
const BAKE_SHA := "9668f2712d6c4d3b3e77b6335eb012172885fce6c176dafed54452a0c1f6ce0a"
var hull_vertices:PackedVector3Array
var baked_vertices:PackedVector3Array
var baked_camera_basis:=Basis.IDENTITY
var baked_mesh_basis:=Basis.IDENTITY
var registered_mesh_id:=0
var watched:WeakRef
var cache_watched:WeakRef
var cached_mesh_id:=0
var cache_valid:=false
var baked_builds:=0
var hull_builds:=0
var full_scan_builds:=0
var visited_vertices:=0

static func _vec(a:Array)->Vector3:
	return Vector3(float(a[0]),float(a[1]),float(a[2]))

static func _basis(a:Array)->Basis:
	return Basis(_vec(a[0]),_vec(a[1]),_vec(a[2]))

func _stop_watching()->void:
	if watched:
		var resource:Mesh=watched.get_ref()
		if resource and resource.changed.is_connected(_mesh_changed):
			resource.changed.disconnect(_mesh_changed)
	watched=null

func _track_cache_resource(mesh:Mesh)->void:
	var previous:Mesh=cache_watched.get_ref() if cache_watched else null
	if previous==mesh:return
	if previous and previous.changed.is_connected(_cache_resource_changed):
		previous.changed.disconnect(_cache_resource_changed)
	cache_watched=weakref(mesh) if mesh else null
	if mesh: mesh.changed.connect(_cache_resource_changed)

func _cache_resource_changed()->void:
	cache_valid=false

func detach()->void:
	_stop_watching()
	_track_cache_resource(null)
	registered_mesh_id=0
	cache_valid=false
	super()

func _mesh_changed()->void:
	# In-place mutation of a bound mesh must not retain starter supports.
	registered_mesh_id=0
	cache_valid=false

func bind_verified_starter(mesh:Mesh, imported_file_sha:String)->bool:
	_stop_watching()
	registered_mesh_id=0
	cache_valid=false
	baked_vertices.clear()
	hull_vertices.clear()
	if mesh==null or imported_file_sha!=STARTER_SHA: return false
	if FileAccess.get_sha256(BAKE_FILE)!=BAKE_SHA: return false
	var manifest=JSON.parse_string(FileAccess.get_file_as_string(BAKE_FILE))
	if not manifest is Dictionary or manifest.get("version")!=1 or manifest.get("asset_sha256")!=STARTER_SHA:
		return false
	baked_camera_basis=_basis(manifest.camera_basis)
	baked_mesh_basis=_basis(manifest.mesh_basis)
	for row:Array in manifest.supports:
		baked_vertices.append(_vec(row))
	for row:Array in manifest.hull_vertices:
		hull_vertices.append(_vec(row))
	if baked_vertices.size()!=4 or hull_vertices.size()!=manifest.hull_vertex_count: return false
	registered_mesh_id=mesh.get_instance_id()
	watched=weakref(mesh)
	mesh.changed.connect(_mesh_changed)
	return true

func _mesh_projection(basis:Basis)->Rect2:
	var mesh:=target.mesh
	var id:=mesh.get_instance_id() if mesh!=null else 0
	var pose:=target.global_transform
	if cache_valid and cached_mesh_id==id and cached_basis==basis and cached_mesh_pose==pose:
		return cached_quad
	_track_cache_resource(mesh)
	var lo:=Vector2.INF
	var hi:=-Vector2.INF
	# Fixed directions use four exact support points; an alternate finite
	# affine transform uses the complete offline hull to preserve extrema.
	if id!=0 and id==registered_mesh_id and basis.is_finite() and pose.is_finite():
		var fixed:=basis==baked_camera_basis and pose.basis==baked_mesh_basis
		var points:=baked_vertices if fixed else hull_vertices
		if fixed: baked_builds+=1
		else: hull_builds+=1
		visited_vertices+=points.size()
		for vertex in points:
			var point:=screen_offset(pose*vertex,basis)
			lo=lo.min(point)
			hi=hi.max(point)
	elif mesh!=null:
		full_scan_builds+=1
		for surface in mesh.get_surface_count():
			var points:PackedVector3Array=mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			visited_vertices+=points.size()
			for vertex in points:
				var point:=screen_offset(pose*vertex,basis)
				lo=lo.min(point)
				hi=hi.max(point)
	cached_basis=basis
	cached_mesh_pose=pose
	cached_mesh_id=id
	cached_quad=Rect2(lo,hi-lo) if lo.is_finite() else Rect2()
	cache_valid=true
	projection_builds+=1
	return cached_quad
