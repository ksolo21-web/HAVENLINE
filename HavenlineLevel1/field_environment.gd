extends Node3D
const Finish = preload("res://field_finishes.gd")
const GroveSurface = preload("res://assets/field_world/grove_surface.gdshader")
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
const PALISADE_ALBEDO: = preload("res://assets/field_camp/frontier_palisade_albedo.jpg")
const PALISADE_ORM: = preload("res://assets/field_camp/frontier_palisade_orm.jpg")
const PALISADE_NORMAL: = preload("res://assets/field_camp/frontier_palisade_normal.jpg")
const PALISADE_FILL: = preload("res://assets/field_camp/frontier_palisade_emission.jpg")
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


const Catalog := preload("res://field_camp_catalog.gd")
var camp_layout_level := 0
var smokehouse_site := Rect2()
var camp_fence := PackedVector2Array()
var polygon_walls: Array[StaticBody3D] = []
var panel_ranges: Array[Vector2i] = []
var packed_floor: MeshInstance3D
var floor_ink := ShaderMaterial.new()
var locked_plots: Node3D
var plot_ink := StandardMaterial3D.new()
const FENCE_DEPTH: = 0.6
const PALISADE_HEIGHT := 2.10
const COUNTER_HATCH_WIDTH := 3.54
const GATE_POST_HEIGHT := 2.20
const ORIGINAL_BANK_TRUNK_SCALE := 1.05
# Keep full-detail shadows on the yard ring. Background groves retain their
# meshes and silhouettes but need not submit the same crowns to shadow maps.
const YARD_SHADOW_BOUNDS := Rect2(-14.6, -13.6, 29.2, 25.0)
const BACKDROP_LOD_BIAS := .6
var counter_center_x: = CounterLayout.CENTER_X
var counter_hatch := Vector2.INF
var perimeter_stage: = -1
var wall_query_bounds := PackedVector4Array()
var wall_revision: = 0
var palisades: MultiMeshInstance3D
var palisade_root: Node3D
var yard_run: Node3D
var yard_panels := PackedInt32Array()
var yard_wall := -1
var palisade_chunks: Array[MultiMeshInstance3D] = []
var palisade_shadow_chunks: Array[MultiMeshInstance3D] = []
# Each authored panel remains indexed by row for reveal/breach updates.
var panel_draw_slots: Array[Vector2i] = []
const PALISADE_CHUNK_METRES := 5.2
var palisade_transforms: Array[Transform3D] = []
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

func _process(delta: float) -> void :
	if world and world.camera and world.actor:
		world.forest.update_render_window(world.camera)
		resource_sightline.update(world, delta)
		_fit_locked_labels(world.camera)

