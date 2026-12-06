extends Node3D
const Finish = preload("res://field_finishes.gd")
const GROVE_BURLEY := [
	"res://assets/field_world/grove_surface.gdshader",
	"res://assets/field_world/grove_burley_unshadowed.gdshader",
]
const GROVE_WRAP := [
	"res://assets/field_world/grove_wrap.gdshader",
	"res://assets/field_world/grove_wrap_unshadowed.gdshader",
]
const PineDepth = preload("res://field_pine_depth.gd")

signal perimeter_changed

const Progress = preload("res://field_progression.gd")
const BUY: = Vector2(0, 2.4)
const UPGRADE: = Vector2(2.65, 1.7)
const FILL: = preload("res://assets/field_camp/payment_fill.gdshader")
const DONOR: = "res://assets/field_camp/"
const PANEL: = preload("res://assets/field_camp/snowbound_palisade.obj")
const DOOR: = preload("res://assets/field_camp/snowbound_gate_leaf.obj")
const POST: = preload("res://assets/field_camp/snowbound_gate_post.obj")
const HINGE: = preload("res://assets/field_camp/snowbound_hinges.obj")
const KEEPER: = preload("res://assets/field_camp/snowbound_latch_keeper.obj")
const BOLT: = preload("res://assets/field_camp/snowbound_sliding_bolt.obj")
const HEARTH: = preload("res://assets/field_camp/furnace.glb")
const StationPad: = preload("res://field_station_pad.gd")
const SNOW: = preload("res://assets/field_camp/field_snow.gdshader")
const TIMBER: = preload("res://assets/field_camp/t03_boundary_v2.gdshader")
const GRAIN: = preload("res://assets/field_camp/golden_timber_grain.png")
var world
var buy_anchor: = Node3D.new()
var upgrade_anchor: = Node3D.new()
var upgrade_label: Label3D
var upgrade_pending: = true
var payment_ink: = {}
var payment_brackets: = {}
var hearth_payment_focus: = false
var payment_costs: Node3D
const CounterLayout = preload("res://field_counter.gd")


const COURTS: = [Vector4(-5, -4, 5, 4), Vector4(-5.5, -5.5, 7.5, 5), Vector4(-10.50, -9.30, 10, 5.4)]
const FENCE_DEPTH: = 0.6
const PALISADE_HEIGHT := 2.10
const GATE_POST_HEIGHT := 2.20
const ORIGINAL_BANK_TRUNK_SCALE := 1.05
# Keep full-detail shadows on the yard ring. Background groves retain their
# meshes and silhouettes but need not submit the same crowns to shadow maps.
const YARD_SHADOW_BOUNDS := Rect2(-14.6, -13.6, 29.2, 25.0)
const BACKDROP_LOD_BIAS := .6
var counter_center_x: = CounterLayout.CENTER_X
var perimeter_stage: = -1
var wall_revision: = 0
var palisades: MultiMeshInstance3D
var palisade_transforms: Array[Transform3D] = []
var garage_wall_half: StaticBody3D
var perimeter_tween: Tween
var camp_state: = -1
var palette: = {}
var canopy_materials: = {}
var pine_shapes: Array[Vector2] = []
var pine_occluders: Array[Array] = []
var pine_scenes: Array[PackedScene] = []
var resource_sightline: = preload("res://field_resource_sightline.gd").new()
var seasonal_pines: Array[Node3D] = []
var seasonal_source_ids: = {}
var grove_source_aliases: Dictionary[Vector2i, String] = {}


const SEASONAL_SOURCE_ANCHORS: = [
	Vector2(-4.8, -3.7), Vector2(-3.0, -3.55), Vector2(-1.25, -3.68), Vector2(0.65, -3.55), Vector2(2.55, -3.68), 
	Vector2(-4.75, -1.94), Vector2(-3.18, -1.77), Vector2(-1.36, -2.11), Vector2(0.4, -2.04), Vector2(2.05, -2.14), 
	Vector2(-4.5, - 0.19), Vector2(-2.9, - 0.27), Vector2(-1.1, - 0.53), Vector2(0.8, - 0.73), 
	Vector2(-4.29, 1.49), Vector2(-2.55, 1.19), 
]
const SEASONAL_POCKETS: = [
	Vector2(-4.8, -3.7), Vector2(-3.0, -3.55), Vector2(-1.25, -3.68), Vector2(-4.5, -9.5), Vector2( - 0.25, -9.0), 
	Vector2(-4.75, -1.94), Vector2(-3.18, -1.77), Vector2(-10.95, -11.9), Vector2(-13.8, -3.6), Vector2(-12.0, 0.0), 
	Vector2(-11.75, 1.75), Vector2(3.0, -9.25), Vector2(3.25, -4.0), Vector2( - 0.5, -11.25), 
	Vector2(-15.4, -2.55), Vector2(-7.2, -11.53), 
]


const QUARRY_EDGE: = [
	Vector2(-10.97, 0.76), Vector2(-9.45, 6.79), Vector2(-10.55, - 0.68), 
	Vector2(-12.93, 1.01), Vector2(-10.08, 1.91)
]



const FOREST_BANKS: = [
	Vector2(-15.7, 16.1), Vector2(-14.0, 16.38), Vector2(-13.8, 18.55), 
	Vector2(-10.35, 16.78), Vector2(-8.45, 17.19), Vector2(-7.08, 17.38), 
	Vector2(-12.5, 17.4), Vector2(-10.8, 18.25), Vector2(-9.2, 18.8), Vector2(-7.5, 19.05), 
	Vector2(-5.8, 18.95), Vector2(-11.65, 19.86), Vector2(-9.95, 20.06), Vector2(-8.24, 20.2), 
	Vector2(-6.43, 20.27), Vector2(-4.72, 19.98), 
	Vector2(2.85, 16.55), Vector2(4.13, 15.15), Vector2(5.64, 13.95), Vector2(7.28, 13.27), 
	Vector2(8.95, 12.6), Vector2(10.45, 13.33), Vector2(12.12, 12.88), 
	Vector2(4.4, 17.8), Vector2(5.43, 16.45), Vector2(6.95, 15.55), Vector2(8.55, 14.62), 
	Vector2(10.05, 15.23), Vector2(11.7, 15.04), Vector2(6.8, 19.3), Vector2(7.8, 17.73), 
	Vector2(9.42, 16.8), Vector2(11.15, 17.15), Vector2(12.65, 16.37), 
	Vector2(-2.55, -9.48), Vector2( - 0.96, -9.95), Vector2(0.65, -10.0), 
]


const FOREST_UNDERSTORY: = [
	Vector2(7.75, 12.06), Vector2(9.96, 12.03), Vector2(11.76, 11.1), 
	Vector2(-5.64, -4.92), Vector2(-4.08, -5.13), 
	Vector2(1.11, -5.01), Vector2(2.41, -5.23), 
	Vector2(9.49, 9.69), Vector2(10.52, 8.79), 
	Vector2(3.58, 13.89), Vector2(5.57, 11.84), 
]
const BANK_CONIFERS: = [
	preload("res://assets/reference_forest/bank_pine_1.glb"), 
	preload("res://assets/reference_forest/bank_pine_2.glb"), 
	preload("res://assets/reference_forest/bank_pine_3.glb"), 
]
var snow: = ShaderMaterial.new()
var reveal_tween: Tween
var gate_art: Array[MeshInstance3D] = []
var hearth_footprint: CollisionShape3D
var hearth_shell: Node3D
var hearth_fire: = preload("res://field_hearth_fire.gd").new()
var coal_glow: OmniLight3D
var hearth_stones: Array[MeshInstance3D] = []
var ignition: = ShaderMaterial.new()

