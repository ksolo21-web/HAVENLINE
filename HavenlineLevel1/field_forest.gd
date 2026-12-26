extends RefCounted





const LIVE_RADIUS: = 5.0
const VIEW_UPDATE_DISTANCE := 0.40
# Keep a guard band beyond the maximum camera motion between window updates.
const VIEW_MARGIN := 0.60
var world: Node3D
var records: Array[Dictionary] = []
var occupied_sources: = {}
var last_scan: = Vector3.INF
var last_worker_scan: = Vector3.INF
var last_sightline_observers := PackedVector3Array()
var last_eye := Vector3.INF
var elapsed: = 0.0
var scan_requested := false
var last_availability: = -1
var worker_probe_offset: = 0
var render_batches: Array[Dictionary] = []
var last_view := Transform3D(Basis.IDENTITY, Vector3.INF)
var last_view_size := 0.0
var last_viewport_size := Vector2.ZERO
var render_window_dirty := true
var pending_proxy_updates := {}

func install(host: Node3D) -> void :
	world = host
	var groves: = world.get_node("PeripheralSnowForest")
	var exterior_records: Array[Dictionary] = []
	var grove_records: Array[Dictionary] = []
	for batch: MultiMeshInstance3D in groves.get_children():
		var variant: = int(batch.get_meta("tree_variant", -1))
		var placements_cpu: Array = batch.get_meta("tree_placements", [])
		var trunk_scales: Array = batch.get_meta("tree_trunk_scales", [])
		var author_order: Array = batch.get_meta("tree_authored_indices", [])
		var exterior_orders: Dictionary = batch.get_meta("tree_exterior_orders", {})
		var mesh_pose: Transform3D = batch.get_meta("tree_mesh_pose", Transform3D.IDENTITY)
		var depth: MultiMesh
		if batch.has_meta("pine_depth_pass"):
			var pass_instance: MultiMeshInstance3D = batch.get_meta("pine_depth_pass")
			depth = pass_instance.multimesh
		var cull_color := batch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if variant < 0 or placements_cpu.size() != batch.multimesh.instance_count \
				or trunk_scales.size() != placements_cpu.size() or author_order.size() != placements_cpu.size():
			push_error("Forest batch is missing authored transforms for simulation.")
			continue
		var render_rows: Array[Dictionary] = []
		var mesh_bounds := batch.multimesh.mesh.get_aabb()
		for i in placements_cpu.size():
			var at: Transform3D = batch.global_transform * placements_cpu[i]
			var render_pose := (placements_cpu[i] as Transform3D) * mesh_pose
			var bounds := (batch.global_transform * render_pose) * mesh_bounds
			var row := {"source": batch, "index": i, "variant": variant, "authored_index": author_order[i],
				"transform": at, "render_pose": render_pose, "render_slot": i,
				"bounds_center": bounds.get_center(), "bounds_extent": bounds.size * .5,
				"trunk_scale": trunk_scales[i], "live": null}
			render_rows.append(row)
			if exterior_orders.has(author_order[i]):
				row.authored_index = exterior_orders[author_order[i]]
				exterior_records.append(row)
			else:
				grove_records.append(row)
		if depth or cull_color:
			var shadow := batch.get_node_or_null("PineShadowPass") as MultiMeshInstance3D
			render_batches.append({"color": batch.multimesh if cull_color else null,
				"depth": depth, "shadow": shadow.multimesh if shadow else null,
				"all_rows": render_rows, "submitted": render_rows, "shadow_rows": render_rows})
	# Rendering groups do not change the authored source registration order
	# used by save navigation and the survivor's resource selection.
	exterior_records.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.authored_index < b.authored_index)
	grove_records.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.authored_index < b.authored_index if a.variant == b.variant else a.variant < b.variant)
	records.append_array(exterior_records)
	records.append_array(grove_records)
	for row in records:
		var p: Vector3 = row.transform.origin
		var key: = Vector2i(roundi(p.x * 1000), roundi(p.z * 1000))
		row["id"] = world.field_env.grove_source_aliases.get(key, "grove@%d,%d" % [key.x, key.y])
		row["proxy_visible"] = true
		var local: Transform3D = row.transform.affine_inverse()
		row["sightline_inverse"] = local
		var aperture := .70 * local.basis.get_scale().abs().x
		var bands: Array[AABB] = []
		for band: AABB in world.field_env.pine_occluders[row.variant]:
			bands.append(band.grow(aperture))
		row["sightline_bands"] = bands
	shift_south_rows(world.field_env.wood_a_position().y - 7.30)
	refresh_camp(false)
	advance(0.25)

