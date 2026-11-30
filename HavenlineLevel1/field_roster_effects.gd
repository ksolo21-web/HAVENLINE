extends Node3D


const SHADOW: = &"shadow_throw"
const KISS: = &"poison_kiss"
const RETREAT: = &"poison_kiss_retreat"
const VINE: = &"vine_lash"
const ROOT: = &"root_rupture"
const STOMP: = &"heavy_stomp"
const STOMP_RADIUS: = 1.12
const VINE_LINKS: = 9
const RELEASE: = 0.55
const ARRIVAL: = 0.85
const RECOVERED: = 0.98
const BLADE: = [
	Vector2( - 0.244, 0.158), Vector2( - 0.185, 0.088), Vector2( - 0.177, 0.047), Vector2( - 0.126, 0.008), 
	Vector2( - 0.055, - 0.012), Vector2(0, 0.021), Vector2(0.055, - 0.012), Vector2(0.126, 0.008), 
	Vector2(0.177, 0.047), Vector2(0.185, 0.088), Vector2(0.244, 0.158), Vector2(0.265, 0.106), 
	Vector2(0.278, 0.047), Vector2(0.252, - 0.004), Vector2(0.213, - 0.051), Vector2(0.201, - 0.08), 
	Vector2(0.171, - 0.064), Vector2(0.14, - 0.071), Vector2(0.109, - 0.106), Vector2(0.074, - 0.09), 
	Vector2(0.031, - 0.108), Vector2(0, - 0.145), Vector2( - 0.031, - 0.108), Vector2( - 0.074, - 0.09), 
	Vector2( - 0.109, - 0.106), Vector2( - 0.14, - 0.071), Vector2( - 0.171, - 0.064), Vector2( - 0.201, - 0.08), 
	Vector2( - 0.213, - 0.051), Vector2( - 0.252, - 0.004), Vector2( - 0.278, 0.047), Vector2( - 0.265, 0.106)]
const LIPS: = [
	[Vector2( - 0.22, 0.0), Vector2( - 0.16, 0.054), Vector2( - 0.086, 0.12), Vector2( - 0.028, 0.107), Vector2(0, 0.08), 
		Vector2(0.028, 0.107), Vector2(0.086, 0.12), Vector2(0.16, 0.054), Vector2(0.22, 0.0), Vector2(0.11, 0.021), Vector2(0, 0.043), Vector2( - 0.11, 0.021)], 
	[Vector2( - 0.22, 0.0), Vector2( - 0.145, - 0.036), Vector2( - 0.08, - 0.038), Vector2(0, - 0.06), 
		Vector2(0.08, - 0.038), Vector2(0.145, - 0.036), Vector2(0.22, 0.0), Vector2(0.148, - 0.078), Vector2(0.083, - 0.114), 
		Vector2(0, - 0.125), Vector2( - 0.083, - 0.114), Vector2( - 0.148, - 0.078)], 
]
const BLOOM_PETAL: = [Vector2( - 0.017, - 0.004), Vector2( - 0.065, 0.045), Vector2( - 0.084, 0.098), 
	Vector2( - 0.065, 0.153), Vector2( - 0.033, 0.193), Vector2(0.0, 0.211), Vector2(0.037, 0.189), 
	Vector2(0.068, 0.151), Vector2(0.079, 0.096), Vector2(0.062, 0.043), Vector2(0.016, - 0.004)]
const BLOOM_LEAF: = [Vector2( - 0.014, - 0.092), Vector2( - 0.074, - 0.043), Vector2( - 0.069, 0.015), 
	Vector2( - 0.04, 0.083), Vector2(0.0, 0.135), Vector2(0.045, 0.078), Vector2(0.065, 0.013), 
	Vector2(0.067, - 0.055), Vector2(0.014, - 0.092)]
var shadow: Node3D
var kiss: Node3D
var vine: Node3D
var roots: Node3D
var kiss_contact: Node3D
var contact_leaves: Node3D
var circle: MeshInstance3D
var stomp_ring: MeshInstance3D
var surface_material: StandardMaterial3D
var lashes: Array[MeshInstance3D] = []
var shoots: Array[MeshInstance3D] = []
var release_at: = Vector3.INF
var rest_end: = Vector3.INF
var active: StringName

