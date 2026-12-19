extends RefCounted
## Live harvest meshes retain their original material overrides whenever they
## leave the character's sightline. Distant grove MultiMeshes stay batched.
const CUTAWAY := preload("res://assets/field_world/resource_sightline.gdshader")
const COMBAT_APERTURES := [&"field_combat_a", &"field_combat_b", &"field_combat_c", &"field_combat_d"]
var material_variants := {}
var cutaway_shaders := {}
# Bit zero belongs to the falling crown. Each other bit controls one surface.
const FALLING_CROWN := 1
const FIRST_SIGHTLINE_SURFACE := 2
var opened := {}
var override_modes := {}
var surface_bounds := {}
var two_sided := {}
var last_feet := Vector3.INF
var last_eye := Vector3.INF
var last_ultra := true
var last_survivors := PackedVector3Array()
var combat_slots: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
var combat_ids: Array[int] = [0, 0, 0, 0]
var combat_rims := Vector4.ZERO
const COMBAT_FADE_SECONDS := 0.22
const CHARACTER_RIM := .66
const WOLF_RIM := 1.28
const ALPHA_RIM := 1.78
## Sample the wolf at chest height. A feet-level aperture left the head and
## haunches in the dither band, so less than three quarters of the body stayed
## fully clear of the pines.
const COMBAT_SAMPLE_LIFT := 0.55

static func wolf_body_clear_fraction(rim: float) -> float:
	var clear_radius := rim - 0.14
	var chest := Vector3(0.0, COMBAT_SAMPLE_LIFT, 0.0)
	var inside := 0
	var total := 0
	for x in [-0.28, 0.0, 0.28]:
		for y in [0.05, 0.48, 0.9]:
			for z in [-0.8, 0.0, 0.8]:
				total += 1
				if Vector3(x, y, z).distance_to(chest) <= clear_radius:
					inside += 1
	return float(inside) / float(total)

static func _channel_weights(channel: int) -> Vector4:
	const WEIGHTS := [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0),
		Vector4(0, 0, 0, 1), Vector4(1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0, 0)]
	return WEIGHTS[channel]

func _cutaway(source: BaseMaterial3D) -> ShaderMaterial:
	if not material_variants.has(source):
		var paint := ShaderMaterial.new()
		var cull := source.cull_mode
		var key := Vector2i(cull, int(source.disable_receive_shadows))
		if cull == BaseMaterial3D.CULL_DISABLED and not source.disable_receive_shadows:
			paint.shader = CUTAWAY
		else:
			if not cutaway_shaders.has(key):
				var shader := Shader.new()
				var mode := "cull_disabled"
				if cull == BaseMaterial3D.CULL_BACK: mode = "cull_back"
				if cull == BaseMaterial3D.CULL_FRONT: mode = "cull_front"
				if source.disable_receive_shadows: mode += ", shadows_disabled"
				shader.code = CUTAWAY.code.replace("cull_disabled", mode)
				cutaway_shaders[key] = shader
			paint.shader = cutaway_shaders[key]
		paint.set_shader_parameter("paint", source.albedo_texture)
		paint.set_shader_parameter("paint_ultra", source.albedo_texture)
		paint.set_shader_parameter("tint", source.albedo_color)
		paint.set_shader_parameter("ultra_filter", source.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC)
		paint.set_shader_parameter("vertex_paint", source.vertex_color_use_as_albedo)
		paint.set_shader_parameter("roughness", source.roughness)
		paint.set_shader_parameter("metalness", source.metallic)
		paint.set_shader_parameter("has_roughness_map", source.roughness_texture != null)
		paint.set_shader_parameter("has_metalness_map", source.metallic_texture != null)
		paint.set_shader_parameter("roughness_map", source.roughness_texture)
		paint.set_shader_parameter("metalness_map", source.metallic_texture)
		paint.set_shader_parameter("packed_surface_map", source.roughness_texture == source.metallic_texture)
		paint.set_shader_parameter("roughness_channel", _channel_weights(source.roughness_texture_channel))
		paint.set_shader_parameter("metalness_channel", _channel_weights(source.metallic_texture_channel))
		paint.set_shader_parameter("specular", source.metallic_specular)
		paint.set_shader_parameter("has_relief", source.normal_enabled)
		paint.set_shader_parameter("relief", source.normal_texture)
		paint.set_shader_parameter("relief_ultra", source.normal_texture)
		paint.set_shader_parameter("relief_depth", source.normal_scale)
		paint.set_shader_parameter("emission", source.emission)
		paint.set_shader_parameter("emission_energy", source.emission_energy_multiplier if source.emission_enabled else 0.0)
		var emission_map: Texture2D = source.emission_texture if source.emission_enabled else null
		paint.set_shader_parameter("has_emission_map", emission_map != null)
		if emission_map != null:
			paint.set_shader_parameter("emission_map", emission_map)
			paint.set_shader_parameter("multiply_emission", source.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY)
		paint.set_shader_parameter("needle_underside", source.resource_name.to_lower() in ["crown", "lip"])
		paint.set_shader_parameter("triplanar", source.uv1_triplanar)
		if source.uv1_triplanar:
			paint.set_shader_parameter("triplanar_scale", source.uv1_scale)
			paint.set_shader_parameter("triplanar_offset", source.uv1_offset)
			paint.set_shader_parameter("triplanar_sharpness", source.uv1_triplanar_sharpness)
		material_variants[source] = paint
	return material_variants[source]