func _process(_delta: float) -> void :
	if world and world.camera and world.actor:
		world.forest.update_render_window(world.camera)
		resource_sightline.update(world)

func _exit_tree() -> void :
	RenderingServer.global_shader_parameter_set("field_player_eye", Vector3.ZERO)
	RenderingServer.global_shader_parameter_set("field_survivor_a", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("field_survivor_b", Vector4.ZERO)

func receiver_position(kind: String) -> Vector2:
	if kind == "upgrade": return UPGRADE
	if kind in world.Inventory.KINDS: return Vector2(-3.6, -1.18)
	return BUY

func install(host: Node3D) -> void :
	world = host
	name = "SettledFieldEnvironment"
	if get_parent() == null: world.add_child(self)
	var snow_mesh: MeshInstance3D = world.get_node("SnowGround_NoPaintedPaths").find_children("*", "MeshInstance3D", false, false)[0]

	var backdrop_width: = 2.0 * (float(world.layout.snow_extent_half) + 76.0)
	snow_mesh.scale = Vector3(backdrop_width, 1.0, backdrop_width)
	snow.shader = SNOW
	snow_mesh.material_override = snow
	world.camp_built.get_node("CampOnlySurface").hide()
	for child in world.camp_built.get_children():
		if "technical-marker" in str(child.name): child.hide()
	install_walls()
	install_hearth()
	install_woods.call_deferred()
	install_payment(buy_anchor, false)
	install_payment(upgrade_anchor, true)
	set_built( not world.ledger.receipt.is_empty(), false)

func donor_mesh(source: Mesh) -> MeshInstance3D:
	var vis: = MeshInstance3D.new()
	vis.mesh = source
	for i in source.get_surface_count():
		var code: = String(source.surface_get_name(i)).to_lower()
		var imported: = source.surface_get_material(i)
		if imported and not imported.resource_name.is_empty(): code = imported.resource_name.to_lower()
		if not palette.has(code):
			var ink: = ShaderMaterial.new()
			ink.shader = TIMBER
			var colors: = {"timber_dark": "af7740", "iron": "343640", "brass": "c69655", "snow": "e8f2f6", "blue": "455966", "rope": "efd0a1", "timber": "ffffff"}
			ink.set_shader_parameter("base_color", Color(colors.get(code, "85614a")))
			ink.set_shader_parameter("detail_strength", 0.012)
			if code in ["timber", "timber_dark"]:
				ink.set_shader_parameter("ground_bounce", 0.43)
				ink.set_shader_parameter("emission_color", Vector3(0.048, 0.033, 0.017))
			if code == "snow":
				ink.set_shader_parameter("emission_color", Vector3(0.16, 0.188, 0.218))
			elif code == "rope":
				ink.set_shader_parameter("emission_color", Vector3(0.118, 0.08, 0.046))
			elif code == "iron":
				ink.set_shader_parameter("emission_color", Vector3(0.038, 0.041, 0.046))
			if code == "timber":
				ink.set_shader_parameter("use_reference_grain", true)
				ink.set_shader_parameter("reference_grain", GRAIN)
			palette[code] = ink
		vis.set_surface_override_material(i, palette[code])
	return vis

func install_walls() -> void :
	var template: = donor_mesh(PANEL)
	var panel_mesh: = PANEL.duplicate() as Mesh
	for surface in panel_mesh.get_surface_count():
		panel_mesh.surface_set_material(surface, template.get_active_material(surface))
	template.free()
	palisades = MultiMeshInstance3D.new()
	palisades.name = "SnowboundPalisades"
	var instances: = MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = panel_mesh
	palisades.multimesh = instances
	world.camp_built.add_child(palisades)
	garage_wall_half = StaticBody3D.new()
	garage_wall_half.name = "SnowGarageSouthFenceEnd"
	garage_wall_half.collision_layer = 0
	world.camp_built.add_child(garage_wall_half)
	garage_wall_half.add_child(Node3D.new())
	var garage_wall_shape: = CollisionShape3D.new()
	garage_wall_shape.shape = BoxShape3D.new()
	garage_wall_half.add_child(garage_wall_shape)
	for i in world.layout.walls_xz.size():
		world.camp_colliders[i].get_child(0).hide()
	for gate in world.gates:
		gate.hinge_moved.connect( func(_angle: float): wall_revision += 1)
		for i in 2:
			var leaf: AnimatableBody3D = gate._leaf_bodies[i]
			for child in leaf.get_children():
				if child is MeshInstance3D: child.hide()
			var vis: = donor_mesh(DOOR)
			leaf.add_child(vis)
			gate_art.append(vis)
			var leaf_y: float = gate.LEAF_HEIGHT / DOOR.get_aabb().end.y
			vis.position.y = - gate.LEAF_HEIGHT * 0.5
			vis.scale.y = leaf_y
			vis.scale.x = (2.0 * gate.HALF_SPAN - gate.LEAF_LENGTH - 0.01) / 1.124
			var sign_x: = -1 if i == 0 else 1
			var hinge: = donor_mesh(HINGE)
			leaf.add_child(hinge)
			gate_art.append(hinge)
			hinge.scale.y = leaf_y
			hinge.position = Vector3(sign_x * 0.505, - gate.LEAF_HEIGHT * 0.5, 0.0)
			var keeper: = donor_mesh(KEEPER)
			leaf.add_child(keeper)
			gate_art.append(keeper)
			keeper.scale.y = leaf_y
			keeper.position = Vector3( - sign_x * 0.537, - gate.LEAF_HEIGHT * 0.5, 0.0)
			if i == 0:
				var bolt: = donor_mesh(BOLT)
				leaf.add_child(bolt)
				gate_art.append(bolt)
				bolt.scale.y = leaf_y
				bolt.position = Vector3(gate.LEAF_LENGTH * 0.5, - gate.LEAF_HEIGHT * 0.5, 0.0)
				gate.hinge_moved.connect( func(angle: float):
					bolt.position.x = gate.LEAF_LENGTH * 0.5 - 0.34 * clampf(angle / 0.18, 0.0, 1.0))

			var post: = donor_mesh(POST)
			gate.add_child(post)
			gate_art.append(post)
			post.position = Vector3(sign_x * (gate.HALF_SPAN + 0.15), - 0.045, 0)
			post.scale.y = (GATE_POST_HEIGHT - post.position.y) / POST.get_aabb().end.y
	set_perimeter(0, false)

func is_inside_camp(pos: Vector3) -> bool:
	if perimeter_stage < 1: return false
	var r: Vector4 = COURTS[perimeter_stage - 1]
	return pos.x >= r.x and pos.x <= r.z and pos.z >= r.y and pos.z <= r.w



func travel_clear(from: Vector3, to: Vector3, radius: = 0.0) -> bool:
	var a: = Vector2(from.x, from.z)
	var b: = Vector2(to.x, to.z)
	radius = maxf(0.0, radius)
	if world.river and not world.river.travel_clear(a, b, radius): return false
	if perimeter_stage < 1: return true
	for i in world.layout.walls_xz.size():
		if world.encounters.has_method("wall_breached") and world.encounters.wall_breached(i): continue
		var row: Array = world.layout.walls_xz[i]
		var center: = Vector2(row[0], row[1])
		var half: = Vector2(float(row[2]), float(row[3])) * 0.5
		if _intersects_box(a, b, center - half - Vector2.ONE * radius, center + half + Vector2.ONE * radius):
			return false
	for gate in world.gates:
		if gate.get("breached") == true: continue
		var local_a: Vector3 = gate.to_local(from)
		var local_b: Vector3 = gate.to_local(to)
		var u: = Vector2(local_a.x, local_a.z)
		var v: = Vector2(local_b.x, local_b.z)
		var limit: float = radius + gate.LEAF_DEPTH * 0.5
		if not _intersects_box(u, v, Vector2( - gate.HALF_SPAN, - gate.LEAF_LENGTH) - Vector2.ONE * limit, Vector2(gate.HALF_SPAN, gate.LEAF_LENGTH) + Vector2.ONE * limit):
			continue
		for side: float in [-1.0, 1.0]:
			var hinge: = Vector2(side * gate.HALF_SPAN, 0.0)
			var tip: = hinge + Vector2( - side * cos(gate.angle), - gate.swing_direction * sin(gate.angle)) * float(gate.LEAF_LENGTH)
			if u.is_equal_approx(v):
				if u.distance_squared_to(Geometry2D.get_closest_point_to_segment(u, hinge, tip)) <= limit * limit: return false
			else:
				var closest: = Geometry2D.get_closest_points_between_segments(u, v, hinge, tip)
				if closest[0].distance_squared_to(closest[1]) <= limit * limit: return false
	return not (world.snow_truck.initialized and world.snow_truck.intersects_closed_door(from, to, radius))




func orbit_planes(feet: Vector3, reach: float) -> PackedVector3Array:
	var planes: = PackedVector3Array()
	if perimeter_stage < 1: return planes
	var rect: Vector4 = COURTS[perimeter_stage - 1]
	if feet.x < rect.x - reach or feet.x > rect.z + reach or feet.z < rect.y - reach or feet.z > rect.w + reach: return planes
	var p: = Vector2(feet.x, feet.z)
	for i in world.layout.walls_xz.size():
		if world.encounters.has_method("wall_breached") and world.encounters.wall_breached(i): continue
		var row: Array = world.layout.walls_xz[i]
		var center: = Vector2(row[0], row[1])
		var half: = Vector2(row[2], row[3]) * 0.5
		_add_orbit_plane(planes, p, p.clamp(center - half, center + half), 0.0, reach)
	for gate in world.gates:
		if gate.get("breached") == true: continue
		var local: Vector3 = gate.to_local(feet)
		if absf(local.x) > reach + gate.HALF_SPAN or absf(local.z) > reach + gate.LEAF_LENGTH: continue
		for side: float in [-1.0, 1.0]:
			var hinge: = Vector2(side * gate.HALF_SPAN, 0.0)
			var tip: = hinge + Vector2( - side * cos(gate.angle), - gate.swing_direction * sin(gate.angle)) * float(gate.LEAF_LENGTH)
			var point: = Geometry2D.get_closest_point_to_segment(Vector2(local.x, local.z), hinge, tip)
			var nearest: Vector3 = gate.to_global(Vector3(point.x, 0, point.y))
			_add_orbit_plane(planes, p, Vector2(nearest.x, nearest.z), gate.LEAF_DEPTH * 0.5, reach)
	if world.snow_truck.initialized and world.snow_truck.garage.visible and world.snow_truck.door.collision_layer != 0:
		var garage: Node3D = world.snow_truck.garage
		var local: = garage.to_local(feet)
		var edge: = garage.to_global(Vector3(clampf(local.x, -1.44, 1.44), 0, 0))
		_add_orbit_plane(planes, p, Vector2(edge.x, edge.z), 0.1, reach)
	return planes

func _add_orbit_plane(planes: PackedVector3Array, p: Vector2, point: Vector2, thickness: float, reach: float) -> void :
	var direction: = p - point
	var d: = direction.length()
	if d >= reach + thickness or d < 1e-05: return
	var n: = direction / d
	planes.append(Vector3(n.x, n.y, n.dot(point) + thickness + 0.04))

func _intersects_box(a: Vector2, b: Vector2, low: Vector2, high: Vector2) -> bool:
	var delta: = b - a
	var enter: = 0.0
	var leave: = 1.0
	for axis in 2:
		if absf(delta[axis]) < 1e-06:
			if a[axis] < low[axis] or a[axis] > high[axis]: return false
		else:
			var first: = (low[axis] - a[axis]) / delta[axis]
			var last: = (high[axis] - a[axis]) / delta[axis]
			enter = maxf(enter, minf(first, last))
			leave = minf(leave, maxf(first, last))
			if enter > leave: return false
	return true


func occupies_camp_ground(pos: Vector3, crown_radius: = 0.17) -> bool:
	if perimeter_stage < 1: return false
	var r: Vector4 = COURTS[perimeter_stage - 1]
	var p: = Vector2(pos.x, pos.z)
	if perimeter_stage == 3:
		var queue: = Rect2(Vector2(counter_center_x - 1.25, r.y - 8.25), Vector2(4.79, 8.25)).grow(crown_radius)
		if queue.has_point(p): return true
	var nearest: = p.clamp(Vector2(r.x, r.y), Vector2(r.z, r.w))
	if p.distance_to(nearest) <= crown_radius + 0.19: return true
	for gate in world.gates:
		var at: Vector3 = gate.to_local(pos)
		if absf(at.x) < gate.HALF_SPAN + crown_radius and absf(at.z) < 2.15 + crown_radius: return true
	return false

func tree_fall_direction(at: Vector3, wanted: Vector3, height: float, radius: float) -> Vector3:
	if perimeter_stage < 1: return wanted
	var r: Vector4 = COURTS[perimeter_stage - 1]
	var p: = Vector2(at.x, at.z)
	var normal: = p - p.clamp(Vector2(r.x, r.y), Vector2(r.z, r.w))
	if normal.is_zero_approx(): return wanted
	var ray: = Vector2(wanted.x, wanted.z) * height
	var margin: = Vector2.ONE * (radius + 0.19)
	if not _intersects_box(p, p + ray, Vector2(r.x, r.y) - margin, Vector2(r.z, r.w) + margin): return wanted
	var outward := Vector3(normal.x, 0, normal.y).normalized()
	# When the cut runs along the fence, steer diagonally out of camp so the
	# enlarged crown clears the yard without sweeping back over the cutter.
	return (outward + wanted.slide(outward)).normalized() if wanted.dot(outward) >= 0.0 else outward

func safe_drop_origin(p: Vector3, radius: float) -> Vector3:
	if world.river: p = world.river.safe_feet(p, radius)
	if travel_clear(p, p, radius): return p


	var inside: = is_inside_camp(p)
	for ring in range(1, 17):
		for i in 16:
			var direction: = Vector2.RIGHT.rotated(TAU * i / 16.0)
			var q: = p + Vector3(direction.x, 0, direction.y) * (0.12 * ring)
			if is_inside_camp(q) == inside and travel_clear(q, q, radius): return q
	return p

func clip_travel(from: Vector3, to: Vector3, radius: float) -> Vector3:
	if travel_clear(from, to, radius): return to
	var safe: = 0.0
	var blocked: = 1.0
	for i in 12:
		var fraction: = (safe + blocked) * 0.5
		if travel_clear(from, from.lerp(to, fraction), radius): safe = fraction
		else: blocked = fraction
	var stop: = from.lerp(to, safe)
	stop.y = to.y
	return stop

func set_perimeter(stage: int, animate: bool, refresh_wall: = false) -> void :
	stage = clampi(stage, 0, COURTS.size())
	if stage == perimeter_stage and not refresh_wall: return
	var previous: = perimeter_stage
	perimeter_stage = stage
	wall_revision += 1
	var r: Vector4 = COURTS[maxi(0, stage - 1)]


	var gap: = float(world.gates[0].HALF_SPAN)
	var rows: = [
		[(r.x - gap) * 0.5, r.w, - gap - r.x, FENCE_DEPTH], [(gap + r.z) * 0.5, r.w, r.z - gap, FENCE_DEPTH], 
		[r.z, (r.y - gap) * 0.5, FENCE_DEPTH, - gap - r.y], [r.z, (gap + r.w) * 0.5, FENCE_DEPTH, r.w - gap], 
		[(r.x + r.z) * 0.5, r.y, r.z - r.x, FENCE_DEPTH], [r.x, (r.y + r.w) * 0.5, FENCE_DEPTH, r.w - r.y]
	]
	garage_wall_half.collision_layer = 0
	if stage == 3 and world.inventory.complete("snow_garage"):
		var left: float = world.snow_truck.GARAGE_X - world.snow_truck.HALF_DOOR
		var right: float = world.snow_truck.GARAGE_X + world.snow_truck.HALF_DOOR
		rows[1] = [(gap + left) * 0.5, r.w, left - gap, FENCE_DEPTH]
		rows.append([(right + r.z) * 0.5, r.w, r.z - right, FENCE_DEPTH])
	world.layout.camp_rect_xz = [r.x, r.y, r.z, r.w]
	world.layout.walls_xz = rows
	world.layout.gates[0].center_xz = [0.0, r.w]
	world.layout.gates[1].center_xz = [r.z, 0.0]
	var transforms: Array[Transform3D] = []
	for i in rows.size():
		var row: Array = rows[i]
		var body: StaticBody3D = world.camp_colliders[i] if i < 6 else garage_wall_half
		body.position = Vector3(row[0], PALISADE_HEIGHT * 0.5, row[1])
		body.collision_layer = 1 if stage > 0 else 0
		var collider: CollisionShape3D = body.get_child(1)
		(collider.shape as BoxShape3D).size = Vector3(row[2], PALISADE_HEIGHT, row[3])
		var along_x: = float(row[2]) > float(row[3])
		var length: = maxf(row[2], row[3])


		var spans: = [Vector2( - length * 0.5, length * 0.5)]
		if i == 4 and stage == 3:
			var dock_offset: = counter_center_x - float(row[0])
			spans = [Vector2( - length * 0.5, dock_offset - CounterLayout.HALF_BAY), Vector2(dock_offset + CounterLayout.HALF_BAY, length * 0.5)]
		for span: Vector2 in spans:
			var width: = span.y - span.x
			var count: = maxi(1, roundi(width / 2.6))
			for j in count:
				var offset: = span.x + width * (j + 0.5) / count
				var center: = Vector3(row[0] + (offset if along_x else 0.0), 0.0, row[1] + (0.0 if along_x else offset))
				var angle: = 0.0
				if i in [2, 3]: angle = PI * 0.5
				elif i == 4: angle = PI
				elif i == 5: angle = - PI * 0.5
				var axes: = Basis(Vector3.UP, angle)
				axes.x *= width / (count * 2.6)
				axes.y *= PALISADE_HEIGHT / PANEL.get_aabb().end.y
				transforms.append(Transform3D(axes, center))
	palisade_transforms = transforms
	var instances: = palisades.multimesh
	instances.instance_count = transforms.size()
	for i in transforms.size(): instances.set_instance_transform(i, transforms[i])
	palisades.visible = stage > 0
	for i in world.gates.size():
		var gate = world.gates[i]
		gate.position = world.point(world.layout.gates[i].center_xz)
		gate.set_earned(stage > 0)
	var half_size: = Vector2((r.z - r.x) * 0.5, (r.w - r.y) * 0.5)
	var center: = Vector2((r.x + r.z) * 0.5, (r.y + r.w) * 0.5)
	if perimeter_tween: perimeter_tween.kill()
	if animate and previous > 0 and stage > previous:
		perimeter_tween = create_tween().set_parallel(true)
		perimeter_tween.tween_method( func(v: Vector2): snow.set_shader_parameter("half_court", v), snow.get_shader_parameter("half_court"), half_size, 0.46)
		perimeter_tween.tween_method( func(v: Vector2): snow.set_shader_parameter("court_center", v), snow.get_shader_parameter("court_center"), center, 0.46)
		palisades.scale.y = 0.12
		perimeter_tween.tween_property(palisades, "scale:y", 1.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		palisades.scale.y = 1.0
		snow.set_shader_parameter("half_court", half_size)
		snow.set_shader_parameter("court_center", center)
	if world.forest and not world.forest.records.is_empty():
		world.forest.refresh_camp(animate)
	if stage > 0:


		if world.resource_tree:
			var starter: Node3D = world.resource_tree
			var size: Vector2 = starter.visual_dimensions()
			var radius: float = size.x + 0.18 * size.y
			if occupies_camp_ground(starter.position, radius):
				starter.position.z = maxf(starter.position.z, r.w + radius + 0.35)
				starter.position.x = minf(starter.position.x, - world.gates[0].HALF_SPAN - radius - 0.22)
		for tree: Node3D in world.trees:
			if tree.phase == "falling" and not tree.is_queued_for_deletion():
				var size: Vector2 = tree.visual_dimensions()
				tree.fall_direction = tree_fall_direction(tree.position, tree.fall_direction, size.y, size.x)
				var fraction: float = tree.falling_clock / tree.FALL_SECONDS
				tree._pose(tree.FALL_MAX * fraction * fraction)
		for drop: Dictionary in world.drops.values():
			var radius: float = world.loose_clearance(drop.kind)
			var start: = safe_drop_origin(drop.from, radius)
			drop.from = start
			drop.at = clip_travel(start, drop.at, radius)
	perimeter_changed.emit()

func install_hearth() -> void :
	var base: Node3D = world.camp_built.get_node("CenteredHearth_StudioTrialOnly")
	for child in base.get_children():
		if not child is StaticBody3D: child.hide()
	const HEARTH_SCALE: = 0.76
	var shell: Node3D = world.model(HEARTH, base, 2.25 * HEARTH_SCALE)
	hearth_shell = shell
	shell.name = "RecoveredStoneFurnace"
	var fire: = OmniLight3D.new()
	coal_glow = fire
	fire.name = "CoalGlow"
	fire.light_color = Color("ff9d4b")
	fire.light_energy = 0.84
	fire.omni_range = 3.0 * HEARTH_SCALE
	fire.position = Vector3(0.03, 0.68, 0.72) * HEARTH_SCALE
	base.add_child(fire)
	ignition.shader = preload("res://assets/field_camp/hearth_ignition.gdshader")
	for m: MeshInstance3D in shell.find_children("*", "MeshInstance3D", true, false):
		m.layers = 2
		hearth_stones.append(m)
	fire.light_cull_mask = 3
	hearth_fire.install(shell, fire)
	for body in base.get_children():
		if body is StaticBody3D:
			var shape: CollisionShape3D = body.get_child(0)
			var cylinder: = shape.shape as CylinderShape3D
			hearth_footprint = shape
			cylinder.radius = 1.14 * HEARTH_SCALE
			cylinder.height = 1.35 * HEARTH_SCALE
			shape.position.y = cylinder.height * 0.5


func clear_hearth_footprint(at: Vector3) -> Vector3:
	var center: = hearth_footprint.global_position
	var offset: = Vector2(at.x - center.x, at.z - center.z)
	var radius: = (hearth_footprint.shape as CylinderShape3D).radius + float(world.layout.actor_radius) + 0.025
	if offset.length_squared() >= radius * radius: return at
	var outward: = offset.normalized() if not offset.is_zero_approx() else Vector2.DOWN
	return Vector3(center.x + outward.x * radius, at.y, center.z + outward.y * radius)

var bank_snow_fill: ImageTexture

func _bank_snow_fill() -> ImageTexture:
	if bank_snow_fill == null:
		var image: = Image.create_empty(4, 192, false, Image.FORMAT_RGB8)

		var tier_light: = [Color("7499c4"), Color("91afd2"), Color("eff9ff")]
		for y in image.get_height():
			var tier: = floori(float(y) / 64.0)
			var across_tier: = (float(y % 64) + 0.5) / 64.0
			var exposed_shoulder: = smoothstep(0.68 if tier == 0 else 0.79, 0.95, across_tier)
			var fill: Color = tier_light[tier] if tier == 2 else tier_light[tier] * lerpf(0.71, 1.0, exposed_shoulder)
			for x in image.get_width():
				image.set_pixel(x, y, fill)
		bank_snow_fill = ImageTexture.create_from_image(image)
	return bank_snow_fill

func canopy_ink(material: Material) -> Material:
	if not material is BaseMaterial3D or material.has_meta(&"snow_pine_tinted") or material.resource_name.to_lower() not in ["crown", "lip"]:
		return material
	if not canopy_materials.has(material):
		var shaded: = material.duplicate() as BaseMaterial3D
		# Use the painted snow tier shading while the crowns cast shadows.
		shaded.disable_receive_shadows = true
		var skirt: = material.resource_name.to_lower() == "lip"
		var bank: = material.resource_path.begins_with("res://assets/reference_forest/bank_pine_")
		if bank:


			shaded.normal_scale = 0.23
			shaded.metallic_specular = 0.04
			shaded.roughness = 1.0
			shaded.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
			shaded.albedo_color *= Color(0.44, 0.51, 0.66) if skirt else Color(0.62, 0.68, 0.77)
			shaded.emission = Color("486996") if skirt else Color("7499c5")
			shaded.emission_energy_multiplier = 0.24 if skirt else 0.64
		else:
			shaded.albedo_color *= Color(0.44, 0.51, 0.66) if skirt else Color(0.62, 0.63, 0.72)
			shaded.emission = Color("4973b0") if skirt else Color("4c79bc")
			shaded.emission_energy_multiplier = 0.32 if skirt else 0.6
		shaded.emission_enabled = true
		shaded.emission_texture = null
		shaded.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
		if bank and not skirt:
			shaded.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			shaded.emission_texture = _bank_snow_fill()
		shaded.set_meta(&"snow_pine_tinted", true)
		canopy_materials[material] = shaded
	return canopy_materials[material]

# Static forest batches use three painted PBR surfaces. Their normal atlases
# are constant across every texel. Preserve that exact tangent-space sample
# and its strength, while omitting the absent metallic/roughness texture reads.
var grove_paints := {}
var grove_shaders := {}
# Keyed by texture identity during forest construction. Ineligible
# images keep the source material on every surface sharing that image.
var grove_normals := {}

func _uniform_grove_normal(texture: Texture2D) -> Variant:
	if grove_normals.has(texture): return grove_normals[texture]
	grove_normals[texture] = null
	var start := Time.get_ticks_usec()
	var image := texture.get_image()
	preload("res://field_wait_trace.gd").finish(&"Forest.normal_texture.get_image", start)
	if not image or image.get_format() not in [Image.FORMAT_RGB8, Image.FORMAT_RGBA8]: return null
	var normal := image.get_pixel(0, 0)
	var uniform_image := Image.create_empty(image.get_width(), image.get_height(), false, image.get_format())
	uniform_image.fill(normal)
	if image.has_mipmaps(): uniform_image.generate_mipmaps()
	if image.get_data() == uniform_image.get_data():
		grove_normals[texture] = Vector3(normal.r, normal.g, normal.b)
	return grove_normals[texture]

func _grove_shader_path(source: BaseMaterial3D) -> String:
	# Preserve the general shader for materials outside the authored trunk
	# and crown combinations. Avoid compiling dead branches for the grove.
	if source.diffuse_mode == BaseMaterial3D.DIFFUSE_BURLEY and not source.emission_texture:
		if source.disable_receive_shadows: return "res://assets/field_world/grove_snow.gdshader"
		return "res://assets/field_world/grove_bark.gdshader"
	var shaders := GROVE_WRAP if source.diffuse_mode == BaseMaterial3D.DIFFUSE_LAMBERT_WRAP else GROVE_BURLEY
	return shaders[int(source.disable_receive_shadows)]

func _grove_paint(source: BaseMaterial3D) -> Material:
	if grove_paints.has(source): return grove_paints[source]
	grove_paints[source] = source
	if source.uv1_scale != Vector3.ONE or source.uv1_offset != Vector3.ZERO \
			or source.uv2_scale != Vector3.ONE or source.uv2_offset != Vector3.ZERO \
			or source.cull_mode != BaseMaterial3D.CULL_BACK \
			or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
			or not source.normal_enabled or not source.normal_texture or not source.albedo_texture \
			or source.roughness_texture or source.metallic_texture \
			or source.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		return source
	var normal: Variant = _uniform_grove_normal(source.normal_texture)
	if normal == null: return source
	# Allocate shader RIDs in original surface order, including on a cold
	# load. Reordering opaque ties changes a few antialiased edge pixels.
	var path := _grove_shader_path(source)
	if not grove_shaders.has(path):
		grove_shaders[path] = load(path)
	var paint := ShaderMaterial.new()
	paint.shader = grove_shaders[path]
	paint.set_shader_parameter("paint", source.albedo_texture)
	paint.set_shader_parameter("tint", source.albedo_color)
	paint.set_shader_parameter("vertex_paint", source.vertex_color_use_as_albedo)
	paint.set_shader_parameter("metallic", source.metallic)
	paint.set_shader_parameter("roughness", source.roughness)
	paint.set_shader_parameter("specular", source.metallic_specular)
	paint.set_shader_parameter("sampled_normal", normal)
	paint.set_shader_parameter("normal_depth", source.normal_scale)
	paint.set_shader_parameter("emission_color", source.emission)
	paint.set_shader_parameter("emission_energy", source.emission_energy_multiplier if source.emission_enabled else 0.0)
	paint.set_shader_parameter("fill_mapped", source.emission_texture != null)
	if source.emission_texture: paint.set_shader_parameter("snow_fill", source.emission_texture)
	paint.set_meta(&"grove_source", source)
	grove_paints[source] = paint
	return paint

func tint_canopy(node: Node3D) -> void :
	var parts: Array[MeshInstance3D] = []
	world.meshes(node, parts)
	for part in parts:
		for i in part.mesh.get_surface_count():
			var material: = part.get_active_material(i)
			var shaded: = canopy_ink(material)
			if material != shaded: part.set_surface_override_material(i, shaded)

func install_woods() -> void :
	var parent: = Node3D.new()
	parent.name = "PeripheralSnowForest"
	world.add_child(parent)

	var positions: = [Vector2(-13, 3), Vector2(-15, 1), Vector2(-12, -1.4), Vector2(-11.7, -5.4), Vector2(-9.7, -7.2), 
		Vector2(-7.5, -9.5), Vector2(-5.7, -10.4), Vector2(-2.4, -10.8), Vector2(0.4, -12.3), Vector2(3.1, -10.6), 
		Vector2(6.2, -11.1), Vector2(9.2, -10.2), Vector2(11.4, -8.6), Vector2(14.8, -7.8), 
		Vector2(-15, 5.5), Vector2(-17, 8.2), Vector2(-14.4, 11.2), Vector2(-12, 14), Vector2(-15, 14.2), 
		Vector2(-7.0, 2.65), Vector2(-8.4, 4.8), Vector2(-7.0, 7.45), Vector2(-9.4, 8.5), 
		Vector2(-10.4, 4.7), Vector2(-9.9, 11.1), Vector2(-7.5, 12.5), Vector2(-6.2, 14.6), 
		Vector2(7.8, -6.0), Vector2(9.55, -4.9), Vector2(11.6, -4.0), Vector2(13.4, -3.5), 
		Vector2(9.8, 3.95), Vector2(11.6, 5.45), Vector2(12.45, 7.85), Vector2(14.5, 8.2), 
		Vector2(10.9, 10.1), Vector2(13.15, 10.3), Vector2(14.1, 12.25), Vector2(16.1, 11.4)]


	for row in 3:
		for column in 13:
			var x: = -13.4 + column * 1.58 + (row % 2) * 0.73
			var z: = -5.3 - row * 1.32 + sin(column * 1.41 + row) * 0.27
			positions.append(Vector2(x, z))
		for column in 8:
			var x: = -6.15 - row * 1.32 + sin(column * 1.7 + row) * 0.22
			var z: = -4.25 + column * 1.58 + (row % 2) * 0.67
			positions.append(Vector2(x, z))
	for column in 8:

		positions.append(Vector2(2.5 + column * 1.45, 21.2 + sin(column) * 0.45))
		positions.append(Vector2(14.8 + sin(column * 1.42) * 0.5, 10.2 + column * 1.5))


	pine_scenes.assign(world.CONIFERS)
	pine_scenes.append_array(BANK_CONIFERS)
	var prototypes: Array[Node3D] = []
	for scene in pine_scenes:
		var tree := scene.instantiate() as Node3D
		prototypes.append(tree)
		var shape: Vector2 = world.ResourceTreeScript.native_shape(scene, tree)
		pine_shapes.append(shape)
		pine_occluders.append(pine_occlusion_bands(tree, shape.y))
	var variant_count: int = world.CONIFERS.size()

	var relocated: Array[Transform3D] = []
	var relocated_trunks: Array[float] = []
	for i in SEASONAL_POCKETS.size():
		var old_root: Vector2 = SEASONAL_SOURCE_ANCHORS[i]
		var root: Vector2 = SEASONAL_POCKETS[i]
		var source_id: = "pine@%d,%d" % [roundi(old_root.x * 1000), roundi(old_root.y * 1000)]
		var height: float = world.ResourceTreeScript.height_at(hash(source_id))
		var yaw: = i * 2.39996
		var trunk_scale: float = world.ResourceTreeScript.TREE_SCALE * (1.05 + 0.2 * fposmod(i * 0.618, 1))
		if root != old_root:

			var key: = Vector2i(roundi(root.x * 1000), roundi(root.y * 1000))
			grove_source_aliases[key] = source_id
			var mesh_scale := height / pine_shapes[variant_count].y
			var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * mesh_scale)
			relocated.append(Transform3D(basis, Vector3(root.x, 0.0, root.y)))
			relocated_trunks.append(trunk_scale * ORIGINAL_BANK_TRUNK_SCALE)
		else:
			seasonal_source_ids[source_id] = true
			if camp_state == 0 and world.has_method("_add_pine"):
				var stem: Node3D = world._add_pine(root, 0, source_id, null, height, yaw, trunk_scale)
				seasonal_pines.append(stem)
	var blocked: Array[Vector2] = []
	if "trees" in world:
		for tree: Node3D in world.trees:
			tint_canopy(tree)
			if tree not in seasonal_pines:
				blocked.append(Vector2(tree.position.x, tree.position.z))

	if not seasonal_pines.is_empty(): blocked.append_array(SEASONAL_SOURCE_ANCHORS)
	var permanent_roots: = blocked.duplicate()
	if "enemies" in world:
		for enemy: Node3D in world.enemies:
			blocked.append(Vector2(enemy.position.x, enemy.position.z))
	var transforms: = []
	var trunk_scales: Array[Array] = []
	for variant in pine_scenes.size():
		transforms.append([])
		trunk_scales.append([])
	var occupied: Array[Vector2] = []
	var quarry_tree: = 0
	var initial := positions.size()
	for i in 32:
		var offset: = Vector2(1.35, 0).rotated(2.39996 * i)
		var candidate: Vector2 = positions[i] + offset
		if absf(candidate.x) > 7.5 or candidate.y < -7.0: positions.append(candidate)
	var existing_count: = positions.size()
	positions.append_array(FOREST_BANKS)
	var understory_start: = positions.size()
	positions.append_array(FOREST_UNDERSTORY)
	var far_bank_start := positions.size()


	for row in range(-2, 4):
		for column in 10:
			var along: = (float(column) - 4.5) * 1.7 + float(row % 2) * 0.77
			var depth: = float(row) * 1.64 + sin(float(column) * 1.73 + float(row)) * 0.24
			positions.append(Vector2(-12.8, -13.6) + Vector2(0.84, - 0.54) * along + Vector2( - 0.54, - 0.84) * depth)
	for i in positions.size():
		var at: Vector2 = positions[i]

		var reserved_roots: = blocked if i < existing_count else permanent_roots
		var root_clearance_squared: = 1.44 if i >= understory_start else 3.2
		if reserved_roots.any( func(p: Vector2): return p.distance_squared_to(at) < root_clearance_squared) or occupied.any( func(p: Vector2): return p.distance_squared_to(at) < 1.60):
			continue
		occupied.append(at)


		if at.distance_squared_to(Vector2(-6, 3)) < 2.4 * 2.4 and quarry_tree < QUARRY_EDGE.size():
			at = QUARRY_EDGE[quarry_tree]
			quarry_tree += 1
		var faces_clearing := i >= existing_count or at.y < -3.8
		var variant := i % variant_count + (variant_count if faces_clearing else 0)
		var seed := hash(Vector2i(roundi(at.x * 1000), roundi(at.y * 1000)))
		var height: float = world.ResourceTreeScript.height_at(seed)
		var basis := Basis(Vector3.UP, i * 2.39996).scaled(Vector3.ONE * (height / pine_shapes[variant].y))
		transforms[variant].append(Transform3D(basis, Vector3(at.x, 0, at.y)))
		# Preserve the original contact datum for this root when its visual grows.
		var trunk_scale := (0.72 + 0.19 * fposmod(i * 0.618, 1)) if i < initial else (0.48 + 0.19 * fposmod(i * 0.414, 1))
		if i >= far_bank_start:
			trunk_scale = 0.76 + 0.14 * fposmod(i * 0.618, 1)
		elif i >= understory_start:
			trunk_scale = 0.63 + 0.1 * fposmod(i * 0.618, 1)
		elif i >= existing_count:
			trunk_scale = 0.75 + 0.15 * fposmod(i * 0.618, 1)
		trunk_scales[variant].append(trunk_scale * (ORIGINAL_BANK_TRUNK_SCALE if faces_clearing else 1.0))
	transforms[variant_count].append_array(relocated)
	trunk_scales[variant_count].append_array(relocated_trunks)
	# The exterior trees use the same authored meshes as the grove. Keep their
	# original transforms, shadow policy, and source registration order.
	var exterior := world.get_node("ExteriorExactT01Visuals") as Node3D
	var exact: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://conifers.json"))
	var exterior_orders: Array[Dictionary] = []
	for variant in pine_scenes.size(): exterior_orders.append({})
	for i in exact.instances.size():
		var row: Dictionary = exact.instances[i]
		var variant := int(row.variant) - 1
		var pine := exterior.get_node(String(row.id)) as Node3D
		exterior_orders[variant][transforms[variant].size()] = i
		transforms[variant].append(pine.global_transform)
		trunk_scales[variant].append(float(row.scale))
	exterior.hide()
	var depth_enabled := DisplayServer.get_name() != "headless" \
		and RenderingServer.get_current_rendering_method() == "gl_compatibility"
	for variant in pine_scenes.size():
		var tree := prototypes[variant]
		var parts: Array[MeshInstance3D] = []
		world.meshes(tree, parts)
		var yard: Array[int] = []
		var backdrop: Array[int] = []
		for i in transforms[variant].size():
			var at: Vector3 = transforms[variant][i].origin
			if not exterior_orders[variant].has(i) and is_backdrop_pine(at):
				backdrop.append(i)
			else:
				yard.append(i)
		# Submit nearer opaque instances first so overlapping crowns can
		# reject backdrop fragments through the ordinary depth buffer.
		var eye: Vector3 = world.camera.global_basis.z
		var authored: Array = transforms[variant]
		for placements: Array[int] in [yard, backdrop]:
			placements.sort_custom(func(a: int, b: int) -> bool:
				return eye.dot(authored[a].origin) > eye.dot(authored[b].origin))
		for part in parts:
			var lit_mesh := part.mesh.duplicate() as Mesh
			for i in lit_mesh.get_surface_count():
				var paint := canopy_ink(part.get_active_material(i))
				if depth_enabled and paint is BaseMaterial3D: paint = _grove_paint(paint)
				lit_mesh.surface_set_material(i, paint)
			var depth_mesh := PineDepth.mesh_for(lit_mesh) if depth_enabled else null
			for is_backdrop: bool in [false, true]:
				var placements := backdrop if is_backdrop else yard
				if placements.is_empty(): continue
				var multi := MultiMesh.new()
				multi.transform_format = MultiMesh.TRANSFORM_3D
				multi.mesh = lit_mesh
				multi.instance_count = placements.size()
				var roots: Array[Transform3D] = []
				var contacts: Array[float] = []
				for i in placements.size():
					var index: int = placements[i]
					var at: Transform3D = transforms[variant][index]
					roots.append(at)
					contacts.append(trunk_scales[variant][index])
					multi.set_instance_transform(i, at * part.transform)
				var grove := MultiMeshInstance3D.new()
				grove.multimesh = multi
				grove.set_meta("tree_variant", variant)
				grove.set_meta("tree_placements", roots)
				grove.set_meta("tree_trunk_scales", contacts)
				grove.set_meta("tree_authored_indices", placements)
				grove.set_meta("tree_exterior_orders", exterior_orders[variant])
				grove.set_meta("tree_mesh_pose", part.transform)
				if is_backdrop:
					configure_backdrop_pine(grove)
					grove.lod_bias = BACKDROP_LOD_BIAS
				parent.add_child(grove)
				if depth_mesh:
					var depth := PineDepth.add_to(grove, depth_mesh)
					grove.set_meta("pine_depth_pass", depth)
					if not is_backdrop:
						# One position-only surface replaces the three lit
						# surfaces in shadow maps. Off-camera pines still cast.
						grove.set_meta("pine_shadow_pass", PineDepth.add_to(grove, depth_mesh, true))
						grove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tree.free()

func pine_occlusion_bands(tree: Node3D, height: float) -> Array[AABB]:
	# Tight, conservative bounds keep the wide upper crowns from promoting
	# every trunk that is merely near the camera ray at ground level.
	const BAND_COUNT := 5
	var band_height := height / BAND_COUNT
	var bands: Array[AABB] = []
	bands.resize(BAND_COUNT)
	var parts: Array[MeshInstance3D] = []
	world.meshes(tree, parts)
	for part in parts:
		var pose := part.transform
		var parent := part.get_parent() as Node3D
		while parent != tree:
			pose = parent.transform * pose
			parent = parent.get_parent() as Node3D
		var faces := part.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var bounds := AABB(pose * faces[i], Vector3.ZERO)
			bounds = bounds.expand(pose * faces[i + 1]).expand(pose * faces[i + 2])
			var first := clampi(floori(bounds.position.y / band_height), 0, BAND_COUNT - 1)
			var last := clampi(floori(bounds.end.y / band_height), 0, BAND_COUNT - 1)
			for j in range(first, last + 1):
				var slab := bounds
				slab.position.y = maxf(bounds.position.y, j * band_height) if j > 0 else bounds.position.y
				slab.size.y = minf(bounds.end.y, (j + 1) * band_height) - slab.position.y
				bands[j] = bands[j].merge(slab) if bands[j].has_surface() else slab
	return bands


func is_backdrop_pine(at: Vector3) -> bool:
	return not YARD_SHADOW_BOUNDS.has_point(Vector2(at.x, at.z))


func configure_backdrop_pine(part: GeometryInstance3D) -> void:
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func flat_label(parent: Node3D, at: Vector3, px: float) -> Label3D:
	var label: = Label3D.new()
	label.position = at
	label.rotation.x = - PI / 2
	label.font_size = 48
	label.pixel_size = px
	label.outline_size = 9
	label.modulate = Color("fff5db")
	label.outline_modulate = Color("332824")
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)
	return label