func _show_pine(row: Dictionary, show: bool) -> void :
	if row.proxy_visible == show: return
	row.proxy_visible = show
	pending_proxy_updates[row.id] = row

func _submit_proxy_transform(row: Dictionary) -> void:
	var batch: MultiMeshInstance3D = row.source
	var local := _render_transform(row)
	var slot: int = row.render_slot
	if batch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		render_window_dirty = true
		if slot >= 0: batch.multimesh.set_instance_transform(slot, local)
	else:
		batch.multimesh.set_instance_transform(row.index, local)
	# Change the submitted color and depth together. A replaced standing
	# proxy must stop writing depth as soon as its live cutaway is shown.
	if slot >= 0 and batch.has_meta("pine_depth_pass"):
		var depth: MultiMeshInstance3D = batch.get_meta("pine_depth_pass")
		depth.multimesh.set_instance_transform(slot, local)


func _render_transform(row: Dictionary) -> Transform3D:
	var local: Transform3D = row.render_pose
	if not row.proxy_visible:
		local.basis = local.basis.scaled(Vector3.ONE * 0.001)
		local.origin.y -= 12.0
	return local


func _flush_proxy_updates() -> void:
	for row: Dictionary in pending_proxy_updates.values():
		_submit_proxy_transform(row)
	pending_proxy_updates.clear()

func update_render_window(camera: Camera3D) -> void:
	if scan_requested:
		scan_requested = false
		_scan_sources()
	# Harvesting changes simulation immediately. Do the color/depth uploads
	# together on the display pass so physics never submits MultiMesh data.
	_flush_proxy_updates()
	if render_batches.is_empty(): return
	var pose := camera.global_transform
	var viewport_size := camera.get_viewport().get_visible_rect().size
	if not render_window_dirty \
			and pose.origin.distance_squared_to(last_view.origin) < VIEW_UPDATE_DISTANCE * VIEW_UPDATE_DISTANCE \
			and pose.basis.is_equal_approx(last_view.basis) and camera.size == last_view_size \
			and viewport_size == last_viewport_size:
		return
	var refresh_shadows := render_window_dirty
	render_window_dirty = false
	last_view = pose
	last_view_size = camera.size
	last_viewport_size = viewport_size
	var planes := camera.get_frustum()
	var normals: Array[Vector3] = []
	for plane in planes: normals.append(plane.normal.abs())
	for group in render_batches:
		if refresh_shadows and group.shadow:
			_compact_shadows(group)
		var visible: Array[Dictionary] = []
		var color: MultiMesh = group.color
		var depth: MultiMesh = group.depth
		var previous: Array[Dictionary] = group.submitted
		for row: Dictionary in group.all_rows:
			row.render_slot = -1
			# A harvested, promoted or occupied root needs no standing draw.
			if not row.proxy_visible: continue
			var outside := false
			for i in planes.size():
				if planes[i].distance_to(row.bounds_center) > normals[i].dot(row.bounds_extent) + VIEW_MARGIN:
					outside = true
					break
			if outside: continue
			var slot := visible.size()
			visible.append(row)
			row.render_slot = slot
			var same_slot: bool = slot < previous.size() and previous[slot].index == row.index
			if same_slot: continue
			var transform: Transform3D = row.render_pose
			if color: color.set_instance_transform(slot, transform)
			if depth: depth.set_instance_transform(slot, transform)
		if color: color.visible_instance_count = visible.size()
		if depth: depth.visible_instance_count = visible.size()
		group.submitted = visible


# Shade every live pine that can cast onto the field, including off-camera
# pines. Harvested roots and live cutaways no longer submit tiny proxies.
func _compact_shadows(group: Dictionary) -> void:
	var shadow: MultiMesh = group.shadow
	var previous: Array[Dictionary] = group.shadow_rows
	var visible: Array[Dictionary] = []
	for row: Dictionary in group.all_rows:
		if not row.proxy_visible: continue
		var slot := visible.size()
		visible.append(row)
		if slot >= previous.size() or previous[slot].index != row.index:
			shadow.set_instance_transform(slot, row.render_pose)
	shadow.visible_instance_count = visible.size()
	group.shadow_rows = visible

