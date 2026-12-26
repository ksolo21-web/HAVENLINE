extends RefCounted
const AXE = preload("res://assets/tools/axe-meshy.glb")
const PICK = preload("res://assets/tools/pickaxe-meshy.glb")
const HeadContacts = preload("res://orbit_head_contacts.gd")
const Sweep = preload("res://orbit_surface_sweep.gd")
const Locomotion = preload("res://orbit_locomotion.gd")
const Trail = preload("res://orbit_trail.gd")
const TOOL_PLANE := Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
# Measured on the source B 5.40–6.50 s strip. Runtime uses the normal equipment camera.
const PERIOD := .89
const MAX_TOOLS := 10
const MAX_TOOLS_PERIOD := .60
const UPGRADED_RADIUS := 1.23
const RADIUS_SIDE := 2.19
const RADIUS_DEPTH := 2.46
# Model-space X crosses the blade, Y follows the shaft, Z is thickness.
# Attack tools must match carried-tool world size (Kaleb). character_kit holds
# the T09 axe/pick at 0.95 / 0.70 so the intended haft is 0.95 m. axe-meshy.glb
# and pickaxe-meshy.glb shafts are 1.903081 m and 1.902848 m, so one uniform
# scale s = 0.95 / 1.9029645 ≈ 0.50 puts both orbit meshes at ~0.951 m, within
# 1.3% of the measured carried axe (0.964 m). The carried pick is longer
# (1.086 m) only because the T09 pick mesh is 0.80 m, not the 0.70 m haft
# reference; both orbit tools stay on the shared 0.95 m target.
const TOOL_SCALE := 0.50
const TRAIL_ARC := deg_to_rad(57.0)
const TRAIL_WIDTH := .235
const CAMERA_NEAR := Vector3(.53687549,0,.84366149)
const CAMERA_RIGHT := Vector3(.84366149,0,-.53687549)
const AXE_EDGE := Vector3(-.64409602,.53566498,.03264396)
const PICK_TIP := Vector3(-.87014508,.37309802,.00000797)
# Distal vertices measured on the authored exports. The shaft runs radially,
# so its farthest visible point is distinct from the leading cutting edge.
const AXE_OUTER := Vector3(-.540056, .95106995, .02607993)
const PICK_OUTER := Vector3(.352607, .94981104, .04023193)
const ARC_STEP := PI / 72.0
const AXE_HEAD := Vector3(-.15,.65,0)
const PICK_HEAD := Vector3(0,.67,0)
var locomotion = Locomotion.new()
var actor: Node3D
var tool_parent: Node
var perimeter: Node3D
var safe_planes := PackedVector3Array()
var primary_deflected := false
var model_boxes := {}
var contact_geometry := {}
var slots: Array[Dictionary] = []
var count := 1
var reach_scale := 1.0
var active := false
var equipped := ""
var display_tool := ""
var elapsed := 0.0
var duration := PERIOD
var turn_id := 0
var hit_this_turn := {}
var active_slot := -1
var slot_last_hit_angle: Array[Dictionary] = []
var last_origin := Vector3.ZERO
var sweep_cache := {}
var current_tip := Vector3.ZERO
var height := .89
var axe_ground_pass := false
var hit_geometry: MeshInstance3D
var hit_position := Vector3.ZERO
var hit_travel := Vector3.ZERO
var trail_refresh_pending := false
var trail_time := 0.0

func install(scene: Node, hero: Node3D, _unused) -> bool:
	actor = hero.get_parent()
	tool_parent = scene
	if "field_env" in scene: perimeter = scene.field_env
	_create_missing_slots()
	rest()
	_prime_pickaxe_display()
	return locomotion.bind(hero)

func _create_missing_slots() -> void:
	for i in range(slots.size(),count):
		var axe := AXE.instantiate() as Node3D
		var pick := PICK.instantiate() as Node3D
		var trail := Trail.new()
		axe.hide()
		pick.hide()
		trail.hide()
		tool_parent.add_child(axe)
		tool_parent.add_child(pick)
		tool_parent.add_child(trail)
		if i == 0:
			model_boxes.axe = _bounds(axe)
			model_boxes.pickaxe = _bounds(pick)
			contact_geometry.axe = _measure_contacts(axe, HeadContacts.AXE, AXE_OUTER, AXE_EDGE)
			contact_geometry.pickaxe = _measure_contacts(pick, HeadContacts.PICKAXE, PICK_OUTER, PICK_TIP)
		slots.append({"axe":axe,"pickaxe":pick,"trail":trail,"before":Transform3D.IDENTITY,"after":Transform3D.IDENTITY,"spokes":PackedVector3Array(),"clear":false,"prev_phase":0.0,"curr_phase":0.0,"warped":false})
		slot_last_hit_angle.append({})

