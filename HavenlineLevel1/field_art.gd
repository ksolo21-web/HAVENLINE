extends RefCounted

const WaitTrace = preload("res://field_wait_trace.gd")

const PATHS := {
	"fuel": "res://assets/fuel_salvage/field_canister.glb",
	"fuel_donor": "res://assets/station_kit/cargo_crate.glb",
	"money": "res://assets/customer_counter/banded_notes.glb",
	"meal": "res://assets/customer_counter/cooked_game_meat.glb",
	"planks": "res://assets/shore_workshops/finished_planks.glb",
	"blocks": "res://assets/shore_workshops/dressed_block.glb",
	"wood": "res://assets/field/wood.glb",
	"stone": "res://assets/field/stone.glb",
	"meat": "res://assets/field/meat.glb",
	"wolf": "res://assets/field/hostile_wolf.glb",
	"coal": "res://assets/field/coal.glb",
	"metal": "res://assets/field/metal.glb",
	"slate": "res://assets/field/slate.glb",
}
# Compact item sizing from the owner's R4 core and selected raw/processed sheets.
# Normalize the longest horizontal side once in model space.
const WIDTHS := {"money": .44, "meal": .46, "planks": .48, "blocks": .48, "wood": .46, "stone": .50, "meat": .45, "wolf": 2.4, "coal": .53, "metal": .51, "slate": .59, "fuel": .39, "fuel_donor": 1.34, "crude_oil": .31}
const GROUND_WIDTHS := {"wood": WIDTHS.wood, "stone": WIDTHS.stone, "meat": WIDTHS.meat, "coal": WIDTHS.coal, "metal": WIDTHS.metal, "slate": WIDTHS.slate, "fuel": WIDTHS.fuel, "crude_oil": WIDTHS.crude_oil}
static var source_bounds := {}
static var source_scenes := {}

static func can_stream_materials() -> bool:
	# Godot 4.7's dummy renderer allocates shader and material RIDs without
	# locks. Headless still loads the same art, on the main thread (#124183).
	return DisplayServer.get_name() != "headless"

static func unit_extents(kind: String) -> Vector3:
	if kind == "crude_oil": return Vector3(.31, .36, .31)
	if not source_bounds.has(kind):
		var probe := make(kind)
		if not probe: return Vector3.ZERO
		probe.free()
	var raw: Vector3 = source_bounds[kind].size
	return raw * (float(WIDTHS[kind]) / maxf(.0001, maxf(raw.x, raw.z)))

static func _bounds(node: Node, parent_xform: Transform3D, found: Array[AABB]) -> void:
	var transform := parent_xform
	if node is Node3D:
		transform *= (node as Node3D).transform
	if node is MeshInstance3D and node.mesh:
		found.append(transform * node.mesh.get_aabb())
	for child in node.get_children():
		_bounds(child, transform, found)

static func make(kind: String, width: float = 0.0) -> Node3D:
	if kind == "crude_oil":
		var drum := _oil_drum()
		if width > 0.0: drum.scale = Vector3.ONE * width / WIDTHS.crude_oil
		return drum
	if not PATHS.has(kind):
		push_error("Unknown field asset " + kind)
		return null
	# Instances hold the mesh, not the PackedScene: retain the source while a
	# stream of identical drops is loaded, carried or displayed on its shelf.
	if not source_scenes.has(kind):
		var scene := load(String(PATHS[kind])) as PackedScene
		if not scene:
			push_error("Cannot load field art for " + kind)
			return null
		source_scenes[kind] = scene
	var model := (source_scenes[kind] as PackedScene).instantiate() as Node3D
	if FINISHES.has(kind): _finish(model, kind)
	if not source_bounds.has(kind):
		var boxes: Array[AABB] = []
		_bounds(model, Transform3D.IDENTITY, boxes)
		if boxes.is_empty():
			model.free()
			return null
		var combined: AABB = boxes[0]
		for box in boxes:
			combined = combined.merge(box)
		source_bounds[kind] = combined
	var bounds: AABB = source_bounds[kind]
	var scale_factor := (width if width > 0.0 else float(WIDTHS[kind])) / maxf(.0001, maxf(bounds.size.x, bounds.size.z))
	var anchor := Node3D.new()
	anchor.name = kind.capitalize()
	var normalization := Node3D.new()
	normalization.name = "GroundedModel"
	anchor.add_child(normalization)
	normalization.add_child(model)
	normalization.scale = Vector3.ONE * scale_factor
	normalization.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * scale_factor
	return anchor


# Lit PBR finishes for props whose imported paint reads as a flat block at
# the gameplay camera. The mesh is unchanged; only its surface is replaced.
const FINISHES := {"money": "res://assets/customer_counter/banded_notes.gdshader"}
static var finish_materials := {}

static func _finish(model: Node, kind: String) -> void:
	if not finish_materials.has(kind):
		var paint := ShaderMaterial.new()
		paint.shader = load(String(FINISHES[kind]))
		finish_materials[kind] = paint
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false) + ([model] if model is MeshInstance3D else []):
		if part.mesh == null: continue
		for i in part.mesh.get_surface_count():
			part.set_surface_override_material(i, finish_materials[kind])


