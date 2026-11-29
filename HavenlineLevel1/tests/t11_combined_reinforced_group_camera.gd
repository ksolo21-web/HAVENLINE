extends "res://tests/t11_combined_inspection_camera.gd"
## Unpriced QA-only exact projection of both authored mesh nodes.
var observed_nodes: Array[MeshInstance3D] = []

func _mesh_projection(basis: Basis) -> Rect2:
	# Meshes are created once in each cold rehearsal, and never changed.
	# A transform/basis is permitted only during fixture initialization.
	var pose := target.global_transform
	if projection_builds > 0 and cached_basis == basis and cached_mesh_pose == pose:
		return cached_quad
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for part in observed_nodes:
		var pose_to_world := part.global_transform
		for i in part.mesh.get_surface_count():
			var vertices: PackedVector3Array = part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for vertex in vertices:
				var point := screen_offset(pose_to_world * vertex,basis)
				lo = lo.min(point)
				hi = hi.max(point)
	cached_basis = basis
	cached_mesh_pose = pose
	cached_quad = Rect2(lo,hi-lo)
	projection_builds += 1
	return cached_quad
