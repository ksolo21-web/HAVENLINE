extends RefCounted





const LIVE_RADIUS: = 5.0
var world: Node3D
var records: Array[Dictionary] = []
var occupied_sources: = {}
var last_scan: = Vector3.INF
var last_worker_scan: = Vector3.INF
var last_sightline_observers := PackedVector3Array()
var last_eye := Vector3.INF
var elapsed: = 0.0
var last_availability: = -1
var worker_probe_offset: = 0

func install(host: Node3D) -> void :
	world = host
	var placements: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://conifers.json"))
	var singles: = world.get_node("ExteriorExactT01Visuals")
	for row in placements.instances:
		var visual: = singles.get_node(String(row.id)) as Node3D
		records.append({"source": visual, "index": -1, "variant": int(row.variant) - 1,
			"transform": visual.global_transform, "trunk_scale": float(row.scale), "live": null})
	var groves: = world.get_node("PeripheralSnowForest")
	var grove_records: Array[Dictionary] = []
	for batch: MultiMeshInstance3D in groves.find_children("*", "MultiMeshInstance3D", true, false):
		if batch.has_meta("alternate_backdrop"): continue
		var variant: = int(batch.get_meta("tree_variant", -1))
		var placements_cpu: Array = batch.get_meta("tree_placements", [])
		var trunk_scales: Array = batch.get_meta("tree_trunk_scales", [])
		var author_order: Array = batch.get_meta("tree_authored_indices", [])
		if variant < 0 or placements_cpu.size() != batch.multimesh.instance_count \
				or trunk_scales.size() != placements_cpu.size() or author_order.size() != placements_cpu.size():
			push_error("Forest batch is missing authored transforms for simulation.")
			continue
		for i in placements_cpu.size():
			var at: Transform3D = batch.global_transform * placements_cpu[i]
			grove_records.append({"source": batch, "index": i, "variant": variant, "authored_index": author_order[i],
				"transform": at, "trunk_scale": trunk_scales[i], "live": null})
	# Rendering groups do not change the authored source registration order
	# used by save navigation and the survivor's resource selection.
	grove_records.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.authored_index < b.authored_index if a.variant == b.variant else a.variant < b.variant)
	records.append_array(grove_records)
	for row in records:
		var p: Vector3 = row.transform.origin
		var key: = Vector2i(roundi(p.x * 1000), roundi(p.z * 1000))
		row["id"] = world.field_env.grove_source_aliases.get(key, "grove@%d,%d" % [key.x, key.y])
		row["proxy_visible"] = true
	refresh_camp(false)
	advance(0.25)

func _show_pine(row: Dictionary, show: bool) -> void :
	row.proxy_visible = show
	if row.index < 0:
		row.source.visible = show
		return
	var batch: MultiMeshInstance3D = row.source
	var local: = batch.global_transform.affine_inverse() * (row.transform as Transform3D)
	if not show:
		local.basis = local.basis.scaled(Vector3.ONE * 0.001)
		local.origin.y -= 12.0
	batch.multimesh.set_instance_transform(row.index, local)
	if batch.has_meta("merged_backdrop"):
		var merged: MultiMeshInstance3D = batch.get_meta("merged_backdrop")
		var slot: int = batch.get_meta("merged_slots")[row.index]
		merged.multimesh.set_instance_transform(slot, local)

func refresh_camp(_animate: bool) -> void :
	for row in records:
		var size: Vector2 = world.field_env.pine_shapes[row.variant]
		var at: Transform3D = row.transform
		var radius: = (size.x + 0.18 * size.y) * at.basis.get_scale().abs().x
		var occupied: bool = world.field_env.occupies_camp_ground(at.origin, radius)
		if (world.lakeshore and world.lakeshore.reserves(row.transform.origin)) or (world.processors and world.processors.reserves(row.transform.origin)):
			occupied = true
		if occupied == row.get("occupied", false): continue
		row["occupied"] = occupied
		if occupied: occupied_sources[row.id] = true
		else: occupied_sources.erase(row.id)
		if occupied and is_instance_valid(row.live):
			row.live.hide()
			world.retire_tree(row.live, false)
			row.live = null
		_show_pine(row, not occupied and not is_instance_valid(row.live) and world.is_source_available(row.id))
	last_scan = Vector3.INF

