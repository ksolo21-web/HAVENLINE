extends SceneTree
## Warden issue 7 (0.10.8) regression: machine/conveyor models stay resident after
## boot warm-up, and a purchase's network rebuild runs on a later frame
## (coalesced), never on the purchase frame itself.
const Warmup = preload("res://field_art.gd").Warmup
const FieldArt = preload("res://field_art.gd")
const Conveyors = preload("res://field_conveyors.gd")
const Fittings = preload("res://field_conveyor_fittings.gd")
var failures: Array[String] = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

class FakeLayout:
	signal layout_changed
class FakeCounter:
	var active := false
class FakeInventory:
	var build_order: Array = []
class FakeWorld:
	var field_ready := true
	var camp_layout := FakeLayout.new()
	var counter := FakeCounter.new()
	var inventory := FakeInventory.new()
	func clear_installed_floor(_a) -> void: pass
class FakeNetwork:
	var aisles = null
	var rebuilds: Array = []
	var frame := 0
	func rebuild(_live) -> Dictionary:
		rebuilds.append(frame)
		return {}
	func local_transfer(_lane) -> PackedVector3Array: return PackedVector3Array()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# --- left-handed bake must tolerate a missing index array (issue: fittings:95) ---
	var unindexed := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.FORWARD])
	unindexed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var flipped: ArrayMesh = Fittings._left_handed(unindexed)
	check(flipped.get_surface_count() == 1 and flipped.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() == 3, "_left_handed builds an index array when the source had none")

	# --- deferral -------------------------------------------------------

	var c := Conveyors.new()
	var world := FakeWorld.new()
	var net := FakeNetwork.new()
	c.world = world
	c.network = net
	var frame := [100]
	c.frame_clock = func(): return frame[0]
	c.purchase_count = 0
	world.inventory.build_order = ["a"]
	c.refresh_paths()
	check(net.rebuilds.is_empty(), "no rebuild on the purchase frame")
	frame[0] = 101; net.frame = 101
	c.refresh_paths()
	check(net.rebuilds == [101], "rebuild runs on the next frame (%s)" % [net.rebuilds])
	c.refresh_paths()
	check(net.rebuilds.size() == 1, "no repeat rebuild once current")
	# Two purchases on consecutive frames coalesce into one rebuild, capped at 2 frames.
	world.inventory.build_order = ["a", "b"]
	frame[0] = 200; net.frame = 200
	c.refresh_paths()
	world.inventory.build_order = ["a", "b", "c"]
	frame[0] = 201; net.frame = 201
	c.refresh_paths()
	check(net.rebuilds.size() == 1, "a second purchase on the next frame keeps coalescing")
	frame[0] = 202; net.frame = 202
	c.refresh_paths()
	check(net.rebuilds.size() == 2 and net.rebuilds[1] == 202, "coalesced rebuild runs within %d frames of the first purchase" % Conveyors.MAX_REBUILD_DEFER_FRAMES)
	# Restore path (field not ready yet) rebuilds immediately.
	world.field_ready = false
	world.inventory.build_order = ["a", "b", "c", "d"]
	frame[0] = 300; net.frame = 300
	c.refresh_paths()
	check(net.rebuilds.size() == 3 and net.rebuilds[2] == 300, "save restore rebuilds immediately")
	# 0.10.10: a relocation (layout_changed) is not a purchase and rebuilds on the same call.
	world.field_ready = true
	frame[0] = 400; net.frame = 400
	world.camp_layout.layout_changed.emit()
	c.refresh_paths()
	check(net.rebuilds.size() == 4 and net.rebuilds[3] == 400, "a relocation rebuilds on the same call, not deferred (%s)" % [net.rebuilds])
	world.inventory.build_order = ["a", "b", "c", "d", "e"]
	frame[0] = 500; net.frame = 500
	c.refresh_paths()
	check(net.rebuilds.size() == 4, "a purchase after a relocation still defers off its frame")
	# --- resident machine models ---------------------------------------
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var w := Warmup.new()
	root.add_child(w)
	w.install(null)
	# --fixed-fps runs frames faster than the threaded loads finish: bound
	# the wait by wall-clock time (as test_warmup does), not a frame count.
	var deadline := Time.get_ticks_msec() + 30000
	while not w.finished and Time.get_ticks_msec() < deadline:
		await process_frame
	var machine_paths: Array = Warmup.resident.keys().filter(func(p): return String(p).begins_with("res://assets/paid_workshops"))
	check(not machine_paths.is_empty(), "machine models resident after warm-up (%d resident)" % Warmup.resident.size())
	var worst := 0
	for path in Warmup.resident.keys():
		var t := Time.get_ticks_usec()
		var res := load(path)
		worst = maxi(worst, Time.get_ticks_usec() - t)
		if res != Warmup.resident[path]: worst = 1 << 30
	print("BENCH_MACHINE_LOAD resident=%d worst_load_after_warm_us=%d" % [Warmup.resident.size(), worst])
	check(worst < 2000, "purchase-time load of any resident model is a cache hit (< 2 ms, worst %d us)" % worst)
	FieldArt.drain_pool()
	Warmup.resident.clear()
	print("MACHINE_SPAWN ", "OK" if failures.is_empty() else "FAILED %s" % [failures])
	quit(0 if failures.is_empty() else 1)
