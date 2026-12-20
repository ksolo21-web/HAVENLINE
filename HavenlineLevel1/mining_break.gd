extends RefCounted
const Finish = preload("res://field_finishes.gd")
## The authored bank stays the strike surface until the finishing contact.
## Its four cut sections retain the bank's actual exterior materials and UVs.
## 0.10.8 (issue 4): the finishing contact now reads as a break. The sections
## burst out, land and rest on the ground, then sink away, inside a dust puff,
## a rolling ground ring and a few chips. All three are CPUParticles3D with
## shared unshaded billboard materials, so they are Compatibility-renderer safe,
## need no new packaged asset and cost about 40 quads for roughly 1.3 s.
const SEAM := preload("res://assets/mining_fracture/working_face.gdshader")
const PIECES := {
	"stone":preload("res://assets/mining_fracture/stone.glb"),
	"slate":preload("res://assets/mining_fracture/slate.glb"),
	"coal":preload("res://assets/mining_fracture/coal.glb"),
	"metal":preload("res://assets/mining_fracture/metal.glb")
}
const FRESH_FACE := {"stone":Color("#817363"),"slate":Color("#526379"),"coal":Color("#2e323c"),"metal":Color("#53545b")}
## Dust tint per deposit. Coal throws darker soot, the rest a pale rock flour.
const DUST_TINT := {"stone":Color("#cdbfae"),"slate":Color("#aeb6c2"),"coal":Color("#6d6a6a"),"metal":Color("#b9b5ad")}
## Already shipped by the workshop quarry (field_processors.gd). Loaded softly
## so a build without it falls back to a flat soft quad instead of failing.
const DUST_TEXTURE_PATH := "res://assets/paid_workshops/quarry_dust.png"
## Whole section sequence: burst, land, rest, sink. Was .43 s in 0.10.7.
const DURATION := .95
## THE timing constant for issue 4: how long the stones dropped by a broken
## rock rest visibly on the ground after landing before they are picked up by
## the player or flown into the truck bed. Read by field_lifecycle.gd (tags
## the drops), field_opening.gd _step_drops (on foot) and
## field_snow_truck.gd show_blade_load (truck). Yield and credit timing for
## the truck are unchanged; on foot the pickup waits this long after landing.
const BROKEN_STONE_REST_SECONDS := .4
## Mirrors the 0.3 s drop arc literal in field_opening.gd _step_drops.
const DROP_LAND_SECONDS := .3
const DUST_SECONDS := 1.3
## Dust/chips on or off. The caller (field_opening) sets this from the
## accessibility setting: reduced motion turns the dust off; the shards still
## separate so the break stays readable.
static var dust_enabled := true
const PUFF_COUNT := 16
const RING_COUNT := 14
const CHIP_COUNT := 8
static var seams := {}
static var dust_materials := {}
static var chip_materials := {}
static var dust_quad: QuadMesh
static var chip_box: BoxMesh
var exposed_seam: MeshInstance3D
var debris: Node3D
var shards := []
var age := 0.
var puffs := []

static var primed := {}