# A draw with the original textures and vertex layout primes the renderer's
# sampler and mesh variants before the first live cutaway.
func warm_opaque_cutaways(world: Node3D) -> Array[Array]:
	var jobs: Array[Array] = []
	var represented := {}
	var parts: Array[MeshInstance3D] = []
	if is_instance_valid(world.resource_tree):
		parts.append_array(world.resource_tree.visual_parts)
	if world.resource_rock in world.surfaces:
		parts.append(world.surfaces[world.resource_rock][0])
	for part in parts:
		if not part.mesh: continue
		for i in part.mesh.get_surface_count():
			var source := world.graphics.filtered(part.get_active_material(i)) as BaseMaterial3D
			if not source: continue
			# Compressed (VRAM) textures make the renderer's first draw of a
			# cutaway with a new mesh/texture set expensive on software GL, so
			# prime every distinct harvest mesh and texture set, not only every
			# cull/shadow shader variant.
			var variant := Vector2i(source.cull_mode, int(source.disable_receive_shadows))
			var key: Array = [variant, part.mesh, source.albedo_texture, source.normal_texture]
			if represented.has(key): continue
			represented[key] = true
			represented[variant] = true
			jobs.append([_cutaway(source), part.mesh])
	for cull: int in [BaseMaterial3D.CULL_BACK, BaseMaterial3D.CULL_DISABLED]:
		for shadowless: bool in [false, true]:
			if represented.has(Vector2i(cull, int(shadowless))): continue
			var source := StandardMaterial3D.new()
			source.cull_mode = cull
			source.disable_receive_shadows = shadowless
			jobs.append([_cutaway(source), null])
	return jobs


# Bank crowns have their own emission texture and a shadowless material
# variant. Warm both the standing surface and its actor cutaway with that atlas.
func warm_bank_crown(world: Node3D, mesh: Mesh) -> Array[Array]:
	for i in mesh.get_surface_count():
		var surface := mesh.surface_get_material(i)
		var material := (surface.get_meta(&"grove_source") if surface and surface.has_meta(&"grove_source") else surface) as BaseMaterial3D
		if not material or not material.has_meta(&"snow_pine_tinted") or material.emission_texture == null:
			continue
		var source := world.graphics.filtered(material) as BaseMaterial3D
		return [[source, mesh], [_cutaway(source), mesh]]
	return []