func _exit_tree() -> void :
	RenderingServer.global_shader_parameter_set("field_player_eye", Vector3.ZERO)
	RenderingServer.global_shader_parameter_set("field_survivor_a", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set("field_survivor_b", Vector4.ZERO)
	for aperture: StringName in resource_sightline.COMBAT_APERTURES:
		RenderingServer.global_shader_parameter_set(aperture, Vector4.ZERO)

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
	floor_ink.shader = SNOW
	floor_ink.set_shader_parameter("packed_floor", true)
	packed_floor = MeshInstance3D.new()
	packed_floor.material_override = floor_ink
	packed_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	packed_floor.name = "AuthoredCampFloor"
	world.camp_built.add_child(packed_floor)
	plot_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plot_ink.albedo_color = Color("#a7773a")
	locked_plots = Node3D.new()
	locked_plots.name = "LockedExpansionPlots"
	add_child(locked_plots)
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
			var colors: = {"timber_dark": "6e5140", "iron": "343640", "brass": "c69655", "snow": "e8f2f6", "blue": "455966", "rope": "d9bb8a", "timber": "b39a8a"}
			ink.set_shader_parameter("base_color", Color(colors.get(code, "85614a")))
			ink.set_shader_parameter("detail_strength", 0.012)
			if code in ["timber", "timber_dark"]:
				ink.set_shader_parameter("ground_bounce", 0.26)
				ink.set_shader_parameter("emission_color", Vector3(0.040, 0.030, 0.022))
			if code == "snow":
				ink.set_shader_parameter("emission_color", Vector3(0.16, 0.188, 0.218))
			elif code == "rope":
				ink.set_shader_parameter("emission_color", Vector3(0.118, 0.08, 0.046))
			elif code == "iron":
				ink.set_shader_parameter("emission_color", Vector3(0.038, 0.041, 0.046))
			if code == "timber":
				ink.set_shader_parameter("use_reference_grain", true)
				ink.set_shader_parameter("reference_grain", GRAIN)
				# Weathered brown to sit with the Meshy palisade (was the golden grain at full strength).
				ink.set_shader_parameter("grain_mix", 0.45)
			palette[code] = ink
		vis.set_surface_override_material(i, palette[code])
	return vis

# A panel keeps its authored four surface colors in a single MultiMesh draw.
static var batched_panel: ArrayMesh
static var panel_shadow: ArrayMesh

func _batched_panel_mesh() -> ArrayMesh:
	if batched_panel: return batched_panel
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var palette_ids := PackedVector2Array()
	var triangles := PackedInt32Array()
	for i in PANEL.get_surface_count():
		var arrays := PANEL.surface_get_arrays(i)
		var imported := PANEL.surface_get_material(i)
		var material_name := imported.resource_name.to_lower()
		var color_index := ["timber", "timber_dark", "snow", "rope", "iron"].find(material_name)
		var count: int = arrays[Mesh.ARRAY_VERTEX].size()
		var vertex_base := vertices.size()
		vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		for j in count:
			colors.append(arrays[Mesh.ARRAY_COLOR][j] if arrays[Mesh.ARRAY_COLOR] != null else Color.WHITE)
			uv.append(arrays[Mesh.ARRAY_TEX_UV][j])
			palette_ids.append(Vector2(maxi(0, color_index), 0.0))
		if arrays[Mesh.ARRAY_INDEX] == null:
			for j in count: triangles.append(vertex_base + j)
		else:
			for j: int in arrays[Mesh.ARRAY_INDEX]: triangles.append(vertex_base + j)
	out[Mesh.ARRAY_VERTEX] = vertices
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_TEX_UV2] = palette_ids
	out[Mesh.ARRAY_INDEX] = triangles
	var material := ShaderMaterial.new()
	material.shader = TIMBER
	material.set_shader_parameter("vertex_palette", true)
	# Meshy frontier palisade: one textured PBR surface (albedo, ORM, normal, ambient fill).
	material.set_shader_parameter("use_maps", true)
	material.set_shader_parameter("albedo_map", PALISADE_ALBEDO)
	material.set_shader_parameter("orm_map", PALISADE_ORM)
	material.set_shader_parameter("normal_map", PALISADE_NORMAL)
	material.set_shader_parameter("emission_map", PALISADE_FILL)
	# The shader's normal map needs tangents; the OBJ arrays carry none.
	var tangent_tool := SurfaceTool.new()
	tangent_tool.create_from_arrays(out)
	tangent_tool.generate_tangents()
	out = tangent_tool.commit_to_arrays()
	# Use the same authored positions, normals, UVs, palette and material.
	# Keep the full mesh when close; a distant panel can use fewer triangles.
	var imported := ImporterMesh.new()
	imported.add_surface(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, material)
	imported.generate_lods(25.0, 60.0, [])
	batched_panel = imported.get_mesh()
	# The visible mesh keeps all donor triangles. A simplified donor
	# silhouette casts the shadow from the same regional transforms.
	var shadow_arrays := out.duplicate()
	var last_lod := imported.get_surface_lod_count(0) - 1
	if last_lod >= 0:
		shadow_arrays[Mesh.ARRAY_INDEX] = imported.get_surface_lod_indices(0, last_lod)
	panel_shadow = ArrayMesh.new()
	panel_shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shadow_arrays)
	return batched_panel

func _make_palisade_chunk() -> MultiMeshInstance3D:
	var chunk := MultiMeshInstance3D.new()
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = _batched_panel_mesh()
	chunk.multimesh = instances
	chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	palisade_root.add_child(chunk)
	palisade_chunks.append(chunk)
	var shadow := MultiMeshInstance3D.new()
	var shadow_instances := MultiMesh.new()
	shadow_instances.transform_format = MultiMesh.TRANSFORM_3D
	shadow_instances.mesh = panel_shadow
	shadow.multimesh = shadow_instances
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	chunk.add_child(shadow)
	palisade_shadow_chunks.append(shadow)
	return chunk


func install_walls() -> void :
	palisade_root = Node3D.new()
	palisade_root.name = "SnowboundPalisades"
	world.camp_built.add_child(palisade_root)
	palisades = _make_palisade_chunk()
	var civilian := preload("res://technical_gate.gd").new()
	world.camp_built.add_child(civilian)
	civilian.rotation.y = -PI * 0.5
	civilian.build("gate-west-civilian", 2.12)
	world.gates.append(civilian)
	for gate in world.gates:
		gate.hinge_moved.connect( func(_angle: float): wall_revision += 1)
		for i in 2:
			var leaf: AnimatableBody3D = gate._leaf_bodies[i]
			var vis: = donor_mesh(DOOR)
			leaf.add_child(vis)
			gate_art.append(vis)
			var leaf_y: float = gate.LEAF_HEIGHT / DOOR.get_aabb().end.y
			vis.position.y = - gate.LEAF_HEIGHT * 0.5
			vis.scale.y = leaf_y
			vis.scale.x = (2.0 * gate.half_span - gate.leaf_length - 0.01) / 1.124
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
				bolt.position = Vector3(gate.leaf_length * 0.5, - gate.LEAF_HEIGHT * 0.5, 0.0)
				gate.hinge_moved.connect( func(angle: float):
					bolt.position.x = gate.leaf_length * 0.5 - 0.34 * clampf(angle / 0.18, 0.0, 1.0))

			var post: = donor_mesh(POST)
			gate.add_child(post)
			gate_art.append(post)
			post.position = Vector3(sign_x * (gate.half_span + 0.15), - 0.045, 0)
			post.scale.y = (GATE_POST_HEIGHT - post.position.y) / POST.get_aabb().end.y
	set_perimeter(0, false)