func _bounds(tool: Node3D) -> AABB:
	var combined := AABB()
	var first := true
	var parts := tool.find_children("*","MeshInstance3D",true,false)
	if tool is MeshInstance3D: parts.append(tool)
	for part: MeshInstance3D in parts:
		var local := tool.global_transform.affine_inverse()*part.global_transform
		var box := local*part.get_aabb()
		combined = box if first else combined.merge(box)
		first = false
	return combined

func _measure_contacts(tool: Node3D, anchors: Array, distal: Vector3, edge: Vector3) -> Dictionary:
	var vertices := PackedVector3Array()
	var parts := tool.find_children("*","MeshInstance3D",true,false)
	if tool is MeshInstance3D: parts.append(tool)
	for part: MeshInstance3D in parts:
		var local := tool.global_transform.affine_inverse() * part.global_transform
		for surface in part.mesh.get_surface_count():
			for vertex: Vector3 in part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				vertices.append(local * vertex)
	var measured: Array[Vector3] = []
	# The authored anchors identify the blade vertices. Read the coordinates
	# from the imported mesh, including any importer quantization.
	for anchor: Vector3 in anchors + [distal, edge]:
		var nearest := Vector3.INF
		var best := INF
		for vertex in vertices:
			var distance := anchor.distance_squared_to(vertex)
			if distance < best:
				best = distance
				nearest = vertex
		measured.append(nearest)
	var actual_edge: Vector3 = measured.pop_back()
	var actual_outer: Vector3 = measured.pop_back()
	return {"edge":actual_edge, "outer":actual_outer, "head":measured}

var pickaxe_primed := false

## vc26: the orbit shows the pickaxe mesh while a quarry bank is in reach.
## Its first visible draw otherwise lands on the opening route's mine frame,
## so draw one pickaxe once as a speck in front of the camera under the boot
## cover. Visibility of the real slots is unchanged.
func _prime_pickaxe_display() -> void:
	if pickaxe_primed or DisplayServer.get_name() == "headless" or not is_instance_valid(tool_parent) or not tool_parent.is_inside_tree(): return
	pickaxe_primed = true
	var tree := tool_parent.get_tree()
	var camera := tool_parent.get_viewport().get_camera_3d()
	for i in 240:
		if camera: break
		await tree.process_frame
		if not is_instance_valid(tool_parent): return
		camera = tool_parent.get_viewport().get_camera_3d()
	if not camera: return
	var pick := PICK.instantiate() as Node3D
	tree.root.add_child(pick)
	pick.global_transform = camera.global_transform * Transform3D(Basis().scaled(Vector3.ONE * 0.004), Vector3(0, 0, -camera.near * 4.0 - 0.05))
	for i in 3:
		await tree.process_frame
	if is_instance_valid(pick): pick.queue_free()

func _idle_tutorial_spawn() -> bool:
	if not is_instance_valid(tool_parent): return false
	var tut = tool_parent.get("tutorial")
	if not is_instance_valid(tut) or tut.world == null or tut.finished(): return false
	if count > 1 or not is_instance_valid(actor): return false
	var sim_t: float = float(tool_parent.get("simulation_time")) if "simulation_time" in tool_parent else 0.0
	return sim_t > 0.35 and tut.active_step == "move" and not tut.learned_movement and actor.global_position.distance_squared_to(tut.start_position) < 0.04

func show_tools() -> void:
	var visual := display_tool if display_tool == "axe" or display_tool == "pickaxe" else equipped
	var hide_idle_spawn := _idle_tutorial_spawn()
	for i in slots.size():
		var show_slot: bool = active and not hide_idle_spawn and i<count and slots[i].clear
		slots[i].axe.visible = show_slot and visual=="axe"
		slots[i].pickaxe.visible = show_slot and visual=="pickaxe"
		slots[i].trail.visible = show_slot