func _settlement_observers(world: Node3D) -> PackedVector3Array:
	var positions := PackedVector3Array([world.actor.global_position])
	for survivor in world.get_tree().get_nodes_in_group("snow_track_survivors"):
		if not survivor.is_visible_in_tree(): continue
		var at: Vector3 = survivor.global_position
		if world.camera.is_position_in_frustum(at + Vector3.UP * 0.95):
			positions.append(at)
	return positions

func _combatants(world: Node3D) -> Array[Node3D]:
	var feet: Vector3 = world.actor.global_position
	var nearby: Array[Node3D] = []
	if world.enemies.is_empty(): return nearby
	var distances := PackedFloat32Array()
	var tower_targets := {}
	for shot: Dictionary in world.defense_tower.flights:
		var target: Node3D = shot.target.get_ref()
		if is_instance_valid(target): tower_targets[target.get_instance_id()] = true
	for enemy in world.enemies:
		if not is_instance_valid(enemy) or not enemy.can_receive_swirl(): continue
		var at: Vector3 = enemy.global_position
		var reach: float = enemy.STRIKE_START + (0.54 if enemy.is_boss else 0.0) + 0.025
		var distance := feet.distance_squared_to(at)
		var on_screen: bool = world.camera.is_position_in_frustum(at + Vector3.UP * COMBAT_SAMPLE_LIFT)
		var involved := distance <= reach * reach or tower_targets.has(enemy.get_instance_id())
		# 8 m is the existing far-wolf cutoff. Closer on-screen wolves still
		# open a cutaway so pines cannot hide the body under the camera.
		involved = involved or (on_screen and distance < 49.0)
		involved = involved or (world.snow_truck.mounted and world.snow_truck.blade_hits.has(enemy.get_instance_id()))
		if not involved and enemy.aim_role != "player" and is_instance_valid(enemy.target):
			var defender: bool = enemy.aim_role == "survivor" or String(enemy.aim_role).begins_with("gate-")
			involved = defender and at.distance_squared_to(enemy._target_point()) <= reach * reach
		if not involved: continue
		var index := distances.bsearch(distance)
		if index >= COMBAT_APERTURES.size(): continue
		distances.insert(index, distance)
		nearby.insert(index, enemy)
		if nearby.size() > COMBAT_APERTURES.size():
			distances.resize(COMBAT_APERTURES.size())
			nearby.resize(COMBAT_APERTURES.size())
	return nearby

func combat_sample(enemy: Node3D) -> Vector3:
	return enemy.global_position + Vector3.UP * COMBAT_SAMPLE_LIFT

func combat_observers(world: Node3D) -> PackedVector3Array:
	var positions := PackedVector3Array()
	for enemy in _combatants(world): positions.append(combat_sample(enemy))
	return positions

func observers(world: Node3D) -> PackedVector3Array:
	var positions := _settlement_observers(world)
	positions.append_array(combat_observers(world))
	for slot in combat_slots:
		if slot.w <= 0.0: continue
		var at := Vector3(slot.x, slot.y, slot.z)
		if not positions.has(at): positions.append(at)
	return positions