func camp_plan() -> Dictionary:
	return Catalog.plan(maxi(1, camp_layout_level))

func south_gate_z() -> float:
	return float(camp_plan().south_gate_z)

func wood_a_position() -> Vector2:
	return Catalog.point(camp_plan().wood_a)

func is_inside_camp(pos: Vector3) -> bool:
	return perimeter_stage > 0 and Catalog.inside(camp_fence, Vector2(pos.x, pos.z))

func wall_rows(group: String) -> Array[int]:
	var indices: Array[int] = []
	for i in world.layout.walls_xz.size():
		if world.layout.walls_xz[i][5] == group:
			indices.append(i)
	return indices

func wall_is_breached(index: int) -> bool:
	return world.encounters.is_structure_down(world.layout.walls_xz[index][5])

func wall_local(index: int, at: Vector2) -> Vector2:
	var row: Array = world.layout.walls_xz[index]
	return (at - Vector2(row[0], row[1])).rotated(row[4])

# The L13 receipts strengthen the appearance of the existing east run.
# Reuse whole panels north of the trunk socket. Collision and raid HP stay
# on the original wall, so a breach still opens the entire passage.
func sync_yard_run(rebuilt := false) -> void:
	var book = world.inventory
	var stage := 0
	if camp_layout_level >= 13:
		if book.work_owned("fence_segment_1"): stage = 2
		elif book.work_owned("fence_segment_1_step1"): stage = 1
	if not rebuilt and stage == yard_panels.size(): return
	if yard_run:
		yard_run.free()
		yard_run = null
	yard_panels.clear()
	var old_wall := yard_wall
	yard_wall = -1
	if not rebuilt and old_wall >= 0:
		set_wall_breached(old_wall,wall_is_breached(old_wall))
	if stage == 0: return
	var port := Catalog.point(Catalog.data.trunk_ports.PE[0])
	for index in wall_rows("fence-east-north"):
		var row := panel_ranges[index]
		# The footprint is clockwise from the north-west corner.
		for local in range(row.x-1,-1,-1):
			var id := row.y + local
			var panel := palisade_transforms[id]
			var half := panel.basis.x * (PANEL.get_aabb().size.x * 0.5)
			if panel.origin.z + half.z > port.y - FENCE_DEPTH: continue
			yard_panels.append(id)
			if yard_panels.size() == stage: break
		if yard_panels.size() == stage:
			yard_wall = index
			break
		yard_panels.clear()
	if yard_wall < 0: return
	yard_run = Node3D.new()
	yard_run.name = "YardFence"
	palisade_root.add_child(yard_run)
	for i in range(stage+1):
		var panel := palisade_transforms[yard_panels[maxi(i-1,0)]]
		var post := donor_mesh(POST)
		post.scale.y = (PALISADE_HEIGHT + 0.55) / POST.get_aabb().end.y
		post.position = panel.origin + panel.basis.x * (PANEL.get_aabb().size.x * (0.5 if i==0 else -0.5))
		yard_run.add_child(post)
	set_wall_breached(yard_wall,wall_is_breached(yard_wall))

# Both the visible batch and its caster use this same transform.
func wall_panel_transform(panel_index: int, broken: bool) -> Transform3D:
	var pose := palisade_transforms[panel_index]
	if panel_index in yard_panels: pose.basis.y *= 1.16
	if broken: pose.origin.y = -16.0
	return pose

func set_wall_breached(index: int, broken: bool) -> void:
	if index == yard_wall: yard_run.visible = not broken
	var body := polygon_walls[index]
	var layer := 0 if broken or perimeter_stage < 1 else 1
	if body.collision_layer != layer:
		body.collision_layer = layer
		wall_revision += 1
	for i in panel_ranges[index].x:
		var panel_index := panel_ranges[index].y + i
		var draw_slot := panel_draw_slots[panel_index]
		var transform := wall_panel_transform(panel_index,broken)
		palisade_chunks[draw_slot.x].multimesh.set_instance_transform(draw_slot.y, transform)
		palisade_shadow_chunks[draw_slot.x].multimesh.set_instance_transform(draw_slot.y, transform)


