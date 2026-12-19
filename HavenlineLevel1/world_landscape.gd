extends Node3D
## World One's outer snowfield. Storage and combat use the same source at every visit.

const CHUNK_METRES := 32
const OPENING_RADIUS := 20.5
const WORLD_SEED := 860342
const INTERACT_DISTANCE := 5.0
const RELEASE_DISTANCE := 8.0
const DISTRICT_MINERALS := ["metal", "coal", "slate"]
const FIRST_MINERAL_RADIUS := 128.0
const BANK_CLEARANCE := 3.6
const PINE_SCALE := 0.69
const QUARRY_SCALE := preload("res://resource_rock.gd").BANK_SCALE
# The snow-chunk pine stand-ins used a fixed factor sized for the old pines'
# native heights. Scale each stand-in by its own native height so a replaced
# pine keeps the stand-in size (and shadow footprint) of the pine it replaces.
const PROXY_REFERENCE_NATIVE_TOP := {
	"res://assets/reference_forest/pine_1.glb": 3.06,
	"res://assets/reference_forest/pine_2.glb": 2.856,
	"res://assets/reference_forest/pine_3.glb": 3.264,
}

var host
var chunks: Dictionary = {}
var templates: Array = []
var district := FastNoiseLite.new()
var center_chunk := Vector2i(99999, 99999)
var retained_worker_chunks: Array[Vector2i] = []
var river_positions := {}
var limit: int
var next_scan := 0.0
# Resource registration and collision release stay on their original physics tick.
# MultiMesh construction, uploads and retirement belong to the display frame.
var new_batches: Array[Dictionary] = []
var retired_batches: Array[Node3D] = []
var proxy_changes: Array[Array] = []

func install(world: Node3D) -> void:
	host = world
	name = "WorldOneLandscape"
	process_physics_priority = 12
	limit = ceili(float(host.layout.snow_extent_half) / CHUNK_METRES)
	district.seed = WORLD_SEED
	district.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	district.frequency = 0.027
	_resolve_river_positions()
	for pine: PackedScene in host.CONIFERS:
		templates.append(_template(pine, false))
	templates.append(_template(host.SNOW_STONE, true))
	for kind: String in DISTRICT_MINERALS:
		var bank: Node3D = host.make_mineral_model(kind)
		templates.append(_mineral_template(bank))
		bank.free()
	_build_outer_drifts(float(host.layout.snow_extent_half))
	_update_neighborhood()

# The foot of the snow ridge marks the playable limit. Its outer skirt fills the
# gameplay camera beyond the last walkable cell, including at the four corners.
func _build_outer_drifts(extent: float) -> void:
	var corners := [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]
	var offsets := PackedFloat32Array([-4.0, .1, 1.8, 4.5, 8.7, 14.0, 34.0, 76.0])
	var heights := PackedFloat32Array([-.12, -.015, .22, 1.35, 4.8, 3.3, .8, -.14])
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var subdivisions := 256
	for side in 4:
		for column in subdivisions:
			var ray: Vector2 = corners[side].lerp(corners[(side+1)%4], float(column)/subdivisions)
			var base := ray * extent
			var wave := district.get_noise_2d(base.x*.70, base.y*.70)
			var local_drift := district.get_noise_2d(base.x*3.4+731.,base.y*3.4-553.)
			var ridge_depth := 1.0 + wave*.55 + local_drift*.34
			for band in offsets.size():
				var xz := ray * (extent + offsets[band] * ridge_depth)
				var height := heights[band] * (1.0 + wave*.78 + local_drift*.55)
				if host.river and host.river.reserves(xz):
					# End the snow ridge at the river outlet. The shared bank
					# section draws the visible shore through this gap.
					height = minf(height,host.river.WATER_HEIGHT-.015)
				vertices.append(Vector3(xz.x,height,xz.y))
	var bands := offsets.size()
	for column in subdivisions*4:
		var next := (column+1) % (subdivisions*4)
		for band in bands-1:
			var a := column*bands + band
			var b := next*bands + band
			indices.append_array(PackedInt32Array([a,b+1,b,a,a+1,b+1]))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for pos in vertices:
		tool.add_vertex(pos)
	for index in indices:
		tool.add_index(index)
	tool.generate_normals()
	var drifts := MeshInstance3D.new()
	drifts.name = "BoundarySnowDrifts"
	drifts.mesh = tool.commit()
	drifts.material_override = host.field_env.snow
	drifts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drifts)

