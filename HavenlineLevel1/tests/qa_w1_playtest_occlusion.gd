extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
var triangles := {}
var uncovered := 0
var crossings := 0
var deepest := 0.0

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_w1_playtest_occlusion.gd"): run.call_deferred()

func probe(part: Mesh, at: Transform3D, bounds: AABB, start: Vector3, end: Vector3, mask: int) -> void:
	if bounds.intersects_segment(start,end) == null: return
	if not triangles.has(part):
		var surfaces := []
		for index in part.get_surface_count():
			var geometry := SurfaceTool.new()
			geometry.create_from(part,index)
			surfaces.append(geometry.commit().generate_triangle_mesh())
		triangles[part] = surfaces
	var inv := at.affine_inverse()
	var local_end := inv * end
	var local_start := inv * start
	for index in part.get_surface_count():
		var hit: Dictionary = triangles[part][index].intersect_segment(local_end,local_start)
		if hit.is_empty(): continue
		var depth := start.distance_to(at * Vector3(hit.position))
		deepest = maxf(deepest,depth)
		crossings += 1
		if (mask & (2 << index)) == 0 or depth > 9.0: uncovered += 1

func run() -> void:
	var field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	field.set_physics_process(false)
	var sight = field.field_env.resource_sightline
	var tallest: Dictionary = field.forest.records[0]
	for row in field.forest.records:
		if row.bounds_extent.y > tallest.bounds_extent.y: tallest = row
	var center: Vector3 = tallest.transform.origin
	for zoom: float in [1.0,field.trial_camera.MAX_ZOOM]:
		field.set_zoom_ratio(zoom)
		var eye: Vector3 = field.camera.global_basis.z.normalized()
		for x in range(-10,11):
			for z in range(-10,11):
				var feet := center + Vector3(x*.5,0,z*.5)
				field.actor.global_position = feet
				field.camera.global_position = feet + field.camera_follow_offset
				field.forest._scan_sources()
				sight.update(field)
				for row in field.forest.records:
					if row.get("occupied",false): continue
					var bounds := AABB(row.bounds_center-row.bounds_extent,row.bounds_extent*2.0)
					for height: float in [.16,.95,1.75,1.90]:
						var start := feet+Vector3.UP*height
						var end := start+eye*eye.dot(field.camera.global_position-start)
						if row.proxy_visible:
							probe(row.source.multimesh.mesh,row.source.global_transform*row.render_pose,bounds,start,end,0)
						elif is_instance_valid(row.live):
							for part: MeshInstance3D in row.live.visual_parts:
								if not part.is_visible_in_tree(): continue
								probe(part.mesh,part.global_transform,part.global_transform*part.get_aabb(),start,end,sight.override_modes.get(part,0))
			await process_frame
	print("Grove view samples=882 mesh crossings=",crossings," opaque crossings=",uncovered," deepest=",deepest)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(crossings == 0 or uncovered != 0))