func rest() -> void:
	active=false
	hit_geometry = null
	equipped=""
	active_slot = -1
	hit_this_turn.clear()
	for seen in slot_last_hit_angle: seen.clear()
	for slot in slots: slot.spokes = PackedVector3Array()
	current_tip=Vector3.ZERO
	show_tools()

func set_upgraded(upgraded: bool) -> void:
	set_count(MAX_TOOLS if upgraded else 1)

func set_count(total: int) -> void:
	var next := clampi(total, 1, MAX_TOOLS)
	if count==next: return
	count=next
	# Increase laps per second with the equipped count while preserving the
	# current phase if the upgrade is granted mid-turn.
	var fraction := float(count - 1) / (MAX_TOOLS - 1)
	var next_duration := 1.0 / lerpf(1.0 / PERIOD,1.0 / MAX_TOOLS_PERIOD,fraction)
	elapsed *= next_duration / duration
	duration = next_duration
	if not is_instance_valid(tool_parent): return
	_create_missing_slots()
	if active:
		pose()
		for s in slots:
			s.before=s.after

func begin(tool: String) -> void:
	var first := not active
	active=true
	equipped=tool
	turn_id+=1
	active_slot = -1
	hit_this_turn.clear()
	for seen in slot_last_hit_angle: seen.clear()
	elapsed=0
	if first: height=desired_height()
	pose()
	for s in slots:
		s.before=s.after

func desired_height() -> float:
	return .89

func offset(angle: float) -> Vector3:
	return (CAMERA_RIGHT*(sin(angle)*RADIUS_SIDE) + CAMERA_NEAR*(cos(angle)*RADIUS_DEPTH)) * reach_scale

func _tool_transform(center: Vector3, radial: Vector3) -> Transform3D:
	var pick := equipped == "pickaxe"
	var azimuth := Basis(Vector3.UP, atan2(radial.x,radial.z))
	var basis := (azimuth * TOOL_PLANE).scaled_local(Vector3.ONE * TOOL_SCALE)
	var head := PICK_HEAD if pick else AXE_HEAD
	return Transform3D(basis, center + radial - basis * head)

func _clear_pose(center: Vector3, radial: Vector3) -> Transform3D:
	var pose_at := _tool_transform(center,radial)
	if safe_planes.is_empty(): return pose_at
	var head: Vector3 = PICK_HEAD if equipped=="pickaxe" else AXE_HEAD
	var box: AABB = model_boxes[equipped]
	# Turn the rigid shaft along the boards as the head reaches the wall.
	# Keep the outward half of the stroke and the model's dimensions unchanged.
	var tuck := 0.
	for plane in safe_planes:
		var normal := Vector3(plane.x,0.,plane.y)
		var head_clear := normal.dot(center+radial)-plane.z
		tuck = maxf(tuck,(1.-smoothstep(-.55,.64,head_clear))*smoothstep(.05,.72,-normal.dot(radial.normalized())))
	if tuck>0.:
		var tangent := radial.rotated(Vector3.UP,PI*.5).normalized()
		var turned := radial.rotated(Vector3.UP,tuck*1.24)
		pose_at = _tool_transform(center,turned)
		pose_at.origin = center+radial+tangent*(.46*tuck)-pose_at.basis*head
	var half := box.size*.5
	# Project the whole measured mesh, including the butt and blade corners.
	# More than one plane can be active alongside a post or between open leaves.
	for iteration in 5:
		var corrected := false
		for plane in safe_planes:
			var n := Vector3(plane.x,0.,plane.y)
			var extent := _projected_extent(pose_at.basis,half,n)
			var push := plane.z + extent - n.dot(pose_at*box.get_center())
			if push>.0001:
				pose_at.origin += n*push
				corrected = true
		if not corrected: break
	return pose_at

func _lift_clear_of_snow(node: Node3D) -> void:
	if not model_boxes.has(equipped) or not is_instance_valid(actor): return
	var box: AABB = model_boxes[equipped]
	if not box.has_volume(): return
	var world_box := node.global_transform * box
	var floor_y := actor.global_position.y + 0.12
	if world_box.position.y < floor_y:
		node.global_position.y += floor_y - world_box.position.y

func _exposed(point: Vector3) -> bool:
	return not perimeter or safe_planes.is_empty() or perimeter.travel_clear(actor.global_position,point,0.)