func _mesh(polygon: PackedVector2Array, thickness: float, color: Color, shade: Color) -> MeshInstance3D:
	var faces: = Geometry2D.triangulate_polygon(polygon)
	var builder: = SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in faces.size():
		var v: = polygon[faces[face]]
		builder.set_color(color)
		builder.add_vertex(Vector3(v.x, v.y, thickness))
	for i in range(faces.size() - 1, -1, -1):
		var v: = polygon[faces[i]]
		builder.set_color(color)
		builder.add_vertex(Vector3(v.x, v.y, - thickness))
	for i in polygon.size():
		var a: = polygon[i]
		var b: = polygon[(i + 1) % polygon.size()]
		for v in [Vector3(a.x, a.y, thickness), Vector3(b.x, b.y, thickness), Vector3(b.x, b.y, - thickness), 
				Vector3(a.x, a.y, thickness), Vector3(b.x, b.y, - thickness), Vector3(a.x, a.y, - thickness)]:
			builder.set_color(shade)
			builder.add_vertex(v)
	builder.generate_normals()
	if not surface_material:
		surface_material = StandardMaterial3D.new()
		surface_material.vertex_color_use_as_albedo = true
		surface_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		surface_material.roughness = 0.49
	builder.set_material(surface_material)
	var part: = MeshInstance3D.new()
	part.mesh = builder.commit()
	return part

func _make_kiss_contact() -> void :
	kiss_contact = Node3D.new()
	kiss_contact.name = "PoisonKissContactPreview"
	add_child(kiss_contact)
	for layer in 2:
		var color: = Color("#b25be0") if layer == 0 else Color("#e39afa")
		for i in 6:
			var arc: = TAU * (i + layer * 0.51) / 6.0
			var petal: = _mesh(PackedVector2Array(BLOOM_PETAL), 0.012, color, Color("#7f3eb0"))
			petal.rotation.z = arc
			petal.position = Vector3( - sin(arc) * 0.023, cos(arc) * 0.023, float(layer) * 0.033)
			petal.scale = Vector3.ONE * (1.28 if layer == 0 else 0.76)
			kiss_contact.add_child(petal)
	var disk: = PackedVector2Array()
	for edge in 18:
		var at: = TAU * edge / 18.0
		disk.append(Vector2(cos(at), sin(at)) * 0.06)
	var center: = _mesh(disk, 0.02, Color("#f4baff"), Color("#ae64da"))
	center.position.z = 0.074
	kiss_contact.add_child(center)
	contact_leaves = Node3D.new()
	kiss_contact.add_child(contact_leaves)
	for i in 5:
		var arc: = TAU * i / 5.0
		var leaf: = _mesh(PackedVector2Array(BLOOM_LEAF), 0.011, Color("#a1c54a"), Color("#496e25"))
		leaf.position = Vector3(cos(arc) * 0.34, sin(arc) * 0.34, - 0.013)
		leaf.rotation.z = arc + 0.7
		contact_leaves.add_child(leaf)

func _segment(parent: Node3D, material: Material, width: float) -> MeshInstance3D:
	var mesh: = CylinderMesh.new()
	mesh.top_radius = width * 0.48
	mesh.bottom_radius = width
	mesh.height = 1.0
	mesh.radial_segments = 7
	mesh.rings = 1
	var part: = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _link(part: MeshInstance3D, from: Vector3, to: Vector3) -> void :
	var axis: = from.direction_to(to)
	if axis.is_zero_approx():
		part.visible = false
		return
	part.visible = true
	part.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, axis)).scaled_local(Vector3(1, from.distance_to(to), 1)), (from + to) * 0.5)

