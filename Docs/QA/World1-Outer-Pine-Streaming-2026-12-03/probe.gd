extends SceneTree
const MIN_VISUAL_HEIGHT := 4.60
const MAX_VISUAL_HEIGHT := 5.40
const PINE_SCALE := 0.69
static var shape_cache := {}
static func native_shape(scene: PackedScene, tree: Node3D) -> Vector2:
	if shape_cache.has(scene.resource_path): return shape_cache[scene.resource_path]
	var size := Vector2.ZERO
	for part: MeshInstance3D in tree.find_children("*","MeshInstance3D",true,false):
		var to_root := part.transform
		var parent := part.get_parent()
		while parent is Node3D and parent != tree:
			to_root = (parent as Node3D).transform*to_root
			parent = parent.get_parent()
		for surface in part.mesh.get_surface_count():
			var points: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for v in points:
				var p := to_root*v
				size.x = maxf(size.x,Vector2(p.x,p.z).length())
				size.y = maxf(size.y,p.y)
	shape_cache[scene.resource_path] = size
	return size

static func height_at(seed: int) -> float:
	return lerpf(MIN_VISUAL_HEIGHT, MAX_VISUAL_HEIGHT, posmod(seed, 101) / 100.0)
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3:
		quit(2)
		return
	var checked := 0
	for v in range(3):
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(args[v], state) != OK:
			quit(3)
			return
		var tree := doc.generate_scene(state) as Node3D
		var scene := PackedScene.new()
		scene.resource_path = "res://pine_%d.glb" % v
		var native := native_shape(scene, tree).y
		tree.free()
		if native <= 0:
			quit(4)
			return
		var lo := INF
		var hi := -INF
		var smaller := 0
		var larger := 0
		for seed in range(101):
			for row_scale: float in [0.86, 1.0, 1.16]:
				var proxy := native * PINE_SCALE * row_scale
				var live := height_at(seed) * row_scale
				var difference := live - proxy
				lo = minf(lo, difference)
				hi = maxf(hi, difference)
				if difference < -.0001: smaller += 1
				if difference > .0001: larger += 1
				checked += 1
		print(JSON.stringify({"variant":v+1,"native_m":native,"proxy_at_scale_1_m":native*PINE_SCALE,"delta_min_m":lo,"delta_max_m":hi,"smaller":smaller,"larger":larger}))
	print("SAMPLES ", checked)
	quit(0)