# The primary tool retains the tight, wall-following turn. Extra tools use the
# open sectors instead of bunching together along a fence or gate leaf.
func _orbit_pose(center: Vector3, radial: Vector3, slot: int) -> Transform3D:
	return _clear_pose(center,radial) if slot == 0 else _tool_transform(center,radial)

func _has_clearance(at: Transform3D, slot: int) -> bool:
	if slot == 0 or safe_planes.is_empty(): return true
	var bounds: AABB = model_boxes[equipped]
	var center := at * bounds.get_center()
	var half := bounds.size * .5
	for plane in safe_planes:
		var normal := Vector3(plane.x,0.,plane.y)
		if normal.dot(center) - _projected_extent(at.basis,half,normal) < plane.z: return false
	if not primary_deflected: return true
	var primary: Transform3D = slots[0].after
	var difference := center - primary * bounds.get_center()
	# The model's X and Y axes are horizontal in both fixed blade poses.
	for direction: Vector3 in [at.basis.x,at.basis.y,primary.basis.x,primary.basis.y]:
		var axis := direction.normalized()
		var extent := _projected_extent(at.basis,half,axis) + _projected_extent(primary.basis,half,axis)
		if absf(axis.dot(difference)) >= extent + .04: return true
	return false

func _projected_extent(basis: Basis, half: Vector3, axis: Vector3) -> float:
	return half.x*absf(axis.dot(basis.x)) + half.y*absf(axis.dot(basis.y)) + half.z*absf(axis.dot(basis.z))

func pose(origin := Vector3.INF) -> void:
	last_origin = actor.global_position if not origin.is_finite() else origin
	if perimeter: safe_planes = perimeter.orbit_planes(last_origin,maximum_radius()+.44)
	var center := last_origin + Vector3.UP*height
	var distal: Vector3 = contact_geometry[equipped].outer
	for i in count:
		var s := slots[i]
		var phase := TAU*(elapsed/duration + float(i)/count)
		var radial := offset(phase)
		var node: Node3D = s[equipped]
		node.global_transform = _orbit_pose(center,radial,i)
		_lift_clear_of_snow(node)
		s.after = node.global_transform
		if i == 0:
			current_tip = node.to_global(distal)
			primary_deflected = not safe_planes.is_empty() and not s.after.is_equal_approx(_tool_transform(center,radial))
		s.clear = _has_clearance(s.after,i)
	show_tools()
	trail_time = elapsed
	if trail_refresh_pending: return
	if tool_parent.is_inside_tree():
		trail_refresh_pending = true
		tool_parent.get_tree().process_frame.connect(_redraw_trails, CONNECT_ONE_SHOT)
	else:
		_redraw_trails()


# Trails use the latest posed tool geometry. Build only one strip per display
# frame, outside physics. All spokes and hit tests still run at every tick.
func _redraw_trails() -> void:
	trail_refresh_pending = false
	if not active or not is_instance_valid(tool_parent): return
	var center := last_origin + Vector3.UP*height
	# Leave a gap between neighboring trails, even at the maximum count.
	var trail_arc := minf(TRAIL_ARC,TAU * (2.0 / 3.0) / count)
	var trail_segments := ceili(Trail.SEGMENTS * trail_arc / TRAIL_ARC)
	for i in count:
		var s := slots[i]
		var phase := TAU*(trail_time/duration + float(i)/count)
		if not s.clear: continue
		var points := PackedVector3Array()
		var axes := PackedVector3Array()
		for j in range(trail_segments+1):
			var behind := trail_arc*float(j)/trail_segments
			var r := offset(phase-behind)
			var point := center+r
			if not safe_planes.is_empty():
				var trail_pose := _orbit_pose(center,r,i)
				if not _has_clearance(trail_pose,i): break
				point = trail_pose * (PICK_HEAD if equipped=="pickaxe" else AXE_HEAD)
			points.append(point+Vector3.UP*.002)
			axes.append(r.normalized())
		if points.size() > 1: s.trail.redraw(points,axes,TRAIL_WIDTH,safe_planes)
		else: s.trail.ribbon.clear_surfaces()