func _prepare() -> void :
	shadow = Node3D.new()
	shadow.name = "ShadowBatarangPreview"
	add_child(shadow)
	shadow.add_child(_mesh(PackedVector2Array(BLADE), 0.018, Color("#262937"), Color("#ef9a5e")))
	kiss = Node3D.new()
	kiss.name = "PoisonKissPreview"
	add_child(kiss)
	for lip: Array in LIPS:
		kiss.add_child(_mesh(PackedVector2Array(lip), 0.037, Color("#d47bff"), Color("#f4b9ff")))
	for i in 3:
		var mote: = _mesh(PackedVector2Array([Vector2( - 0.04, 0), Vector2(0, 0.021), Vector2(0.052, 0), Vector2(0, - 0.021)]), 
			0.009, Color("#a4c449"), Color("#dee576"))
		mote.position = Vector3((i - 1) * 0.19, 0.13 * sin(i * 2.3), - 0.068)
		kiss.add_child(mote)
	_make_kiss_contact()
	var stem: = StandardMaterial3D.new()
	stem.albedo_color = Color("#849e3d")
	stem.roughness = 0.68
	vine = Node3D.new()
	vine.name = "VineLashPreview"
	add_child(vine)
	for i in VINE_LINKS:
		lashes.append(_segment(vine, stem, lerpf(0.047, 0.016, float(i) / 8.0)))
	roots = Node3D.new()
	roots.name = "RootRupturePreview"
	add_child(roots)
	for i in 10:
		shoots.append(_segment(roots, stem, 0.063 if i % 2 == 0 else 0.034))
	circle = MeshInstance3D.new()
	var torus: = TorusMesh.new()
	torus.inner_radius = 0.47
	torus.outer_radius = 0.505
	torus.rings = 24
	torus.ring_segments = 6
	var cue: = StandardMaterial3D.new()
	cue.albedo_color = Color("#d79cff")
	cue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	circle.mesh = torus
	circle.material_override = cue
	roots.add_child(circle)
	stomp_ring = circle.duplicate() as MeshInstance3D
	var snow_cue: = cue.duplicate() as StandardMaterial3D
	snow_cue.albedo_color = Color("#9bc4dc")
	stomp_ring.material_override = snow_cue
	add_child(stomp_ring)

static func vine_point(hand: Vector3, end: Vector3, side: Vector3, phase: float, index: int) -> Vector3:
	var extension: = smoothstep(0.3, 0.55, phase) * (1.0 - smoothstep(0.65, 0.94, phase))
	var along: = float(index + 1) / VINE_LINKS
	var ripple: = sin(PI * along)
	var bend: = side * sin(phase * 8.0 - along * 4.5) * ripple * 0.4 + Vector3.UP * ripple * 0.24
	return hand.lerp(end, along * extension) + bend * extension

func _grow_vine(hand: Vector3, end: Vector3, side: Vector3, phase: float, path: PackedVector3Array) -> void :
	var previous: = hand
	for i in lashes.size():
		if not path.is_empty() and i >= path.size():
			lashes[i].hide()
			continue
		var next: = vine_point(hand, end, side, phase, i) if path.is_empty() else path[i]
		_link(lashes[i], previous, next)
		previous = next

func _raise_roots(ground: Vector3, phase: float) -> void :
	circle.global_position = ground + Vector3.UP * 0.028
	circle.scale = Vector3.ONE * lerpf(0.43, 1.29, smoothstep(0.13, 0.54, phase))
	circle.visible = phase < 0.61
	var rise: = smoothstep(0.48, 0.62, phase) * (1.0 - smoothstep(0.72, 0.96, phase))
	for i in 5:
		var angle: = TAU * i / 5.0
		var outward: = Vector3(cos(angle), 0.0, sin(angle))
		var base: = ground + outward * 0.47
		var elbow: = base + (Vector3.UP * (0.16 + 0.028 * i) - outward * 0.11) * rise
		var tip: = elbow + (Vector3.UP * (0.22 + 0.034 * i) - outward * 0.24) * rise
		_link(shoots[i * 2], base, elbow)
		_link(shoots[i * 2 + 1], elbow, tip)

