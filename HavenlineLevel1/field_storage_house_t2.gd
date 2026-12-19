extends Node3D
## Storehouse T2 shell for the catalog form "storehouse_t2" (the L10 slot
## intake.storehouse, 5.00 x 4.50 m). It loads Loom's GLB (LOD0 plus the two
## LOD files), builds its collision from the authored JSON boxes and exposes the
## GLB markers. The frame is the slot's: origin at the floor centre, +X east,
## +Y up, +Z south (door side), house unrotated, the same as field_depot.
## If the GLB is missing it shows a labelled stand-in so a build never crashes.
const FORM := "storehouse_t2"
const SLOT_ID := "intake.storehouse"
const DIR := "res://assets/storage_house/t2/"
const SHELL_PATH := DIR + "storehouse_t2.glb"
const LOD_PATHS: Array[String] = [DIR + "storehouse_t2_LOD1.glb", DIR + "storehouse_t2_LOD2.glb"]
const COLLISION_PATH := DIR + "storehouse_t2_collision.json"
const FOOTPRINT := Rect2(-2.5, -2.25, 5.0, 4.5)
const HEIGHT := 5.09
# Camera-distance bands in metres: LOD0, then LOD1, then LOD2, then hidden.
# The authored game camera sits about 16.5 m from its target and the shared
# far cut-off for field art is 48 m (field_art.gd).
const LOD_RANGES: Array[float] = [24.0, 36.0, 48.0]
const LOD_MARGIN := 3.0
const MARKERS: Array[String] = ["Door", "DoorClearCentre", "ApronEntry", "RoofTop",
	"port_out_wood_0", "port_in_planks_0", "port_out_stone_0", "port_in_blocks_0"]

var shell_path := SHELL_PATH
var shell: Node3D
var lods: Array[Node3D] = []
var collision: StaticBody3D
var markers: Node3D
var fallback_used := false

## True for a catalog slot row whose form is the T2 house.
static func is_t2_slot(slot: Dictionary) -> bool:
	return String(slot.get("form", "")) == FORM

static func collision_data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(COLLISION_PATH))

## Each entry: {name, center: Vector3, size: Vector3} in house-local metres.
static func collision_boxes(with_roof: bool = false) -> Array[Dictionary]:
	var boxes: Array[Dictionary] = []
	for box: Dictionary in collision_data().boxes:
		if box.name == "ColRoof" and not with_roof: continue
		boxes.append({"name": String(box.name), "center": _vec3(box.center), "size": _vec3(box.size)})
	return boxes

## XZ rectangle of one box when the house sits at the slot centre `at`.
static func box_rect(box: Dictionary, at: Vector2) -> Rect2:
	var c: Vector3 = box.center
	var s: Vector3 = box.size
	return Rect2(at + Vector2(c.x - s.x * .5, c.z - s.z * .5), Vector2(s.x, s.z))

## Where an axis-aligned belt segment (centreline a to b, XZ) with `half_width`
## either side overlaps `rect`: "length" of the centreline inside the rect and
## "depth" of the belt body across it. End caps are not counted.
static func segment_overlap(a: Vector2, b: Vector2, half_width: float, rect: Rect2) -> Dictionary:
	var along_x := absf(b.x - a.x) >= absf(b.y - a.y)
	var lo := minf(a.x, b.x) if along_x else minf(a.y, b.y)
	var hi := maxf(a.x, b.x) if along_x else maxf(a.y, b.y)
	var across := a.y if along_x else a.x
	var r_lo := rect.position.x if along_x else rect.position.y
	var r_hi := rect.end.x if along_x else rect.end.y
	var c_lo := rect.position.y if along_x else rect.position.x
	var c_hi := rect.end.y if along_x else rect.end.x
	var length := minf(hi, r_hi) - maxf(lo, r_lo)
	var depth := minf(across + half_width, c_hi) - maxf(across - half_width, c_lo)
	if length <= 0.0 or depth <= 0.0: return {"length": 0.0, "depth": 0.0}
	return {"length": length, "depth": depth}