## vc26: the per-blade orbit can finish a bank right after its first
## contacts, before the background art pass draws that kind's break pieces.
## Draw the finished break pieces once, as a speck in front of the camera,
## when the bank is built so the break itself does not pay their first draw.
func prime(part: MeshInstance3D, kind: String) -> void:
	if primed.has(kind) or not is_instance_valid(part) or not part.is_inside_tree(): return
	if DisplayServer.get_name() == "headless": return
	primed[kind] = true
	var pieces: Node3D = PIECES.get(kind, PIECES.stone).instantiate()
	var interior := Finish.paint(FRESH_FACE.get(kind, FRESH_FACE.stone), .96)
	for shard: MeshInstance3D in pieces.find_children("*", "MeshInstance3D", true, false):
		for surface in shard.mesh.get_surface_count():
			var slot := shard.mesh.surface_get_material(surface).resource_name
			var material: Material = interior
			if slot.begins_with("bank_surface_") and part.mesh:
				material = part.mesh.surface_get_material(int(slot.trim_prefix("bank_surface_")))
			shard.set_surface_override_material(surface, material)
	var camera := part.get_viewport().get_camera_3d()
	for i in 240:
		if camera: break
		await part.get_tree().process_frame
		if not is_instance_valid(part):
			pieces.queue_free()
			return
		camera = part.get_viewport().get_camera_3d()
	part.get_tree().root.add_child(pieces)
	var tint: Color = DUST_TINT.get(kind, DUST_TINT.stone)
	for spec in [[_dust_material(tint), _dust_mesh()], [_dust_material(tint.darkened(.08)), _dust_mesh()], [_chip_material(FRESH_FACE.get(kind, FRESH_FACE.stone)), _chip_mesh()]]:
		var e := CPUParticles3D.new()
		e.amount = 4
		e.material_override = spec[0]
		e.mesh = spec[1]
		e.emitting = true
		pieces.add_child(e)
	var art: GDScript = load("res://field_art.gd")
	var drop: Node3D = art.take(kind, float(art.GROUND_WIDTHS.get(kind, 0.0)))
	if drop:
		pieces.add_child(drop)
		drop.scale = Vector3.ONE
	if camera:
		pieces.global_transform = camera.global_transform * Transform3D(Basis().scaled(Vector3.ONE * 0.004), Vector3(0, 0, -camera.near * 4.0 - 0.05))
	else:
		pieces.scale = Vector3.ONE * 0.004
	for i in 3:
		await part.get_tree().process_frame
	if is_instance_valid(drop):
		if drop.get_parent(): drop.get_parent().remove_child(drop)
		art.give(drop)
	if is_instance_valid(pieces): pieces.queue_free()

func show_contacts(part: MeshInstance3D, count: int) -> void:
	if count < 1 or count > 2:
		if exposed_seam: exposed_seam.hide()
		return
	if not seams.has(part.mesh): seams[part.mesh] = {}
	var stages: Dictionary = seams[part.mesh]
	if not stages.has(count):
		var seam := ShaderMaterial.new()
		seam.shader = SEAM
		var bounds := part.mesh.get_aabb()
		seam.set_shader_parameter("bank_center",bounds.get_center())
		seam.set_shader_parameter("bank_size",bounds.size[bounds.size.max_axis_index()])
		seam.set_shader_parameter("contacts",float(count))
		stages[count] = seam
	if not exposed_seam:
		exposed_seam = MeshInstance3D.new()
		exposed_seam.name = "ExposedFissure"
		exposed_seam.mesh = part.mesh
		exposed_seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		exposed_seam.material_override = stages[count]
		part.add_child(exposed_seam)
	else:
		exposed_seam.material_override = stages[count]
		exposed_seam.show()

func separate(part: MeshInstance3D, kind: String) -> void:
	clear()
	debris = PIECES[kind].instantiate()
	part.get_parent().add_child(debris)
	debris.transform = part.transform
	var interior := Finish.paint(FRESH_FACE[kind],.96)
	var bounds := part.mesh.get_aabb()
	var bank_center := bounds.get_center()
	var bank_size := maxf(bounds.size[bounds.size.max_axis_index()], .05)
	var ground := bounds.position.y
	var index := 0
	for shard: MeshInstance3D in debris.find_children("*","MeshInstance3D",true,false):
		for surface in shard.mesh.get_surface_count():
			var slot := shard.mesh.surface_get_material(surface).resource_name
			var material: Material = interior
			if slot.begins_with("bank_surface_"):
				material = part.mesh.surface_get_material(int(slot.trim_prefix("bank_surface_")))
			shard.set_surface_override_material(surface,material)
		var box := shard.mesh.get_aabb()
		var pivot := box.get_center()
		var radial := pivot-bank_center
		radial.y = 0.
		var out := radial.normalized() if radial.length_squared() > 1e-6 else Vector3(cos(index*2.1),0,sin(index*2.1))
		# Each section topples outward; lower it until its tumbled base meets
		# the bank's ground plane so it visibly lies on the snow while resting.
		var spin := 1.05 + .16 * float(index % 3)
		var axis := Vector3.UP.cross(out).normalized()
		var lowest := INF
		for corner in 8:
			lowest = minf(lowest, (Basis(axis, spin) * (box.get_endpoint(corner) - pivot)).y)
		var settle := ground - (pivot.y + lowest) + .004 * bank_size
		shards.append({"piece":shard,"pivot":pivot,"out":out,"reach":bank_size*(.34+.08*float(index%2)),
			"pop":bank_size*(.22+.05*float(index%3)),"settle":settle,"spin":spin})
		index += 1
	_emit_dust(part, kind, bank_center, bank_size, ground)
	age = 0.
	advance(0.)