func _template(scene: PackedScene, stone: bool) -> Array:
	var source := scene.instantiate() as Node3D
	var meshes: Array[MeshInstance3D] = []
	host.meshes(source, meshes)
	var parts: Array = []
	for part in meshes:
		var transform_from_root := part.transform
		var ancestor := part.get_parent()
		while ancestor != null and ancestor != source and ancestor is Node3D:
			transform_from_root = ancestor.transform * transform_from_root
			ancestor = ancestor.get_parent()
		if stone:
			transform_from_root.origin.y = -part.mesh.get_aabb().position.y
		var mesh: Mesh = part.mesh.duplicate()
		for i in mesh.get_surface_count():
			var material := part.get_active_material(i)
			if not stone:
				material = host.field_env.canopy_ink(material)
			mesh.surface_set_material(i, material)
		var scale_factor := QUARRY_SCALE if stone else PINE_SCALE
		if not stone and PROXY_REFERENCE_NATIVE_TOP.has(scene.resource_path):
			var native_top: float = preload("res://resource_tree.gd").native_shape(scene, source).y
			if native_top > 0.0:
				scale_factor *= float(PROXY_REFERENCE_NATIVE_TOP[scene.resource_path]) / native_top
		parts.append({"mesh": mesh, "local": Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale_factor), Vector3.ZERO) * transform_from_root})
	source.free()
	return parts

# Build from the same normalized, grounded model mounted on the live resource.
# Preserve each surface's effective material, including node-level overrides.
func _mineral_template(bank: Node3D) -> Array:
	var meshes: Array[MeshInstance3D] = []
	host.meshes(bank, meshes)
	var parts := []
	for part in meshes:
		var local := part.transform
		var ancestor := part.get_parent()
		while ancestor is Node3D and ancestor != bank.get_parent():
			local = ancestor.transform * local
			ancestor = ancestor.get_parent()
		var mesh: Mesh = part.mesh.duplicate()
		for surface in mesh.get_surface_count():
			mesh.surface_set_material(surface, host.graphics.filtered(part.get_active_material(surface)))
		parts.append({"mesh": mesh, "local": local})
	return parts

func _physics_process(dt: float) -> void:
	if host == null: return
	next_scan -= dt
	if next_scan <= 0.0:
		next_scan = 0.15
		_update_neighborhood(true)

func _process(_dt: float) -> void:
	_flush_visuals()

func _flush_visuals() -> void:
	for node in retired_batches: node.queue_free()
	retired_batches.clear()
	for chunk in new_batches:
		if is_same(chunks.get(chunk.key), chunk): _build_batches(chunk)
	new_batches.clear()
	for change in proxy_changes:
		var chunk: Dictionary = change[0]
		if is_same(chunks.get(chunk.key), chunk):
			_submit_proxy(chunk, change[1])
	proxy_changes.clear()

func chunk_for(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / CHUNK_METRES), floori(pos.z / CHUNK_METRES))

