extends Node3D
const Finish = preload("res://field_finishes.gd")
## A successful axe contact drives one recoil, chip burst and notch.
const TREE_ID := "wood-a"
const TREE_SCALE := 0.69
const MIN_VISUAL_HEIGHT := 4.60
const MAX_VISUAL_HEIGHT := 5.40
const FALL_DIR := Vector3(-0.953582665, 0, -0.301131367)
const FALL_MAX := 1.41
const MIN_REACH := 0.52
const MAX_REACH := 1.65
const MIN_FACING_DOT := 0.80
const CONTACT_COOLDOWN := 0.32
const FALL_SECONDS := 0.72
const SETTLE_SECONDS := 0.12
const REGROW_SECONDS := 5.0
const RECOIL_SECONDS := .30
const RETURN_SECONDS := .45
var recoil_elapsed := RECOIL_SECONDS
var recoil_direction := Vector3.FORWARD
var burst_elapsed := .56
var chips: Array[MeshInstance3D] = []
var chip_origins: Array[Vector3] = []
var chip_velocities: Array[Vector3] = []
const SPLINTER := preload("res://assets/field_finishes/timber_splinter.tres")
const POWDER := preload("res://assets/field_finishes/loose_powder.tres")
const NOTCH := preload("res://assets/field_finishes/bark_notch.tres")
static var splinter_paint: ShaderMaterial
static var powder_paint: ShaderMaterial
static var notch_paint: ShaderMaterial
var phase := "rooted"
var strikes := 0
var last_sequence := 0
var cooldown := 0.0
var falling_clock := 0.0
var settle_clock := 0.0
var fall_direction := FALL_DIR
var fall_reach := 2.4
var fall_away := false
var safe_fall: Callable
var crown_size := Vector2.ZERO # radius and height at the mesh's native unit scale
static var shape_cache := {}
static var trunk_cache := {}
var visual_scale := TREE_SCALE
var visual_parts: Array[MeshInstance3D] = []
var render_standing_proxy: Callable
var using_standing_proxy := false

var blocked := false
var regrows := false
var starter_credit_seen := false
var _regrow_remaining := 0.0
var _pivot: Node3D
var _marks: Array[Node3D] = []

func build(source_mesh: PackedScene, allow_regrowth := false, height := 0.0, show_notches := true) -> void:
	regrows = allow_regrowth
	_pivot = Node3D.new()
	add_child(_pivot)
	var tree := source_mesh.instantiate() as Node3D
	_pivot.add_child(tree)
	crown_size = native_shape(source_mesh,tree)
	if height > 0.0 and crown_size.y > 0.0:
		visual_scale = height / crown_size.y
	tree.scale = Vector3.ONE * visual_scale
	visual_parts.assign(tree.find_children("*", "MeshInstance3D", true, false))
	if not show_notches: return
	for i in range(2):
		var mark := MeshInstance3D.new()
		mark.mesh = NOTCH
		mark.scale.z = 1.0 - .16 * float(i)
		var visual_ratio := visual_scale / TREE_SCALE
		mark.position = Vector3(.151 * visual_ratio,.56 - .12 * float(i),.02 * visual_ratio)
		if not notch_paint: notch_paint = Finish.paint(Color("#594131"),.94)
		mark.material_override = notch_paint
		_pivot.add_child(mark)
		mark.hide()
		_marks.append(mark)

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

func visual_dimensions() -> Vector2:
	return crown_size * visual_scale * global_basis.get_scale().abs().x

func orbit_trunk_surface(original_scale := TREE_SCALE) -> Array:
	for part in visual_parts:
		var mesh := part.mesh
		if not mesh: continue
		if not trunk_cache.has(mesh):
			var faces := PackedVector3Array()
			for surface in mesh.get_surface_count():
				var material := mesh.surface_get_material(surface)
				if not material or material.resource_name.to_lower() != "trunk": continue
				var arrays := mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				for index in arrays[Mesh.ARRAY_INDEX]: faces.append(vertices[index])
			if faces.is_empty(): continue
			var triangle_mesh := TriangleMesh.new()
			triangle_mesh.create_from_faces(faces)
			var bounds := AABB(faces[0], Vector3.ZERO)
			for vertex in faces: bounds = bounds.expand(vertex)
			trunk_cache[mesh] = [triangle_mesh, bounds]

		# Keep the original contact footprint so a larger canopy cannot take
		# gathering focus from a neighboring source beyond the original reach.
		var contact := MeshInstance3D.new()
		contact.name = "HarvestTrunkQuery"
		contact.mesh = mesh
		# Preserve the source identity while bounding the exact indexed trunk.
		contact.set_meta(&"orbit_contact_bounds", trunk_cache[mesh][1])
		contact.hide()
		_pivot.add_child(contact)
		var pose := _pivot.global_transform.affine_inverse() * part.global_transform
		var scale_cap := minf(1.0, original_scale / visual_scale)
		contact.transform = Transform3D(pose.basis.scaled(Vector3.ONE * scale_cap), pose.origin * scale_cap)
		return [contact, trunk_cache[mesh][0]]
	return []