func _update_combat(world: Node3D, delta: float) -> PackedVector3Array:
	var combatants := _combatants(world)
	if combatants.is_empty() and combat_rims == Vector4.ZERO: return PackedVector3Array()
	var wanted := {}
	var newcomers: Array[int] = []
	for combatant in combatants:
		var id := combatant.get_instance_id()
		wanted[id] = combatant
		if id not in combat_ids: newcomers.append(id)
	var step := clampf(delta / COMBAT_FADE_SECONDS, 0.0, 1.0)
	var positions := PackedVector3Array()
	var rims := combat_rims
	for i in combat_ids.size():
		var id := combat_ids[i]
		var old := combat_slots[i]
		var opacity := move_toward(old.w, 1.0 if wanted.has(id) else 0.0, step)
		if opacity == 0.0:
			id = 0
			if not newcomers.is_empty():
				id = newcomers.pop_front()
				opacity = step
		var at := Vector3(old.x, old.y, old.z)
		if wanted.has(id):
			var enemy = wanted[id]
			at = combat_sample(enemy)
			rims[i] = ALPHA_RIM if enemy.is_boss else WOLF_RIM
		elif id == 0:
			rims[i] = 0.0
		var aperture := Vector4(at.x, at.y, at.z, opacity)
		if old != aperture:
			RenderingServer.global_shader_parameter_set(COMBAT_APERTURES[i], aperture)
		combat_ids[i] = id
		combat_slots[i] = aperture
		if opacity > 0.0: positions.append(at)
	if rims != combat_rims:
		combat_rims = rims
		RenderingServer.global_shader_parameter_set(&"field_combat_rims", rims)
	return positions

func _near_sightline(bounds: AABB, feet: Vector3, ray: Vector3) -> bool:
	for height: float in [0.16, 0.95, 1.74]:
		var from := feet + Vector3.UP * height
		if bounds.intersects_segment(from, from + ray) != null:
			return true
	return false

func _material_bounds(mesh: Mesh) -> Array[AABB]:
	if not surface_bounds.has(mesh):
		var boxes: Array[AABB] = []
		for i in mesh.get_surface_count():
			var vertices: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			if vertices.is_empty():
				boxes.append(mesh.get_aabb())
				continue
			var box := AABB(vertices[0], Vector3.ZERO)
			for vertex in vertices: box = box.expand(vertex)
			boxes.append(box)
		surface_bounds[mesh] = boxes
	return surface_bounds[mesh]


func _projects_into_actor(box: AABB, feet: Vector3, eye: Vector3, right: Vector3, up: Vector3, rim: float) -> bool:
	# A conservative orthographic rectangle for the projected capsule in
	# character_sightline.gdshaderinc, including its entire dithered rim.
	var relative := box.get_center() - (feet + Vector3.UP * .16)
	var half := box.size * .5
	if absf(relative.dot(right)) > right.abs().dot(half) + rim: return false
	var vertical := relative.dot(up)
	var vertical_extent := up.abs().dot(half) + rim
	if vertical < -vertical_extent or vertical > 1.58 * up.y + vertical_extent: return false
	var depth := relative.dot(eye)
	var depth_extent := eye.abs().dot(half)
	return depth + depth_extent > 0.0 and depth - depth_extent <= 9.0


func _sightline_surfaces(part: MeshInstance3D, positions: PackedVector3Array, eye: Vector3, rim: float) -> int:
	if part.mesh == null or not part.is_visible_in_tree(): return 0
	var pose := part.global_transform
	var bounds := AABB()
	var ray := eye * 9.0
	var candidates := PackedVector3Array()
	for observer in positions:
		if pose.origin.distance_squared_to(observer) > 144.0: continue
		if not bounds.has_volume(): bounds = (pose * part.get_aabb()).grow(rim)
		if _near_sightline(bounds, observer, ray): candidates.append(observer)
	if candidates.is_empty(): return 0
	var right := Vector3(eye.z, 0.0, -eye.x).normalized()
	var up := eye.cross(right)
	var mask := 0
	var boxes := _material_bounds(part.mesh)
	for i in boxes.size():
		var surface_box := (pose * boxes[i]).grow(.001)
		for observer in candidates:
			if _projects_into_actor(surface_box, observer, eye, right, up, rim):
				mask |= FIRST_SIGHTLINE_SURFACE << i
				break
	return mask


func _restore(part: MeshInstance3D, overrides: Array) -> void:
	for i in overrides.size():
		part.set_surface_override_material(i, overrides[i])