func travel_clear(from: Vector3, to: Vector3, radius: = 0.0) -> bool:
	var a: = Vector2(from.x, from.z)
	var b: = Vector2(to.x, to.z)
	radius = maxf(0.0, radius)
	if world.river and not world.river.travel_clear(a, b, radius): return false
	if perimeter_stage < 1: return true
	if smokehouse_site.has_area():
		var limit := smokehouse_site.grow(radius)
		if _intersects_box(a, b, limit.position, limit.end): return false
	# Conservative broad phase only. The old exact local slab test below
	# still decides every candidate, including contacts on an end or corner.
	var inflation := radius * sqrt(2.) + .0001
	var query := Vector4(minf(a.x,b.x)-inflation, minf(a.y,b.y)-inflation,
		maxf(a.x,b.x)+inflation, maxf(a.y,b.y)+inflation)
	for i in world.layout.walls_xz.size():
		var bounds := wall_query_bounds[i]
		if query.z < bounds.x or query.x > bounds.z or query.w < bounds.y or query.y > bounds.w: continue
		if wall_is_breached(i): continue
		var row: Array = world.layout.walls_xz[i]
		var half := Vector2(row[2], row[3]) * 0.5 + Vector2.ONE * radius
		if _intersects_box(wall_local(i, a), wall_local(i, b), -half, half):
			return false
	for gate in world.gates:
		if not gate.active or gate.breached: continue
		var local_a: Vector3 = gate.to_local(from)
		var local_b: Vector3 = gate.to_local(to)
		var u: = Vector2(local_a.x, local_a.z)
		var v: = Vector2(local_b.x, local_b.z)
		var limit: float = radius + gate.LEAF_DEPTH * 0.5
		if not _intersects_box(u, v, Vector2( - gate.half_span, - gate.leaf_length) - Vector2.ONE * limit, Vector2(gate.half_span, gate.leaf_length) + Vector2.ONE * limit):
			continue
		for side: float in [-1.0, 1.0]:
			var hinge: = Vector2(side * gate.half_span, 0.0)
			var tip: = hinge + Vector2( - side * cos(gate.angle), - gate.swing_direction * sin(gate.angle)) * float(gate.leaf_length)
			if u.is_equal_approx(v):
				if u.distance_squared_to(Geometry2D.get_closest_point_to_segment(u, hinge, tip)) <= limit * limit: return false
			else:
				var closest: = Geometry2D.get_closest_points_between_segments(u, v, hinge, tip)
				if closest[0].distance_squared_to(closest[1]) <= limit * limit: return false
	return not (world.snow_truck.initialized and world.snow_truck.intersects_closed_door(from, to, radius))




func orbit_planes(feet: Vector3, reach: float) -> PackedVector3Array:
	var planes: = PackedVector3Array()
	if perimeter_stage < 1: return planes
	var p := Vector2(feet.x, feet.z)
	if not Catalog.bounds(camp_fence).grow(reach).has_point(p): return planes
	for i in world.layout.walls_xz.size():
		if wall_is_breached(i): continue
		var row: Array = world.layout.walls_xz[i]
		var center := Vector2(row[0], row[1])
		var half := Vector2(row[2], row[3]) * 0.5
		var local := wall_local(i, p).clamp(-half, half)
		_add_orbit_plane(planes, p, center + local.rotated(-float(row[4])), 0.0, reach)
	for gate in world.gates:
		if not gate.active or gate.breached: continue
		var local: Vector3 = gate.to_local(feet)
		if absf(local.x) > reach + gate.half_span or absf(local.z) > reach + gate.leaf_length: continue
		for side: float in [-1.0, 1.0]:
			var hinge: = Vector2(side * gate.half_span, 0.0)
			var tip: = hinge + Vector2( - side * cos(gate.angle), - gate.swing_direction * sin(gate.angle)) * float(gate.leaf_length)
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
	var p := Vector2(pos.x, pos.z)
	if Catalog.lane_rect().grow(crown_radius).has_point(p): return true
	if Catalog.inside(camp_fence, p) or p.distance_to(Catalog.nearest_edge(camp_fence, p)) <= crown_radius + 0.19:
		return true
	for outline: Array in camp_plan().apron:
		var poly := Catalog.polygon(outline)
		if Catalog.inside(poly, p) or p.distance_to(Catalog.nearest_edge(poly, p)) <= crown_radius + 0.19:
			return true
	for gate in world.gates:
		var at: Vector3 = gate.to_local(pos)
		if gate.active and absf(at.x) < gate.half_span + crown_radius and absf(at.z) < 2.15 + crown_radius: return true
	return false

func _fall_clears_fence(start: Vector2, direction: Vector3, height: float, padding: float) -> bool:
	var endpoint := start + Vector2(direction.x, direction.z) * height
	for i in camp_fence.size():
		var a := camp_fence[i]
		var b := camp_fence[(i + 1) % camp_fence.size()]
		var closest := Geometry2D.get_closest_points_between_segments(start, endpoint, a, b)
		if closest[0].distance_to(closest[1]) <= padding: return false
	return true

func tree_fall_direction(at: Vector3, wanted: Vector3, height: float, radius: float) -> Vector3:
	if perimeter_stage < 1: return wanted
	var p := Vector2(at.x, at.z)
	var normal := p - Catalog.nearest_edge(camp_fence, p)
	if normal.is_zero_approx() or Catalog.inside(camp_fence, p): return wanted
	var padding := radius + 0.19
	if _fall_clears_fence(p, wanted, height, padding): return wanted
	var outward := Vector3(normal.x, 0, normal.y).normalized()
	# When the cut runs along the fence, steer diagonally out of camp so the
	# enlarged crown clears the yard without sweeping back over the cutter.
	var preferred := (outward + wanted.slide(outward)).normalized() if wanted.dot(outward) >= 0.0 else outward
	if _fall_clears_fence(p, preferred, height, padding): return preferred
	# By a notch, the preferred exit can sweep into another edge. Find the
	# closest clear bearing around the outward normal of the rooted tree.
	for step in range(1, 9):
		for side in [-1.0, 1.0]:
			var alternate := preferred.rotated(Vector3.UP, step * side * PI / 12.0)
			if _fall_clears_fence(p, alternate, height, padding): return alternate
	return preferred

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

