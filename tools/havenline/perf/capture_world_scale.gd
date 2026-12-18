extends SceneTree
## Invoke with a guarded profile and a software-GL display. The same scene
## driver captures the PR base and the candidate at the native camera size.

const Session = preload("res://tests/lifecycle_test_profile.gd")
const Profile = preload("res://opening_save.gd")
const WorkshopProfile = preload("res://tests/qa_workshop_profile.gd")
const Quality = preload("res://orbit_visual_quality.gd")
const SUBJECT_LAYER := 1 << 15
const CAMP_WORK_RING_M := 8.0
const SLIDE_STEP_M := 0.1
const SLIDE_STEPS := 10
# The focus in b21dad0b's opening receipt. Keep the shipping camera basis,
# zoom and aspect while registering the old and new disposable captures.
const OPENING_FOCUS := Vector3(-0.689, 0.0, 5.059)
const CAMPAIGN := [
	"center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat",
	"expansion_2", "orbit_upgrade", "camp_cooker", "saw_bench",
]

var game
var directory := ""
var candidate := false
var failures: Array[String] = []
var evidence := {}


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error(label)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var reference_path := ""
	var approved_path := ""
	for arg in args:
		if arg.begins_with("--capture-dir="): directory = arg.trim_prefix("--capture-dir=")
		if arg.begins_with("--reference-cutaways="): reference_path = arg.trim_prefix("--reference-cutaways=")
		if arg.begins_with("--approved-cutaways="): approved_path = arg.trim_prefix("--approved-cutaways=")
	candidate = "--scale-candidate" in args
	if not Profile.new().configure(args):
		push_error("A guarded disposable profile is required")
		quit(2)
		return
	if "--trunk-diagnostics-only" in args and not directory.is_empty():
		await run_trunk_probe()
		return
	if "--belt-diagnostics-only" in args and not directory.is_empty():
		await run_belt_probe(args)
		return
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		push_error("A capture directory and a display are required")
		quit(2)
		return

	seed(113001)
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	if "--combat-cutaway-only" in args:
		game.set_physics_process(false)
		await combat_sightline_probe()
		write_evidence("combat-cutaway.json")
		await Session.drain_field_audio(self, game)
		quit(int(not failures.is_empty()))
		return
	# Reproduce the profiler encounter on both revisions. Older reference
	# builds also used this pack when reserving grove positions.
	for wolf in game.enemies.duplicate(): game.encounters._remove(wolf)
	game.encounters.rng.seed = 113001
	game.encounters.launch(false)
	for i in 18: await physics_frame
	check(game.field_ready and not game.persist_blocked, "field booted in the disposable profile")
	if not failures.is_empty():
		quit(1)
		return
	game.set_physics_process(false)
	register_capture_camera()
	check(is_equal_approx(game.camera.size, 13.0), "registered camera starts at size 13.0")
	frame_opening_focus()
	evidence["renderer"] = RenderingServer.get_video_adapter_name()
	evidence["camera_size"] = game.camera.size
	evidence["opening_camera"] = str(game.camera.global_transform)
	evidence["opening_poses"] = poses()
	evidence["forest_placements"] = forest_placements()
	if "--pine-presets" in args:
		await capture_pine_presets()
		await Session.drain_field_audio(self, game)
		quit(int(not failures.is_empty()))
		return
	await save_image("opening")
	evidence["opening_draw_calls"] = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	if "--measure-overdraw" in args:
		evidence["opening_pine_overdraw"] = await pine_overdraw()
		evidence["opening_pine_after_depth"] = await pine_overdraw(true)
	if "--opening-only" in args:
		write_evidence("scene-measurements.json")
		await Session.drain_field_audio(self, game)
		quit(int(not failures.is_empty()))
		return
	pay(CAMPAIGN[0])
	game.set_physics_process(true)
	for frame in 60:
		await physics_frame
		if game.camp_active: break
	game.set_physics_process(false)
	for id: String in CAMPAIGN.slice(1):
		pay(id)
	game.flush_saves()
	# Let the ordinary fences and hearth complete their reveal animations.
	for i in 72: await process_frame
	check(game.camp_active and game.field_env.perimeter_stage > 0 and game.field_env.palisades.visible and game.depot.house.tier > 0, "native purchases revealed the camp and storehouse")
	register_capture_camera()
	frame_opening_focus()
	evidence["revealed_poses"] = poses()
	await save_image("revealed-camp")
	game.set_zoom_ratio(2.0)
	check(is_equal_approx(game.camera.size, 6.5), "native twofold pinch uses size 6.5")
	await save_image("revealed-camp-pinch")
	game.set_zoom_ratio(1.0)
	# Measure the occupied camp with the gate in the state a walker uses.
	var visitors: Array[Vector4] = []
	for gate in game.gates:
		if gate.active:
			for tick in 90:
				gate.advance_automatic(1.0 / 60.0, gate.to_global(Vector3(0, 0, -1.5)), .7, Vector3.INF, visitors)
	for tick in 4: await physics_frame
	evidence["walker_clearance"] = walk_clearance()
	if candidate and "camp_fence" in game.field_env:
		for goal: String in ["storehouse", "gate-south", "kitchen feed", "saw feed", "stone feed", "gate-west-civilian"]:
			check(evidence.walker_clearance.goals[goal].passes, "the 1.40 m storehouse walk reaches " + goal)
	if "--scale-candidate" in args or "--compare-cutaway" in args:
		var reference := {}
		if not reference_path.is_empty():
			var prior: Variant = JSON.parse_string(FileAccess.get_file_as_string(reference_path))
			if prior is Dictionary and prior.get("occlusion") is Dictionary:
				reference = prior.occlusion
			else:
				check(false, "load previous native cutaway cases")
		# registered_feet holds each close-range pine case's previous world-space
		# sample (the previous capture's feet, overlaid in order by the approved
		# reference). The starter trunk is paired there. For any other registered
		# case it is only the last resort in sightline_probes(), which samples
		# the worker behind the tree's current position.
		var registered_feet := {}
		var controls: Array = []
		for label: String in reference:
			if label.begins_with("pine-") and reference[label].get("nearby", false):
				var point: Variant = str_to_var("Vector3" + String(reference[label].feet))
				check(point is Vector3, "load the registered sample for " + label)
				if point is Vector3: registered_feet[label] = point
		if not approved_path.is_empty():
			var approval: Variant = JSON.parse_string(FileAccess.get_file_as_string(approved_path))
			if approval is Dictionary and approval.get("changes") is Array:
				for ruling in approval.registered_rulings:
					controls.append_array(ruling.get("paired_pine_controls", []))
				for row: Dictionary in approval.changes:
					var path: Array = row.path
					if path.size() == 3 and path[0] == "occlusion" and String(path[1]).begins_with("pine-") and path[2] == "feet":
						var point: Variant = str_to_var("Vector3" + String(row.approved))
						if point is Vector3: registered_feet[String(path[1])] = point
			check(registered_feet.get("pine-starter-wood", Vector3.INF).is_finite(), "load the approved starter-pine sample")
		await sightline_probes(reference, registered_feet, retired_cases(approved_path), controls)
	write_evidence("scene-measurements.json")

	await Session.drain_field_audio(self, game)
	quit(int(not failures.is_empty()))


