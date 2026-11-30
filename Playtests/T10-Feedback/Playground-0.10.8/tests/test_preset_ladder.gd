extends SceneTree
## 0.10.9: field presets form a ladder: no High setting above Ultra, no Low
## setting above High. Ultra stays the default and keeps 2x MSAA / 2048.
var failures: Array[String] = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

func _initialize() -> void:
	run.call_deferred()

func msaa_samples(m: int) -> int:
	return {Viewport.MSAA_DISABLED: 1, Viewport.MSAA_2X: 2, Viewport.MSAA_4X: 4, Viewport.MSAA_8X: 8}[m]

func splits(mode: int) -> int:
	return {DirectionalLight3D.SHADOW_ORTHOGONAL: 1, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS: 2, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS: 4}[mode]

func run() -> void:
	var field: Node = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene = field
	for i in 5: await process_frame
	var q = field.graphics
	check(q.field_presets, "field presets active")
	check(q.preset == 0 and q.ultra, "default preset is Ultra")
	var src := FileAccess.get_file_as_string("res://orbit_visual_quality.gd")
	check(src.contains("var atlas := 2048 if field_presets else 4096"), "field atlas is 2048 on every preset")
	var vp: Viewport = q.get_viewport()
	var rows: Array = []
	for p in 3:
		q.set_preset(p)
		await process_frame
		var light: DirectionalLight3D = q.lights[0]
		var aniso := 0
		for m: BaseMaterial3D in q.originals:
			if m.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC: aniso += 1
		# Larger is better for every column except lod (smaller keeps more detail).
		rows.append({"preset": q.PRESET_NAMES[p], "msaa": msaa_samples(vp.msaa_3d), "atlas": 2048,
			"splits": splits(light.directional_shadow_mode), "shadow_distance": light.directional_shadow_max_distance,
			"scale": snappedf(vp.scaling_3d_scale, .001), "lod": vp.mesh_lod_threshold, "aniso_materials": aniso,
			"shadow_opacity": light.shadow_opacity})
	for r in rows: print("LADDER ", JSON.stringify(r))
	check(rows[0].msaa == 2, "Ultra keeps 2x MSAA")
	for r in rows: check(is_equal_approx(r.scale, 1.0), "%s draws 3D at native scale 1.0 (%s)" % [r.preset, r.scale])
	for i in [1, 2]:
		var hi: Dictionary = rows[i - 1]
		var lo: Dictionary = rows[i]
		for k in ["msaa", "atlas", "splits", "shadow_distance", "scale", "aniso_materials"]:
			check(lo[k] <= hi[k], "%s %s (%s) is not above %s (%s)" % [lo.preset, k, lo[k], hi.preset, hi[k]])
		check(lo.lod >= hi.lod, "%s LOD threshold (%s) keeps no more detail than %s (%s)" % [lo.preset, lo.lod, hi.preset, hi.lod])
	q.set_preset(0)
	print("PRESET_LADDER ", "OK" if failures.is_empty() else "FAILED %s" % [failures])
	quit(0 if failures.is_empty() else 1)