func _emit_dust(part: MeshInstance3D, kind: String, bank_center: Vector3, bank_size: float, ground: float) -> void:
	if not dust_enabled: return
	var host := part.get_parent()
	if not is_instance_valid(host) or not host.is_inside_tree(): return
	var world_size := bank_size * part.global_basis.get_scale().x
	var centre := part.global_transform * bank_center
	var foot := part.global_transform * Vector3(bank_center.x, ground, bank_center.z)
	var tint: Color = DUST_TINT.get(kind, DUST_TINT.stone)
	var puff := _emitter(PUFF_COUNT, 1.15, _dust_material(tint), _dust_mesh())
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puff.emission_sphere_radius = world_size * .34
	puff.direction = Vector3.UP
	puff.spread = 70.
	puff.initial_velocity_min = .7
	puff.initial_velocity_max = 1.7
	puff.gravity = Vector3(0, -.45, 0)
	puff.damping_min = 1.2
	puff.damping_max = 2.0
	puff.scale_amount_min = world_size * .55
	puff.scale_amount_max = world_size * .95
	puff.scale_amount_curve = _grow_curve(.45, 1.7)
	puff.angle_min = -180.
	puff.angle_max = 180.
	puff.angular_velocity_min = -40.
	puff.angular_velocity_max = 40.
	var ring := _emitter(RING_COUNT, DUST_SECONDS, _dust_material(tint.darkened(.08)), _dust_mesh())
	ring.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	ring.emission_ring_axis = Vector3.UP
	ring.emission_ring_radius = world_size * .42
	ring.emission_ring_inner_radius = world_size * .25
	ring.emission_ring_height = .02
	ring.direction = Vector3(1, .12, 0)
	ring.spread = 180.
	ring.flatness = .85
	ring.initial_velocity_min = 1.1
	ring.initial_velocity_max = 2.1
	ring.gravity = Vector3(0, .12, 0)
	ring.damping_min = 2.2
	ring.damping_max = 3.0
	ring.scale_amount_min = world_size * .45
	ring.scale_amount_max = world_size * .80
	ring.scale_amount_curve = _grow_curve(.6, 1.9)
	ring.angle_min = -180.
	ring.angle_max = 180.
	var chips := _emitter(CHIP_COUNT, .62, _chip_material(FRESH_FACE.get(kind, FRESH_FACE.stone)), _chip_mesh())
	chips.particle_flag_align_y = false
	chips.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	chips.emission_sphere_radius = world_size * .22
	chips.direction = Vector3.UP
	chips.spread = 55.
	chips.initial_velocity_min = 2.0
	chips.initial_velocity_max = 3.2
	chips.gravity = Vector3(0, -9.8, 0)
	chips.angular_velocity_min = -360.
	chips.angular_velocity_max = 360.
	chips.scale_amount_min = world_size * .05
	chips.scale_amount_max = world_size * .10
	chips.scale_amount_curve = _shrink_curve()
	for row: Array in [[puff, centre], [ring, foot + Vector3.UP * .05], [chips, centre]]:
		var emitter: CPUParticles3D = row[0]
		host.add_child(emitter)
		emitter.global_position = row[1]
		emitter.restart()
		puffs.append({"node": emitter, "age": 0.})

func _emitter(count: int, life: float, material: Material, mesh: Mesh) -> CPUParticles3D:
	var e := CPUParticles3D.new()
	e.name = "BreakDust"
	e.amount = count
	e.lifetime = life
	e.one_shot = true
	e.explosiveness = .88
	e.randomness = .5
	e.local_coords = false
	e.fixed_fps = 30
	e.draw_order = CPUParticles3D.DRAW_ORDER_INDEX
	e.mesh = mesh
	e.material_override = material
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.color_ramp = _fade_ramp()
	e.emitting = false
	return e