func _edge_group(center: Vector2, outward: Vector2) -> String:
	if absf(outward.x) > absf(outward.y):
		if outward.x < 0.0: return "fence-west"
		return "fence-east-north" if center.y < 0.0 else "fence-east-south"
	if outward.y < 0.0: return "fence-north"
	return "fence-south-west" if center.x < 0.0 else "fence-south-east"

func garage_fence_exit() -> Vector2:
	var x: float = world.snow_truck.GARAGE_X
	var bounds := Catalog.bounds(camp_fence)
	var north := Vector2(x, bounds.position.y - 1.0)
	var south := Vector2(x, bounds.end.y + 1.0)
	var exit_at := Vector2(x, -INF)
	for i in camp_fence.size():
		var hit: Variant = Geometry2D.segment_intersects_segment(north, south, camp_fence[i], camp_fence[(i + 1) % camp_fence.size()])
		if hit is Vector2 and hit.y > exit_at.y:
			exit_at = hit
	return exit_at

func _wall_runs(gaps: Array[Vector2], garage_exit: Vector2) -> Array:
	var rows: Array = []
	for i in camp_fence.size():
		var a := camp_fence[i]
		var b := camp_fence[(i + 1) % camp_fence.size()]
		var midpoint := a.lerp(b, 0.5)
		var direction := (b - a).normalized()
		var outward := direction.orthogonal()
		if Catalog.inside(camp_fence, midpoint + outward * 0.1): outward = -outward
		var length := a.distance_to(b)
		var openings: Array[Vector2] = []
		if counter_hatch.is_finite() and Geometry2D.get_closest_point_to_segment(counter_hatch, a, b).is_equal_approx(counter_hatch):
			var center := a.distance_to(counter_hatch)
			var half_span := COUNTER_HATCH_WIDTH * 0.5
			openings.append(Vector2(center - half_span, center + half_span))
		for gap in gaps:
			var nearest := Geometry2D.get_closest_point_to_segment(gap, a, b)
			if not nearest.is_equal_approx(gap): continue
			var center := a.distance_to(gap)
			var pitch := float(Catalog.data.door_clear) * 0.5
			openings.append(Vector2(center - pitch, center + pitch))
		if garage_exit.is_finite() and Geometry2D.get_closest_point_to_segment(garage_exit, a, b).is_equal_approx(garage_exit):
			var center := a.distance_to(garage_exit)
			var half_door: float = world.snow_truck.HALF_DOOR
			openings.append(Vector2(center - half_door, center + half_door))
		openings.sort_custom(func(first: Vector2, second: Vector2) -> bool: return first.x < second.x)
		openings.append(Vector2(length, length))
		var start := 0.0
		for opening in openings:
			var end := minf(opening.x, length)
			var span := end - start
			if span > 0.001:
				var center := a + direction * (start + end) * 0.5
				rows.append([center.x, center.y, span, FENCE_DEPTH, -direction.angle(), _edge_group(center, outward)])
			start = maxf(start, opening.y)
	return rows

func set_counter_hatch(at: Vector2) -> void:
	if counter_hatch == at: return
	counter_hatch = at
	if not polygon_walls.is_empty():
		set_perimeter(perimeter_stage, false, true)

func _append_wall_art(transforms: Array[Transform3D], along: Basis, center: Vector3,
		span: float, height: float) -> void:
	if span <= 0.001: return
	var count := maxi(1, roundi(span / 2.6))
	var shape := along.scaled_local(Vector3(span / (count * 2.6), height / PANEL.get_aabb().end.y, 1.0))
	for j in count:
		var offset := span * ((j + 0.5) / count - 0.5)
		transforms.append(Transform3D(shape, center + along.x * offset))

func _rebuild_walls(rows: Array) -> void:
	var transforms: Array[Transform3D] = []
	panel_ranges.clear()
	for i in rows.size():
		if i == polygon_walls.size():
			var body := StaticBody3D.new()
			# Keep the wall layer for actor movement/direct queries. An immobile
			# wall never scans for other bodies, including adjacent wall boxes.
			body.collision_mask = 0
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			body.add_child(shape)
			world.camp_built.add_child(body)
			polygon_walls.append(body)
		var row: Array = rows[i]
		var body := polygon_walls[i]
		body.position = Vector3(row[0], PALISADE_HEIGHT * 0.5, row[1])
		body.rotation.y = row[4]
		(body.get_child(0).shape as BoxShape3D).size = Vector3(row[2], PALISADE_HEIGHT, row[3])
		var first := transforms.size()
		var along := Basis(Vector3.UP, row[4])
		var center := Vector3(row[0], 0.0, row[1])
		_append_wall_art(transforms, along, center, float(row[2]), PALISADE_HEIGHT)
		panel_ranges.append(Vector2i(transforms.size() - first, first))
	for i in range(rows.size(), polygon_walls.size()):
		polygon_walls[i].collision_layer = 0
	palisade_transforms = transforms
	_refresh_palisade_chunks()
	if camp_layout_level >= 13 or yard_run: sync_yard_run(true)
	for i in rows.size():
		set_wall_breached(i, wall_is_breached(i))