func update(world: Node3D, delta := 1.0 / 60.0) -> void:
	var feet: Vector3 = world.actor.global_position
	var eye: Vector3 = world.camera.global_basis.z.normalized()
	if feet != last_feet:
		RenderingServer.global_shader_parameter_set("field_player_feet", feet)
		last_feet = feet
	if eye != last_eye:
		RenderingServer.global_shader_parameter_set("field_player_eye", eye)
		last_eye = eye
	var positions := _settlement_observers(world)
	var survivors := positions.slice(1)
	if survivors != last_survivors:
		last_survivors = survivors
		for i in 2:
			var value := Vector4.ZERO
			if i < survivors.size():
				var at := survivors[i]
				value = Vector4(at.x, at.y, at.z, 1.0)
			RenderingServer.global_shader_parameter_set("field_survivor_a" if i == 0 else "field_survivor_b", value)
	positions.append_array(_update_combat(world, delta))
	var rim := maxf(CHARACTER_RIM, maxf(maxf(combat_rims.x, combat_rims.y), maxf(combat_rims.z, combat_rims.w)))
	if world.graphics.ultra != last_ultra:
		last_ultra = world.graphics.ultra
		for source: BaseMaterial3D in material_variants:
			material_variants[source].set_shader_parameter("ultra_filter", source.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC)
	for source in world.surfaces:
		if not source.has_meta("field_source_id"):
			continue
		var is_pine: bool = source.get_meta("resource_kind", "") == "wood"
		var parts: Array = source.visual_parts if is_pine else [world.surfaces[source][0]]
		var falling: bool = is_pine and source.phase in ["falling", "ready_to_credit"]
		for part: MeshInstance3D in parts:
			var mode := _sightline_surfaces(part, positions, eye, rim)
			if falling and part.is_visible_in_tree(): mode |= FALLING_CROWN
			_apply_mode(world, part, mode)
	# Streamed-out sources can disappear between two render frames.
	for part in opened.keys():
		if not is_instance_valid(part):
			opened.erase(part)
			override_modes.erase(part)


# Material jobs for one live pine part: every surface as the player sees it
# standing, behind the sightline, and (crowns) as the two-sided falling crown.
func live_surface_jobs(world: Node3D, part: MeshInstance3D) -> Array[Array]:
	var jobs: Array[Array] = []
	if not part.mesh: return jobs
	for i in part.mesh.get_surface_count():
		var material := world.graphics.filtered(part.get_active_material(i)) as BaseMaterial3D
		if not material: continue
		jobs.append([_cutaway(material), part.mesh])
		if material.resource_name.to_lower() in ["crown", "lip"]:
			jobs.append([_two_sided(world, material), part.mesh])
			jobs.append([_cutaway(_two_sided(world, material)), part.mesh])
	return jobs

func _two_sided(world: Node3D, material: BaseMaterial3D) -> BaseMaterial3D:
	if not two_sided.has(material):
		var underside := material.duplicate() as BaseMaterial3D
		underside.texture_filter = world.graphics.originals.get(material, material.texture_filter)
		underside.cull_mode = BaseMaterial3D.CULL_DISABLED
		two_sided[material] = world.graphics.filtered(underside)
	return two_sided[material]

func _apply_mode(world: Node3D, part: MeshInstance3D, mode: int) -> void:
	if mode == override_modes.get(part, 0):
		return
	if opened.has(part):
		_restore(part, opened[part])
		opened.erase(part)
		override_modes.erase(part)
	if mode == 0:
		return

	world.graphics.configure_mesh(part)
	var originals := []
	for i in part.mesh.get_surface_count():
		originals.append(part.get_surface_override_material(i))
		var material := part.get_active_material(i) as BaseMaterial3D
		if not material:
			continue
		if mode & FALLING_CROWN and material.resource_name.to_lower() in ["crown", "lip"]:
			material = _two_sided(world, material)
		part.set_surface_override_material(i, _cutaway(material) if mode & (FIRST_SIGHTLINE_SURFACE << i) else material)
	opened[part] = originals
	override_modes[part] = mode