func advance(dt: float, at := Vector3.INF) -> void:
	if not active: return
	var standalone := not at.is_finite()
	if standalone: at = actor.global_position
	var start_origin := last_origin
	var initial_height := height
	var initial_scale := reach_scale
	var initial_time := elapsed
	for s in slots:
		s.before = s.after
		s.previous_clear = s.clear
	# Carry fractional time across loop boundaries so the measured period is not rounded to ticks.
	reach_scale = move_toward(reach_scale, UPGRADED_RADIUS if count > 1 else 1.0, dt)
	elapsed+=dt
	height=move_toward(height,desired_height(),2.*dt)
	pose(at)
	# Repositioning a save, testing, or a respawn must never cut the space
	# between unrelated positions. The new pose still has a live local spoke.
	var warp := discontinuous(start_origin,at,dt)
	var travel := TAU * dt / duration
	var steps := maxi(1, ceili(absf(travel) / ARC_STEP))
	var distal: Vector3 = contact_geometry[equipped].outer
	for i in count:
		var slot := slots[i]
		var phi := TAU * (initial_time / duration + float(i) / count)
		slot.prev_phase = phi
		slot.curr_phase = phi + travel
		if not slot.clear:
			slot.spokes = PackedVector3Array()
			slot.warped = true
			continue
		var fresh := warp or not bool(slot.previous_clear)
		slot.warped = fresh
		if fresh:
			slot.before = slot.after
		var points := PackedVector3Array()
		for j in range(steps+1):
			var t := 1.0 if fresh else float(j) / steps
			var origin := start_origin.lerp(at,t)
			var center := origin + Vector3.UP * lerpf(initial_height,height,t)
			var r := offset(phi + travel*t) * lerpf(initial_scale,reach_scale,t) / reach_scale
			var visual := _orbit_pose(center,r,i)
			if not _has_clearance(visual,i):
				slot.before = slot.after
				points.clear()
				continue
			var tip := visual * distal
			points.append(Vector3(center.x,tip.y,center.z))
			points.append(tip)
		slot.spokes = points
	if standalone:
		finish_turn()

func gather_surface(part: MeshInstance3D, mesh: TriangleMesh, center: Vector3, heading: Vector3) -> Vector3:
	var phi := atan2(heading.dot(CAMERA_RIGHT) / RADIUS_SIDE, heading.dot(CAMERA_NEAR) / RADIUS_DEPTH)
	var local := part.global_transform.affine_inverse()
	var geometry: Dictionary = contact_geometry[equipped]
	var points := PackedVector3Array()
	# Cover the bearing of the resource with the same spoke geometry as the
	# live orbit, at the authored contact height and independent of lap phase.
	for sample in range(-6, 7):
		var radial := offset(phi + sample * ARC_STEP * 2.0)
		var pose_at := _orbit_pose(center, radial, 0)
		var tip := pose_at * Vector3(geometry.outer)
		points.append(Vector3(center.x, tip.y, center.z))
		points.append(tip)
	var hit := _spoke_contact(mesh, part, local, points)
	return part.to_global(hit) if hit.is_finite() else Vector3.INF

func maximum_radius() -> float:
	# Conservative upper bound of both measured tool tips, independent of phase.
	return RADIUS_DEPTH * reach_scale + .25

func discontinuous(start: Vector3, end: Vector3, dt: float) -> bool:
	return start.distance_to(end) > maxf(.24,6.0 * dt + .06)

func finish_turn() -> void:
	if elapsed >= duration - .0000001:
		elapsed = maxf(0., fmod(elapsed + .0000001, duration) - .0000001)
		turn_id += 1
		hit_this_turn.clear()

static func contact_bounds(part: MeshInstance3D) -> AABB:
	if part.has_meta(&"orbit_contact_bounds"):
		return part.get_meta(&"orbit_contact_bounds")
	return part.mesh.get_aabb()

func prepare_sweep(mesh: TriangleMesh) -> void:
	if not sweep_cache.has(mesh):
		sweep_cache[mesh] = Sweep.new(mesh)