# 0.10.8: reuse loose drop and transfer-piece models instead of
# instantiating a new GLB scene for every resource drop or flight.
const POOL_LIMIT_PER_KEY := 48
const POOL_KEY := &"field_art_pool_key"
static var pool := {}
static var parking: Node3D

static func mount_pool(host: Node) -> void:
	parking = Node3D.new()
	parking.name = "IdleFieldModels"
	parking.hide()
	parking.process_mode = Node.PROCESS_MODE_DISABLED
	host.add_child(parking)

static var pool_made := 0
static var pool_reused := 0

static func take(kind: String, width: float = 0.0) -> Node3D:
	var key := "%s@%.3f" % [kind, width]
	var spare: Array = pool.get(key, [])
	while not spare.is_empty():
		var reused := spare.pop_back() as Node3D
		if is_instance_valid(reused):
			if reused.get_parent(): reused.get_parent().remove_child(reused)
			reused.transform = Transform3D.IDENTITY
			reused.visible = true
			pool_reused += 1
			return reused
	var made := make(kind, width)
	if made:
		made.set_meta(POOL_KEY, key)
		_crowd_range(made)
		pool_made += 1
	return made

## Return a model obtained from take(). Models from make() are freed.
static func give(node: Node3D) -> void:
	if not is_instance_valid(node): return
	if not node.has_meta(POOL_KEY):
		node.queue_free()
		return
	var key: String = node.get_meta(POOL_KEY)
	if not pool.has(key): pool[key] = []
	var spare: Array = pool[key]
	if spare.size() >= POOL_LIMIT_PER_KEY or spare.has(node):
		if not spare.has(node): node.queue_free()
		return
	if node.get_parent(): node.get_parent().remove_child(node)
	node.visible = false
	if not is_instance_valid(parking) or not parking.is_inside_tree():
		node.free()
		return
	parking.add_child(node)
	spare.append(node)

# Crowd culling for loose art (see the Warmup class below); presets untouched.
static func _crowd_range(node: Node) -> void:
	if node is GeometryInstance3D and (node as GeometryInstance3D).visibility_range_end <= 0.0:
		(node as GeometryInstance3D).visibility_range_end = 48.0
		(node as GeometryInstance3D).visibility_range_end_margin = 4.0
	for child in node.get_children(): _crowd_range(child)

## Free pooled models (scene teardown).
static func drain_pool() -> void:
	for key in pool:
		for node in pool[key]:
			if is_instance_valid(node): node.free()
	pool.clear()
	source_scenes.clear()
	parking = null

static var drum_parts: Array[CylinderMesh] = []