func _refresh_palisade_chunks() -> void:
	# One MultiMesh has one aggregate culling box. Keep the authored panels
	# and single material, but bound each batch tightly so an off-camera wing
	# isn't drawn (and needn't all be submitted for shadow culling).
	var bucket_by_cell: Dictionary = {}
	var indices: Array[PackedInt32Array] = []
	panel_draw_slots.resize(palisade_transforms.size())
	for i in palisade_transforms.size():
		var p := palisade_transforms[i].origin
		var cell := Vector2i(floori(p.x / PALISADE_CHUNK_METRES), floori(p.z / PALISADE_CHUNK_METRES))
		if not bucket_by_cell.has(cell):
			bucket_by_cell[cell] = indices.size()
			indices.append(PackedInt32Array())
		var bucket: int = bucket_by_cell[cell]
		var row := indices[bucket]
		panel_draw_slots[i] = Vector2i(bucket, row.size())
		row.append(i)
		indices[bucket] = row
	for i in indices.size():
		var chunk := palisade_chunks[i] if i < palisade_chunks.size() else _make_palisade_chunk()
		var row := indices[i]
		var shadow := palisade_shadow_chunks[i].multimesh
		chunk.multimesh.instance_count = row.size()
		shadow.instance_count = row.size()
		for j in row.size():
			chunk.multimesh.set_instance_transform(j, palisade_transforms[row[j]])
			shadow.set_instance_transform(j, palisade_transforms[row[j]])
		chunk.show()
	for i in range(indices.size(), palisade_chunks.size()):
		palisade_chunks[i].multimesh.instance_count = 0
		palisade_shadow_chunks[i].multimesh.instance_count = 0
		palisade_chunks[i].hide()

func _floor_mesh(outlines: Array[PackedVector2Array]) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for outline in outlines:
		var indices := Geometry2D.triangulate_polygon(outline)
		for i in indices:
			var vertex := outline[i]
			surface.set_normal(Vector3.UP)
			surface.add_vertex(Vector3(vertex.x, 0.008, vertex.y))
	return surface.commit() if not outlines.is_empty() else null

func _sync_locked_plots(plan: Dictionary) -> void:
	for child in locked_plots.get_children():
		locked_plots.remove_child(child)
		child.queue_free()
	if plan.locked.is_empty(): return
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES, plot_ink)
	var drawn := false
	for plot: Dictionary in plan.locked:
		var outline := Catalog.polygon(plot.verts)
		var outside := Geometry2D.clip_polygons(outline, camp_fence)
		if outside.is_empty(): continue
		drawn = true
		for loop: PackedVector2Array in outside:
			for i in loop.size():
				var a := loop[i]
				var b := loop[(i + 1) % loop.size()]
				lines.surface_add_vertex(Vector3(a.x, 0.023, a.y))
				lines.surface_add_vertex(Vector3(b.x, 0.023, b.y))
		var plot_center := Catalog.bounds(outside[0]).get_center()
		var spot := locked_label_spot(plot_center, Catalog.bounds(outline), _pad_points(plan))
		var label := Label3D.new()
		label.name = plot.id
		label.text = "🔒 %s\n%s" % [plot.title, Catalog.LOCKED_COPY]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 22
		label.pixel_size = 0.0075
		label.outline_size = 8
		label.outline_modulate = Color(0.05, 0.08, 0.1, 0.9)
		label.modulate = Color("#f8e6c4")
		locked_plots.add_child(label)
		label.position = Vector3(spot.x, 1.35 if plot.id == "crew_alcove" else 1.15, spot.y)
	if drawn:
		lines.surface_end()
		var overlay := MeshInstance3D.new()
		overlay.mesh = lines
		overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		locked_plots.add_child(overlay)

## A locked-area caption shows only while all of it fits on screen. One that
## runs past a screen edge hides until the camera brings it fully back.
func _fit_locked_labels(camera: Camera3D) -> void:
	if locked_plots.get_child_count() == 0: return
	var view := camera.get_viewport().get_visible_rect()
	for child in locked_plots.get_children():
		var label := child as Label3D
		if label: label.visible = label_fits_view(label, camera, view)

## True when every corner of a billboard caption projects inside the view.
static func label_fits_view(label: Label3D, camera: Camera3D, view: Rect2) -> bool:
	var box := label.get_aabb()
	var scale := label.global_basis.get_scale()
	var right := camera.global_basis.x.normalized() * scale.x
	var up := camera.global_basis.y.normalized() * scale.y
	for x: float in [box.position.x, box.end.x]:
		for y: float in [box.position.y, box.end.y]:
			var corner := label.global_position + right * x + up * y
			if camera.is_position_behind(corner): return false
			var at := camera.unproject_position(corner)
			if at.x < view.position.x or at.y < view.position.y or at.x > view.end.x or at.y > view.end.y:
				return false
	return true