func _open_pine(row: Dictionary, cutaway := false) -> void :
	var at: Transform3D = row.transform
	var scene: PackedScene = world.field_env.pine_scenes[row.variant]
	var height: float = world.field_env.pine_shapes[row.variant].y * at.basis.get_scale().y
	var yaw := at.basis.orthonormalized().get_euler().y
	var tree = world.add_resource_source(row.id, "wood", Vector2(at.origin.x, at.origin.z),
		row.variant, scene, height, yaw, row.trunk_scale)
	world.field_env.tint_canopy(tree)
	if world.field_env.is_backdrop_pine(at.origin):
		for part: MeshInstance3D in tree.visual_parts:
			world.field_env.configure_backdrop_pine(part)
	row.live = tree
	if row.index >= 0 and tree.global_position.is_equal_approx(at.origin):
		tree.render_standing_proxy = func(show: bool) -> void: _show_pine(row, show)
		if not cutaway and tree.phase == "rooted" and tree.strikes == 0:
			tree.set_standing_proxy(true)
			return
	_show_pine(row, false)

func offer_worker_trees(origin: Vector3) -> bool:


	var candidates: Array[Dictionary] = []
	for row in records:
		if row.get("occupied", false) or is_instance_valid(row.live) or not world.is_source_available(row.id): continue
		candidates.append(row)
	if candidates.is_empty(): return false
	candidates.sort_custom( func(a, b): return origin.distance_squared_to(a.transform.origin) < origin.distance_squared_to(b.transform.origin))
	var count: = mini(4, candidates.size())
	for i in count: _open_pine(candidates[posmod(worker_probe_offset + i, candidates.size())])
	worker_probe_offset = posmod(worker_probe_offset + count, candidates.size())
	last_scan = Vector3.INF
	return true

func advance(dt: float) -> void :
	if not world: return
	elapsed += dt
	if elapsed < 0.16: return
	elapsed = 0.0
	var here: Vector3 = world.actor.global_position
	var worker: Vector3 = world.survivor.resource_observer() if is_instance_valid(world.survivor) else Vector3.INF
	var worksite: Node3D = world.survivor.active_worksite() if is_instance_valid(world.survivor) else null
	var observers: PackedVector3Array = world.field_env.resource_sightline.observers(world)
	var eye: Vector3 = world.camera.global_basis.z.normalized()
	var worker_unchanged: = worker == last_worker_scan or worker.distance_squared_to(last_worker_scan) < 0.04
	if here.distance_squared_to(last_scan) < 0.04 and worker_unchanged and observers == last_sightline_observers \
		and eye.is_equal_approx(last_eye) and last_availability == world.lifecycle.availability_revision: return
	last_availability = world.lifecycle.availability_revision
	last_scan = here
	last_worker_scan = worker
	last_sightline_observers = observers
	last_eye = eye
	for row in records:
		if row.get("occupied", false): continue
		var at: Transform3D = row.transform
		var distance: = minf(at.origin.distance_squared_to(here), at.origin.distance_squared_to(worker))
		var cutaway := _proxy_in_sightline(row, observers, eye)
		if (distance < LIVE_RADIUS * LIVE_RADIUS or cutaway) and not is_instance_valid(row.live):
			_open_pine(row, cutaway)
		elif distance > 40.0 and not cutaway and is_instance_valid(row.live) and row.live != worksite:
			world.unload_resource_source(row.id)
			row.live = null
		var available: bool = world.is_source_available(row.id)
		if is_instance_valid(row.live):
			var tree = row.live
			# Keep the harvest surface live. Use its original batch until
			# the player needs a cutaway or the tree starts to animate.
			tree.set_standing_proxy(available and not cutaway and tree.phase == "rooted" and tree.strikes == 0)
		elif available != row.proxy_visible:
			_show_pine(row, available)

# Promote only a projected foreground obstruction. This retains batching
# across the unrelated trees and reuses the live tree's camera-only cutaway.
func _proxy_in_sightline(row: Dictionary, observers: PackedVector3Array, eye: Vector3) -> bool:
	var at: Transform3D = row.transform
	var local := at.affine_inverse()
	var ray := local.basis * (eye * 9.0)
	var aperture := .70 * local.basis.get_scale().abs().x
	var bounds: Array = world.field_env.pine_occluders[row.variant]
	for feet in observers:
		if at.origin.distance_squared_to(feet) > 144.0: continue
		for height: float in [.15, .95, 1.75]:
			var start := local * (feet + Vector3.UP * height)
			for band: AABB in bounds:
				if band.grow(aperture).intersects_segment(start, start + ray) != null: return true
	return false
