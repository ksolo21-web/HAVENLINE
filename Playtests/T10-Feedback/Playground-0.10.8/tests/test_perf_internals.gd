extends SceneTree
## 0.10.8 / Warden issue 1: blade sweep gating and render internals.
const Quality = preload("res://orbit_visual_quality.gd")
var failures: Array[String] = []

class FakeWorld extends Node:
	var trees: Array = []
	var rocks: Array = []
	var enemies: Array = []
	var persist_blocked := false
	var simulation_time := 0.0
	var survivor = null

class CountingTruck extends "res://field_snow_truck.gd":
	var contacts := {"tree": 0, "rock": 0, "enemy": 0}
	func _blade_contact(node, _now: float, _a = Vector3.INF, _b = Basis.IDENTITY, _c = Vector3.INF, _d = Basis.IDENTITY) -> void:
		contacts[String(node.get_meta(&"kind"))] += 1

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

func tagged(kind: String) -> Node3D:
	var n := Node3D.new()
	n.set_meta(&"kind", kind)
	return n

func _initialize() -> void:
	var w := FakeWorld.new()
	root.add_child(w)
	for i in 40: w.trees.append(tagged("tree"))
	for i in 12: w.rocks.append(tagged("rock"))
	for i in 3: w.enemies.append(tagged("enemy"))
	var t := CountingTruck.new()
	t.world = w
	t.mounted = true
	# 60 frames parked: throttled to every BLADE_IDLE_SWEEP_SECONDS.
	for f in 60: t._sweep_blades(false)
	var parked_sweeps: int = t.blade_sweeps
	check(parked_sweeps >= 9 and parked_sweeps <= 11, "parked truck sweeps about every 0.1 s, not every frame (%d sweeps in 60 frames)" % parked_sweeps)
	check(t.contacts.enemy == parked_sweeps * 3 and t.contacts.rock == parked_sweeps * 12, "parked sweeps still check every enemy and rock")
	t.blade_sweeps = 0
	t._blade_have_from = false
	t._blade_sweep_clock = 0.0
	t._unswept_distance = 0.0
	t._sweep_blades(true)
	# A few throttled moving frames, then idle: official test_truck calls
	# drive(0) after a moving sweep and needs that first idle frame to cut.
	for f in 5: t._sweep_blades(true)
	t.blade_sweeps = 0
	t._sweep_blades(false)
	check(t.blade_sweeps == 1, "the first idle frame after driving sweeps immediately (official test_truck idle-rock check)")
	# Official test_truck then calls bare _sweep_blades() after a drive-out;
	# that must still cut, even if the last moving sweep just reset the clock.
	for f in 2: t._sweep_blades(true)
	t.blade_sweeps = 0
	t._sweep_blades()
	check(t.blade_sweeps == 1, "a bare _sweep_blades() call after a moving stretch still sweeps (official central-blade checks)")
	# Driving: first frame, then about every 0.05 s (not every frame).
	t.contacts = {"tree": 0, "rock": 0, "enemy": 0}
	t.blade_sweeps = 0
	for f in 30: t._sweep_blades(true)
	check(t.blade_sweeps >= 9 and t.blade_sweeps <= 11, "moving truck sweeps about every 0.05 s (%d/30 frames)" % t.blade_sweeps)
	check(t.contacts.tree == t.blade_sweeps * 40 and t.contacts.rock == t.blade_sweeps * 12 and t.contacts.enemy == t.blade_sweeps * 3, "moving sweeps still check trees, rocks and enemies")
	check(t._blade_segment_reaches(Vector3.ZERO, Vector3(0, 0, -1), Vector3(0, 0, -.5), .1), "swept segment catches a target between poses")
	check(not t._blade_segment_reaches(Vector3.ZERO, Vector3(0, 0, -1), Vector3(3, 0, 0), .1), "swept segment ignores a far target")
	t.mounted = false
	t.blade_sweeps = 0
	t._sweep_blades(true)
	check(t.blade_sweeps == 0, "no sweep while dismounted")
	var src := FileAccess.get_file_as_string("res://field_snow_truck.gd")
	check(src.contains("_sweep_blades(requested or absf(drive_speed) > .001, dt)"), "drive loop passes the moving flag")
	# Render internals: names/default/look constants unchanged.
	check(Quality.PRESET_NAMES == ["Ultra", "High", "Low"], "preset names unchanged")
	var q := Quality.new()
	check(q.preset == Quality.Preset.ULTRA and q.ultra, "default preset stays Ultra")
	check(Quality.FIELD_SHADOW_MODE == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS and is_equal_approx(Quality.FIELD_SHADOW_SPLIT_1, .5), "field Ultra/High use 2 slices at the old visible boundary")
	var qsrc := FileAccess.get_file_as_string("res://orbit_visual_quality.gd")
	check(qsrc.contains("viewport.msaa_3d = [ultra_sampling, high_sampling, Viewport.MSAA_DISABLED][preset]"), "field Ultra MSAA is 2x; High and Low sampling unchanged")
	check(qsrc.contains("var atlas := 2048 if field_presets else 4096"), "field Ultra, High and Low use a 2048 shadow atlas (High/Low never above Ultra)")
	# 0.10.10 (Alfred): field distances stay 36/30/22; the orbit trial's High drops 64 -> 30 to keep the ladder.
	check(qsrc.contains("const SHADOW_MAX_DISTANCE := [36., 30., 22.]") and qsrc.contains("light.directional_shadow_max_distance = SHADOW_MAX_DISTANCE[preset]"), "field shadow distances unchanged (36/30/22); orbit High no longer 64")
	# T68/T69 (Kaleb 30 Nov 2026): every preset draws 3D at native resolution.
	check(qsrc.contains("viewport.scaling_3d_scale = scale_for(preset, window.size)") and not qsrc.contains("* (.75 if preset == Preset.LOW"), "3D scale is native for every preset")
	q.free()
	t.free()
	print("PERF_INTERNALS ", JSON.stringify({"failures": failures, "passed": failures.is_empty()}))
	quit(0 if failures.is_empty() else 1)