func _update_neighborhood(display_later := false) -> void:
	var here: Vector3 = host.actor.global_position
	var center := chunk_for(here)
	var worker: Vector3 = host.survivor.resource_observer() if is_instance_valid(host.survivor) else Vector3.INF
	var worksite: Node3D = host.survivor.active_worksite() if is_instance_valid(host.survivor) else null
	var worker_chunks: Array[Vector2i] = []
	if worker.is_finite() and worker.length_squared() > OPENING_RADIUS * OPENING_RADIUS:
		worker_chunks.append(chunk_for(worker))
	if worksite and worksite.global_position.length_squared() > OPENING_RADIUS * OPENING_RADIUS:
		var key := chunk_for(worksite.global_position)
		if not worker_chunks.has(key): worker_chunks.append(key)
	if center != center_chunk or worker_chunks != retained_worker_chunks:
		center_chunk = center
		retained_worker_chunks = worker_chunks
		for key: Vector2i in chunks.keys():
			if not worker_chunks.has(key) and (absi(key.x-center.x)>1 or absi(key.y-center.y)>1):
				_unload_chunk(key)
		for z in range(maxi(-limit, center.y-1), mini(limit, center.y+2)):
			for x in range(maxi(-limit, center.x-1), mini(limit, center.x+2)):
				var key := Vector2i(x, z)
				if not chunks.has(key):
					_load_chunk(key)
		for key in worker_chunks:
			if not chunks.has(key): _load_chunk(key)
	for chunk: Dictionary in chunks.values():
		for row: Dictionary in chunk.sources:
			var distance := minf(here.distance_squared_to(row.position),worker.distance_squared_to(row.position))
			if distance <= INTERACT_DISTANCE * INTERACT_DISTANCE and not is_instance_valid(row.live):
				row.live = host.add_resource_source(row.id, row.kind, Vector2(row.position.x, row.position.z), mini(2, row.variant))
				if is_instance_valid(row.live):
					row.live.rotation.y = row.yaw
					row.live.scale = Vector3.ONE * float(row.scale)
					if row.kind == "wood": host.field_env.tint_canopy(row.live)
			elif distance > RELEASE_DISTANCE * RELEASE_DISTANCE and is_instance_valid(row.live) and row.live != worksite:
				host.unload_resource_source(row.id)
				row.live = null
			var show_proxy: bool = not is_instance_valid(row.live) and host.is_source_available(row.id)
			if show_proxy != row.proxy_visible:
				row.proxy_visible = show_proxy
				if chunk.node: proxy_changes.append([chunk, row])
	if not display_later: _flush_visuals()

func _unload_chunk(key: Vector2i) -> void:
	var chunk: Dictionary = chunks[key]
	for row: Dictionary in chunk.sources:
		if is_instance_valid(row.live):
			host.unload_resource_source(row.id)
	if chunk.node: retired_batches.append(chunk.node)
	chunks.erase(key)

func _load_chunk(key: Vector2i) -> void:
	var chunk := {"key":key, "node":null, "sources":describe_chunk(key), "batches":[]}
	chunks[key] = chunk
	new_batches.append(chunk)

func _build_batches(chunk: Dictionary) -> void:
	var key: Vector2i = chunk.key
	var root := Node3D.new()
	chunk.node = root
	root.name = "Snow_%d_%d" % [key.x, key.y]
	root.position = Vector3(key.x*CHUNK_METRES, 0, key.y*CHUNK_METRES)
	add_child(root)
	var rows: Array = chunk.sources
	var batches: Array = chunk.batches
	for variant in templates.size():
		batches.append([])
	for variant in templates.size():
		var count := 0
		for row in rows:
			if row.variant == variant:
				row.index = count
				count += 1
		if count == 0: continue
		for part: Dictionary in templates[variant]:
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = part.mesh
			batch.instance_count = count
			var visual := MultiMeshInstance3D.new()
			visual.multimesh = batch
			root.add_child(visual)
			chunk.batches[variant].append({"mesh":batch, "local":part.local})
	for row in rows:
		_submit_proxy(chunk, row)

func _submit_proxy(chunk: Dictionary, row: Dictionary) -> void:
	var remaining_scale := 1.0
	if row.kind != "wood":
		remaining_scale -= .18 * int(host.lifecycle.partial.get(row.id,0))
	var basis := Basis(Vector3.UP, row.yaw).scaled(Vector3.ONE * float(row.scale) * remaining_scale)
	var local: Vector3 = row.position - chunk.node.position
	if not row.proxy_visible:
		local.y = -10.0
		basis = basis.scaled(Vector3.ONE * 0.001)
	var pose := Transform3D(basis, local)
	for part: Dictionary in chunk.batches[row.variant]:
		part.mesh.set_instance_transform(row.index, pose * part.local)

