extends "res://tests/t11_objective_anchor_restore_camera.gd"
## Isolated QA adapter over the real combined camera.
const BakedProjector = preload("res://tests/t11_baked_shelter_camera.gd")
const PINNED_VERTICES := 83571
const PINNED_STREAM_SHA := "2215bae6853b7561ae330c2639c6d52a644ca6175d40913b45f10b795e90f830"
var projection := BakedProjector.new()
var optimized := true
var admission_us := 0
var admission_ok := false

func admit_mesh(mesh: Mesh) -> bool:
	# Check the actual imported geometry, not a caller's claimed file digest.
	if not mesh is ArrayMesh:
		return false
	var hash := HashingContext.new()
	if hash.start(HashingContext.HASH_SHA256) != OK:
		return false
	var count := 0
	for surface in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		count += vertices.size()
		if count > PINNED_VERTICES:
			return false
		var bytes := vertices.to_byte_array()
		if bytes.size() != 12 * vertices.size() or hash.update(bytes) != OK:
			return false
	if count != PINNED_VERTICES or hash.finish().hex_encode() != PINNED_STREAM_SHA:
		return false
	return projection.bind_verified_starter(mesh, BakedProjector.STARTER_SHA)

func attach(world: Node, authored: MeshInstance3D, doorstep: Vector2) -> void:
	super(world, authored, doorstep)
	projection.target = authored
	if optimized:
		var start := Time.get_ticks_usec()
		admission_ok = admit_mesh(authored.mesh)
		admission_us = Time.get_ticks_usec() - start

func _mesh_projection(basis: Basis) -> Rect2:
	if not optimized:
		return super(basis)
	var result := projection._mesh_projection(basis)
	projection_builds = projection.projection_builds
	return result

func detach() -> void:
	projection.detach()
	projection.target = null
	super()