static func _fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0., .12, .55, 1.])
	g.colors = PackedColorArray([Color(1,1,1,0.), Color(1,1,1,.8), Color(1,1,1,.5), Color(1,1,1,0.)])
	return g

static func _grow_curve(from: float, to: float) -> Curve:
	var c := Curve.new()
	c.max_value = maxf(to, 1.)
	c.add_point(Vector2(0., from))
	c.add_point(Vector2(1., to))
	return c

static func _shrink_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0., 1.))
	c.add_point(Vector2(.7, .85))
	c.add_point(Vector2(1., 0.))
	return c

static func _dust_mesh() -> QuadMesh:
	if not dust_quad:
		dust_quad = QuadMesh.new()
		dust_quad.size = Vector2.ONE
	return dust_quad

static func _chip_mesh() -> BoxMesh:
	if not chip_box:
		chip_box = BoxMesh.new()
		chip_box.size = Vector3(1., .7, .85)
	return chip_box

static func _dust_material(tint: Color) -> StandardMaterial3D:
	var key := tint.to_html()
	if dust_materials.has(key): return dust_materials[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = tint
	m.disable_receive_shadows = true
	m.no_depth_test = false
	if ResourceLoader.exists(DUST_TEXTURE_PATH):
		m.albedo_texture = load(DUST_TEXTURE_PATH)
	else:
		m.albedo_texture = _soft_disc()
	dust_materials[key] = m
	return m

static func _chip_material(tint: Color) -> StandardMaterial3D:
	var key := tint.to_html()
	if chip_materials.has(key): return chip_materials[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = tint.lightened(.1)
	chip_materials[key] = m
	return m

static func _soft_disc() -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1,1,1,1), Color(1,1,1,0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(.5,.5)
	t.fill_to = Vector2(1.,.5)
	t.width = 32
	t.height = 32
	return t

## Warm-up hook for field_warmup.gd: compiles the dust and chip materials once
## behind the loading screen so the first break does not hitch.
static func warm_materials() -> Array[Material]:
	var list: Array[Material] = []
	for kind: String in DUST_TINT:
		list.append(_dust_material(DUST_TINT[kind]))
		list.append(_dust_material((DUST_TINT[kind] as Color).darkened(.08)))
		list.append(_chip_material(FRESH_FACE[kind]))
	return list

func advance(dt: float) -> void:
	_advance_dust(dt)
	if not debris: return
	age = minf(DURATION,age+dt)
	if age >= DURATION:
		clear()
		return
	var t := age / DURATION
	for row: Dictionary in shards:
		var out: Vector3 = row.out
		var pivot: Vector3 = row.pivot
		var reach: float = row.reach
		var settle: float = row.settle
		# 0-.24 burst up and out, .24-.42 fall to the ground, .42-.54 small
		# bounce, .54-.80 rest, .80-1 sink and shrink away before the next one.
		var travel := smoothstep(0., .42, t)
		var lift := 0.
		if t < .42:
			var u := t / .42
			lift = float(row.pop) * 4. * u * (1. - u) + settle * u * u
		elif t < .54:
			var u := (t - .42) / .12
			lift = settle + float(row.pop) * .18 * sin(PI * u)
		else:
			lift = settle - smoothstep(.80, 1., t) * .06
		var tumble := float(row.spin) * smoothstep(0., .42, t)
		var axis := Vector3.UP.cross(out)
		var rotation := Basis(axis.normalized(), tumble) if axis.length_squared()>.81 else Basis.IDENTITY
		var frame := rotation.scaled(Vector3.ONE*lerpf(1.,.05,smoothstep(.80,1.,t)))
		# Scale and tumble around each piece's centroid rather than the shared model origin.
		row.piece.transform = Transform3D(frame,pivot-frame*pivot+out*(reach*(.12+.88*travel))+Vector3.UP*lift)

func _advance_dust(dt: float) -> void:
	for i in range(puffs.size() - 1, -1, -1):
		var row: Dictionary = puffs[i]
		row.age += dt
		if not is_instance_valid(row.node):
			puffs.remove_at(i)
		elif row.age > DUST_SECONDS + .2:
			row.node.queue_free()
			puffs.remove_at(i)

func clear() -> void:
	if debris:
		debris.hide()
		debris.queue_free()
		debris = null
	shards.clear()