func _outside_opening(at: Vector2) -> bool:
	return maxf(absf(at.x), absf(at.y)) > OPENING_RADIUS

func _seeded_chunk(key: Vector2i) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	# String hashing is stable across fresh processes and negative cell coordinates.
	rng.seed = ("%s/%s/%s" % [WORLD_SEED, key.x, key.y]).sha256_text().left(15).hex_to_int()
	var origin := Vector2(key) * CHUNK_METRES
	var rows: Array[Dictionary] = []
	var rocks: Array[Vector2] = []
	var geology := district.get_noise_2d(origin.x-199.0, origin.y+427.0)
	var deposits := 4 if geology > 0.1 else 2
	for i in deposits:
		var at := origin + Vector2(rng.randf_range(4.0, 28.0), rng.randf_range(4.0, 28.0))
		if not _outside_opening(at) or rocks.any(func(p: Vector2): return p.distance_squared_to(at)<11): continue
		rocks.append(at)
		rows.append(_source(key, "stone", i, at, 3, rng))
	for z in 8:
		for x in 8:
			var at := origin + Vector2(x*4+rng.randf_range(.4, 3.6), z*4+rng.randf_range(.4, 3.6))
			var canopy := district.get_noise_2d(at.x, at.y)
			var density := lerpf(.10, .94, smoothstep(-.37, .37, canopy))
			if rng.randf() > density or not _outside_opening(at): continue
			if rocks.any(func(p: Vector2): return p.distance_squared_to(at)<9.0): continue
			rows.append(_source(key, "wood", z*8+x, at, rng.randi_range(0, 2), rng))
	_append_district_bank(key, origin, rows)
	return rows

func describe_chunk(key: Vector2i) -> Array[Dictionary]:
	var rows := _seeded_chunk(key)
	# Filter after the seeded draws so existing deposits elsewhere keep their poses.
	if host and host.lakeshore:
		# Seeded positions still lie in their original cell here. Distant
		# cells cannot overlap a camp reservation, even after the player has
		# moved a machine. Only intersecting cells need point-level queries.
		var cell := Rect2(Vector2(key) * CHUNK_METRES, Vector2.ONE * CHUNK_METRES)
		if cell.intersects(host.lakeshore.reservation_bounds(), true):
			rows.assign(rows.filter(func(row): return not host.lakeshore.reserves(row.position)))
		if host.processors and host.processors.available and cell.intersects(host.processors.reservation_bounds(), true):
			rows.assign(rows.filter(func(row): return not host.processors.reserves(row.position)))
	for row in rows:
		if river_positions.has(row.id): row.position = river_positions[row.id]
	return rows

func _resolve_river_positions() -> void:
	var river = host.river
	if not river: return
	var occupied := {}
	var pending: Array[Dictionary] = []
	var low := floori((river.corridor_min - 32.0)/CHUNK_METRES)
	var high := floori((river.corridor_max + 32.0)/CHUNK_METRES)
	for z in range(low,high+1):
		for x in range(-limit,limit):
			for row in _seeded_chunk(Vector2i(x,z)):
				var at := Vector2(row.position.x,row.position.z)
				if river.reserves(at,1.5): pending.append(row)
				else: _occupy_bank(occupied,at,row.kind)
	# Larger deposits keep their standard approach clearance. Settle them
	# first, then move smaller banks and trees around those reserved positions.
	pending.sort_custom(func(a,b):
		return _bank_spacing(a.kind) > _bank_spacing(b.kind) or (_bank_spacing(a.kind) == _bank_spacing(b.kind) and a.id < b.id))
	for row in pending:
		var start := Vector2(row.position.x,row.position.z)
		var target: Vector2 = _free_river_bank(river,occupied,start,row.kind)
		river_positions[row.id] = Vector3(target.x,0.0,target.y)
		_occupy_bank(occupied,target,row.kind)