const PlotCostLabel = preload("res://plot_cost_label.gd")

func cost_row(parent: Node3D, kinds: Array, z: float) -> Node3D:
	var row: = Node3D.new()
	row.position = Vector3(0, 0.009, z)
	parent.add_child(row)
	for kind: String in kinds:
		var icon: = Sprite3D.new()
		icon.name = kind + "_icon"
		icon.axis = Vector3.AXIS_Y
		icon.centered = true
		if kind in ["planks", "blocks"]:
			const Atlas = preload("res://assets/field_ui/camp_goods.png")
			var glyph: = AtlasTexture.new()
			glyph.atlas = Atlas
			var side: = Atlas.get_width() / 4.0
			var index: = 9 if kind == "planks" else 10
			glyph.region = Rect2((index % 4) * side, floori(index / 4.0) * side, side, side)
			icon.texture = glyph
		else:
			icon.texture = preload("res://field_hud.gd").MATERIAL_ICONS.get(kind)
		icon.pixel_size = 0.0046
		icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		row.add_child(icon)
		var number: = flat_label(row, Vector3.ZERO, 0.0092)
		number.modulate = Color.WHITE
		number.name = kind
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PlotCostLabel.reflow(row)
	return row

func show_costs(row: Node3D, due: Dictionary) -> void :
	for kind in due:
		var number: = row.get_node_or_null(NodePath(kind)) as Label3D
		if number:
			var units: int = int(due[kind]) if Progress.Kinds.form(kind) in ["piece", "unit"] else Progress.units(due[kind])
			number.text = str(units) if preload("res://field_hud.gd").MATERIAL_ICONS.has(kind) or kind in ["planks", "blocks"] else "%d %s" % [units, Progress.Kinds.label(kind).to_lower()]
	PlotCostLabel.reflow(row)

