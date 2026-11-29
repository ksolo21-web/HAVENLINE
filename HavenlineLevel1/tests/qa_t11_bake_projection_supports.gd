extends "res://tests/qa_t11_shelter_placement.gd"
## Offline authoring probe. Uses the same verified GLB and engine import/pose
## as the QA scene. Never loaded by the inspection camera or the game.
func _pack(v:Vector3) -> Array:
	return [v.x,v.y,v.z]

func extra_projection_trials(mesh:MeshInstance3D) -> void:
	var pose:=mesh.global_transform
	var basis:Basis=field.camera.global_basis
	var low:=Vector2.INF
	var high:=-Vector2.INF
	var supports:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
	var vertices:=0
	for surface in mesh.mesh.get_surface_count():
		var points:PackedVector3Array=mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex in points:
			vertices+=1
			var v:=CampCamera.screen_offset(pose.basis*vertex,basis)
			if v.x<low.x:
				low.x=v.x
				supports[0]=vertex
			if v.y<low.y:
				low.y=v.y
				supports[1]=vertex
			if v.x>high.x:
				high.x=v.x
				supports[2]=vertex
			if v.y>high.y:
				high.y=v.y
				supports[3]=vertex
	verify("offline projection bake contains authored vertices",vertices>4)
	print("T11_PROJECTION_SUPPORTS "+JSON.stringify({
		"version":1,"asset_sha256":ASSET_SHA,
		"camera_basis":[_pack(basis.x),_pack(basis.y),_pack(basis.z)],
		"mesh_basis":[_pack(pose.basis.x),_pack(pose.basis.y),_pack(pose.basis.z)],
		"supports":supports.map(_pack),"authored_vertex_count":vertices,
	}, "", true, true))
