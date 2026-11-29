extends "res://tests/qa_t11_combined_objective_lifecycle.gd"
## Headless timings in microseconds. Rehearsal, not a device/render benchmark.
const Camera = preload("res://tests/t11_verified_baked_anchor_camera.gd")
const EPS := .00001
var use_bake := OS.get_cmdline_user_args().has("--t11-baked-opt")
var use_cue_projection := OS.get_cmdline_user_args().has("--t11-baked-cue")
var pixel_witnesses := {}
var perf_camera
var timings: Dictionary[String, Array] = {}
var states := {}
var fallback := {}

func install_cue() -> void:
	super()
	combined.detach()
	combined.local_panels = Callable()
	combined = Camera.new()
	combined.optimized = use_bake
	combined.card = cue
	combined.local_panels = visible_hud_rects
	combined.probe_card_size = status_card_size()
	combined.attach(field, authored, VIEWING_SPOT)
	var started := Time.get_ticks_usec()
	combined._mesh_projection(field.camera.global_basis)
	timings.first_projection = [Time.get_ticks_usec() - started]
	verify("candidate admitted only by exact imported hash; control has no admission", combined.admission_ok == use_bake)
	combined.sync_cue = reflow_cue
	field.field_camera = combined
	perf_camera = combined

func close_rect(a: Rect2, b: Rect2) -> bool:
	return a.position.distance_to(b.position) <= EPS and a.end.distance_to(b.end) <= EPS

func mesh_screen(mesh: MeshInstance3D) -> Rect2:
	if not use_cue_projection or not is_instance_valid(perf_camera) or mesh != perf_camera.target or mesh.mesh == null:
		return super(mesh)
	if perf_camera.projection.registered_mesh_id != mesh.mesh.get_instance_id():
		return super(mesh)
	var camera: Camera3D = field.camera
	if camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		return super(mesh)
	var basis := camera.global_basis
	var pixel_at_zero := camera.unproject_position(Vector3.ZERO)
	var unit_x := camera.unproject_position(basis.x) - pixel_at_zero
	var unit_y := camera.unproject_position(-basis.y) - pixel_at_zero
	# The mapper must still be orthographic + axis-aligned after viewport and
	# lens changes. The native unproject oracle is the safe QA fallback.
	if unit_x.x <= 0. or unit_y.y <= 0. or absf(unit_x.y) > .001 or absf(unit_y.x) > .001:
		return super(mesh)
	var units := Vector2(unit_x.x,unit_y.y)
	var box: Rect2 = perf_camera._mesh_projection(basis)
	return Rect2(pixel_at_zero + box.position * units,box.size * units)

func traced_layout(label: String) -> void:
	var hud = field.opening_hud
	var mesh := mesh_screen(authored)
	if use_cue_projection:
		var independent := super.mesh_screen(authored)
		var miss := maxf(mesh.position.distance_to(independent.position),mesh.end.distance_to(independent.end))
		pixel_witnesses[label] = miss
		verify("fixed-camera pixel rectangle matches native unproject at " + label,miss <= .025)
	var actor: Vector2 = field.camera.unproject_position(field.actor.global_position)
	states[label] = {"window":[root.size.x,root.size.y], "zoom":field.get_zoom_ratio(), "effective":combined.effective_ratio,
		"compact":hud.objective_compact, "framed":combined.framed, "clear":geometry_clear(), "cue":str(cue.get_global_rect()),
		"mesh":[mesh.position.x,mesh.position.y,mesh.size.x,mesh.size.y], "actor":[actor.x,actor.y], "native_objective":str(hud.objective_screen_bounds())}

func verify_cue(label: String) -> bool:
	var good := super(label)
	if label in ["compact", "expanded", "Escape", "re-entered", "final"] and is_instance_valid(perf_camera):
		traced_layout(label)
	return good

func camera_tick() -> void:
	field.follow_camera(1. / 60.)

func expand_window(label: String, size: Vector2i, lens: float) -> void:
	root.size = size
	await process_frame
	var actor: Vector3 = field.actor.global_position
	field.actor.global_position = actor + Vector3(combined.EXIT_RANGE + .22,0.,0.)
	camera_tick()
	field.actor.global_position = actor
	field.trial_camera.set_ratio(field.camera, lens)
	for _i in 50:
		camera_tick()
	traced_layout(label)

func measure_projection(basis: Basis) -> void:
	var pose: Transform3D = authored.global_transform
	var first_rect: Rect2 = combined._mesh_projection(basis)
	for mode: String in ["fixed_cold", "alternate_cold","steady_cache","steady_combined_update"]:
		var samples: Array[int] = []
		var n := 36 if mode.ends_with("_cold") else 256
		for i in n:
			if mode.ends_with("_cold"):
				authored.global_position = pose.origin + Vector3(.0025 * (i + 1), 0., .0017 * (i + 1))
			var before := Time.get_ticks_usec()
			if mode == "steady_combined_update":
				camera_tick()
			else:
				var used := basis.rotated(Vector3.UP,.11) if mode == "alternate_cold" else basis
				combined._mesh_projection(used)
			samples.append(Time.get_ticks_usec()-before)
		timings[mode] = samples
		authored.global_transform = pose
		combined._mesh_projection(basis)
	verify("benchmark restores original authored rectangle", close_rect(combined._mesh_projection(basis),first_rect))