func set_standing_proxy(enabled: bool) -> void:
	if not render_standing_proxy.is_valid() or enabled == using_standing_proxy:
		return
	using_standing_proxy = enabled
	for part in visual_parts:
		part.visible = not enabled
	render_standing_proxy.call(enabled)


func can_address(feet: Vector3, facing: Vector3) -> bool:
	if phase != "rooted":
		return false
	var to_target := global_position - feet
	to_target.y = 0.0
	var planar := Vector3(facing.x, 0, facing.z)
	var dist := to_target.length()
	return dist >= MIN_REACH and dist <= float(get_meta("orbit_reach", MAX_REACH)) and planar.normalized().dot(to_target.normalized()) >= MIN_FACING_DOT

func strike(source: String, sequence: int, feet: Vector3, facing: Vector3, travel := Vector3.ZERO, hit_at := Vector3.INF, surface_contact := false, strength := 1, ignore_cooldown := false) -> bool:
	if source != TREE_ID or sequence <= last_sequence:
		return false
	last_sequence = sequence
	if (not ignore_cooldown and cooldown > 0.0 and strength < 3) or phase != "rooted" or (not surface_contact and not can_address(feet, facing)):
		return false
	# Bring in the animated mesh before the first recoil and bark notch.
	set_standing_proxy(false)
	cooldown = CONTACT_COOLDOWN
	strikes = mini(3,strikes + clampi(strength,1,3))
	recoil_direction = travel if Vector2(travel.x,travel.z).length_squared()>.000001 else global_position-feet
	recoil_direction.y = 0.
	recoil_direction = recoil_direction.normalized()
	recoil_elapsed = 0.
	_emit_chips(hit_at)
	if strikes <= _marks.size():
		_marks[strikes - 1].show()
	if strikes == 3:
		if fall_away:
			var away := global_position - feet
			away.y = 0.0
			if away.length_squared() > .0001: fall_direction = away.normalized()
		if safe_fall.is_valid():
			var size := visual_dimensions()
			fall_direction = safe_fall.call(global_position,fall_direction,size.y,size.x)
		phase = "falling"
	return true

func sweep_clear(feet: Vector3, capsule_radius: float) -> bool:
	var offset := feet - global_position
	var along := offset.dot(fall_direction)
	var across := offset.dot(Vector3(-fall_direction.z, 0, fall_direction.x))
	# Entire measured footprint: freezes proactively before any step. No push.
	var heel := .18 if fall_away else 1.0
	var reach := fall_reach
	var breadth := 1.25
	if visual_scale != TREE_SCALE:
		var size := visual_dimensions()
		reach = maxf(reach, size.y * sin(FALL_MAX) + size.x * cos(FALL_MAX))
		breadth = maxf(breadth, size.x)
	return along < -(heel + capsule_radius) or along > reach + capsule_radius or absf(across) > breadth + capsule_radius

func advance(dt: float, feet: Vector3, capsule_radius: float) -> void:
	if using_standing_proxy and (phase != "rooted" or strikes > 0):
		set_standing_proxy(false)
	var step := clampf(dt, 0.0, .04)
	cooldown = maxf(cooldown - step, 0.0)
	blocked = false
	if burst_elapsed < .56:
		_step_chips(step)
	if phase == "rooted" and recoil_elapsed < RECOIL_SECONDS:
		recoil_elapsed = minf(RECOIL_SECONDS,recoil_elapsed+step)
		var t := recoil_elapsed/RECOIL_SECONDS
		var lean := sin(t*TAU*1.23)*pow(1.-t,1.7)*(.15+.025*strikes)
		var local := global_basis.inverse()*recoil_direction
		var axis := Vector3.UP.cross(local).normalized()
		_pivot.basis = Basis.IDENTITY if axis.is_zero_approx() else Basis(axis, lean)
	if regrows and phase == "credited":
		_regrow_remaining = maxf(_regrow_remaining - maxf(dt, 0.0), 0.0)
		show_return(_regrow_remaining)
		if is_zero_approx(_regrow_remaining):
			_regrow()
		return
	if phase != "falling":
		return
	if not sweep_clear(feet, capsule_radius):
		blocked = true
		return
	# Do not count the first terminal-pose step as stationary time.
	var was_terminal := falling_clock >= FALL_SECONDS
	falling_clock = minf(falling_clock + step, FALL_SECONDS)
	var f := falling_clock / FALL_SECONDS
	_pose(FALL_MAX * f * f)
	if was_terminal:
		settle_clock += step
		if settle_clock >= SETTLE_SECONDS:
			phase = "ready_to_credit"

