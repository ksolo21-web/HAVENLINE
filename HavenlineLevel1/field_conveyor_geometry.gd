extends Node3D
const Finish = preload("res://field_finishes.gd")




const Fittings = preload("res://field_conveyor_fittings.gd")
const KIT = preload("res://assets/conveyors/connected_transport_kit.glb")
const HALF: = 0.21
const PROFILE: = [Vector2( - 0.034, 0.014), Vector2( - 0.024, 0.025), Vector2(0.018, 0.025), 
	Vector2(0.032, 0.01), Vector2(0.032, - 0.147), Vector2(0.02, - 0.166), 
	Vector2( - 0.02, - 0.166), Vector2( - 0.034, - 0.15)]
var kit: Dictionary = {}
var fitted = Fittings.new()
var gauge
var instances: Dictionary = {}
var used: Dictionary = {}
var runs: Dictionary = {}
var orange: = SurfaceTool.new()
var under: = SurfaceTool.new()
var guard_mat: = Finish.paint(Color("#fa851f"), 0.43, 0.1)
var frame_mat: = Finish.paint(Color("#303942"), 0.46, 0.38)
var sections: = 0
var carriage_index: Dictionary = {}

func setup() -> void :
	name = "D01TransportKit"
	add_child(fitted)
	fitted.install()
	var prototype: Node3D = KIT.instantiate()
	for piece: MeshInstance3D in prototype.find_children("*", "MeshInstance3D", true, false):
		kit[String(piece.name)] = piece.mesh
	prototype.free()
	for target in [orange, under]: target.begin(Mesh.PRIMITIVE_TRIANGLES)

static func direction(forward: Vector3) -> Basis:
	var f: = forward
	f.y = 0
	f = f.normalized()
	return Basis(Vector3.UP.cross(f), Vector3.UP, f)

func component(id: String, at: Vector3, forward: Vector3, scale_by: = Vector3.ONE) -> void :
	var key: String = id + str(at.snapped(Vector3.ONE * 0.026))
	if used.has(key): return
	used[key] = true
	if not instances.has(id): instances[id] = []
	instances[id].append(Transform3D(direction(forward).scaled_local(scale_by), at))

func movable(id: String, at: Vector3, forward: Vector3, width_scale: = 1.0) -> Node3D:

	var mount: = Node3D.new()
	add_child(mount)
	mount.transform = Transform3D(direction(forward), at)
	var part: = MeshInstance3D.new()
	part.mesh = kit[id]
	part.scale.x = width_scale
	mount.add_child(part)
	return part

func dock(at: Vector3, outward: Vector3, inbound: bool) -> void :
	component("Dock", at, outward)
	component("InSign" if inbound else "OutSign", at, outward)
	component("Socket", at + outward.normalized() * 0.27, outward)
func socket(at: Vector3, outward: Vector3) -> void :
	component("Socket", at + outward.normalized() * 0.09, outward)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void :
	var order: = [a, c, b] if (b - a).cross(c - a).dot(n) > 0 else [a, b, c]
	for p in order:
		st.set_normal(n)
		st.add_vertex(p)
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void :
	_tri(st, a, b, c, n)
	_tri(st, a, c, d, n)

func _section(a: Vector3, b: Vector3, ra: Vector3, rb: Vector3, external: = true) -> void :
	if external:
		ra *= gauge.fitted_width(a) / Fittings.WIDTH
		rb *= gauge.fitted_width(b) / Fittings.WIDTH
	if a.distance_squared_to(b) < 1e-06: return
	sections += 1
	for side: float in [-1.0, 1.0]:
		for k in PROFILE.size():
			var q: Vector2 = PROFILE[k]
			var w: Vector2 = PROFILE[(k + 1) % PROFILE.size()]
			var p1: = a + ra * (HALF + q.x) * side + Vector3.UP * q.y
			var p2: = a + ra * (HALF + w.x) * side + Vector3.UP * w.y
			var p3: = b + rb * (HALF + w.x) * side + Vector3.UP * w.y
			var p4: = b + rb * (HALF + q.x) * side + Vector3.UP * q.y
			var n: = ((ra + rb).normalized() * (q.y - w.y) * side + Vector3.UP * (w.x - q.x)).normalized()
			_quad(orange, p1, p2, p3, p4, n)
	var top_a: = a - Vector3.UP * 0.07
	var top_b: = b - Vector3.UP * 0.07
	_quad(under, top_a - ra * 0.197, top_b - rb * 0.197, top_b + rb * 0.197, top_a + ra * 0.197, Vector3.UP)
	_quad(under, top_a - ra * 0.182 - Vector3.UP * 0.025, top_a + ra * 0.182 - Vector3.UP * 0.025, top_b + rb * 0.182 - Vector3.UP * 0.025, top_b - rb * 0.182 - Vector3.UP * 0.025, Vector3.DOWN)



