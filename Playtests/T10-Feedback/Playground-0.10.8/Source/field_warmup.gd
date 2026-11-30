extends Node3D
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
const FieldArt = preload("res://field_art.gd")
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
			if entry[2]: FieldArt.give(entry[0])
			elif is_instance_valid(entry[0]): entry[0].queue_free()
	var budget := MAX_INSTANCES_PER_FRAME
	# Loose art first: prime the pool and compile its materials.
	for kind: String in FieldArt.PATHS:
		if budget <= 0: break
		if ("art:" + kind) in warmed: continue
		warmed.append("art:" + kind)
		for i in POOL_PRIME_PER_KIND:
			var piece := FieldArt.take(kind, float(FieldArt.GROUND_WIDTHS.get(kind, 0.0)))
			if not piece: break
			if i == 0:
				_show(piece, camera, true)
			else:
				FieldArt.give(piece)
		budget -= 1
	if budget > 0 and not queue.is_empty() and warmed.size() >= FieldArt.PATHS.size():
		_request_streams()
	for path in pending.duplicate():
		if budget <= 0: break
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		pending.erase(path)
		if status != ResourceLoader.THREAD_LOAD_LOADED: continue
		var res := ResourceLoader.load_threaded_get(path)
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
	if queue.is_empty() and pending.is_empty() and showing.is_empty() and warmed.size() >= FieldArt.PATHS.size():
		finished = true
		set_process(false)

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
