extends SceneTree
## 0.10.8: boot warm-up streams every listed scene, primes the drop pool, finishes.
const Warmup = preload("res://field_art.gd").Warmup
const FieldArt = preload("res://field_art.gd")
var failures: Array[String] = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var paths := Warmup.warm_paths()
	check(paths.size() >= 10, "warm list has %d scenes/meshes" % paths.size())
	var w := Warmup.new()
	root.add_child(w)
	w.install(null)
	var frames := 0
	var worst := 0
	# Threaded loads run on wall-clock time; --fixed-fps 60 headless frames can
	# outrun them, so bound the wait by time (30 s), not by frame count.
	var deadline := Time.get_ticks_msec() + 30000
	while not w.finished and Time.get_ticks_msec() < deadline:
		var t := Time.get_ticks_usec()
		await process_frame
		worst = maxi(worst, Time.get_ticks_usec() - t)
		frames += 1
	check(w.finished, "warm-up finished in %d frames" % frames)
	check(FieldArt.pool_made >= FieldArt.PATHS.size(), "drop pool primed (%d models)" % FieldArt.pool_made)
	check(w.get_child_count() == 0 or w.get_children().all(func(n): return n.is_queued_for_deletion()), "no warm-up instance left in the scene")
	print("BENCH_WARMUP frames=%d items=%d worst_frame_us=%d (headless; shader compile not exercised without a GPU)" % [frames, w.warmed.size(), worst])
	FieldArt.drain_pool()
	print("WARMUP ", "OK" if failures.is_empty() else "FAILED %s" % [failures])
	quit(0 if failures.is_empty() else 1)
