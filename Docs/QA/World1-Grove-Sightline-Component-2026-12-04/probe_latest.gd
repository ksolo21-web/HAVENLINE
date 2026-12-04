extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
var game
var test_rows: Array[Dictionary] = []
var cases: Array[Array] = []
var failures: Array[String] = []
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	Session.prepare_headless_fields(self)
	seed(113001)
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for wolf in game.enemies.duplicate(): game.encounters._remove(wolf)
	game.encounters.rng.seed = 113001
	game.encounters.launch(false)
	for i in 18: await physics_frame
	if not game.field_ready or game.persist_blocked:
		quit(2)
		return
	game.set_physics_process(false)
	var batch = await check_batches()
	var eye: Vector3 = game.camera.global_basis.z.normalized()
	var t0 := Time.get_ticks_usec()
	for row: Dictionary in game.forest.records:
		if row.get("occupied", false): continue
		var t: Transform3D = row.transform
		var inverse := t.affine_inverse()
		var aperture := .70 * inverse.basis.get_scale().abs().x
		var bands: Array[AABB] = []
		for band: AABB in game.field_env.pine_occluders[row.variant]:
			bands.append(band.grow(aperture))
		test_rows.append({"row": row, "inverse": inverse, "bands": bands})
	var setup := Time.get_ticks_usec() - t0
	cases.append([PackedVector3Array(), eye])
	for x in range(-24,25,3):
		for z in range(-24,25,3):
			var pos := Vector3(x,0,z)
			var obs := PackedVector3Array([pos])
			if (x+z)%2 == 0: obs.append(pos + Vector3(6,0,-7))
			cases.append([obs, eye.rotated(Vector3.UP, float(x) / 30.0)])
	for row: Dictionary in test_rows.slice(0,12):
		var origin: Vector3 = row.row.transform.origin
		for d in [11.999, 12.0, 12.001]:
			cases.append([PackedVector3Array([origin + Vector3(d,0,0)]), eye])
	var mismatch := 0
	var hits := 0
	for input: Array in cases:
		for cached: Dictionary in test_rows:
			var before: bool = game.forest._proxy_in_sightline(cached.row, input[0], input[1])
			var after := candidate(cached, input[0], input[1])
			hits += int(before)
			mismatch += int(before != after)
	var baseline := []
	var changed := []
	for i in 10:
		if i % 2 == 0:
			baseline.append(measure(false))
			changed.append(measure(true))
		else:
			changed.append(measure(true))
			baseline.append(measure(false))
	print("SCAN_RECEIPT ", JSON.stringify({"batches":batch,"failures":failures,"rows":test_rows.size(),"cases":cases.size(),"checks":test_rows.size()*cases.size(),"positives":hits,"mismatches":mismatch,"cache_setup_usec":setup,"baseline_usec":baseline,"candidate_usec":changed}))
	await Session.drain_field_audio(self, game)
	quit(int(mismatch != 0 or hits == 0 or not failures.is_empty()))

func measure(fast: bool) -> int:
	var hits := 0
	var started := Time.get_ticks_usec()
	for input: Array in cases:
		for cached: Dictionary in test_rows:
			if fast:
				hits += int(candidate(cached, input[0], input[1]))
			else:
				hits += int(game.forest._proxy_in_sightline(cached.row, input[0], input[1]))
	return Time.get_ticks_usec() - started

func candidate(cached: Dictionary, observers: PackedVector3Array, eye: Vector3) -> bool:
	var at: Transform3D = cached.row.transform
	var local: Transform3D = cached.inverse
	var bands: Array[AABB] = cached.bands
	var ray := Vector3.ZERO
	var prepared := false
	for feet in observers:
		if at.origin.distance_squared_to(feet) > 144.0: continue
		if not prepared:
			ray = local.basis * (eye * 9.0)
			prepared = true
		for height: float in [.15, .95, 1.75]:
			var start := local * (feet + Vector3.UP * height)
			for band: AABB in bands:
				if band.intersects_segment(start, start + ray) != null: return true
	return false

func check(ok: bool, label: String) -> void:
	if not ok and not failures.has(label): failures.append(label)
	
func check_batches() -> Dictionary:
	var env = game.field_env
	var cells: int = env.backdrop_cells.size()
	var merged: int = env.merged_backdrops.size()
	check(cells > 0 and merged > 0 and merged < cells, "expected alternate and cell groups")
	var slots := {}
	var mappings := 0
	for cell: MultiMeshInstance3D in env.backdrop_cells:
		var mapped: MultiMeshInstance3D = cell.get_meta("merged_backdrop")
		var indices: Array = cell.get_meta("merged_slots")
		var roots: Array = cell.get_meta("tree_placements")
		var merged_roots: Array = mapped.get_meta("tree_placements")
		check(indices.size() == roots.size(), "cell slot count")
		check(cell.cast_shadow == 0 and mapped.cast_shadow == 0, "expected backdrop shadow flag")
		check(is_equal_approx(cell.lod_bias,0.6) and is_equal_approx(mapped.lod_bias,0.6), "expected backdrop LOD bias")
		for i in indices.size():
			var slot: int = indices[i]
			var id := "%s:%s" % [mapped.get_instance_id(), slot]
			check(not slots.has(id), "unique merged slot per authored mesh instance")
			slots[id] = true
			check(slot >= 0 and slot < merged_roots.size() and mapped.global_transform * merged_roots[slot] == cell.global_transform * roots[i], "equal world transforms")
			mappings += 1
	var total := 0
	for g: MultiMeshInstance3D in env.merged_backdrops: total += g.multimesh.instance_count
	check(total == mappings, "expected no extra merged slots")
	var sources: Dictionary = {}
	for row: Dictionary in game.forest.records:
		check(not sources.has(row.id), "duplicate gameplay tree registration")
		check(not row.source.has_meta("alternate_backdrop"), "alternate render batch registered as gameplay source")
		sources[row.id] = true
	var counts: Array = []
	for preset in [0,2,1,2,0]:
		game.graphics.set_preset(preset)
		await process_frame
		await process_frame
		var visible_cells: int = env.backdrop_cells.filter(func(g): return g.visible).size()
		var visible_merged: int = env.merged_backdrops.filter(func(g): return g.visible).size()
		check(visible_cells == (0 if preset == 2 else cells), "cell visibility across preset switch")
		check(visible_merged == (merged if preset == 2 else 0), "merged visibility across preset switch")
		counts.append([preset,visible_cells,visible_merged])
	return {"cell_meshes":cells,"merged_meshes":merged,"mapped_mesh_slots":mappings,"registered_sources":sources.size(),"switches":counts}