func _bank_spacing(kind: String) -> float:
	if kind in DISTRICT_MINERALS: return BANK_CLEARANCE
	return 2.1 if kind == "stone" else 1.55

func _river_bin(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x/4.0),floori(at.y/4.0))

func _occupy_bank(occupied: Dictionary, at: Vector2, kind: String) -> void:
	var cell := _river_bin(at)
	if not occupied.has(cell): occupied[cell] = []
	occupied[cell].append(Vector3(at.x,_bank_spacing(kind),at.y))

func _bank_clear(occupied: Dictionary, at: Vector2, spacing: float) -> bool:
	var cell := _river_bin(at)
	for z in range(-1,2):
		for x in range(-1,2):
			for neighbor: Vector3 in occupied.get(cell+Vector2i(x,z),[]):
				if at.distance_squared_to(Vector2(neighbor.x,neighbor.z)) < pow(maxf(spacing,neighbor.y),2.0): return false
	return true

func _free_river_bank(river: Node3D, occupied: Dictionary, start: Vector2, kind: String) -> Vector2:
	var spacing := _bank_spacing(kind)
	var shore: Vector2 = river.resource_bank_position(start,1.65)
	var side := signf(shore.y - start.y)
	for row in 16:
		for offset in [0.0,-1.8,1.8,-3.6,3.6,-5.4,5.4]:
			var at := shore + Vector2(offset,side*float(row)*1.7)
			at.x = clampf(at.x,-river.half_map+1.2,river.half_map-1.2)
			if kind in DISTRICT_MINERALS and at.length_squared() < FIRST_MINERAL_RADIUS*FIRST_MINERAL_RADIUS: continue
			if river.reserves(at,1.5) or not _bank_clear(occupied,at,spacing): continue
			return at
	assert(false,"No compatible dry bank placement for a protected source")
	return shore

func _append_district_bank(key: Vector2i, origin: Vector2, rows: Array[Dictionary]) -> void:
	# Append from an independent RNG stream so legacy stone and timber positions,
	# yaw, size and persistent IDs are identical even when a new bank is skipped.
	var rng := RandomNumberGenerator.new()
	rng.seed = ("mineral/%d/%d/%d" % [WORLD_SEED, key.x, key.y]).sha256_text().left(15).hex_to_int()
	if rng.randf() >= 0.40:
		return
	# Adjacent cells share a predominant bed across a 96 m geological district.
	var bed := Vector2i(floori(key.x / 3.0), floori(key.y / 3.0))
	var variant := ("bed/%d/%d/%d" % [WORLD_SEED, bed.x, bed.y]).sha256_text().left(8).hex_to_int() % DISTRICT_MINERALS.size()
	for attempt in 12:
		# Edge inset also protects every neighboring chunk's existing trees.
		var at := origin + Vector2(rng.randf_range(5.0, 27.0), rng.randf_range(5.0, 27.0))
		if at.length_squared() < FIRST_MINERAL_RADIUS * FIRST_MINERAL_RADIUS:
			continue
		var pos := Vector3(at.x, 0.0, at.y)
		if rows.any(func(row: Dictionary): return pos.distance_squared_to(row.position) < BANK_CLEARANCE * BANK_CLEARANCE):
			continue
		rows.append(_source(key, DISTRICT_MINERALS[variant], 0, at, 4 + variant, rng))
		return

func _source(key: Vector2i, kind: String, i: int, at: Vector2, variant: int, rng: RandomNumberGenerator) -> Dictionary:
	return {"id":"world1/%d/%d/%s/%d" % [key.x,key.y,kind,i], "kind":kind,
		"variant":variant, "position":Vector3(at.x,0,at.y), "yaw":rng.randf_range(-PI, PI),
		"scale":rng.randf_range(.86,1.16), "index":-1, "live":null, "proxy_visible":false}