func run_belt_probe(args: PackedStringArray) -> void:
	if not WorkshopProfile.install_earned_start(args, 10):
		push_error("Could not open the earned Level 10 layout with both belts")
		quit(2)
		return
	Session.prepare_headless_fields(self)
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for frame in 8: await physics_frame
	check(game.field_ready and not game.persist_blocked, "earned L10 camp loaded")
	check(game.inventory.complete("meal_conveyor") and game.inventory.complete("supply_conveyors"),
		"both conveyor purchases are present in the earned L10 save")
	evidence = belt_clearance()
	write_evidence("belt-measurements.json")
	await Session.drain_field_audio(self, game)
	quit(int(not failures.is_empty()))


func run_trunk_probe() -> void:
	Session.prepare_headless_fields(self)
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for frame in 8: await physics_frame
	game.set_physics_process(false)
	check(game.field_ready and not game.persist_blocked, "opened the fresh field for trunk measurements")
	for row: Dictionary in game.forest.records:
		if not is_instance_valid(row.live) and not row.get("occupied", false):
			game.forest._open_pine(row)
	var radii := {}
	var spans := {}
	for tree in game.trees:
		if not game.surfaces.has(tree): continue
		var pair: Array = game.surfaces[tree]
		var radius := 0.0
		var planar := PackedVector2Array()
		for local: Vector3 in pair[1].get_faces():
			var offset: Vector3 = (pair[0] as Node3D).to_global(local) - (tree as Node3D).global_position
			var at := Vector2(offset.x, offset.z)
			planar.append(at)
			radius = maxf(radius, at.length())
		var id: String = tree.get_meta("field_source_id", "")
		if not id.is_empty() and radius > 0.0:
			radii[id] = radius
			var hull := Geometry2D.convex_hull(planar)
			var diameter_sq := 0.0
			for i in hull.size():
				for j in range(i + 1, hull.size()):
					diameter_sq = maxf(diameter_sq, hull[i].distance_squared_to(hull[j]))
			spans[id] = sqrt(diameter_sq)
	check(radii.size() >= 200, "measured indexed trunk triangles for the forest and starter trees")
	evidence["contact_radius_m"] = radii
	evidence["contact_diameter_m"] = spans
	write_evidence("trunk-measurements.json")
	await Session.drain_field_audio(self, game)
	quit(int(not failures.is_empty()))


func write_evidence(file_name: String) -> void:
	var output := FileAccess.open(directory.path_join(file_name), FileAccess.WRITE)
	if output:
		evidence["failures"] = failures
		output.store_string(JSON.stringify(evidence, "  ") + "\n")
		output.close()
	else:
		check(false, "write scene measurement evidence")


func pay(id: String) -> void:
	var due: Dictionary = game.inventory.remaining(id)
	for kind: String in due:
		for index in int(due[kind]):
			game.inventory.collect("capture-%s-%s-%d" % [id, kind, index], kind)
		check(game.inventory.payment(id, kind, false, int(due[kind])), "paid " + id + " " + kind)
	game._finish_purchase(id)