static func _oil_drum() -> Node3D:
	if drum_parts.is_empty():
		for spec in [[.145, .34, Color("#313948")], [.155, .035, Color("#8796a0")], [.149, .062, Color("#d38b3c")], [.041, .020, Color("#211c1a")]]:
			var mesh := CylinderMesh.new()
			mesh.top_radius = spec[0]
			mesh.bottom_radius = spec[0]
			mesh.height = spec[1]
			mesh.radial_segments = 12
			mesh.rings = 0
			var material := StandardMaterial3D.new()
			material.albedo_color = spec[2]
			material.metallic = .48
			material.roughness = .55
			mesh.material = material
			drum_parts.append(mesh)
	var drum := Node3D.new()
	drum.name = "CrudeOilDrum"
	for spec in [[0, .17], [1, .044], [1, .288], [2, .17], [3, .35]]:
		var part := MeshInstance3D.new()
		part.mesh = drum_parts[spec[0]]
		part.position = Vector3(.058 if spec[0] == 3 else 0., spec[1], 0.)
		drum.add_child(part)
	return drum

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
## (0.10.8: inner class so prepare_runtime.py can rebuild the shipped field_art.gdc.)
class Warmup extends Node3D:
	# Outer statics (take/give) are reached through the cached outer script.
	static func _art() -> GDScript:
		return load("res://field_art.gd")

	const VEHICLE_ART_DIR := "res://assets/snow_truck"
	const WARM_DIRECTORIES := [
		"res://assets/mining_fracture", "res://assets/paid_workshops", VEHICLE_ART_DIR,
		"res://assets/conveyors/Meshy", "res://assets/conveyors/Meshy/fitted", "res://assets/field_world",
		"res://assets/storage_house", "res://assets/shore_workshops", "res://assets/fuel_salvage",
	]
	const WARM_FRAMES := 3
	const WARM_SCALE := .004
	const MAX_INSTANCES_PER_FRAME := 1
	const BACKGROUND_WARM_CAMERA_TRAVEL := 0.04
	const CROWD_VISIBILITY_END := 48.0
	const CROWD_VISIBILITY_MARGIN := 4.0
	# One shader sample and one ready spare. Returning the same spare
	# inside the old eight-pass loop only checked it out six more times.
	const POOL_PRIME_PER_KIND := 2
	const WORK_PINE := preload("res://assets/reference_forest/forester_work_pine_meshy_p2_final.glb")

	var world
	var queue: Array[String] = []
	var pending: Array[String] = []
	# Observe completion on one process frame and consume that ticket on a
	# later frame. Teardown always owns any unclaimed tickets.
	var ready_frame := -1
	var showing: Array = []
	var finished := false
	var warmed: Array[String] = []
	var warmed_break := false
	var cutaway_queue: Array[Array] = []
	var instance_queue: Array[MultiMesh] = []
	# Live pine models the forest swaps in beside the player (standing, cut
	# away and falling). Drawn in the main view at boot so the first harvest
	# approach does not compile them.
	var pine_queue: Array[PackedScene] = []
	var pine_jobs: Array[Array] = []
	var pine_jobs_seen := {}
	# Set from install until the deferred pine list exists, so boot cannot
	# report finished before the pine warms were even queued.
	var pines_pending := false
	var main_views_pending := false
	const PINE_JOBS_PER_FRAME := 6
	var customer_queue: Array[String] = []
	# Warden issue 7 (0.10.8): machine and conveyor models stay resident after
	# boot so a purchase never loads them from disk (cache hit).
	const RESIDENT_DIRECTORIES := ["res://assets/paid_workshops", "res://assets/conveyors/Meshy", "res://assets/conveyors/Meshy/fitted", "res://assets/shore_workshops", "res://assets/storage_house"]
	static var resident := {}
	# 0.10.9: the boot pass above only drew the Ultra shaders. High draws the
	# filtered material copies with each material's own texture filter (another
	# BaseMaterial3D shader), and Low also switches to orthogonal shadows without
	# MSAA, which changes every material's shader. On the compatibility renderer
	# the first High or Low frame compiled all of those at once. After the Ultra
	# pass, each mesh seen at boot that wears a copy is drawn once more as a speck
	# with the High filter variant in the main view, and every distinct mesh and
	# multimesh is drawn once in a tiny private world lit and sampled like Low.
	# The variant materials stay referenced for the session so their shaders
	# survive later switches. Nothing changes what any preset shows.
	const VARIANT_MESHES_PER_FRAME := 3
	const VARIANT_WARM_FRAMES := 1
	const VARIANT_VIEW_SIZE := Vector2i(64, 64)
	static var variants := {}
	var variant_meshes := {}
	var variant_queue: Array = []
	var low_queue: Array = []
	var low_shown := 0
	var variants_started := false
	var variants_shown := 0
	var low_view: SubViewport
	var previous_camera_origin := Vector3.INF
	var camp_art_started := false
	static func keeps_resident(path: String) -> bool:
		return path.get_base_dir() in RESIDENT_DIRECTORIES

	static func warm_paths(warm_vehicle_art: bool) -> Array[String]:
		var out: Array[String] = []
		for dir: String in WARM_DIRECTORIES:
			if dir == VEHICLE_ART_DIR and not warm_vehicle_art: continue
			if not DirAccess.dir_exists_absolute(dir): continue
			for file: String in ResourceLoader.list_directory(dir):
				if file.ends_with("/"): continue
				if file.get_extension() in ["glb", "res", "tscn", "scn"]:
					out.append(dir.path_join(file))
		return out

	func install(field) -> void:
		world = field
		name = "BootWarmup"
		_art().mount_pool(field)
		if world.camp_active:
			start_camp_art()
		if DisplayServer.get_name() != "headless":
			cutaway_queue = world.field_env.resource_sightline.warm_opaque_cutaways(world)
			if world.resource_rock in world.surfaces:
				var rock_part: MeshInstance3D = world.surfaces[world.resource_rock][0]
				if rock_part.mesh:
					for i in rock_part.mesh.get_surface_count():
						var rm: Material = world.graphics.filtered(rock_part.get_active_material(i))
						if rm: cutaway_queue.append([rm, rock_part.mesh] as Array)
			if RenderingServer.get_current_rendering_method() == "gl_compatibility":
				if world.counter.active:
					customer_queue.assign(world.counter.CUSTOMER_PORTRAITS)
				_queue_instance_samples.call_deferred()
				pines_pending = true
				main_views_pending = true
				# Cover the very first frame, then draw the main views in parallel
				# with the private probe so both finish inside the boot frames.
				_raise_cover()
				_queue_pine_samples.call_deferred()
				# The probe copies the spawn view, so queue it before the
				# main-view pass moves the live camera.
				_warm_field_visibility.call_deferred()
				_warm_main_views.call_deferred()

	func start_camp_art() -> void:
		if camp_art_started: return
		camp_art_started = true
		# Wait until the camp unlocks its workshops and storage. The opening
		# already warms its visible materials, cutaways and loose resources.
		queue = warm_paths(world.snow_truck._needs_vehicle())
		finished = false
		set_process(true)

	# Prime the real camp and nearby terrain at startup in a small, private
	# viewport. Match the live lighting, meshes and sampling so moving the
	# field camera into view of the camp does not compile those shaders in play.
	func _warm_field_visibility() -> void:
		var main_view := get_viewport()
		var field_eye: Camera3D = world.camera
		var probe := SubViewport.new()
		probe.name = "FieldVisibilityWarmView"
		var extent := main_view.get_visible_rect().size
		var scale := float(VARIANT_VIEW_SIZE.x) / maxf(1.0, minf(extent.x, extent.y))
		probe.size = Vector2i(extent * scale).max(VARIANT_VIEW_SIZE)
		probe.world_3d = main_view.find_world_3d()
		probe.msaa_3d = main_view.msaa_3d
		probe.canvas_cull_mask = 0
		probe.mesh_lod_threshold = main_view.mesh_lod_threshold
		probe.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(probe)
		var eye := Camera3D.new()
		eye.projection = field_eye.projection
		eye.keep_aspect = field_eye.keep_aspect
		eye.cull_mask = field_eye.cull_mask
		eye.near = field_eye.near
		eye.far = field_eye.far
		eye.size = field_eye.size
		eye.h_offset = field_eye.h_offset
		eye.v_offset = field_eye.v_offset
		probe.add_child(eye)
		eye.global_transform = field_eye.global_transform
		eye.make_current()
		# A wide view of the spawn does not submit the same lit materials
		# as the close harvest and payment views. Warm those approaches
		# independently without steering the player or the gameplay camera.
		for at in _visibility_warm_origins(field_eye.global_position):
			eye.global_position = at
			probe.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
		probe.queue_free()

	# The private probe still left the first full-size harvest and payment
	# views compiling on Mesa/llvmpipe (frame 8 of the opening route). Draw
	# each of those views once through the live camera, one frame each, under
	# an opaque boot cover raised in install(), then hand the camera back.
	# MAIN_VIEW_FRAME_CAP bounds the whole pass: past it the cover drops and
	# the camera returns home even if an await never resumes.
	const MAIN_VIEW_FRAME_CAP := 12
	var cover: CanvasLayer
	var cover_home := Transform3D()
	var cover_camera: Camera3D
	var cover_frames := 0
	var main_views_drawn := false
	## Loose art primed per frame while the cover hides the screen.
	const COVERED_INSTANCES_PER_FRAME := 4

	func _raise_cover() -> void:
		cover = CanvasLayer.new()
		cover.name = "BootWarmCover"
		cover.layer = 128
		var fill := ColorRect.new()
		fill.color = ProjectSettings.get_setting("application/boot_splash/bg_color", Color.BLACK)
		fill.set_anchors_preset(Control.PRESET_FULL_RECT)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cover.add_child(fill)
		add_child(cover)
		cover_frames = 0
		RenderingServer.frame_post_draw.connect(_count_cover_frame)

	func _count_cover_frame() -> void:
		cover_frames += 1
		if cover_frames > MAIN_VIEW_FRAME_CAP: _drop_cover()

	func _drop_cover() -> void:
		if RenderingServer.frame_post_draw.is_connected(_count_cover_frame):
			RenderingServer.frame_post_draw.disconnect(_count_cover_frame)
		if is_instance_valid(cover_camera): cover_camera.global_transform = cover_home
		cover_camera = null
		if is_instance_valid(cover): cover.queue_free()
		cover = null
		# The return to home is not player motion.
		previous_camera_origin = Vector3.INF
		main_views_pending = false

	func _warm_main_views() -> void:
		var camera: Camera3D = world.camera
		if not is_instance_valid(camera) or not is_instance_valid(world.actor):
			_drop_cover()
			return
		# Move the camera node itself so the forest render window and the
		# shadow fit follow it; the follow lerp only eases it back a little.
		cover_camera = camera
		cover_home = camera.global_transform
		for focus: Vector3 in _main_view_focuses():
			if cover == null or not is_instance_valid(camera) or not is_instance_valid(world.actor): break
			camera.global_position = cover_home.origin + focus - world.actor.global_position
			await RenderingServer.frame_post_draw
		if cover == null: return
		if is_instance_valid(camera): camera.global_transform = cover_home
		# One covered frame at home so the reveal never shows the camera settle.
		await RenderingServer.frame_post_draw
		if cover == null: return
		cover_camera = null
		main_views_drawn = true
		# _process drops the cover once the loose art is primed as well.

	func _main_view_focuses() -> Array[Vector3]:
		var focuses: Array[Vector3] = [world.resource_tree.global_position, world.resource_rock.global_position]
		if world.camp_active:
			var pad := _first_payment_view()
			if pad: focuses.append(pad.global_position)
			# The storehouse apron is the first camp stop after the counter.
			var depot = world.get("depot")
			if depot and is_instance_valid(depot.apron) and depot.is_visible_in_tree():
				focuses.append(depot.apron.global_position)
			# And the saw outfeed beside the wood belt, the next stop after it.
			var loop = world.get("settlement_loop")
			var belts = loop.get("conveyors") if loop else null
			if belts and belts.paths.has("wood") and belts.lengths.has("wood") and belts.line_live("wood"):
				var outfeed: Vector3 = belts._sample("wood", 0.24)
				focuses.append(Vector3(outfeed.x, 0.0, outfeed.z + 1.25))
		return focuses

	func _visibility_warm_origins(spawn: Vector3) -> Array[Vector3]:
		var offset: Vector3 = world.camera_follow_offset
		var views: Array[Vector3] = [spawn, world.resource_tree.global_position + offset,
			world.resource_rock.global_position + offset]
		if world.camp_active:
			var pad := _first_payment_view()
			if pad: views.append(pad.global_position + offset)
		return views

	func _first_payment_view() -> Node3D:
		var pad: Node3D = world.carry.receivers.get(world.next_project)
		if is_instance_valid(pad) and pad.is_visible_in_tree(): return pad
		# Earned campaign starts can have finished every starter offer.
		for id: String in world.campaign_pending:
			if not world.inventory.offer_open(id): continue
			pad = world.carry.receivers.get(id)
			if is_instance_valid(pad) and pad.is_visible_in_tree(): return pad
		return null

	func _queue_instance_samples() -> void:
		var network = world.settlement_loop.conveyors.network
		if is_instance_valid(network) and is_instance_valid(network.art):
			for child: Node in network.art.fitted.get_children():
				if child is MultiMeshInstance3D and child.multimesh.instance_count > 0:
					instance_queue.append(child.multimesh)
					break
		var grove_root: Node3D = world.get_node_or_null("PeripheralSnowForest")
		if not grove_root: return
		var seen := {}
		var needs_crown_warm := get_viewport().msaa_3d != Viewport.MSAA_DISABLED
		for grove: MultiMeshInstance3D in grove_root.get_children():
			var mesh := grove.multimesh.mesh
			if seen.has(mesh): continue
			seen[mesh] = true
			instance_queue.append(grove.multimesh)
			if needs_crown_warm:
				var crown: Array[Array] = world.field_env.resource_sightline.warm_bank_crown(world, mesh)
				if not crown.is_empty():
					cutaway_queue.append_array(crown)
					needs_crown_warm = false

	func _queue_pine_samples() -> void:
		var seen := {}
		var scenes: Array[PackedScene] = []
		scenes.assign(world.field_env.pine_scenes)
		scenes.append(WORK_PINE)
		for scene: PackedScene in scenes:
			if scene and not seen.has(scene):
				seen[scene] = true
				pine_queue.append(scene)
		pines_pending = false

	func _warm_live_pine(scene: PackedScene, camera: Camera3D) -> void:
		var tree := scene.instantiate() as Node3D
		if not tree: return
		_show(tree, camera, false, VARIANT_WARM_FRAMES)
		world.field_env.tint_canopy(tree)
		for part: MeshInstance3D in tree.find_children("*", "MeshInstance3D", true, false):
			world.graphics.configure_mesh(part)
			for job: Array in world.field_env.resource_sightline.live_surface_jobs(world, part):
				var key: Array = [job[0], job[1]]
				if pine_jobs_seen.has(key): continue
				pine_jobs_seen[key] = true
				pine_jobs.append(job)

	func _warm_next(camera: Camera3D) -> bool:
		if not _art().can_stream_materials():
			if queue.is_empty(): return false
			var path: String = queue.pop_front()
			return _show_loaded_art(path, ResourceLoader.load(path), camera)
		if pending.is_empty():
			if queue.is_empty() or not background_load_allowed(): return false
			var path: String = queue.pop_front()
			var start := Time.get_ticks_usec()
			var result := ResourceLoader.load_threaded_request(path, "", false)
			WaitTrace.finish(&"Warmup.load_threaded_request", start)
			if result == OK: pending.append(path)
			return false
		var path := pending[0]
		if ready_frame < 0:
			var start := Time.get_ticks_usec()
			var status := ResourceLoader.load_threaded_get_status(path)
			WaitTrace.finish(&"Warmup.load_threaded_get_status", start)
			if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				ready_frame = Engine.get_process_frames()
			return false
		if Engine.get_process_frames() == ready_frame: return false
		pending.pop_front()
		ready_frame = -1
		return _show_loaded_art(path, _get_requested_art(path), camera)

	# Even a threaded request can publish texture data on a following
	# physics frame. Finish any existing ticket and start optional loads
	# when the camp is clear and no one is handing off a payment.
	func background_load_allowed() -> bool:
		if not is_instance_valid(world): return true
		if world.hud_danger or world.showing_plot or world._transfer_in_flight(): return false
		for enemy in world.enemies:
			if enemy.raid_member and enemy.hp > 0: return false
		return true

	func _get_requested_art(path: String) -> Resource:
		var start := Time.get_ticks_usec()
		var resource := ResourceLoader.load_threaded_get(path)
		WaitTrace.finish(&"Warmup.load_threaded_get", start)
		return resource

	func drain_pending() -> void:
		for path: String in pending: _get_requested_art(path)
		pending.clear()
		ready_frame = -1

	func _show_loaded_art(path: String, res: Resource, camera: Camera3D) -> bool:
		if res and keeps_resident(path): resident[path] = res
		var node: Node3D
		if res is PackedScene:
			node = (res as PackedScene).instantiate() as Node3D
		elif res is Mesh:
			var mesh := MeshInstance3D.new()
			mesh.mesh = res
			node = mesh
		if not node: return false
		# A single Compatibility draw primes the multisampled path.
		var frames := WARM_FRAMES
		if get_viewport().msaa_3d != Viewport.MSAA_DISABLED \
				and RenderingServer.get_current_rendering_method() == "gl_compatibility":
			frames = VARIANT_WARM_FRAMES
		_show(node, camera, false, frames)
		warmed.append(path)
		return true

	func _process(_dt: float) -> void:
		if finished: return
		var camera: Camera3D = get_viewport().get_camera_3d()
		# Retire instances that have been drawn for WARM_FRAMES frames.
		for entry: Array in showing.duplicate():
			entry[1] -= 1
			if entry[1] <= 0:
				showing.erase(entry)
				_note_meshes(entry[0])
				if entry[2]: _art().give(entry[0])
				elif is_instance_valid(entry[0]): entry[0].queue_free()
		# The first counter view can show both the skinned customer and their
		# order card. Warm both on the selected preset before service starts.
		while not customer_queue.is_empty():
			var visitor: Node3D = world.counter.make_customer.call(customer_queue.pop_front())
			if visitor:
				var order: Node3D = world.counter._order_request(visitor)
				var basket := order.get_node("OrderBasket") as Label3D
				basket.text = "35"
				_show(visitor, camera, false, VARIANT_WARM_FRAMES)
			if cover == null: break
		# Spread the harvest material variants across render frames.
		while cover != null and cutaway_queue.size() > 1:
			var early: Array = cutaway_queue.pop_front()
			_warm_material(early[0], camera, world.graphics.preset != world.graphics.Preset.LOW, early[1])
		if not cutaway_queue.is_empty():
			# A cutaway already drawn on Low needs no second Low stand-in.
			var warm_for_low: bool = world.graphics.preset != world.graphics.Preset.LOW
			var job: Array = cutaway_queue.pop_front()
			_warm_material(job[0], camera, warm_for_low, job[1])
		# Live pines and their cutaway/falling-crown surfaces: drain under the
		# boot cover so first-launch gameplay does not stall on pine compiles.
		while not pine_queue.is_empty():
			_warm_live_pine(pine_queue.pop_front(), camera)
			if cover == null: break
		var pine_job_limit := pine_jobs.size() if cover != null else mini(PINE_JOBS_PER_FRAME, pine_jobs.size())
		for i in pine_job_limit:
			var pine_job: Array = pine_jobs.pop_front()
			_warm_material(pine_job[0], camera, world.graphics.preset != world.graphics.Preset.LOW, pine_job[1])
		# Warm authored instanced meshes under cover before they come into view.
		while not instance_queue.is_empty():
			var sample := MultiMeshInstance3D.new()
			sample.multimesh = _warm_instance(instance_queue.pop_front())
			sample.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sample.set_meta(&"warm_variant", true)
			_show(sample, camera, false, VARIANT_WARM_FRAMES)
			var size := sample.multimesh.mesh.get_aabb().size
			sample.scale /= maxf(maxf(size.x, size.y), maxf(size.z, 1.0))
			if cover == null: break
		# Wait for a steady view before submitting background art and preset
		# previews. The critical customer, pine and cutaway samples run above.
		if DisplayServer.get_name() != "headless" and camera:
			var camera_origin := camera.global_position
			var moving := previous_camera_origin.is_finite() \
				and camera_origin.distance_squared_to(previous_camera_origin) > BACKGROUND_WARM_CAMERA_TRAVEL * BACKGROUND_WARM_CAMERA_TRAVEL
			previous_camera_origin = camera_origin
			# Under the boot cover the camera jumps are the main-view warm
			# itself and nothing is visible, so keep the background warm going
			# instead of pushing it into the first playable frames.
			if cover != null: moving = false
			if moving or world.runner_requested_motion: return
		var budget := MAX_INSTANCES_PER_FRAME if cover == null else COVERED_INSTANCES_PER_FRAME
		# Loose art first: prime the pool and compile its materials.
		for kind: String in PATHS:
			if budget <= 0: break
			if ("art:" + kind) in warmed: continue
			warmed.append("art:" + kind)
			for i in POOL_PRIME_PER_KIND:
				var piece: Node3D = _art().take(kind, float(GROUND_WIDTHS.get(kind, 0.0)))
				if not piece: break
				if i == 0:
					_show(piece, camera, true)
				else:
					_art().give(piece)
			budget -= 1
		if budget > 0 and not warmed_break and warmed.size() >= PATHS.size():
			warmed_break = true
			_warm_break_materials(camera)
			budget -= 1
		if cover != null and main_views_drawn and warmed.size() >= PATHS.size() 				and cutaway_queue.is_empty() and instance_queue.is_empty() 				and customer_queue.is_empty() and pine_queue.is_empty() 				and pine_jobs.is_empty() and not pines_pending and showing.is_empty():
			_drop_cover()
		if budget > 0 and warmed.size() >= PATHS.size() and (not queue.is_empty() or not pending.is_empty()):
			_warm_next(camera)
		if queue.is_empty() and pending.is_empty() and warmed.size() >= PATHS.size():
			if _queues_drained():
				_stop_low_view()
				_finish()

	## Every boot warm queue is empty and nothing is still on screen. Warm jobs
	## are finite and the critical ones drain each frame, so this always arrives.
	func _queues_drained() -> bool:
		return showing.is_empty() and cutaway_queue.is_empty() and instance_queue.is_empty() \
			and customer_queue.is_empty() and pine_queue.is_empty() and pine_jobs.is_empty() \
			and not pines_pending and not main_views_pending

	func _finish() -> void:
		assert(_queues_drained(), "BootWarmup finished with warm jobs still queued")
		finished = true
		set_process(false)

	## Loom issue 4: compile the rock-break dust and chip materials behind the
	## loading screen on one hidden quad each.
	func _warm_break_materials(camera: Camera3D) -> void:
		for material: Material in load("res://mining_break.gd").warm_materials():
			_warm_material(material, camera)

	func _warm_material(material: Material, camera: Camera3D, warm_other_presets := true, source_mesh: Mesh = null) -> void:
		var sample := MeshInstance3D.new()
		sample.mesh = source_mesh if source_mesh else QuadMesh.new()
		sample.material_override = material
		if not warm_other_presets: sample.set_meta(&"warm_variant", true)
		_show(sample, camera, false)
		if source_mesh:
			var size := source_mesh.get_aabb().size
			sample.scale /= maxf(maxf(size.x, size.y), maxf(size.z, 1.0))

	func _graphics():
		if world == null or not is_instance_valid(world): return null
		var g = world.get("graphics")
		return g if g != null and g.get("material_copies") != null else null

	## Remember each mesh drawn during boot (already wearing the filtered copies).
	func _note_meshes(node: Node) -> void:
		if variants_started or not is_instance_valid(node) or _graphics() == null: return
		var found: Array = node.find_children("*", "MeshInstance3D", true, false)
		if node is MeshInstance3D: found.append(node)
		for m: MeshInstance3D in found:
			if m.mesh and not m.has_meta(&"warm_variant") and not variant_meshes.has(m.mesh):
				var surfaces: Array = []
				for i in m.mesh.get_surface_count(): surfaces.append(m.get_active_material(i))
				variant_meshes[m.mesh] = surfaces

	# Several forest batches may use identical mesh and instance layout. Warm
	# one representative draw so the preset caches still cover that layout.
	func _warm_instance(source: MultiMesh) -> MultiMesh:
		var sample := MultiMesh.new()
		sample.mesh = source.mesh
		sample.transform_format = source.transform_format
		sample.use_colors = source.use_colors
		sample.use_custom_data = source.use_custom_data
		sample.instance_count = 1
		if sample.transform_format == MultiMesh.TRANSFORM_3D:
			sample.set_instance_transform(0, Transform3D.IDENTITY)
		else:
			sample.set_instance_transform_2d(0, Transform2D.IDENTITY)
		if sample.use_colors: sample.set_instance_color(0, Color.WHITE)
		if sample.use_custom_data: sample.set_instance_custom_data(0, source.get_instance_custom_data(0))
		return sample

	func _start_variants() -> void:
		variants_started = true
		var graphics = _graphics()
		if graphics == null: return
		var scene: Node = graphics.scene if graphics.get("scene") else world
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			if m.mesh and not m.has_meta(&"warm_variant") and not variant_meshes.has(m.mesh):
				var surfaces: Array = []
				var restored: Array = world.field_env.resource_sightline.opened.get(m, [])
				for i in m.mesh.get_surface_count():
					var material: Material = m.get_active_material(i)
					if i < restored.size() and m.material_override == null:
						material = restored[i] if restored[i] != null else m.mesh.surface_get_material(i)
					surfaces.append(material)
				variant_meshes[m.mesh] = surfaces
		for copy: Material in graphics.originals:
			var standard: int = graphics.originals[copy]
			if standard == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC or variants.has(copy): continue
			var low: BaseMaterial3D = copy.duplicate()
			low.texture_filter = standard
			var high: BaseMaterial3D = copy.duplicate()
			high.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			variants[copy] = [low, high] # [High/Low filter, Ultra filter]
		# High: same lights, shadows and MSAA as Ultra, so only meshes that wear a
		# filtered copy need a second draw, in the main view.
		for mesh: Mesh in variant_meshes:
			var surfaces: Array = variant_meshes[mesh]
			if surfaces.any(func(m): return variants.has(m)): variant_queue.append([mesh, surfaces])
		# Low: orthogonal directional shadows and no MSAA change every material's
		# shader, so every distinct mesh/material set is drawn once in a small
		# private world lit and sampled like Low. Nothing in it reaches the field.
		var seen := {}
		for mesh: Mesh in variant_meshes:
			var key: Array = [mesh] + variant_meshes[mesh]
			if not seen.has(key):
				seen[key] = true
				low_queue.append([mesh, variant_meshes[mesh], null])
		var omni_shadows := {}
		for g: GeometryInstance3D in scene.find_children("*", "GeometryInstance3D", true, false):
			if g.has_meta(&"warm_variant") or not g.is_visible_in_tree(): continue
			if g is MultiMeshInstance3D:
				if g.multimesh and g.multimesh.mesh and g.multimesh.instance_count > 0:
					var mm: MultiMesh = g.multimesh
					var key: Array = [mm.mesh, mm.transform_format, mm.use_colors, mm.use_custom_data, g.material_override]
					if not seen.has(key):
						seen[key] = true
						low_queue.append([_warm_instance(mm), [], g.material_override])
			elif g is SpriteBase3D or g is Label3D or g is GPUParticles3D or g is CPUParticles3D:
				# Billboards, labels and particles build their own materials from
				# these flags; one stand-in per combination is enough.
				var key: Array = [g.get_class(), g.material_override]
				for flag in ["billboard", "shaded", "transparent", "alpha_cut", "double_sided", "no_depth_test", "fixed_size", "process_material", "draw_pass_1", "mesh"]:
					key.append(g.get(flag))
				if not seen.has(key):
					seen[key] = true
					# Copied now: the original may be gone before its turn.
					var stand_in: GeometryInstance3D = g.duplicate(0)
					for child in stand_in.get_children(): child.free()
					low_queue.append([stand_in, [], null])
		for light: OmniLight3D in scene.find_children("*", "OmniLight3D", true, false):
			omni_shadows[light.shadow_enabled] = true
		variant_meshes.clear()
		if low_queue.is_empty(): return
		low_view = SubViewport.new()
		low_view.name = "LowPresetWarmView"
		low_view.size = VARIANT_VIEW_SIZE
		low_view.own_world_3d = true
		low_view.world_3d = World3D.new()
		var main_world := get_viewport().find_world_3d()
		if main_world:
			low_view.world_3d.environment = main_world.environment
			low_view.world_3d.fallback_environment = main_world.fallback_environment
		low_view.msaa_3d = Viewport.MSAA_DISABLED
		low_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var eye := Camera3D.new()
		low_view.add_child(eye)
		var sun := DirectionalLight3D.new()
		sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 22.0
		sun.rotation_degrees = Vector3(-55, 30, 0)
		var field_sun = graphics.lights[0] if graphics.get("lights") and not graphics.lights.is_empty() else null
		if field_sun:
			sun.light_color = field_sun.light_color
			sun.light_energy = field_sun.light_energy
			sun.shadow_opacity = 1.0
		low_view.add_child(sun)
		for shadowed: bool in omni_shadows:
			var lamp := OmniLight3D.new()
			lamp.shadow_enabled = shadowed
			lamp.omni_range = 6.0
			lamp.position = Vector3(.5 if shadowed else -.5, .5, -1.5)
			low_view.add_child(lamp)
		add_child(low_view)
		eye.current = true

	func _show_variants(camera: Camera3D) -> void:
		var budget := VARIANT_MESHES_PER_FRAME
		while budget > 0 and not variant_queue.is_empty():
			var job: Array = variant_queue.pop_back()
			_show(_variant_speck(job[0], job[1], null), camera, false, VARIANT_WARM_FRAMES)
			variants_shown += 1
			budget -= 1
		while budget > 0 and not low_queue.is_empty():
			var job: Array = low_queue.pop_back()
			var speck := _variant_speck(job[0], job[1], job[2])
			low_view.add_child(speck)
			# Front of the private camera; multimesh instances pulled into view.
			var shrink := .04 if speck is MultiMeshInstance3D else .5
			speck.transform = Transform3D(Basis().scaled(Vector3.ONE * shrink), Vector3(0, 0, -2))
			showing.append([speck, VARIANT_WARM_FRAMES, false])
			low_shown += 1
			budget -= 1

	func _variant_speck(source: Object, surfaces: Array, override: Material) -> GeometryInstance3D:
		var speck: GeometryInstance3D
		if source is GeometryInstance3D:
			speck = source
			if speck is GPUParticles3D: speck.emitting = true
			elif speck is CPUParticles3D: speck.emitting = true
		elif source is MultiMesh:
			speck = MultiMeshInstance3D.new()
			speck.multimesh = source
		else:
			speck = MeshInstance3D.new()
			speck.mesh = source
			for s in surfaces.size():
				if variants.has(surfaces[s]): speck.set_surface_override_material(s, variants[surfaces[s]][0])
				elif surfaces[s]: speck.set_surface_override_material(s, surfaces[s])
		if override: speck.material_override = variants[override][0] if variants.has(override) else override
		speck.set_meta(&"warm_variant", true)
		return speck

	func _exit_tree() -> void:
		# Each successful request owns a loader token. Finish those requests
		# while the renderer is alive, even when the field closes mid-warmup.
		drain_pending()
		if RenderingServer.frame_post_draw.is_connected(_count_cover_frame):
			RenderingServer.frame_post_draw.disconnect(_count_cover_frame)
		for job: Array in low_queue:
			if job[0] is Node: job[0].free()
		low_queue.clear()

	func _stop_low_view() -> void:
		for job: Array in low_queue:
			if job[0] is Node: job[0].free()
		low_queue.clear()
		if low_view:
			low_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
			low_view.queue_free()
			low_view = null

	func _show(node: Node3D, camera: Camera3D, pooled: bool, frames := WARM_FRAMES) -> void:
		add_child(node)
		if camera:
			node.global_transform = camera.global_transform * Transform3D(Basis().scaled(Vector3.ONE * WARM_SCALE), Vector3(0, 0, -camera.near * 4.0 - .05))
		showing.append([node, frames, pooled])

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