static func _vec3(v: Array) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2]))

func _ready() -> void:
	if shell == null: build()

## `with_roof` keeps the optional ColRoof camera blocker; the player body must
## not touch it, so it is off by default.
func build(with_roof: bool = false) -> void:
	if shell != null: return
	var scene := load(shell_path) as PackedScene if ResourceLoader.exists(shell_path) else null
	if scene == null:
		_build_stand_in()
		return
	shell = scene.instantiate()
	shell.name = "StorehouseT2Shell"
	# The GLB also carries the boxes as convex hulls; the JSON boxes replace them
	# so the physics bodies are cheap BoxShape3D and exactly as authored.
	var baked: Node = shell.get_node_or_null("Collision")
	if baked:
		shell.remove_child(baked)
		baked.free()
	markers = shell.get_node_or_null("Markers")
	add_child(shell)
	_build_collision(with_roof)
	_build_lods()

func _build_collision(with_roof: bool) -> void:
	collision = StaticBody3D.new()
	collision.name = "StorehouseT2Walls"
	collision.collision_layer = 1
	add_child(collision)
	for box: Dictionary in collision_boxes(with_roof):
		var shape := CollisionShape3D.new()
		var body := BoxShape3D.new()
		body.size = box.size
		shape.name = box.name
		shape.shape = body
		shape.position = box.center
		collision.add_child(shape)

func _build_lods() -> void:
	_set_range(shell, 0.0, LOD_RANGES[0])
	for i in LOD_PATHS.size():
		if not ResourceLoader.exists(LOD_PATHS[i]): continue
		var lod := (load(LOD_PATHS[i]) as PackedScene).instantiate() as Node3D
		lod.name = "StorehouseT2LOD%d" % (i + 1)
		add_child(lod)
		lods.append(lod)
		# All three GLBs import with the same external materials (materials/*.tres)
		# and one shared texture set (shared/), set in their .glb.import files.
		_set_range(lod, LOD_RANGES[i], LOD_RANGES[i + 1])

func _set_range(root: Node, begin: float, end: float) -> void:
	for mesh: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		mesh.visibility_range_begin = begin
		mesh.visibility_range_begin_margin = LOD_MARGIN if begin > 0.0 else 0.0
		mesh.visibility_range_end = end
		mesh.visibility_range_end_margin = LOD_MARGIN
		mesh.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

func _build_stand_in() -> void:
	fallback_used = true
	shell = Node3D.new()
	shell.name = "StorehouseT2StandIn"
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(FOOTPRINT.size.x, 2.8, FOOTPRINT.size.y)
	mesh.mesh = box
	mesh.position.y = 1.4
	shell.add_child(mesh)
	var label := Label3D.new()
	label.text = "STOREHOUSE T2 (placeholder)"
	label.position = Vector3(0, 3.0, 0)
	shell.add_child(label)
	add_child(shell)
	_build_collision(false)

## Marker position in house-local space, or Vector3.INF if the GLB lacks it.
func marker_local(id: String) -> Vector3:
	var node := markers.get_node_or_null(id) as Node3D if markers else null
	return node.position if node else Vector3.INF

# The square uses separate east-wall sockets rather than moving the GLB
# mouths. Keep the stone transfer above the wood guide inside the shell.
func feed_guide(kind: String, socket: Vector3) -> PackedVector3Array:
	var mouth := marker_local("port_out_" + kind + "_0")
	if not mouth.is_finite(): return PackedVector3Array()
	var start := to_global(mouth)
	var y := socket.y + (0.85 if kind == "stone" else 0.0)
	var inset := 0.85 if kind == "stone" else 0.30
	var guide := PackedVector3Array([start])
	for point: Vector3 in [Vector3(start.x - inset, y, start.z),
			Vector3(socket.x - inset, y, socket.z), socket]:
		if not guide[-1].is_equal_approx(point): guide.append(point)
	return guide