func install_payment(anchor: Node3D, upgrade: bool) -> void :
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DONOR + "build_inlay.json"))
	anchor.name = "OrbitUpgradeFloor" if upgrade else "ConstructionPaymentFloor"
	add_child(anchor)
	var at: = UPGRADE if upgrade else BUY
	anchor.position = Vector3(at.x, 0.008, at.y)
	anchor.add_child(StationPad.create("upgrade" if upgrade else "build"))
	StationPad.glyph_socket(anchor, "upgrade" if upgrade else "build", false)
	if upgrade: anchor.scale = Vector3(0.84, 1.0, 0.84)
	for role in ["gray", "brackets"]:
		var brush: = SurfaceTool.new()
		brush.begin(Mesh.PRIMITIVE_TRIANGLES)
		var layer: = StationPad.FACE_Y + (0.0 if role == "gray" else 0.002)
		for p in data.vertices[role]:
			brush.set_normal(Vector3.UP)
			var point: = Vector2(float(p[0]), float(p[2]))
			if role == "brackets":


				var uv: = point.abs()
				var elbow: = Vector2(0.43, 0.43)
				var centerline: Vector2
				if uv.x < elbow.x:
					centerline = Vector2(maxf(uv.x, 0.332), 0.506)
				elif uv.y < elbow.y:
					centerline = Vector2(0.506, maxf(uv.y, 0.332))
				else:
					centerline = elbow + (uv - elbow).normalized() * 0.076
				var pivot: = Vector2(0.506, 0.506)
				point = point.sign() * (pivot + Vector2(0.035, 0.035) + (centerline - pivot) * 1.04 + (uv - centerline) * 2.65)
			brush.add_vertex(Vector3(point.x * 2.64, layer, - point.y * 2.18))
		var mark: = MeshInstance3D.new()
		mark.name = role.capitalize()
		mark.mesh = brush.commit()
		if role == "gray":
			var fill: = ShaderMaterial.new()
			fill.shader = FILL
			StationPad.ground_color(fill, "upgrade" if upgrade else "build")
			fill.set_shader_parameter("funded", Color("3bc615"))
			payment_ink["upgrade" if upgrade else "buy"] = fill
			mark.material_override = fill
		else:
			var ink: = Finish.tinted(Finish.INK, StationPad.bracket_color(false))
			payment_brackets["upgrade" if upgrade else "buy"] = ink
			mark.material_override = ink
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		anchor.add_child(mark)
	if upgrade:
		var icon: = Sprite3D.new()
		icon.texture = preload("res://assets/field_camp/orbit_upgrade.svg")
		icon.axis = Vector3.AXIS_Y
		icon.pixel_size = 0.005
		icon.position = Vector3(0, StationPad.FACE_Y + 0.006, - 0.24)
		icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		anchor.add_child(icon)
		upgrade_label = flat_label(anchor, Vector3(0, StationPad.FACE_Y + 0.007, 0.53), 0.0068)
		set_upgrade_payment(Progress.OFFERS[Progress.AXES])
	else:
		var castle: = Sprite3D.new()
		castle.name = "Castle"
		castle.axis = Vector3.AXIS_Y
		castle.texture = preload("res://assets/field_camp/hearth_mark.svg")
		castle.pixel_size = 0.0084
		castle.position = Vector3(0, StationPad.FACE_Y + 0.006, - 0.29)
		castle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		anchor.add_child(castle)
		payment_costs = cost_row(anchor, ["wood"], 0.49)
		payment_costs.position.y += StationPad.FACE_Y
		show_costs(payment_costs, Progress.OFFERS[Progress.HEARTH])

