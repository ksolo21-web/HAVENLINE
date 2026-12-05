extends "res://tests/qa_worker_jobs.gd"
const Hit = preload("res://field_hit_point.gd")
const Display = preload("res://field_companion_motion.gd")
const Swing = preload("res://forester_work_swing.gd")
const HIP_NORMAL := .85
const HIP_LOW := .70
const LOW_CONTACT := .45
const MODELS := ["Character1CoatA190","Character1Fresh","Character2Compact","Character3Compact","Character4Compact"]
const PHASES := [0.,.16,.32,.47,.61,.74,.87,1.]
var totals := {}
var cells := 0
var violations := {}
var first_cases := {}
var orbit_geometry := {}

func record(condition: bool, label: String, cell: String) -> void:
	if condition: return
	violations[label] = int(violations.get(label,0)) + 1
	if not first_cases.has(label): first_cases[label] = cell

func geometry_cases() -> Dictionary:
	var shapes := {}
	for site in game.surfaces:
		if not (site in game.trees or site in game.rocks or site == game.resource_tree or site == game.resource_rock): continue
		var mesh: MeshInstance3D = game.surfaces[site][0]
		var name_key: String = mesh.mesh.resource_path
		if site == game.resource_tree: name_key += "/starter-tree"
		if site == game.resource_rock: name_key += "/starter-rock"
		if shapes.has(name_key): continue
		# Use the actual collision triangles, excluding the canopy on trunk-only surfaces.
		var faces: TriangleMesh = game.surfaces[site][1]
		var vertices := faces.get_faces()
		var box := AABB(vertices[0],Vector3.ZERO)
		for vertex in vertices: box = box.expand(vertex)
		var local: Transform3D = mesh.global_transform
		local.origin -= site.global_position
		shapes[name_key] = {"faces":faces,"transform":local,"bounds":box}
	# A flat cut stump is the deliberately low geometry-only fixture. It
	# exercises the low hip allowance without adding any display geometry.
	var stump := CylinderMesh.new()
	stump.top_radius = .45
	stump.bottom_radius = .48
	stump.height = .43
	shapes["low stump"] = {"faces":stump.generate_triangle_mesh(),"transform":Transform3D(Basis.IDENTITY,Vector3.UP*stump.height*.5),"bounds":stump.get_aabb()}
	return shapes

func verify_live_orbit() -> void:
	var kit = game.character_kit
	var feet: Vector3 = game.actor.global_position
	record(is_equal_approx(game.actor_collider.shape.height, 1.90) and
		game.opening_character_scene().resource_path.ends_with("Character1CoatA190.glb"),
		"approved lead rehearsal", "C1")
	for tool in ["axe", "pickaxe"]:
		var geometry: Dictionary = kit.contact_geometry[tool]
		var distal: Vector3 = geometry.outer
		var head_points: Array = geometry.head.duplicate()
		head_points.append(distal)
		head_points.append(geometry.edge)
		var hit_samples := AABB(head_points[0], Vector3.ZERO)
		for point: Vector3 in head_points.slice(0, -2): hit_samples = hit_samples.expand(point)
		kit.set_count(1)
		kit.begin(tool)
		var node: Node3D = kit.slots[0][tool]
		var vertices := PackedVector3Array()
		for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var local := node.global_transform.affine_inverse() * part.global_transform
			for surface in part.mesh.get_surface_count():
				for vertex: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
					vertices.append(local * vertex)
		record(not vertices.is_empty(), "imported orbit mesh", tool)
		if vertices.is_empty(): continue
		var bounds := AABB(vertices[0], Vector3.ZERO)
		for vertex in vertices: bounds = bounds.expand(vertex)
		var imported_vertices := Array(vertices)
		for point: Vector3 in head_points:
			record(imported_vertices.any(func(vertex): return point.distance_squared_to(vertex) <= 0.0000000001),
				"orbit samples are direct mesh vertices", tool)
		orbit_geometry[tool] = {"native_m": str(bounds.size), "visible_m": str(bounds.size * .5),
			"visible_head_sample_span_m": str(hit_samples.size * .5)}

		for count in [1, 10]:
			kit.set_count(count)
			kit.begin(tool)
			for step in 32:
				kit.advance(1.0 / 60.0, feet)
				for slot: Dictionary in kit.slots.slice(0, count):
					if not slot.clear: continue
					var tool_mesh: Node3D = slot[tool]
					var points: PackedVector3Array = slot.spokes
					record(tool_mesh.global_basis.get_scale().is_equal_approx(Vector3.ONE * .50),
						"orbit mesh keeps its approved uniform scale", tool)
					record(not points.is_empty() and points[-1].distance_to(tool_mesh.to_global(distal)) <= .00001,
						"live swept tip equals displayed distal vertex", "%s/%s/%s" % [tool,count,step])
				kit.finish_turn()
		kit.set_count(1)
		kit.begin(tool)
		var edge: Vector3 = geometry.edge
		var start: Vector3 = node.to_global(edge)
		kit.advance(1.0 / 60.0, feet)
		var end: Vector3 = node.to_global(edge)
		var center := (start + end) * .5
		var direction := (end - start).normalized()
		var side := direction.cross(Vector3.UP).normalized() * .006
		var up := direction.cross(side).normalized() * .006
		var probe := SurfaceTool.new()
		probe.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a := center + 2.0 * up
		var b := center - up + 2.0 * side
		var c := center - up - 2.0 * side
		for point in [a,b,c,a,c,b]: probe.add_vertex(point)
		var face := MeshInstance3D.new()
		face.mesh = probe.commit()
		root.add_child(face)
		kit.slots[0].spokes = PackedVector3Array()
		var triangle := face.mesh.generate_triangle_mesh()
		record(kit.crosses_surface(face, triangle) and
			kit.hit_position.distance_to(Geometry3D.get_closest_point_to_segment(kit.hit_position,start,end)) <= .00001,
			"live head sweep matches mesh edge", tool)
		face.position.y += .4
		record(not kit.crosses_surface(face, triangle), "head sweep rejects an off-path surface", tool)
		face.free()
		kit.rest()
	kit.set_count(1)