## Keep a locked-plot caption inside the fence, clear of the trees, and clear
## of every payment pad. A short inward step handles the screen edge; nearby
## pads then push the caption along the inset.
static func locked_label_spot(plot_center: Vector2, camp: Rect2, pads: PackedVector2Array = PackedVector2Array()) -> Vector2:
	var inner := camp.grow(-1.15)
	var spot := plot_center
	var inward := camp.get_center() - plot_center
	if inward.length() > 0.2:
		spot += inward.normalized() * minf(0.8, inward.length() * 0.25)
	if _inset_open(inner):
		spot = _clamp_to_inset(spot, inner)
	const CLEARANCE := 3.2
	for _step in 8:
		var push := Vector2.ZERO
		for pad in pads:
			var away := spot - pad
			var distance := away.length()
			if distance < 0.05:
				away = Vector2.RIGHT
				distance = 0.05
			if distance < CLEARANCE:
				push += away.normalized() * (CLEARANCE - distance)
		if push.length() < 0.04:
			break
		spot += push
		if _inset_open(inner):
			spot = _clamp_to_inset(spot, inner)
	return spot

static func _inset_open(inner: Rect2) -> bool:
	return inner.has_area() and inner.size.x > 0.4 and inner.size.y > 0.4

static func _clamp_to_inset(spot: Vector2, inner: Rect2) -> Vector2:
	var margin := Vector2(0.05, 0.05)
	return spot.clamp(inner.position + margin, inner.end - margin)

func _pad_points(plan: Dictionary) -> PackedVector2Array:
	var pads := PackedVector2Array()
	for id in plan.get("projects", {}):
		var project: Dictionary = plan.projects[id]
		if project.has("xz"):
			pads.append(Catalog.point(project.xz))
	for row: Dictionary in plan.get("slots", []):
		if row.has("xz"):
			pads.append(Catalog.point(row.xz))
	return pads

func _move_harvest(plan: Dictionary) -> void:
	var wood := Catalog.point(plan.wood_a)
	if is_instance_valid(world.resource_tree):
		# Keep the gathering route anchored at wood-a and the trunk beyond the notch.
		var crown: Vector2 = world.resource_tree.visual_dimensions()
		world.resource_tree.position = Vector3(wood.x, world.resource_tree.position.y, wood.y + crown.x)
	if is_instance_valid(world.survivor):
		world.survivor.update_harvest_sites(wood)
	for tree: Node3D in world.trees:
		if tree.has_meta(&"camp_harvest_home") and tree.phase != "falling":
			tree.position.z = float(tree.get_meta(&"camp_harvest_home")) + wood.y - 7.30
		if tree.phase == "falling" and not tree.is_queued_for_deletion():
			var size: Vector2 = tree.visual_dimensions()
			tree.fall_direction = tree_fall_direction(tree.position, tree.fall_direction, size.y, size.x)
			var fraction: float = tree.falling_clock / tree.FALL_SECONDS
			tree._pose(tree.FALL_MAX * fraction * fraction)

