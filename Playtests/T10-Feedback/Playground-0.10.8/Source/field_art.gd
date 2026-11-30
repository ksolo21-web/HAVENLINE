extends RefCounted

const PATHS := {
	"fuel": "res://assets/fuel_salvage/field_canister.glb",
	"fuel_donor": "res://assets/station_kit/cargo_crate.glb",
	"money": "res://assets/customer_counter/banded_notes.glb",
	"meal": "res://assets/customer_counter/cooked_game_meat.glb",
	"planks": "res://assets/shore_workshops/finished_planks.glb",
	"blocks": "res://assets/shore_workshops/dressed_block.glb",
	"wood": "res://assets/field/wood.glb",
	"stone": "res://assets/field/stone.glb",
	"meat": "res://assets/field/meat.glb",
	"wolf": "res://assets/field/hostile_wolf.glb",
	"coal": "res://assets/field/coal.glb",
	"metal": "res://assets/field/metal.glb",
	"slate": "res://assets/field/slate.glb",
}
# Compact item sizing from the owner's R4 core and selected raw/processed sheets.
# Normalize the longest horizontal side once in model space.
const WIDTHS := {"money": .44, "meal": .46, "planks": .48, "blocks": .48, "wood": .46, "stone": .50, "meat": .45, "wolf": 2.4, "coal": .53, "metal": .51, "slate": .59, "fuel": .39, "fuel_donor": 1.34, "crude_oil": .31}
const GROUND_WIDTHS := {"wood": WIDTHS.wood, "stone": WIDTHS.stone, "meat": WIDTHS.meat, "coal": WIDTHS.coal, "metal": WIDTHS.metal, "slate": WIDTHS.slate, "fuel": WIDTHS.fuel, "crude_oil": WIDTHS.crude_oil}
static var source_bounds := {}
static var source_scenes := {}

static func unit_extents(kind: String) -> Vector3:
	if kind == "crude_oil": return Vector3(.31, .36, .31)
	if not source_bounds.has(kind):
		var probe := make(kind)
		if not probe: return Vector3.ZERO
		probe.free()
	var raw: Vector3 = source_bounds[kind].size
	return raw * (float(WIDTHS[kind]) / maxf(.0001, maxf(raw.x, raw.z)))

static func _bounds(node: Node, parent_xform: Transform3D, found: Array[AABB]) -> void:
	var transform := parent_xform
	if node is Node3D:
		transform *= (node as Node3D).transform
	if node is MeshInstance3D and node.mesh:
		found.append(transform * node.mesh.get_aabb())
	for child in node.get_children():
		_bounds(child, transform, found)

static func make(kind: String, width: float = 0.0) -> Node3D:
	if kind == "crude_oil":
		var drum := _oil_drum()
		if width > 0.0: drum.scale = Vector3.ONE * width / WIDTHS.crude_oil
		return drum
	if not PATHS.has(kind):
		push_error("Unknown field asset " + kind)
		return null
	# Instances hold the mesh, not the PackedScene: retain the source while a
	# stream of identical drops is loaded, carried or displayed on its shelf.
	if not source_scenes.has(kind):
		var scene := load(String(PATHS[kind])) as PackedScene
		if not scene:
			push_error("Cannot load field art for " + kind)
			return null
		source_scenes[kind] = scene
	var model := (source_scenes[kind] as PackedScene).instantiate() as Node3D
	if not source_bounds.has(kind):
		var boxes: Array[AABB] = []
		_bounds(model, Transform3D.IDENTITY, boxes)
		if boxes.is_empty():
			model.free()
			return null
		var combined: AABB = boxes[0]
		for box in boxes:
			combined = combined.merge(box)
		source_bounds[kind] = combined
	var bounds: AABB = source_bounds[kind]
	var scale_factor := (width if width > 0.0 else float(WIDTHS[kind])) / maxf(.0001, maxf(bounds.size.x, bounds.size.z))
	var anchor := Node3D.new()
	anchor.name = kind.capitalize()
	var normalization := Node3D.new()
	normalization.name = "GroundedModel"
	anchor.add_child(normalization)
	normalization.add_child(model)
	normalization.scale = Vector3.ONE * scale_factor
	normalization.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * scale_factor
	return anchor


# 0.10.8: reuse loose drop and transfer-piece models instead of
# instantiating a new GLB scene for every resource drop or flight.
const POOL_LIMIT_PER_KEY := 48
const POOL_KEY := &"field_art_pool_key"
static var pool := {}
static var pool_made := 0
static var pool_reused := 0

static func take(kind: String, width: float = 0.0) -> Node3D:
	var key := "%s@%.3f" % [kind, width]
	var spare: Array = pool.get(key, [])
	while not spare.is_empty():
		var reused := spare.pop_back() as Node3D
		if is_instance_valid(reused):
			reused.transform = Transform3D.IDENTITY
			reused.visible = true
			pool_reused += 1
			return reused
	var made := make(kind, width)
	if made:
		made.set_meta(POOL_KEY, key)
		_crowd_range(made)
		pool_made += 1
	return made

## Return a model obtained from take(). Models from make() are freed.
static func give(node: Node3D) -> void:
	if not is_instance_valid(node): return
	if not node.has_meta(POOL_KEY):
		node.queue_free()
		return
	var key: String = node.get_meta(POOL_KEY)
	if not pool.has(key): pool[key] = []
	var spare: Array = pool[key]
	if spare.size() >= POOL_LIMIT_PER_KEY or spare.has(node):
		if not spare.has(node): node.queue_free()
		return
	if node.get_parent(): node.get_parent().remove_child(node)
	node.visible = false
	spare.append(node)

# Crowd culling for loose art (see field_warmup.gd); presets untouched.
static func _crowd_range(node: Node) -> void:
	if node is GeometryInstance3D and (node as GeometryInstance3D).visibility_range_end <= 0.0:
		(node as GeometryInstance3D).visibility_range_end = 48.0
		(node as GeometryInstance3D).visibility_range_end_margin = 4.0
	for child in node.get_children(): _crowd_range(child)

## Free pooled models (scene teardown).
static func drain_pool() -> void:
	for key in pool:
		for node in pool[key]:
			if is_instance_valid(node): node.free()
	pool.clear()

static var drum_parts: Array[CylinderMesh] = []

static func _oil_drum() -> Node3D:
	if drum_parts.is_empty():
		for spec in [[.145, .34, Color("#313948")], [.155, .035, Color("#8796a0")], [.149, .062, Color("#d38b3c")], [.041, .020, Color("#211c1a")]]:
			var mesh := CylinderMesh.new()
			mesh.top_radius = spec[0]
			mesh.bottom_radius = spec[0]
			mesh.height = spec[1]
			mesh.radial_segments = 12
			mesh.rings = 0
			var material := StandardMaterial3D.new()
			material.albedo_color = spec[2]
			material.metallic = .48
			material.roughness = .55
			mesh.material = material
			drum_parts.append(mesh)
	var drum := Node3D.new()
	drum.name = "CrudeOilDrum"
	for spec in [[0, .17], [1, .044], [1, .288], [2, .17], [3, .35]]:
		var part := MeshInstance3D.new()
		part.mesh = drum_parts[spec[0]]
		part.position = Vector3(.058 if spec[0] == 3 else 0., spec[1], 0.)
		drum.add_child(part)
	return drum