# Preserve source IDs and accepted receipts while the gathering edge moves.
func shift_south_rows(offset: float) -> void:
	for row in records:
		var pose: Transform3D = row.transform
		var previous := float(row.get("south_shift", 0.0))
		if pose.origin.z - previous < 12.0 or absf(pose.origin.x) > 17.0:
			continue
		var delta := offset - previous
		if is_zero_approx(delta): continue
		row.south_shift = offset
		pose.origin.z += delta
		row.transform = pose
		var render_pose: Transform3D = row.render_pose
		render_pose.origin.z += delta
		row.render_pose = render_pose
		row.bounds_center.z += delta
		row.sightline_inverse = pose.affine_inverse()
		if is_instance_valid(row.live) and row.live.phase != "falling":
			row.live.global_position.z += delta
		pending_proxy_updates[row.id] = row
		render_window_dirty = true

func refresh_camp(_animate: bool) -> void :
	var streamed := {}
	for row in records:
		if is_instance_valid(row.live): streamed[row.live] = true
		var size: Vector2 = world.field_env.pine_shapes[row.variant]
		var at: Transform3D = row.transform
		var radius: = (size.x + 0.18 * size.y) * at.basis.get_scale().abs().x
		var occupied: bool = world.field_env.occupies_camp_ground(at.origin, radius)
		if (world.lakeshore and world.lakeshore.reserves(row.transform.origin)) or (world.processors and world.processors.reserves(row.transform.origin)):
			occupied = true
		# P1-5: clear the full pine crown, not just the trunk, around the survivor rescue spot.
		if not occupied and world.survivor:
			var rescue_clear := maxf(3.8, radius + 2.1)
			if at.origin.distance_to(world.survivor.RESCUE) < rescue_clear:
				occupied = true
			elif is_instance_valid(world.survivor.wildlife) and at.origin.distance_to(world.survivor.wildlife.HOME) < 1.65:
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
	# Standalone quarry pines do not have a MultiMesh row to retire them when
	# the authored polygon reaches their crowns. The starter tree follows the
	# harvest edge, and the first reveal owns removal of the seasonal pines.
	for tree in world.trees.duplicate():
		if tree == world.resource_tree or tree in world.field_env.seasonal_pines or streamed.has(tree): continue
		var crown: Vector2 = tree.visual_dimensions()
		var near_survivor := false
		if world.survivor:
			var rescue_clear := maxf(3.8, crown.x + 2.1)
			near_survivor = tree.global_position.distance_to(world.survivor.RESCUE) < rescue_clear
		if world.field_env.occupies_camp_ground(tree.global_position, crown.x) or near_survivor:
			tree.hide()
			world.retire_tree(tree, false)
	last_scan = Vector3.INF

func _open_pine(row: Dictionary, cutaway := false) -> void :
	var at: Transform3D = row.transform
	var scene: PackedScene = world.field_env.pine_scenes[row.variant]
	var height: float = world.field_env.pine_shapes[row.variant].y * at.basis.get_scale().y
	var yaw := at.basis.orthonormalized().get_euler().y
	var tree = world.add_resource_source(row.id, "wood", Vector2(at.origin.x, at.origin.z),
		row.variant, scene, height, yaw, row.trunk_scale)
	world.field_env.tint_canopy(tree)
	for part: MeshInstance3D in tree.visual_parts:
		if world.field_env.is_backdrop_pine(at.origin):
			world.field_env.configure_backdrop_pine(part)
		part.lod_bias = row.source.lod_bias
	row.live = tree
	if tree.global_position.is_equal_approx(at.origin):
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

func advance(dt: float, defer_streaming := false) -> void :
	if not is_instance_valid(world): return
	elapsed += dt
	if elapsed < 0.16: return
	elapsed = 0.0
	if defer_streaming:
		# Deferred calls still drain inside a Godot physics step. Let the
		# display update scan and promote pines before it submits the batches.
		# The live radius leads tool reach even through catch-up ticks.
		scan_requested = true
	else:
		_scan_sources()
		# Explicit scans also serve cameras that paused the display callback.
		_flush_proxy_updates()


func _scan_sources() -> void:
	if not is_instance_valid(world) or world.closing: return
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
	var origin: Vector3 = row.transform.origin
	for feet in observers:
		if origin.distance_squared_to(feet) > 144.0: continue
		var local: Transform3D = row.sightline_inverse
		var ray := local.basis * (eye * 9.0)
		for height: float in [.15, .95, 1.75]:
			var start := local * (feet + Vector3.UP * height)
			for band: AABB in row.sightline_bands:
				if band.intersects_segment(start, start + ray) != null: return true
	return false