func exercise(display, label: String, shape: Dictionary, mining: bool, depth: float, angle: float, stats: Dictionary) -> void:
	cells += 1
	var body = display.actor
	var bounds: AABB = shape.transform * shape.bounds
	var center := bounds.get_center()
	var facing := Vector3(sin(angle),0.,cos(angle))
	# Determine near/middle/far *reachable* stances independently on each
	# heading, inside the fixed resource gates. Empty envelopes are failures.
	var neutral := Hit.profile(1.90,display.motion.rig,body.global_position)
	var reachable: Array[Vector3] = []
	for step in 24:
		var radius := lerpf(.53,1.64,float(step)/23.)
		var probe := (center-facing*radius).slide(Vector3.UP)
		var sample := Hit.solve(neutral,probe,facing,shape,mining)
		if sample.ok and sample.depth > .12: reachable.append(probe)
	if reachable.size() < 3:
		record(false,"reachable envelope",label + "/" + stats.model + "/" + str(angle))
		return
	var feet := reachable[roundi(depth*(reachable.size()-1))]
	body.global_position = feet
	body.rotation.y = angle + (-.74 if mining else -.14)
	display.motion.clear_pose()
	var rig: Skeleton3D = display.motion.rig
	var profile := Hit.profile(1.90,rig,feet)
	var result := Hit.solve(profile,feet,facing,shape,mining)
	if stats.model == "Character1CoatA190":
		# The lead uses the orbital mesh sweep in shipping play. Check its
		# bound rig's reach without steering or resizing that sweep.
		var hero := Hit.profile(1.90,game.character_motion.rig,game.actor.global_position)
		var hero_contact := Hit.solve(hero,feet,facing,shape,mining)
		record(hero_contact.ok and hero_contact.point.is_finite(),"lead orbit reach",label)
	var cell := "%s/%s/%s/%.2f/%.2f" % [stats.model,label,"pick" if mining else "axe",depth,angle]
	record(result.ok,"reachable",cell + ": " + result.reason)
	if not result.ok: return
	record(result == Hit.solve(profile,feet,facing,shape,mining),"deterministic",cell)
	var inv: Transform3D = shape.transform.affine_inverse()
	var pt: Vector3 = result.point
	var ray_start := Vector3(feet.x,pt.y,feet.z)
	var hit: Dictionary = shape.faces.intersect_segment(inv*ray_start,inv*(pt + ray_start.direction_to(pt)*.03))
	record(not hit.is_empty() and pt.distance_to(shape.transform*hit.position) <= .01,"on_triangle",cell)
	var hip := rig.find_bone("Pelvis")
	var standing := rig.to_global(rig.get_bone_global_pose(hip).origin).y - feet.y
	var boots := [display.gait._boot_world(0).origin,display.gait._boot_world(1).origin]
	body.work_strike_point = pt
	var tool: Node3D = body.mining_tool if mining else body.tool
	var grips: Array = Display.PICK_GRIPS if mining else Display.AXE_GRIPS
	for phase: float in PHASES:
		display.motion.clear_pose()
		body.pose("mine" if mining else "chop",phase,true)
		var state = display.motion.select(0.,body.rotation.y,body.rotation.y,&"mine" if mining else &"chop",phase,display.motion.COMPANION)
		display.motion.pose(state,.55,pt)
		display.motion.grip_tool(tool,grips,.32 if mining else .21,mining,phase)
		var ratio := (rig.to_global(rig.get_bone_global_pose(hip).origin).y-feet.y)/standing
		stats.shoulder = profile.shoulder
		stats.arm = profile.arm
		stats.standing_hip = standing
		stats.lowest_hip = minf(stats.lowest_hip,ratio)
		var band := "low" if result.height < LOW_CONTACT else "normal"
		stats[band] = minf(stats[band],ratio)
		record(ratio >= (HIP_LOW if result.height < LOW_CONTACT else HIP_NORMAL),"hip",cell+" h=%.2f depth=%.2f ratio=%.2f phase=%.2f"%[result.height,result.depth,ratio,phase])
		var palms: Dictionary = display.motion.sockets()
		for side in 2:
			var gap := tool.to_global(grips[side]).distance_to(palms["left_hand" if side == 0 else "right_hand"])
			stats.max_grip = maxf(stats.max_grip,gap)
			record(gap <= .035,"grip",cell)
			var slip: float = (display.gait._boot_world(side).origin-boots[side]).slide(Vector3.UP).length()
			stats.max_slide = maxf(stats.max_slide,slip)
			record(slip <= .015,"foot_slide",cell)
		if phase == .61:
			var error := tool.to_global(Swing.PICK_TIP if mining else Swing.AXE_EDGE).distance_to(pt)
			stats.max_tip = maxf(stats.max_tip,error)
			record(error <= .02,"tip",cell)