func mark_credited() -> void:
	if phase == "ready_to_credit":
		_finish_fall()

func restore_collected() -> void:
	# Existing paid ledger remains the only durable authority; no regrant on reload.
	strikes = 3
	for mark in _marks:
		mark.show()
	_pose(FALL_MAX)
	_finish_fall()

func _finish_fall() -> void:
	starter_credit_seen = true
	phase = "credited"
	if regrows:
		_pivot.hide()
		_regrow_remaining = REGROW_SECONDS

func restore_notches(count: int) -> void:
	strikes = count
	for i in _marks.size(): _marks[i].visible = i < count

func pending_fall() -> Array:
	return [falling_clock,minf(settle_clock,SETTLE_SECONDS),fall_direction.x,fall_direction.z]

func restore_pending_fall(state: Array) -> void:
	restore_notches(3)
	falling_clock = float(state[0])
	settle_clock = float(state[1])
	fall_direction = Vector3(state[2],0.,state[3])
	if safe_fall.is_valid():
		var size := visual_dimensions()
		fall_direction = safe_fall.call(global_position,fall_direction,size.y,size.x)
	_pivot.show()
	var progress := falling_clock/FALL_SECONDS
	_pose(FALL_MAX*progress*progress)
	phase = "ready_to_credit" if settle_clock >= SETTLE_SECONDS else "falling"

func show_return(remaining: float) -> void:
	if remaining > RETURN_SECONDS:
		_pivot.hide()
		return
	var f := 1.-clampf(remaining/RETURN_SECONDS,0.,1.)
	var radius := lerpf(.08,1.,smoothstep(.05,.94,f))
	var height := lerpf(.03,1.,smoothstep(0.,1.,f))
	_pivot.basis = Basis.IDENTITY.scaled(Vector3(radius,height,radius))
	_pivot.show()
	for mark in _marks: mark.hide()

func _regrow() -> void:
	strikes = 0
	recoil_elapsed = RECOIL_SECONDS
	cooldown = 0.0
	falling_clock = 0.0
	settle_clock = 0.0
	for mark in _marks:
		mark.hide()
	_pose(0.0)
	_pivot.show()
	phase = "rooted"

func _pose(radians: float) -> void:
	var local_direction := global_basis.inverse()*fall_direction if is_inside_tree() else fall_direction
	_pivot.basis = Basis(Vector3.UP.cross(local_direction).normalized(), radians)

func _emit_chips(hit_at: Vector3) -> void:
	if not splinter_paint:
		splinter_paint = Finish.paint(Color("d79b58"),.92)
		powder_paint = Finish.paint(Color("e1f1ff"),.96)
	var incoming := (global_basis.inverse()*recoil_direction).normalized()
	var side := Vector3.UP.cross(incoming)
	if chips.is_empty():
		for i in 7:
			var chip := MeshInstance3D.new()
			chip.mesh = SPLINTER if i < 3 else POWDER
			chip.material_override = splinter_paint if i < 3 else powder_paint
			chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(chip)
			chips.append(chip)
			chip_origins.append(Vector3.ZERO)
			chip_velocities.append(Vector3.ZERO)
	for i in chips.size():
		var spread := sin(float(i)*2.4+strikes*.8)
		var eject := -incoming*(.9+.28*cos(i+strikes))+side*spread
		if i < 3:
			chip_origins[i] = to_local(hit_at) if hit_at.is_finite() else -incoming*.14 + Vector3.UP*(.51+.055*i)
			chip_velocities[i] = eject*.89+Vector3.UP*(.93+.18*i)
		else:
			chip_origins[i] = side*spread*.40+Vector3.UP*(1.22+.15*(i-3))
			chip_velocities[i] = eject*.61+Vector3.UP*(.18+.10*(i-3))
		chips[i].show()
	burst_elapsed = 0.
	_step_chips(0.)

func _step_chips(dt: float) -> void:
	burst_elapsed = minf(.56,burst_elapsed+dt)
	var t := burst_elapsed
	for i in chips.size():
		var chip := chips[i]
		if t >= .56:
			chip.hide()
		else:
			chip.position = chip_origins[i]+chip_velocities[i]*t+Vector3.DOWN*(2.7*t*t)
			chip.rotation = Vector3(i*.91+t*8.,i*.7+t*3.,i*.56-t*5.)
			chip.scale = Vector3.ONE*(1.-smoothstep(.34,.56,t))