func distribution(samples: Array) -> Dictionary:
	var a := samples.duplicate()
	a.sort()
	return {"n":a.size(),"min":a[0],"p50":a[ceili(.50 * a.size())-1],"p95":a[ceili(.95 * a.size())-1],"max":a[-1],"samples":samples}

func independent_rectangle(mesh: Mesh, pose: Transform3D, basis: Basis) -> Rect2:
	if mesh == null:
		return Rect2()
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for surface in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for p in vertices:
			var q := CampCamera.screen_offset(pose * p,basis)
			lo=lo.min(q)
			hi=hi.max(q)
	return Rect2(lo, hi-lo)

func negative_paths(basis: Basis) -> void:
	if not use_bake: return
	var pose: Transform3D = authored.global_transform
	var source: Mesh = authored.mesh
	var probe := Camera.new()
	var unknown := BoxMesh.new()
	verify("unknown primitive cannot be admitted", not probe.admit_mesh(unknown))
	var twin := ArrayMesh.new()
	for s in source.get_surface_count():
		var arrays: Array = source.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if s == 0:
			v[0] += Vector3(.31,.25,-.9)
		arrays[Mesh.ARRAY_VERTEX] = v
		twin.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	verify("same-count altered mesh cannot be admitted", not probe.admit_mesh(twin))
	authored.mesh = twin
	var prior_full: int = combined.projection.full_scan_builds
	var unknown_rectangle: Rect2 = combined._mesh_projection(basis)
	verify("unknown same-position resource uses exact full fallback", close_rect(unknown_rectangle, independent_rectangle(twin,pose,basis)) and combined.projection.full_scan_builds == prior_full + 1)
	authored.mesh = unknown
	combined._mesh_projection(basis)
	var prior_box: int = combined.projection.full_scan_builds
	unknown.size = Vector3(2.9,1.5,.71)
	verify("same-resource mutation invalidates fallback cache", close_rect(combined._mesh_projection(basis),independent_rectangle(unknown,pose,basis)) and combined.projection.full_scan_builds == prior_box+1)
	authored.mesh = null
	verify("absent mesh cannot consume stale rectangle", combined._mesh_projection(basis) == Rect2())
	authored.mesh = source
	verify("exact permitted resource resumes and matches transform oracle", close_rect(combined._mesh_projection(basis),independent_rectangle(source,pose,basis)))
	var alt := basis.rotated(Vector3.UP,.115)
	verify("noncanonical camera basis matches full exact oracle", close_rect(combined._mesh_projection(alt),independent_rectangle(source,pose,alt)))
	source.emit_changed()
	var old_full: int = combined.projection.full_scan_builds
	verify("mutation signal discards pinned supports", close_rect(combined._mesh_projection(basis),independent_rectangle(source,pose,basis)) and combined.projection.full_scan_builds == old_full+1)
	verify("exact resource explicitly re-admits after mutation signal",combined.admit_mesh(source))
	fallback = {"full_scan_builds":combined.projection.full_scan_builds, "baked_builds":combined.projection.baked_builds, "hull_builds":combined.projection.hull_builds,"visited_vertices":combined.projection.visited_vertices}

func capture(label: String) -> void:
	await super(label)
	if label != "starter-complete":
		return
	var compact: Dictionary = states.compact
	var escape: Dictionary = states.Escape
	verify("anchored Escape restores exact initial card position", escape.cue == compact.cue)
	field.set_physics_process(false)
	var original_size := root.size
	var original_zoom: float = field.get_zoom_ratio()
	await expand_window("inner_1x",Vector2i(2184,1968),1.0)
	await expand_window("cover_1x",Vector2i(1080,2520),1.0)
	await expand_window("cover_2x",Vector2i(1080,2520),2.0)
	await expand_window("inner_2x",original_size,original_zoom)
	var basis: Basis = field.camera.global_basis
	measure_projection(basis)
	negative_paths(basis)
	var stats := {}
	for k: String in timings:
		stats[k] = distribution(timings[k])
	print("T11_BAKED_ANCHOR_PERF " + JSON.stringify({"mode":"baked-cue" if use_cue_projection else ("baked" if use_bake else "full"), "admission_us":combined.admission_us, "headless":DisplayServer.get_name()=="headless","timings_us":stats,"layouts":states,"fallback":fallback,"native_unprojection_error_px":pixel_witnesses,"scope":"QA-only headless CPU compute; not on-device frame time, rendering or all-world collision proof"}))
	field.set_physics_process(true)