func _spoke_contact(mesh: TriangleMesh, part: MeshInstance3D, local: Transform3D, points: PackedVector3Array) -> Vector3:
	var box := contact_bounds(part).grow(.00001)
	for j in range(2, points.size(), 2):
		var a := local * points[j-2]
		var b := local * points[j-1]
		var c := local * points[j+1]
		var d := local * points[j]
		var span := AABB(a,Vector3.ZERO).expand(b).expand(c).expand(d).grow(.00001)
		if not span.intersects(box): continue
		for pair in [[a,b],[c,d],[b,c],[d,a],[a,c]]:
			if (pair[0] as Vector3).is_equal_approx(pair[1]): continue
			var edge := mesh.intersect_segment(pair[0],pair[1])
			if not edge.is_empty(): return edge.position
		prepare_sweep(mesh)
		var cut = sweep_cache[mesh]
		var hit: Vector3 = cut.triangle_contact(a,b,c)
		if not hit.is_finite(): hit = cut.triangle_contact(a,c,d)
		if hit.is_finite(): return hit
	return Vector3.INF

func slot_angle(slot_index: int) -> float:
	return TAU * (float(turn_id) + elapsed / duration + float(slot_index) / float(maxi(count, 1)))

func slot_can_hit(slot_index: int, body: Object) -> bool:
	if slot_index < 0 or slot_index >= slot_last_hit_angle.size(): return false
	var seen: Dictionary = slot_last_hit_angle[slot_index]
	if not seen.has(body): return true
	return slot_angle(slot_index) - float(seen[body]) >= TAU * 0.85

func mark_slot_hit(slot_index: int, body: Object) -> void:
	if slot_index >= 0 and slot_index < slot_last_hit_angle.size():
		slot_last_hit_angle[slot_index][body] = slot_angle(slot_index)
	hit_this_turn[body] = true

func _slot_swept_point(slot_index: int, world_point: Vector3) -> bool:
	var slot := slots[slot_index]
	if not slot.clear or bool(slot.warped): return false
	var delta := world_point - last_origin
	delta.y = 0.0
	var u := delta.dot(CAMERA_RIGHT) / (RADIUS_SIDE * reach_scale)
	var v := delta.dot(CAMERA_NEAR) / (RADIUS_DEPTH * reach_scale)
	if u * u + v * v > 1.0: return false
	if not _exposed(world_point): return false
	var prev_phi := float(slot.prev_phase)
	var travel := float(slot.curr_phase) - prev_phi
	if travel <= 0.0: return false
	var theta := 0.0 if delta.length() < 0.08 else atan2(u, v)
	return fposmod(theta - prev_phi, TAU) <= travel + 0.0001

func crosses_surface_slot(slot_index: int, part: MeshInstance3D, mesh: TriangleMesh, bank_pass := false, allow_radial_sweep := false) -> bool:
	hit_geometry = null
	if not active or slot_index < 0 or slot_index >= count: return false
	if not slots[slot_index].clear: return false
	var local := part.global_transform.affine_inverse()
	# Short banks use the original mining contact plane. Keep exposure and impact
	# points on the bank mesh, independently of the waist-high display pose.
	if bank_pass:
		local = local.translated_local(Vector3.DOWN * (height - 0.28))
	var geometry: Dictionary = contact_geometry[equipped]
	var samples: Array = geometry.head
	var before: Transform3D = local * slots[slot_index].before
	var after: Transform3D = local * slots[slot_index].after
	var points: PackedVector3Array = slots[slot_index].spokes
	var spoke_hit := _spoke_contact(mesh,part,local,points)
	if spoke_hit.is_finite() and _exposed(part.to_global(spoke_hit)):
		hit_geometry = part
		hit_position = part.to_global(spoke_hit)
		hit_travel = after * geometry.edge - before * geometry.edge
		hit_travel = part.global_basis * hit_travel
		return true
	for p: Vector3 in samples:
		var intersection := mesh.intersect_segment(before*p,after*p)
		if not intersection.is_empty() and _exposed(part.to_global(intersection.position)):
			hit_geometry = part
			hit_position = part.to_global(intersection.position)
			hit_travel = part.global_basis*((after*p)-(before*p))
			return true
	if allow_radial_sweep:
		var box: AABB = part.global_transform * contact_bounds(part)
		var nearest := last_origin.clamp(box.position, box.end)
		if _slot_swept_point(slot_index, nearest):
			hit_geometry = part
			hit_position = nearest
			hit_travel = part.global_basis * (after * geometry.edge - before * geometry.edge)
			return true
	return false

func crosses_surface(part: MeshInstance3D, mesh: TriangleMesh, bank_pass := false) -> bool:
	hit_geometry = null
	if not active: return false
	for i in count:
		if crosses_surface_slot(i, part, mesh, bank_pass, false):
			return true
	return false