func set_perimeter(stage: int, animate: bool, refresh_wall := false) -> void:
	var level := Catalog.extent_level(world.inventory)
	if stage == perimeter_stage and level == camp_layout_level and not refresh_wall: return
	var previous := perimeter_stage
	var grew := level > camp_layout_level or stage > previous
	perimeter_stage = stage
	camp_layout_level = level
	wall_revision += 1
	var plan := camp_plan()
	camp_fence = Catalog.polygon(plan.fence)
	var r := Catalog.bounds(camp_fence)
	# Legacy broad-phase readers may use this box. Occupancy uses camp_fence.
	world.layout.camp_rect_xz = [r.position.x, r.position.y, r.end.x, r.end.y]
	var gaps: Array[Vector2] = []
	for gate in world.gates:
		var at := Catalog.gate_position(plan, gate.gate_id)
		var available: bool = at.is_finite() and (gate.gate_id != "gate-east" or level >= 11)
		gate.set_earned(stage > 0 and available)
		if not available: continue
		gaps.append(at)
		gate.position = Vector3(at.x, 0.0, at.y)
		if gate.gate_id == "gate-south":
			var side_x := float(Catalog.data.door_clear) * 0.5
			gate.exterior_return_depth = 0.0
			for vertex in camp_fence:
				if is_equal_approx(absf(vertex.x), side_x):
					gate.exterior_return_depth = maxf(gate.exterior_return_depth, vertex.y - at.y)

	var garage_exit := Vector2.INF
	if stage > 0 and world.snow_truck.initialized and world.inventory.complete("snow_garage"):
		garage_exit = garage_fence_exit()
	var rows := _wall_runs(gaps, garage_exit)
	world.layout.walls_xz = rows
	wall_query_bounds.resize(rows.size())
	for i in rows.size():
		var row: Array = rows[i]
		var center := Vector2(row[0], row[1])
		var half := Vector2(row[2], row[3]) * .5
		var c := absf(cos(row[4]))
		var s := absf(sin(row[4]))
		var pad := Vector2(c * half.x + s * half.y, s * half.x + c * half.y)
		wall_query_bounds[i] = Vector4(center.x-pad.x, center.y-pad.y, center.x+pad.x, center.y+pad.y)
	_rebuild_walls(rows)
	palisade_root.visible = stage > 0
	var outlines: Array[PackedVector2Array] = [camp_fence]
	for outline: Array in plan.apron:
		outlines.append(Catalog.polygon(outline))
	packed_floor.mesh = _floor_mesh(outlines)
	packed_floor.visible = stage > 0
	_sync_locked_plots(plan)
	_move_harvest(plan)
	if world.forest and not world.forest.records.is_empty():
		world.forest.shift_south_rows(wood_a_position().y - 7.30)
		world.forest.refresh_camp(animate)
	if stage > 0:
		for drop: Dictionary in world.drops.values():
			var radius: float = world.loose_clearance(drop.kind)
			var start := safe_drop_origin(drop.from, radius)
			drop.from = start
			drop.at = clip_travel(start, drop.at, radius)
	if perimeter_tween: perimeter_tween.kill()
	if animate and previous > 0 and grew:
		perimeter_tween = create_tween()
		palisade_root.scale.y = 0.12
		perimeter_tween.tween_property(palisade_root, "scale:y", 1.0, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		palisade_root.scale.y = 1.0
	perimeter_changed.emit()


func install_hearth() -> void :
	var base: Node3D = world.camp_built.get_node("CenteredHearth")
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

static func _is_pbr_pine(material: Material) -> bool:
	if material == null: return false
	var path := material.resource_path
	return material.has_meta(&"havenline_pbr_pine") or (
		path.begins_with("res://assets/reference_forest/")
		and ("bank_pine_" in path or "/pine_" in path or "forester_work_pine" in path))

func canopy_ink(material: Material, imported_material: Material = null) -> Material:
	# The graphics preset may have cloned a material and cleared its path.
	# Its originating mesh surface still identifies the authored PBR asset.
	if _is_pbr_pine(material) or _is_pbr_pine(imported_material):
		return material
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
	var start := Time.get_ticks_usec()
	var image := source.normal_texture.get_image()
	preload("res://field_wait_trace.gd").finish(&"Forest.normal_texture.get_image", start)
	# Only literal three/four-channel normal images are eligible. A two-channel
	# normal (including BC5/RGTC_RG) reconstructs Z in the source shader.
	if not image or image.get_format() not in [Image.FORMAT_RGB8, Image.FORMAT_RGBA8]: return source
	var normal := image.get_pixel(0, 0)
	var uniform_image := Image.create_empty(image.get_width(), image.get_height(), false, image.get_format())
	uniform_image.fill(normal)
	if image.has_mipmaps(): uniform_image.generate_mipmaps()
	if image.get_data() != uniform_image.get_data(): return source
	var key := Vector2i(source.diffuse_mode, int(source.disable_receive_shadows))
	if not grove_shaders.has(key):
		var modes := "diffuse_lambert_wrap" if source.diffuse_mode == BaseMaterial3D.DIFFUSE_LAMBERT_WRAP else "diffuse_burley"
		if source.disable_receive_shadows: modes += ", shadows_disabled"
		var shader := Shader.new()
		shader.code = GroveSurface.code.replace("diffuse_burley", modes)
		grove_shaders[key] = shader
	var paint := ShaderMaterial.new()
	paint.shader = grove_shaders[key]
	paint.set_shader_parameter("paint", source.albedo_texture)
	paint.set_shader_parameter("tint", source.albedo_color)
	paint.set_shader_parameter("vertex_paint", source.vertex_color_use_as_albedo)
	paint.set_shader_parameter("metallic", source.metallic)
	paint.set_shader_parameter("roughness", source.roughness)
	paint.set_shader_parameter("specular", source.metallic_specular)
	paint.set_shader_parameter("sampled_normal", Vector3(normal.r, normal.g, normal.b))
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
			var shaded := canopy_ink(material, part.mesh.surface_get_material(i))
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

		# Preserve the opening east clearing and the original indices used for
		# yaw, variant and generated neighbours, regardless of encounter state.
		if at == Vector2(9.8, 3.95): continue
		var root_clearance_squared: = 1.44 if i >= understory_start else 3.2
		if blocked.any( func(p: Vector2): return p.distance_squared_to(at) < root_clearance_squared) or occupied.any( func(p: Vector2): return p.distance_squared_to(at) < 1.60):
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
	part.lod_bias = BACKDROP_LOD_BIAS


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
			var units := Progress.price_units(kind, int(due[kind]))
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
		reveal_tween.tween_method( func(t: float): floor_ink.set_shader_parameter("reveal", t), 0.0, 1.0, 0.34).set_delay(0.075)
		palisade_root.position.y = -1.55
		reveal_tween.tween_property(palisade_root, "position:y", 0.0, 0.23).set_delay(0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		for mesh in gate_art:
			var y: = mesh.position.y
			mesh.position.y = y - 1.55
			reveal_tween.tween_property(mesh, "position:y", y, 0.23).set_delay(0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		reveal_tween.chain().tween_callback(_clear_ignition)
	else:
		_clear_ignition()
		floor_ink.set_shader_parameter("reveal", 1.0 if built else 0.0)

func _clear_ignition() -> void :
	for mesh in hearth_stones:
		mesh.material_overlay = null