func set_payment(remaining: Dictionary) -> void :
	show_costs(payment_costs, remaining)

func set_payment_progress(fraction: float, receiver: String = "buy") -> void :
	if payment_ink.has(receiver):
		payment_ink[receiver].set_shader_parameter("paid", clampf(fraction, 0, 1))

func set_hearth_payment_focus(focused: bool) -> void :
	if focused == hearth_payment_focus: return
	hearth_payment_focus = focused
	payment_brackets.buy.set_shader_parameter("pigment", StationPad.bracket_color(focused))

func set_upgrade_payment(remaining: Dictionary) -> void :
	var stone: = int(remaining.get("stone", 0))
	var meat: = int(remaining.get("meat", 0))
	upgrade_pending = stone + meat > 0
	upgrade_label.text = "Stone  %d    Meat  %d" % [Progress.units(stone), Progress.units(meat)]
	upgrade_anchor.hide()

func set_built(built: bool, animate: = true) -> void :
	animate = animate and not world.access.values.reduced_motion
	if camp_state == int(built): return
	camp_state = int(built)
	hearth_fire.set_fired(built)
	set_perimeter(maxi(1, perimeter_stage) if built else 0, animate)
	if built:
		for tree in seasonal_pines:
			tree.hide()
			world.retire_tree(tree, false)
		seasonal_pines.clear()
	world.purchase_pad_view.hide()
	buy_anchor.visible = not built
	upgrade_anchor.hide()
	if reveal_tween: reveal_tween.kill()
	if built and animate:


		var final_height: = hearth_shell.scale.y
		reveal_tween = create_tween().set_parallel(true).set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		hearth_shell.scale.y = final_height * 0.78
		reveal_tween.tween_property(hearth_shell, "scale:y", final_height, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		for mesh in hearth_stones:
			mesh.material_overlay = ignition
		ignition.set_shader_parameter("heat", 0.0)
		reveal_tween.tween_method( func(t: float): ignition.set_shader_parameter("heat", t), 0.0, 1.0, 0.06).set_delay(0.035)
		reveal_tween.tween_method( func(t: float): ignition.set_shader_parameter("heat", t), 1.0, 0.0, 0.33).set_delay(0.18)
		reveal_tween.tween_method( func(t: float): snow.set_shader_parameter("reveal", t), 0.0, 1.0, 0.34).set_delay(0.075)
		palisades.position.y = -1.55
		reveal_tween.tween_property(palisades, "position:y", 0.0, 0.23).set_delay(0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		for mesh in gate_art:
			var y: = mesh.position.y
			mesh.position.y = y - 1.55
			reveal_tween.tween_property(mesh, "position:y", y, 0.23).set_delay(0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		reveal_tween.chain().tween_callback(_clear_ignition)
	else:
		_clear_ignition()
		snow.set_shader_parameter("reveal", 1.0 if built else 0.0)

func _clear_ignition() -> void :
	for mesh in hearth_stones:
		mesh.material_overlay = null