func _straight(a: Vector3, b: Vector3, axis: int) -> void :
	var along_a: float = a.x if axis == 0 else a.z
	var along_b: float = b.x if axis == 0 else b.z
	var offset: float = a.z if axis == 0 else a.x
	var key: = Vector3i(axis, roundi(offset * 1000), roundi(a.y * 1000))
	if not runs.has(key): runs[key] = []
	runs[key].append(Vector3(minf(along_a, along_b), maxf(along_a, along_b), signf(along_b - along_a)))

func survey(paths: Dictionary) -> void :


	for path: PackedVector3Array in paths.values():
		for i in range(1, path.size()):
			var a: = path[i - 1]
			var b: = path[i]
			var length: = a.distance_to(b)
			var steps: = maxi(1, ceili(length / 0.16))
			for j in steps:
				var p: = a.lerp(b, (j + 0.5) / steps)
				var key: = Vector2i(floori(p.x / 0.65), floori(p.z / 0.65))
				if not carriage_index.has(key): carriage_index[key] = []
				carriage_index[key].append([p, direction(b - a).z])

func _pier_width(at: Vector3, tangent: Vector3) -> float:
	# Leave the raised pedestrian span open between the supported ramps.
	if at.y >= Fittings.WALK_UNDER_RAIL_Y: return 0.0
	var key: = Vector2i(floori(at.x / 0.65), floori(at.z / 0.65))
	var wide: = 1.0
	for x in range(-1, 2):
		for z in range(-1, 2):
			for record: Array in carriage_index.get(key + Vector2i(x, z), []):
				var p: Vector3 = record[0]
				if p.y > at.y - 0.3: continue
				var delta: = p - at
				delta.y = 0
				var upper: float = gauge.fitted_width(at)
				var lower: float = gauge.fitted_width(p)
				if delta.length() > maxf(0.45, (upper + lower) * 0.5 + 0.025): continue
				if absf(tangent.dot(record[1])) > 0.93 and delta.length() < 0.16:
					wide = maxf(wide, maxf(2.12, (lower * 0.5 + 0.055) / (0.35 * upper)))
				else: return 0.0
	return wide

func _hardware(a: Vector3, b: Vector3, long_run: bool) -> void :
	var delta: = b - a
	var length: = delta.length()
	if length < 0.001: return
	var tangent: = delta.normalized()
	var inclined: = absf(tangent.y) > 0.13
	var pitch: = 0.09 if inclined else 0.094
	var pieces: = maxi(1, roundi(length / pitch))
	for j in pieces:
		var at: = a.lerp(b, (j + 0.5) / pieces)
		component("InclineTread" if inclined else "Roller", at, tangent, Vector3(gauge.fitted_width(at) / Fittings.WIDTH, 1.0, 1.0))
	if not long_run: return
	var modules: = maxi(1, ceili(length / 1.49))
	for i in modules:
		var p: = a.lerp(b, (i + 0.5) / modules)
		var width_scale: float = gauge.fitted_width(p) / Fittings.WIDTH
		var leg_scale: = maxf(0.14, p.y - 0.095) / 0.267
		for shift: float in [0.0, - 0.26, 0.26]:
			var place: = p + tangent * shift * minf(1.0, length)
			var wide: = _pier_width(place, tangent)
			if wide > 0.0:
				component("Trestle", Vector3(place.x, 0.006, place.z), tangent, Vector3(wide * width_scale, leg_scale, 1.36))
				break
		component("Coupler", p, tangent, Vector3(width_scale, 1.0, 1.0))
		if length > 0.84:
			var marker: = a.lerp(b, (i + 0.69) / modules)
			component("Arrows", marker, tangent, Vector3(gauge.fitted_width(marker) / Fittings.WIDTH, 1.0, 1.0))
		if (i == 0 or i % 3 == 2) and length > 0.91:
			component("VentedDrive", a.lerp(b, (i + 0.28) / modules) + direction(tangent).x * 0.122 * width_scale - Vector3.UP * 0.055, tangent, Vector3(1.11, 1.2, 1.1))

func local_guide(a: Vector3, b: Vector3) -> void :
	var motion: = b - a
	if absf(motion.y) > 0.04 and Vector2(motion.x, motion.z).length() < 0.08:
		component("LiftFrame", Vector3(a.x, minf(a.y, b.y), a.z) - Vector3.BACK * 0.15, Vector3.BACK, Vector3(1, absf(motion.y) / 0.35, 1))
		return
	if Vector2(motion.x, motion.z).length() < 0.03: return
	var side: = direction(motion).x * 0.57
	_section(a, b, side, side, false)
	var count: = maxi(1, roundi(motion.length() / 0.1))
	for i in count:
		component("Roller", a.lerp(b, (i + 0.5) / count), motion, Vector3(0.58, 0.7, 1.0))

