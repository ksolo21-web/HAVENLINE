extends SceneTree
## 0.10.9: boot warm-up also draws the High/Low (standard-filter) material
## variants, without new material copies and without touching the presets.
const FieldArt = preload("res://field_art.gd")
const ANISO := BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
var failures: Array[String] = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var field: Node = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene = field
	var w = root.find_child("BootWarmup", true, false)
	check(w != null, "boot warm-up installed")
	if w == null: return finish()
	var deadline := Time.get_ticks_msec() + 60000
	var frames := 0
	while not w.finished and Time.get_ticks_msec() < deadline:
		await process_frame
		frames += 1
	check(w.finished, "warm-up finished in %d frames" % frames)
	var g = field.graphics
	check(g.preset == 0, "still boots on the Ultra preset")
	var standard := 0
	var covered := 0
	var ultra_filtered := 0
	for copy: BaseMaterial3D in g.originals:
		if copy.texture_filter == ANISO: ultra_filtered += 1
		if g.originals[copy] == ANISO: continue
		standard += 1
		var pair = FieldArt.Warmup.variants.get(copy)
		if pair and pair[0].texture_filter == g.originals[copy] and pair[1].texture_filter == ANISO: covered += 1
	check(standard > 0 and covered == standard, "every High/Low filter variant was prepared (%d of %d copies)" % [covered, standard])
	check(ultra_filtered == g.originals.size(), "Ultra copies keep anisotropic filtering (%d of %d)" % [ultra_filtered, g.originals.size()])
	check(w.variants_shown > 0, "variant specks were drawn (%d meshes)" % w.variants_shown)
	var leftovers := field.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.has_meta(&"warm_variant") and not m.is_queued_for_deletion())
	check(leftovers.is_empty(), "no variant speck left in the scene")
	var variant_set := {}
	for pair in FieldArt.Warmup.variants.values():
		variant_set[pair[0]] = true
		variant_set[pair[1]] = true
	check(not g.material_copies.keys().any(func(m): return variant_set.has(m)) and not g.originals.keys().any(func(m): return variant_set.has(m)), "warm variants were not re-copied by the quality pass")
	check(root.find_child("LowPresetWarmView", true, false) == null, "the MSAA-off warm view is gone after boot")
	print("BENCH_WARMUP_VARIANTS frames=%d copies=%d variants=%d shown=%d" % [frames, g.material_copies.size(), FieldArt.Warmup.variants.size(), w.variants_shown])
	finish()

func finish() -> void:
	print("WARMUP_VARIANTS ", "OK" if failures.is_empty() else "FAILED %s" % [failures])
	quit(0 if failures.is_empty() else 1)