static func flight_position(origin: Vector3, end: Vector3, phase: float, finish_phase: float) -> Vector3:
	var u: = clampf((phase - RELEASE) / (finish_phase - RELEASE), 0.0, 1.0)
	return origin.lerp(end, u) + Vector3.UP * sin(PI * u) * 0.28

func present(actor: Node3D, hand: Vector3, action: StringName, phase: float, target: = Vector3.INF, 
		impact: = true, released_from: = Vector3.INF, reduced_motion: = false, flight_at: = Vector3.INF, 
		vine_path: = PackedVector3Array()) -> void :
	if not shadow:
		_prepare()
	if active != action or phase < 0.5:
		active = action
		release_at = Vector3.INF
		rest_end = Vector3.INF
	var guided: = target.is_finite()
	var throwing_kiss: = action in [KISS, RETREAT]
	var arrived: = guided and impact and phase >= ARRIVAL
	shadow.visible = action == SHADOW and phase > 0.14 and phase < RECOVERED
	var blade_fade: = smoothstep(0.14, 0.238, phase) * (1.0 - smoothstep(0.936, RECOVERED, phase))
	shadow.scale = Vector3.ONE * maxf(0.01, blade_fade)
	var kiss_fade: = 1.0 - smoothstep(ARRIVAL, 0.897, phase) if guided else 1.0 - smoothstep(0.94, RECOVERED, phase)
	kiss.visible = throwing_kiss and phase >= RELEASE and phase < RECOVERED and kiss_fade > 0.01
	kiss.scale = Vector3.ONE * maxf(0.01, kiss_fade)
	kiss_contact.visible = throwing_kiss and arrived and phase < RECOVERED
	if kiss_contact.visible:
		var bloom: = smoothstep(ARRIVAL, 0.891, phase) * (1.0 - smoothstep(0.925, RECOVERED, phase))
		kiss_contact.global_position = target
		var camera: = get_viewport().get_camera_3d()
		if camera:
			kiss_contact.look_at(camera.global_position, Vector3.UP, true)
		kiss_contact.scale = Vector3.ONE * maxf(0.025, bloom)
		contact_leaves.rotation.z = 0.0 if reduced_motion else TAU * (phase - ARRIVAL)
	vine.visible = action == VINE and phase > 0.3 and phase < 0.94
	roots.visible = action == ROOT and phase > 0.13 and phase < 0.96
	stomp_ring.visible = action == STOMP and target.is_finite() and phase >= RELEASE and phase < 0.74
	if stomp_ring.visible:
		stomp_ring.global_position = target + Vector3.UP * 0.032
		var radius: = STOMP_RADIUS / 0.505
		stomp_ring.scale = Vector3.ONE * (radius if reduced_motion else lerpf(0.38, radius, smoothstep(RELEASE, 0.7, phase)))
	var forward: = actor.global_basis.z.normalized()
	if vine.visible:
		var finish: = target if target.is_finite() else hand + forward * 2.55
		_grow_vine(hand, finish, actor.global_basis.x.normalized(), phase, vine_path)
	if roots.visible:
		var floor: = target if target.is_finite() else actor.global_position + forward * 2.4
		_raise_roots(floor, phase)
	if not shadow.visible and not kiss.visible:
		return
	var effect: = shadow if shadow.visible else kiss
	var finish_phase: = ARRIVAL if guided else RECOVERED
	var u: = clampf((phase - RELEASE) / (finish_phase - RELEASE), 0.0, 1.0)
	if released_from.is_finite():
		release_at = released_from
	elif phase >= RELEASE and not release_at.is_finite():
		release_at = hand
		rest_end = hand + forward * 3.8
	var end: = target if guided else rest_end
	if flight_at.is_finite():
		effect.global_position = flight_at
	elif release_at.is_finite():
		effect.global_position = flight_position(release_at, end, phase, finish_phase)
	else:
		effect.global_position = hand
	var spin: = 0.0 if reduced_motion else TAU * u * (2.2 if shadow.visible else 0.34)
	effect.global_rotation = Vector3(0.16 * sin(u * PI), actor.global_rotation.y + spin, 0.0)