func run() -> void:
	if Session.isolated(self,get_script().resource_path): return
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for i in 4: await physics_frame
	game.set_physics_process(false)
	verify_live_orbit()
	worker = game.survivor
	setup_camp()
	var pine_sources: PackedStringArray = []
	for variant in game.CONIFERS.size():
		var specimen = game.add_resource_source("matrix-pine-%d"%variant,"wood",Vector2(30+variant,1),variant)
		var visual: MeshInstance3D = specimen.visual_parts[0]
		pine_sources.append(visual.mesh.resource_path)
	for kind in game.MiningResources.KINDS:
		game.add_resource_source("matrix-bank-"+kind,kind,Vector2(30,3))
	var shapes := geometry_cases()
	record(shapes.has("low stump") and shapes.size() > 3,"target coverage","scene")
	for path in pine_sources:
		record(not path.is_empty() and shapes.has(path), "authored pine contact coverage", path)
	for name_key: String in MODELS:
		var display := Display.new()
		worker.actor.add_child(display)
		display.actor = worker.actor
		display.model = game.model(load("res://assets/characters/"+name_key+".glb"),display,1.90)
		# The compact alternate-player GLBs carry the rig and sockets but no
		# locomotion clips. Use the bound C1 animation graph for the sole motor.
		var clip_source: Node3D
		if not display.locomotion.bind(display.model):
			clip_source = game.model(load("res://assets/characters/Character1CoatA190.glb"),display,1.90)
			display.locomotion.bind(clip_source)
			clip_source.hide()
		display.locomotion.use_field_run()
		display.character_kit = {"locomotion": display.locomotion}
		display.gait.use_field_run()
		display.gait._bind_soles(display,display.model)
		var bound := display.motion.bind(worker.actor,display.model,display.gait)
		record(bound,"skeleton and sockets",name_key)
		if bound:
			var stats := {"model":name_key,"lowest_hip":INF,"normal":INF,"low":INF,"max_grip":0.,"max_slide":0.,"max_tip":0.}
			worker.actor.tool_pose = display.clear_tool_path
			for label: String in shapes:
				for mining in [false,true]:
					for distance in [0.,.5,1.]:
						for angle in [0.,TAU/3.,2.*TAU/3.]:
							exercise(display,label,shapes[label],mining,distance,angle,stats)
			totals[name_key] = stats
		worker.actor.tool_pose = Callable()
		display.free()
	verify_rigs()
	print("HIT_MATRIX ",JSON.stringify({"cells":cells,"targets":shapes.keys(),"phases":PHASES,"rigs":totals,"orbit_geometry":orbit_geometry,"violations":violations,"first":first_cases}))
	await Session.drain_field_audio(self,game)
	game.free()
	quit(int(not violations.is_empty()))


func verify_rigs() -> void:
	record(totals.size() == MODELS.size(),"rig coverage","all requested models")
	record(cells == 990,"matrix coverage","990 measured rig and surface cells")