func poses() -> Dictionary:
	var points := {}
	for id in game.offer_floors:
		var at: Transform3D = game.offer_floors[id].global_transform
		points[id] = [str(at.origin), str(at.basis)]
	for id in game.carry.receivers:
		var at: Transform3D = game.carry.receivers[id].global_transform
		points["receiver:" + id] = [str(at.origin), str(at.basis)]
	return {"poses": points, "walls": game.layout.walls_xz.duplicate(true),
		"court": game.layout.camp_rect_xz.duplicate(), "gates": game.layout.gates.duplicate(true)}


func forest_placements() -> Array[String]:
	var placements: Array[String] = []
	for row: Dictionary in game.forest.records:
		var at: Transform3D = row.transform
		var height: float = game.field_env.pine_shapes[row.variant].y * at.basis.get_scale().y
		placements.append("%s %s variant %d %.3f m" % [row.id, str(at.origin), row.variant, height])
	placements.sort()
	return placements


func save_image(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(not image.is_empty() and image.save_png(directory.path_join(label + ".png")) == OK,
		"capture native viewport for " + label)


func capture_pine_presets() -> void:
	var presets := {}
	for index in Quality.PRESET_NAMES.size():
		var preset: String = Quality.PRESET_NAMES[index]
		game.graphics.set_preset(index)
		frame_opening_focus()
		await save_image("pine-" + preset.to_lower())
		var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var raw := await pine_overdraw()
		var shaded := await pine_overdraw(true)
		presets[preset] = {"geometric": raw, "shaded": shaded, "draw_calls": draws}
	var size := root.get_texture().get_image().get_size()
	evidence = {"size": [size.x, size.y], "presets": presets}
	write_evidence("pine-measurements.json")


func register_capture_camera() -> void:
	# Compare the same exposure across revisions even when the gameplay
	# camera follows the authored camp extent.
	if "play_span" in game.trial_camera:
		game.trial_camera.play_span = 13.0
	game.set_zoom_ratio(1.0)


func frame_opening_focus() -> void:
	game.camera.global_position = OPENING_FOCUS + game.camera_follow_offset
	if game.forest.has_method("update_render_window"):
		game.forest.update_render_window(game.camera)


func pine_overdraw(with_depth_pass := false) -> Dictionary:
	# Report geometric depth complexity and, separately, the fragments
	# that survive the shipping pine depth pass. The latter is an upper
	# bound on lit pine fragments before ordinary opaque scene depth tests.
	var size := root.get_texture().get_image().get_size()
	var count_view := SubViewport.new()
	count_view.size = size
	count_view.mesh_lod_threshold = root.mesh_lod_threshold
	count_view.own_world_3d = true
	count_view.use_hdr_2d = true
	count_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(count_view)
	var view := Camera3D.new()
	count_view.add_child(view)
	match_camera(view, game.camera)
	view.environment = Environment.new()
	view.environment.background_mode = Environment.BG_COLOR
	view.environment.background_color = Color.BLACK
	view.make_current()

	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, cull_back, fog_disabled;
void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 1.0;
}
"""
	if with_depth_pass:
		shader.code = shader.code.replace("depth_test_disabled", "depth_draw_never")
	var counter := ShaderMaterial.new()
	counter.shader = shader
	# Calibrate additive alpha in the floating-point framebuffer.
	var card := MeshInstance3D.new()
	card.mesh = QuadMesh.new()
	card.material_override = counter
	count_view.add_child(card)
	card.global_basis = view.global_basis
	card.global_position = view.global_position - view.global_basis.z * 2.0
	count_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var pixel := size / 2
	var one_layer := count_view.get_texture().get_image()
	var background := one_layer.get_pixel(0, 0).a
	var one := one_layer.get_pixelv(pixel).a - background
	var second := card.duplicate() as MeshInstance3D
	count_view.add_child(second)
	count_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var two := count_view.get_texture().get_image().get_pixelv(pixel).a - background
	check(one == 1.0 and two == 2.0, "calibrate additive pine fragment count")
	if with_depth_pass:
		var occluder := card.duplicate() as MeshInstance3D
		var opaque := StandardMaterial3D.new()
		opaque.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		opaque.albedo_color = Color.BLACK
		opaque.render_priority = -110
		occluder.material_override = opaque
		count_view.add_child(occluder)
		occluder.global_position += view.global_basis.z * .25
		count_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var hidden := count_view.get_texture().get_image().get_pixelv(pixel).a - background
		check(hidden == 0.0, "calibrate opaque depth rejection before counting pine fragments")
		occluder.hide()
	card.hide()
	second.hide()

	var instances := {}
	for row: Dictionary in game.forest.records:
		if is_instance_valid(row.live): instances[row.live] = true
		if is_instance_valid(row.source): instances[row.source] = true
	for tree in game.trees:
		if is_instance_valid(tree): instances[tree] = true
	# Earlier Low uses an alternate batch that isn't attached to a forest
	# record. Include every visible authored batch in either audit mode.
	for grove in game.get_node("PeripheralSnowForest").get_children():
		if grove is MultiMeshInstance3D: instances[grove] = true
	var depth_batches := 0
	for node: Node3D in instances:
		if not node.is_visible_in_tree(): continue
		if node is MultiMeshInstance3D:
			if with_depth_pass and node.has_meta("pine_depth_pass"):
				var source: MultiMeshInstance3D = node.get_meta("pine_depth_pass")
				if source.is_visible_in_tree():
					var depth := MultiMeshInstance3D.new()
					depth.multimesh = source.multimesh
					depth.lod_bias = source.lod_bias
					depth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					count_view.add_child(depth)
					depth.global_transform = source.global_transform
					depth_batches += 1
			add_pine_counter(count_view, node, counter)
		else:
			for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
				if part.is_visible_in_tree() and part.mesh and part.name != "HarvestTrunkQuery":
					add_pine_counter(count_view, part, counter)
	count_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := count_view.get_texture().get_image()
	var covered := 0
	var passes := 0
	var saturated := 0
	var peak := 0
	for y in size.y:
		for x in size.x:
			var value := roundi(image.get_pixel(x, y).a - background)
			if value == 0: continue
			covered += 1
			passes += value
			peak = maxi(peak, value)
			if value >= 2048: saturated += 1
	count_view.queue_free()
	check(covered > 0 and saturated == 0, "measured unsaturated pine depth complexity")
	var stage := "after the forest depth pass" if with_depth_pass else "before depth rejection"
	return {"metric": "front-facing pine fragments " + stage, "depth_batches": depth_batches,
		"resolution": [size.x, size.y], "covered_px": covered,
		"mean_fragments_per_screen_px": float(passes) / (size.x * size.y),
		"mean_fragments_per_covered_px": float(passes) / maxi(covered, 1),
		"max_fragments_per_px": peak, "saturated_px": saturated}


func add_pine_counter(view: SubViewport, node: GeometryInstance3D, counter: ShaderMaterial) -> void:
	var copy: GeometryInstance3D
	if node is MultiMeshInstance3D:
		copy = MultiMeshInstance3D.new()
		copy.multimesh = node.multimesh
	else:
		copy = MeshInstance3D.new()
		copy.mesh = node.mesh
	copy.material_override = counter
	copy.lod_bias = node.lod_bias
	copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.add_child(copy)
	copy.global_transform = node.global_transform


## Close-range cases retired by a recorded ruling in the approved reference
## ("retired_cutaway_cases"). A retired case is not probed and not reported.
func retired_cases(approved_path: String) -> Array:
	var retired := []
	if approved_path.is_empty(): return retired
	var approval: Variant = JSON.parse_string(FileAccess.get_file_as_string(approved_path))
	if approval is Dictionary and approval.get("retired_cutaway_cases") is Array:
		for row: Dictionary in approval.retired_cutaway_cases:
			if row.get("label") is String: retired.append(String(row.label))
	return retired


func match_camera(view: Camera3D, camera: Camera3D) -> void:
	view.global_transform = camera.global_transform
	view.projection = camera.projection
	view.size = camera.size
	view.near = camera.near
	view.far = camera.far
	view.h_offset = camera.h_offset
	view.v_offset = camera.v_offset
	view.keep_aspect = camera.keep_aspect


func sightline_probes(reference: Dictionary, registered_feet: Dictionary, retired := [], controls := []) -> void:
	var reports := {}
	var worker: Node3D = game.survivor.actor
	var camera: Camera3D = game.camera
	var eye := camera.global_basis.z.normalized()
	var behind := -Vector3(eye.x, 0.0, eye.z).normalized()
	var left := worker.global_position
	var worksite: Node3D = game.survivor.tree
	game.field_env.set_process(false)
	reports["left-rescue-pad"] = await measure_worker("left-rescue-pad", worker)
	game.inventory.settlement.rescued = true
	game.survivor.phase = "chopping"
	worker.pose("chop", .40, true)
	check(game.survivor.active_worksite() == worksite and is_instance_valid(worksite),
		"the left survivor has a live tree and a chopping pose")
	reports["left-working"] = await measure_worker("left-working", worker)

	# Keep the exact left screenshot with the HUD. The moving survey isolates
	# physical occlusion by hiding the temporary tutorial and purchase UI.
	var overlay: CanvasLayer = game.opening_hud.get_parent()
	overlay.hide()
	var probes := {}
	for row: Dictionary in game.forest.records:
		if row.get("occupied", false) or not game.is_source_available(row.id): continue
		var at: Vector3 = row.transform.origin
		var label := "pine-" + String(row.id).replace("@", "-").replace(",", "-")
		if retired.has(label): continue
		if registered_feet.has(label) or camera.is_position_in_frustum(at + behind + Vector3.UP * 0.95):
			probes[label] = [at, row]
	for tree: Node3D in game.trees:
		if not is_instance_valid(tree) or not tree.is_visible_in_tree() or tree.phase != "rooted": continue
		if not game.forest.records.any(func(row: Dictionary) -> bool: return row.live == tree):
			var tree_label := "pine-" + str(tree.get_meta("field_source_id", tree.name)).replace("@", "-").replace(",", "-")
			if retired.has(tree_label): continue
			probes[tree_label] = [tree.global_position, {}]
	# The first chunk now contains only the distant north-west wall.
	# Survey every physical panel once, excluding duplicate shadow batches.
	var panel := 0
	var chunks: Array = [game.field_env.palisades]
	if "palisade_chunks" in game.field_env: chunks = game.field_env.palisade_chunks
	for fence: MultiMeshInstance3D in chunks:
		for i in fence.multimesh.instance_count:
			var at := fence.global_transform * fence.multimesh.get_instance_transform(i).origin
			probes["palisade-%02d" % panel] = [at, {}]
			panel += 1
	# The longer walls can change panel indices. Revisit the prior places
	# as well as surveying the panels at their actual new positions.
	for label: String in reference:
		if not label.begins_with("palisade-") or not reference[label]["nearby"]: continue
		var site: Array = reference[label]["site_xz"]
		probes["reference-" + label] = [Vector3(site[0], 0.0, site[1]), {}]
	for i in game.gates.size():
		var gate: Node3D = game.gates[i]
		gate.angle = 0.0
		gate._update_hinges()
		probes["gate-%02d" % i] = [gate.to_global(Vector3(.55, 0, 0)), {}]

	var yard: Rect2 = game.camp_layout.bounds()
	evidence["nearby_pine_limit_from_yard_m"] = CAMP_WORK_RING_M
	for label: String in probes:
		var at: Vector3 = probes[label][0]
		var feet := Vector3(at.x, 0, at.z) + behind
		var sample := "behind-trunk"
		if label == "pine-starter-wood" and registered_feet.has(label):
			# The starter trunk tracks the crown clearance from the fixed trail.
			# Register its paired silhouette at the approved world-space sample.
			feet = registered_feet[label]
			sample = "registered-previous-feet"
		elif registered_feet.has(label) and not camera.is_position_in_frustum(feet + Vector3.UP * .95):
			# An approved move (the 3.0 m gate gap moves the south rows with
			# wood-a) can carry a registered tree toward the frame edge. Keep the
			# worker directly behind the trunk on the same sightline and slide
			# it away from the camera in 0.1 m steps until the sample is on
			# screen. The camera stays fixed: no pan, zoom or reframing.
			for step in range(1, SLIDE_STEPS + 1):
				var slid := Vector3(at.x, 0, at.z) + behind * (1.0 + SLIDE_STEP_M * step)
				if camera.is_position_in_frustum(slid + Vector3.UP * .95):
					feet = slid
					sample = "slid-behind-trunk"
					break
		# Do not pan or zoom to make an otherwise offscreen test pass.
		if not camera.is_position_in_frustum(feet + Vector3.UP * .95): continue
		worker.global_position = feet
		worker.look_at(Vector3(at.x, 0, at.z))
		worker.pose("chop", .40, true)
		game.forest.advance(.25)
		var row: Dictionary = probes[label][1]
		game.survivor.tree = row.get("live", worksite)
		if not is_instance_valid(game.survivor.tree): game.survivor.tree = worksite
		var root_xz := Vector2(at.x, at.z)
		var nearby := label.begins_with("reference-") or registered_feet.has(label) \
			or root_xz.distance_to(root_xz.clamp(yard.position, yard.end)) <= CAMP_WORK_RING_M
		reports[label] = await measure_worker(label, worker, nearby)
		reports[label]["site_xz"] = [at.x, at.z]
		reports[label]["sample"] = sample
	# Preserve the original close-up challenge even for sites the new
	# footprint cleared or moved out of view. Rebuild the original occluder
	# for this shot only. No camera changes or proxy-only empty-ground passes.
	for label: String in controls:
		if reports.has(label): continue
		var site: Array = reference[label].site_xz
		var tree := preload("res://resource_tree.gd").new()
		var trunk_scale: float = tree.TREE_SCALE
		var source: PackedScene = game.CONIFERS[0]
		var height := tree.height_at(hash("pine@%d,%d" % [roundi(site[0]*1000), roundi(site[1]*1000)]))
		if label.begins_with("pine-grove-"):
			var found := false
			for row: Dictionary in game.forest.records:
				if "pine-" + String(row.id).replace("@","-").replace(",","-") != label: continue
				var xf: Transform3D = row.transform
				trunk_scale = row.trunk_scale
				source = game.field_env.pine_scenes[row.variant]
				height = game.field_env.pine_shapes[row.variant].y * xf.basis.get_scale().y
				tree.rotation.y = xf.basis.orthonormalized().get_euler().y
				found = true
				break
			check(found, "registered grove source " + label)
		tree.position = Vector3(site[0], 0, site[1])
		game.add_child(tree)
		tree.build(source, true, height, false)
		# Register the transient control with the shipping cutaway pass only.
		# The disposable shot must never enter the persistent harvest ledger.
		game._configure_stem(tree)
		tree.set_meta("field_source_id", label)
		tree.set_meta("resource_kind", "wood")
		game.surfaces[tree] = tree.orbit_trunk_surface(trunk_scale)
		game.field_env.tint_canopy(tree)
		game.survivor.tree = tree
		worker.global_position = registered_feet[label]
		worker.look_at(tree.global_position)
		worker.pose("chop", .40, true)
		reports[label] = await measure_worker(label, worker, true)
		reports[label]["sample"] = "registered-pine-control"
		reports[label]["site_xz"] = site
		game.survivor.tree = worksite
		game.surfaces.erase(tree)
		tree.free()
	worker.global_position = left
	overlay.show()
	for label: String in retired: reports.erase(label)
	evidence["occlusion"] = reports
	evidence["retired_cutaway_cases"] = retired
	if candidate:
		for prefix in ["pine-", "palisade-"]:
			check(reports.keys().any(func(label: String) -> bool:
				return (label.begins_with(prefix) and reports[label]["nearby"]
					and reports[label]["without_cutaway_fraction"] < .92)),
				"normal frame includes an obstructing " + prefix.trim_suffix("-"))


func rendered_frame() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func combat_sightline_probe() -> void:
	game.field_env.set_process(false)
	game.carry.set_physics_process(false)
	while not game.get_node("BootWarmup").finished: await process_frame
	game.opening_hud.get_parent().hide()
	for ordinary in game.enemies.duplicate(): game.encounters._remove(ordinary)
	var row: Dictionary = {}
	for record: Dictionary in game.forest.records:
		if record.id == "grove@-6430,20270":
			row = record
			break
	check(not row.is_empty(), "The registered combat pine is present")
	if row.is_empty(): return
	for player: AnimationPlayer in game.hero_model.find_children("*", "AnimationPlayer", true, false):
		player.pause()
	for blend: AnimationTree in game.hero_model.find_children("*", "AnimationTree", true, false):
		blend.active = false
	var camera: Camera3D = game.camera
	var center: Vector3 = row.transform.origin
	var base_eye: Vector3 = game.camera_follow_offset.normalized()
	var reports := {}
	for angle: float in [0.0, -.38, .38]:
		var eye := base_eye.rotated(Vector3.UP, angle)
		var right := Vector3(eye.z, 0.0, -eye.x).normalized()
		var behind := center - eye.slide(Vector3.UP).normalized() * 1.9
		for enemy_type: String in ["wolf", "alpha_wolf"]:
			var alpha := enemy_type == "alpha_wolf"
			var hostile_feet := behind - right * (1.12 if alpha else .65)
			var player_feet := behind + right * (1.05 if alpha else .95)
			game.actor.global_position = player_feet
			var facing := hostile_feet - player_feet
			game.actor.rotation.y = atan2(facing.x, facing.z)
			var enemy = game.encounters._add(hostile_feet, alpha, 9000, hostile_feet, false, enemy_type)
			enemy.rotation.y = atan2(-facing.x, -facing.z)
			enemy.animator.seek(.21, true)
			enemy.animator.pause()
			var focus := (player_feet + hostile_feet) * .5 + Vector3.UP * .65
			camera.global_position = focus + eye * game.camera_follow_offset.length()
			camera.look_at(focus)
			game.forest.advance(.25)
			game.forest.update_render_window(camera)
			for tick in 15: game.field_env.resource_sightline.update(game)
			var label := "%s-angle-%.2f" % [enemy_type, angle]
			check(is_instance_valid(row.live) and not row.proxy_visible, label + " promotes the obstructing pine")
			var player := await measure_worker(label + "-player", game.hero_model, false, false)
			var hostile := await measure_worker(label + "-hostile", enemy.visual, false, false)
			for result: Dictionary in [player, hostile]:
				check(result.without_cutaway_fraction <= .10, label + " needs a cutaway")
				check(result.visible_fraction >= .75, label + " reveals at least 75% of both actors")
			reports[label] = {"player": player, "hostile": hostile}
			game.encounters._remove(enemy)
			await process_frame
	evidence["combat_cutaway"] = reports


func measure_worker(label: String, worker: Node3D, nearby := true, save_images := true) -> Dictionary:
	var geometry: Array[MeshInstance3D] = []
	var originals := []
	for part: MeshInstance3D in worker.find_children("*", "MeshInstance3D", true, false):
		if part.is_visible_in_tree():
			geometry.append(part)
			originals.append([part.layers, part.cast_shadow])
	game.field_env.resource_sightline.update(game)
	var camera: Camera3D = game.camera
	var normal := await rendered_frame()
	var draw_calls := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	set_worker_rgb(geometry, originals, false)
	var absent := await rendered_frame()
	set_worker_rgb(geometry, originals, true)
	RenderingServer.global_shader_parameter_set("field_player_eye", Vector3.ZERO)
	var covered := await rendered_frame()
	set_worker_rgb(geometry, originals, false)
	var covered_absent := await rendered_frame()
	set_worker_rgb(geometry, originals, true)
	RenderingServer.global_shader_parameter_set("field_player_eye", camera.global_basis.z.normalized())

	# Render a registered alpha silhouette with the original mesh, pose and
	# materials. Only the full-scene RGB frames contribute to visible area.
	var mask := SubViewport.new()
	mask.size = normal.get_size()
	mask.world_3d = root.world_3d
	mask.transparent_bg = true
	mask.msaa_3d = root.msaa_3d
	mask.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(mask)
	var view := Camera3D.new()
	mask.add_child(view)
	match_camera(view, camera)
	view.cull_mask = SUBJECT_LAYER
	view.make_current()
	for part in geometry: part.layers |= SUBJECT_LAYER
	await RenderingServer.frame_post_draw
	var silhouette := mask.get_texture().get_image()
	for i in geometry.size(): geometry[i].layers = originals[i][0]
	mask.queue_free()
	check(silhouette.get_size() == normal.get_size(), label + " registers with the normal framebuffer")

	var crop := silhouette.get_used_rect()
	var full := 0
	var visible := 0
	var obstructed := 0
	for y in range(crop.position.y, crop.end.y):
		for x in range(crop.position.x, crop.end.x):
			if silhouette.get_pixel(x, y).a < .5: continue
			full += 1
			if pixel_changed(normal.get_pixel(x, y), absent.get_pixel(x, y)): visible += 1
			if pixel_changed(covered.get_pixel(x, y), covered_absent.get_pixel(x, y)): obstructed += 1
	var fraction := float(visible) / maxi(full, 1)
	check(full >= 200, label + " has a measurable native silhouette")
	if candidate and nearby: check(fraction >= .50, label + " retains at least half the normal rendered silhouette")
	if save_images and full > 0:
		crop = crop.grow(36).intersection(Rect2i(Vector2i.ZERO, normal.get_size()))
		check(normal.get_region(crop).save_png(directory.path_join(label + ".png")) == OK, "save " + label)
		check(covered.get_region(crop).save_png(directory.path_join(label + "-no-cutaway.png")) == OK,
			"save occlusion control for " + label)
	return {"nearby": nearby, "pose": game.survivor.phase, "feet": str(worker.global_position), "camera": str(camera.global_transform),
		"draw_calls": draw_calls, "silhouette_px": full, "visible_px": visible, "visible_fraction": fraction,
		"without_cutaway_fraction": float(obstructed) / maxi(full, 1)}


func set_worker_rgb(parts: Array[MeshInstance3D], originals: Array, visible: bool) -> void:
	for i in parts.size():
		var part := parts[i]
		var cast: int = originals[i][1]
		if cast == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			part.visible = visible
		else:
			part.cast_shadow = cast if visible else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func pixel_changed(a: Color, b: Color) -> bool:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))) >= 4.0 / 255.0


func capsule_query(diameter: float) -> PhysicsShapeQueryParameters3D:
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule: CapsuleShape3D = game.actor_collider.shape.duplicate()
	capsule.radius = diameter * .5
	query.shape = capsule
	query.collision_mask = game.actor.collision_mask
	var excluded: Array[RID] = [game.actor.get_rid()]
	for wolf in game.enemies:
		if is_instance_valid(wolf.body): excluded.append(wolf.body.get_rid())
	query.exclude = excluded
	return query


func capsule_sweep(query: PhysicsShapeQueryParameters3D, start: Vector3, end: Vector3) -> bool:
	var physics: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var offset: Vector3 = game.actor_collider.position
	query.transform = Transform3D(Basis.IDENTITY, end + offset)
	if not physics.intersect_shape(query, 1).is_empty(): return false
	query.transform.origin = start + offset
	if not physics.intersect_shape(query, 1).is_empty(): return false
	query.motion = end - start
	return physics.cast_motion(query)[0] >= 1.0


func walk_clearance() -> Dictionary:
	var fence_bounds: Array = game.layout.camp_rect_xz
	var bounds := Rect2(Vector2(fence_bounds[0], fence_bounds[1]),
		Vector2(fence_bounds[2] - fence_bounds[0], fence_bounds[3] - fence_bounds[1]))
	var goals := {
		"saw feed": game.processors.apron_position("wood"),
		"stone feed": game.processors.apron_position("stone"),
		"kitchen feed": game.lakeshore.apron_position(),
		"roast pickup": game.lakeshore.output_apron_position(),
		"counter": game.counter.service_point.global_position,
		"storehouse": game.depot.apron.global_position,
	}
	# Before the east wing opens, the stone handoff is in the storehouse aisle.
	var stone_shelf := Vector3.ZERO
	var uses_stone_bay: bool = "camp_fence" in game.field_env and not game.inventory.is_machine_owned("stone")
	if uses_stone_bay:
		stone_shelf = game.settlement_loop.exchange.pickup_position("stone")
		var aisle: Vector3 = game.depot.house.to_local(stone_shelf)
		aisle.x *= 0.5  # Stand between the stone shelf face and the aisle center.
		goals["stone feed"] = game.depot.house.to_global(aisle)
	var inward := {"gate-south": Vector3.FORWARD, "gate-west-civilian": Vector3.RIGHT, "gate-east": Vector3.LEFT}
	for gate in game.gates:
		if gate.active:
			goals[gate.gate_id] = gate.global_position + inward[gate.gate_id] * 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.70
	capsule.height = 1.90
	query.shape = capsule
	query.collision_mask = game.actor.collision_mask
	var excluded: Array[RID] = [game.actor.get_rid()]
	for wolf in game.enemies:
		if is_instance_valid(wolf.body): excluded.append(wolf.body.get_rid())
	query.exclude = excluded
	var physics: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var free := {}
	const STEP := .26
	for x in range(1, ceili(bounds.size.x / STEP)):
		for z in range(1, ceili(bounds.size.y / STEP)):
			var station := bounds.position + Vector2(x, z) * STEP
			var floor_point := Vector3(station.x, 0, station.y)
			if not game.field_env.is_inside_camp(floor_point): continue
			query.transform = Transform3D(Basis.IDENTITY, floor_point + Vector3.UP * 1.01)
			if physics.intersect_shape(query, 1).is_empty(): free[Vector2i(x, z)] = floor_point
	var seed := Vector2i(((Vector2(1.72, 1.80) - bounds.position) / STEP).round())
	if "camp_fence" in game.field_env:
		var south_entry: Vector3 = goals["gate-south"]
		var closest := INF
		for cell: Vector2i in free:
			var distance: float = south_entry.distance_to(free[cell])
			if distance < closest:
				closest = distance
				seed = cell
	var reachable: Array[Vector2i] = []
	var seen := {}
	if free.has(seed):
		reachable.append(seed)
		seen[seed] = true
	var cursor := 0
	while cursor < reachable.size():
		var at := reachable[cursor]
		cursor += 1
		for direction in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = at + direction
			if free.has(next) and not seen.has(next):
				seen[next] = true
				reachable.append(next)
	var result := {}
	for name in goals:
		var nearest := INF
		for cell in reachable:
			var point: Vector3 = free[cell]
			if name == "stone feed" and uses_stone_bay:
				if not game.depot.at_loading_area(point) or not game.depot.house.on_walkable_aisle(point, capsule.radius):
					continue
				if point.distance_to(stone_shelf) >= game.Reach.NEAR: continue
			nearest = minf(nearest, point.distance_to(goals[name]))
		result[name] = {"passes": nearest <= .32, "approach_error_m": snappedf(nearest, .001) if is_finite(nearest) else null}
	return {"diameter_m": 1.40, "grid_pitch_m": STEP, "goals": result}


func belt_clearance() -> Dictionary:
	var network = game.settlement_loop.conveyors.network
	var ready: bool = network and network.aisles and network.aisles.ready
	check(ready, "both conveyor purchases created physical aisle geometry")
	if not ready:
		return {"required_m": 0.96, "minimum_parallel_belt_fence_gap_m": null, "passes": false}
	check(network.routes.size() == 8, "all eight typed belt routes exist")
	var route_points := {}
	for lane in network.routes:
		var points: PackedVector3Array = network.routes[lane]
		route_points[lane] = Array(points).map(func(at: Vector3) -> Array: return [at.x, at.y, at.z])
	var aisles = network.aisles
	var closest := INF
	var narrowest := {}
	var samples := 0
	var by_fence := {}
	var guide_gap := INF
	var guide_segments := 0
	for guide in network.counter_feed.guide_paths(): guide_segments += guide.size() - 1
	var first_guide: int = aisles.rail_segments.size() - guide_segments
	var center: Vector2 = aisles.boundary.get_center()
	for index in aisles.rail_segments.size():
		var segment: Array = aisles.rail_segments[index]
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		var half_width: float = segment[2]
		var axis := 0 if absf(a.x - b.x) > absf(a.y - b.y) else 1
		var other := 1 - axis
		if absf(a[other] - b[other]) > absf(a[axis] - b[axis]) * .1: continue
		for panel: Rect2 in aisles.fence_panels:
			if panel.size[axis] <= panel.size[other]: continue
			var overlap := minf(maxf(a[axis], b[axis]), panel.end[axis]) - maxf(minf(a[axis], b[axis]), panel.position[axis])
			if overlap <= .05: continue
			samples += 1
			var edge := (a[other] + b[other]) * .5
			var gap := absf(edge - clampf(edge, panel.position[other], panel.end[other])) - half_width
			var name: String
			if axis == 0:
				name = "north" if panel.get_center().y < center.y else "south"
			else:
				name = "west" if panel.get_center().x < center.x else "east"
			by_fence[name] = minf(by_fence.get(name, INF), gap)
			if index >= first_guide: guide_gap = minf(guide_gap, gap)
			if gap < closest:
				closest = gap
				narrowest = {"rail_span_xz": [str(a), str(b)], "fence_panel_xz": str(panel)}
	check(is_finite(closest), "measured a parallel belt-to-fence gap in the established camp")
	var query := capsule_query(1.40)
	# Feed the drill from the public court, on the +Z side of its footprint.
	var drill_approach := PackedVector3Array([
		Vector3(1.72, 0, 1.80), Vector3(-5.25, 0, 1.80), Vector3(-5.25, 0, 1.25), Vector3(-8.40, 0, 1.25)])
	var drill_passes := true
	if "camp_fence" in game.field_env:
		var feed: Vector3 = game.processors.apron_position("stone")
		var court := Vector3(1.72, 0, 1.80)
		var east_aisle := feed + Vector3.RIGHT * 4.0
		drill_approach = PackedVector3Array([court, Vector3(east_aisle.x, 0, court.z), east_aisle, feed])
		drill_passes = game.processors.at_station(feed) == "stone"
	for i in range(1, drill_approach.size()):
		var from := drill_approach[i - 1]
		var to := drill_approach[i]
		drill_passes = drill_passes and capsule_sweep(query, from, to) \
			and aisles.line_clear(Vector2(from.x, from.z), Vector2(to.x, to.z), .70)
	check(drill_passes, "1.40 m drill route on the +Z side")
	return {"required_m": .96, "rail_segments": aisles.rail_segments.size(), "route_points": route_points,
		"minimum_parallel_belt_fence_gap_m": snappedf(closest, .001) if is_finite(closest) else null,
		"minimum_gap_by_fence_m": by_fence,
		"minimum_counter_guide_gap_m": snappedf(guide_gap, .001) if is_finite(guide_gap) else null,
		"parallel_samples": samples, "narrowest": narrowest,
		"drill_plus_z": {"diameter_m": 1.40, "waypoints": str(drill_approach), "passes": drill_passes},
		"passes": is_finite(closest) and closest >= .96 and drill_passes}
