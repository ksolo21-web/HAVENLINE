extends SceneTree
## 0.10.8 regression: resource drops and transfer pieces reuse pooled models.
const FieldArt = preload("res://field_art.gd")
var failures: Array[String] = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

func _initialize() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var kinds := ["wood", "stone", "meat"]
	var first: Array[Node3D] = []
	for kind in kinds:
		for i in 12:
			var n := FieldArt.take(kind, FieldArt.GROUND_WIDTHS[kind])
			holder.add_child(n)
			n.position = Vector3(i, 2, 0)
			n.rotation.y = 1.0
			first.append(n)
	var made := FieldArt.pool_made
	check(made == 36, "36 first drops instantiate 36 models (got %d)" % made)
	for n in first: FieldArt.give(n)
	check(first.all(func(n): return n.get_parent() == null and not n.visible), "returned models leave the scene and hide")
	var second: Array[Node3D] = []
	for kind in kinds:
		for i in 12:
			var n := FieldArt.take(kind, FieldArt.GROUND_WIDTHS[kind])
			holder.add_child(n)
			second.append(n)
	check(FieldArt.pool_made == made, "next 36 drops instantiate nothing new")
	check(second.all(func(n): return n.visible and n.transform == Transform3D.IDENTITY), "reused models reset transform and visibility")
	check(first.all(func(n): return second.has(n)), "same model instances were reused")
	var stray := FieldArt.make("wood")
	FieldArt.give(stray)
	check(stray.is_queued_for_deletion(), "non-pooled models are freed, not pooled")
	# Box benchmark: 10 waves of 48 stone drops (spawn + despawn), instantiate vs pool.
	for n in second: FieldArt.give(n)
	var t0 := Time.get_ticks_usec()
	for wave in 10:
		var fresh: Array[Node3D] = []
		for i in 48:
			var n := FieldArt.make("stone", FieldArt.GROUND_WIDTHS.stone)
			holder.add_child(n)
			fresh.append(n)
		for n in fresh: n.free()
	var make_us := Time.get_ticks_usec() - t0
	t0 = Time.get_ticks_usec()
	for wave in 10:
		var warm: Array[Node3D] = []
		for i in 48:
			var n := FieldArt.take("stone", FieldArt.GROUND_WIDTHS.stone)
			holder.add_child(n)
			warm.append(n)
		for n in warm: FieldArt.give(n)
	var pool_us := Time.get_ticks_usec() - t0
	print("BENCH_DROPS_480_US instantiate+free=%d pooled=%d (headless CPU only; GPU upload not measured)" % [make_us, pool_us])
	FieldArt.drain_pool()
	holder.free()
	print("ART_POOL ", "OK" if failures.is_empty() else "FAILED %s" % [failures])
	quit(0 if failures.is_empty() else 1)
