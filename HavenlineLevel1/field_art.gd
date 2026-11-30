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

# Crowd culling for loose art (see the Warmup class below); presets untouched.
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

## 0.10.8 boot warm-up and crowd culling.
##
## Shader/pipeline compiles and first GLB instancing used to land on the
## first frames a resource, machine, fracture or truck appeared. During the
## boot frames this node streams those scenes with threaded loads, shows one
## instance of each just in front of the camera for WARM_FRAMES rendered
## frames (scaled to a speck so nothing is readable) so every material
## compiles while the intro plays, then frees it. Loose art kinds are routed
## through the FieldArt pool, so the first drops are already instantiated.
##
## Crowd culling: loose drops, flights and forest props get a visibility
## range end well beyond the play camera's view, so far-off crowds stop
## drawing. No graphics preset is changed (Ultra/High/Low untouched).
## (0.10.8: inner class so prepare_runtime.py can rebuild the shipped field_art.gdc.)
class Warmup extends Node3D:
	# Outer statics (take/give) are reached through the cached outer script.
	static func _art() -> GDScript:
		return load("res://field_art.gd")

	const WARM_DIRECTORIES := [
		"res://assets/mining_fracture", "res://assets/paid_workshops", "res://assets/snow_truck",
		"res://assets/conveyors/Meshy", "res://assets/conveyors/Meshy/fitted", "res://assets/field_world",
		"res://assets/storage_house", "res://assets/shore_workshops", "res://assets/fuel_salvage",
	]
	const WARM_FRAMES := 3
	const WARM_SCALE := .004
	const MAX_INSTANCES_PER_FRAME := 1
	const CROWD_VISIBILITY_END := 48.0
	const CROWD_VISIBILITY_MARGIN := 4.0
	const POOL_PRIME_PER_KIND := 8

	var world
	var queue: Array[String] = []
	var pending: Array[String] = []
	var showing: Array = []
	var finished := false
	var warmed: Array[String] = []
	var warmed_break := false
	# Warden issue 7 (0.10.8): machine and conveyor models stay resident after
	# boot so a purchase never loads them from disk (cache hit).
	const RESIDENT_DIRECTORIES := ["res://assets/paid_workshops", "res://assets/conveyors/Meshy", "res://assets/conveyors/Meshy/fitted", "res://assets/shore_workshops", "res://assets/storage_house"]
	static var resident := {}
	static func keeps_resident(path: String) -> bool:
		return path.get_base_dir() in RESIDENT_DIRECTORIES

	static func warm_paths() -> Array[String]:
		var out: Array[String] = []
		for dir: String in WARM_DIRECTORIES:
			if not DirAccess.dir_exists_absolute(dir): continue
			for file: String in ResourceLoader.list_directory(dir):
				if file.ends_with("/"): continue
				if file.get_extension() in ["glb", "res", "tscn", "scn"]:
					out.append(dir.path_join(file))
		return out

	func install(field) -> void:
		world = field
		name = "BootWarmup"
		queue = warm_paths()

	func _request_streams() -> void:
		# Only after the loose-art phase: never race a synchronous FieldArt load.
		for path in queue:
			if ResourceLoader.load_threaded_request(path, "", false) == OK:
				pending.append(path)
		queue.clear()

	func _process(_dt: float) -> void:
		if finished: return
		var camera: Camera3D = get_viewport().get_camera_3d()
		# Retire instances that have been drawn for WARM_FRAMES frames.
		for entry: Array in showing.duplicate():
			entry[1] -= 1
			if entry[1] <= 0:
				showing.erase(entry)
				if entry[2]: _art().give(entry[0])
				elif is_instance_valid(entry[0]): entry[0].queue_free()
		var budget := MAX_INSTANCES_PER_FRAME
		# Loose art first: prime the pool and compile its materials.
		for kind: String in PATHS:
			if budget <= 0: break
			if ("art:" + kind) in warmed: continue
			warmed.append("art:" + kind)
			for i in POOL_PRIME_PER_KIND:
				var piece: Node3D = _art().take(kind, float(GROUND_WIDTHS.get(kind, 0.0)))
				if not piece: break
				if i == 0:
					_show(piece, camera, true)
				else:
					_art().give(piece)
			budget -= 1
		if budget > 0 and not warmed_break and warmed.size() >= PATHS.size():
			warmed_break = true
			_warm_break_materials(camera)
			budget -= 1
		if budget > 0 and not queue.is_empty() and warmed.size() >= PATHS.size():
			_request_streams()
		for path in pending.duplicate():
			if budget <= 0: break
			var status := ResourceLoader.load_threaded_get_status(path)
			if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
			pending.erase(path)
			if status != ResourceLoader.THREAD_LOAD_LOADED: continue
			var res := ResourceLoader.load_threaded_get(path)
			if res and keeps_resident(path): resident[path] = res
			var node: Node3D
			if res is PackedScene:
				node = (res as PackedScene).instantiate() as Node3D
			elif res is Mesh:
				var m := MeshInstance3D.new()
				m.mesh = res
				node = m
			if node:
				_show(node, camera, false)
				warmed.append(path)
				budget -= 1
		if queue.is_empty() and pending.is_empty() and showing.is_empty() and warmed.size() >= PATHS.size():
			finished = true
			set_process(false)

	## Loom issue 4: compile the rock-break dust and chip materials behind the
	## loading screen on one hidden quad each.
	func _warm_break_materials(camera: Camera3D) -> void:
		for material: Material in load("res://mining_break.gd").warm_materials():
			var quad := MeshInstance3D.new()
			quad.mesh = QuadMesh.new()
			quad.material_override = material
			_show(quad, camera, false)

	func _show(node: Node3D, camera: Camera3D, pooled: bool) -> void:
		add_child(node)
		if camera:
			node.global_transform = camera.global_transform * Transform3D(Basis().scaled(Vector3.ONE * WARM_SCALE), Vector3(0, 0, -camera.near * 4.0 - .05))
		showing.append([node, WARM_FRAMES, pooled])

	## Visibility ranges for crowded scenes; harmless for anything on screen.
	static func apply_crowd_range(node: Node) -> void:
		if node is GeometryInstance3D:
			var g := node as GeometryInstance3D
			if g.visibility_range_end <= 0.0:
				g.visibility_range_end = CROWD_VISIBILITY_END
				g.visibility_range_end_margin = CROWD_VISIBILITY_MARGIN
				g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		for child in node.get_children():
			apply_crowd_range(child)