func counter_guide(path: PackedVector3Array) -> void :
	for i in range(1, path.size()):
		var a: = path[i - 1]
		var b: = path[i]
		var tangent: = b - a
		var start: = direction(b - path[maxi(0, i - 2)]).x
		var finish: = direction(path[mini(path.size() - 1, i + 1)] - a).x
		_section(a, b, start * 0.92, finish * 0.92, false)
		component("Roller", a.lerp(b, 0.5), tangent, Vector3(0.92, 0.82, 1.0))
		if i % 7 == 0 and a.y > 0.81:
			component("Trestle", Vector3(a.x, 0.006, a.z), tangent, Vector3(0.7, (a.y - 0.09) / 0.267, 0.76))

func track(path: PackedVector3Array) -> void :
	var skip_to: = -1
	for i in range(1, path.size()):
		if i <= skip_to: continue
		var corner_end: int = fitted.place_corner(path, i - 1, _pier_width)
		if corner_end >= i:
			skip_to = corner_end
			continue
		var a: = path[i - 1]
		var b: = path[i]
		var delta: = b - a
		if delta.length_squared() < 1e-05: continue
		if Vector2(delta.x, delta.z).length() < 0.003: continue
		var side: = direction(delta).x
		var prev: = side
		var next: = side
		if i > 1:
			var other: = direction(a - path[i - 2]).x
			if side.dot(other) > 0.88: prev = (side + other).normalized()
		if i + 1 < path.size():
			var other: = direction(path[i + 1] - b).x
			if side.dot(other) > 0.88: next = (side + other).normalized()
		if absf(delta.y) < 0.0001 and (absf(delta.x) < 0.0001 or absf(delta.z) < 0.0001):
			_straight(a, b, 0 if absf(delta.z) < 0.0001 else 1)
		else:
			var key: String = "Bend" + str(a.snapped(Vector3.ONE * 0.003)) + str(b.snapped(Vector3.ONE * 0.003))
			if used.has(key): continue
			used[key] = true
			if fitted.place_span(a, b, _pier_width): continue
			_section(a, b, prev, next)
			_hardware(a, b, delta.length() > 0.4)

func _emit_run(key: Vector3i, lo: float, hi: float, forward: float) -> void :
	var z_or_x: = key.y / 1000.0
	var y: = key.z / 1000.0
	var a: = Vector3(lo, y, z_or_x) if key.x == 0 else Vector3(z_or_x, y, lo)
	var b: = Vector3(hi, y, z_or_x) if key.x == 0 else Vector3(z_or_x, y, hi)
	if forward < 0:
		var swap: = a
		a = b
		b = swap
	if fitted.place_span(a, b, _pier_width): return
	var side: = direction(b - a).x
	_section(a, b, side, side)
	_hardware(a, b, hi - lo > 0.28)

func finish() -> void :
	for key: Vector3i in runs:
		var spans: Array = runs[key]
		spans.sort_custom( func(a, b): return a.x < b.x)
		var lo: float = spans[0].x
		var hi: float = spans[0].y
		var forward: float = spans[0].z
		for i in range(1, spans.size()):
			var next: Vector3 = spans[i]
			if next.x <= hi + 0.006:
				hi = maxf(hi, next.y)
			else:
				_emit_run(key, lo, hi, forward)
				lo = next.x
				hi = next.y
				forward = next.z
		_emit_run(key, lo, hi, forward)
	for span: Array in fitted.suspended:
		var a: Vector3 = span[0]
		var b: Vector3 = span[1]
		var tangent: Vector3 = span[2]
		for t: float in [0.1, 0.9]:
			var at: = a.lerp(b, t)
			var wide: = _pier_width(at, tangent)
			if wide == 0.0: continue
			component("Trestle", Vector3(at.x, 0.006, at.z), tangent, Vector3(wide * gauge.fitted_width(at) / Fittings.WIDTH, maxf(0.17, at.y - 0.13) / 0.267, 1.36))
	fitted.finish()
	if sections:
		for pair in [[orange, guard_mat, "AmberSideguards"], [under, frame_mat, "RollerCradles"]]:
			var skin: = MeshInstance3D.new()
			skin.name = pair[2]
			skin.mesh = pair[0].commit()
			skin.material_override = pair[1]
			add_child(skin)
	for id: String in instances:
		var xforms: Array = instances[id]
		var batch: = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = kit[id]
		batch.instance_count = xforms.size()
		for i in xforms.size(): batch.set_instance_transform(i, xforms[i])
		var draw: = MultiMeshInstance3D.new()
		draw.name = id + "Modules"
		draw.multimesh = batch
		add_child(draw)
