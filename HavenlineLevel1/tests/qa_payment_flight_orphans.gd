extends "res://tests/perf_profile_level.gd"

const Lifecycle := preload("res://tests/lifecycle_test_profile.gd")
const Store := preload("res://field_save.gd")
const Carry := preload("res://field_carry.gd")
const TEST := "res://tests/qa_payment_flight_orphans.gd"
const REVIEWED_BASE := {2: 109, 4: 109, 10: 101}

func _initialize() -> void:
	Lifecycle.prepare_headless_fields(self)
	run.call_deferred()

func checks_reserve() -> bool:
	var carry := Carry.new()
	carry.add_child(carry.finished_goods)
	for _index in Carry.PICKUP_PIECES_PER_KIND:
		carry._release_flight("wood", Node3D.new())
	var overflow := Node3D.new()
	carry.add_child(overflow)
	carry._release_flight("wood", overflow)
	var first := carry._take_flight("wood")
	var passed: bool = not is_instance_valid(overflow) and first.get_parent() == carry \
		and carry.spare_flights.wood.size() == Carry.PICKUP_PIECES_PER_KIND - 1
	carry.free()
	return passed

func run() -> void:
	ordinal = int(argument("--ordinal"))
	if ordinal == 0:
		var failed := not checks_reserve()
		if failed: push_error("Carry must retire excess flight meshes as they land and reuse the usual spares")
		for level: int in REVIEWED_BASE:
			var directory := Lifecycle.make_directory()
			if directory.is_empty():
				stop("Could not create a disposable payment profile")
				return
			var code := Lifecycle.child(TEST, directory, "--ordinal=%d" % level)
			Lifecycle.remove_owned(directory)
			failed = failed or code != 0
		quit(int(failed))
		return
	var guard := Profile.new()
	if not REVIEWED_BASE.has(ordinal) or not guard.configure(OS.get_cmdline_user_args()):
		stop("Invalid payment profile or ordinal")
		return
	var path := "res://tests/fixtures/w1_l%02d_start_v18.json" % ordinal
	var payload := FileAccess.get_file_as_string(path)
	var source = JSON.parse_string(payload)
	if source is Dictionary and source.has("payload"):
		payload = source.payload
		source = JSON.parse_string(payload)
	if not source is Dictionary or source.get("version") != 18 or source.settlement.level != ordinal:
		stop("Invalid earned payment profile for L%d" % ordinal)
		return
	var encoded := {"format": 1, "payload": payload, "sha256": payload.sha256_text()}
	var save := FileAccess.open(guard._dir.path_join(Store.PRIMARY), FileAccess.WRITE)
	if save == null:
		stop("Could not stage the earned payment profile")
		return
	save.store_string(JSON.stringify(encoded))
	save.close()

	root.size = Vector2i(1080, 2520)
	seed(113000 + ordinal)
	field = Field.instantiate()
	root.add_child(field)
	if field.persist_blocked or field.inventory.settlement.level != ordinal:
		stop("The earned payment profile did not load")
		return
	field.encounters.rng.seed = 113000 + ordinal
	field.graphics.set_preset(Quality.PRESET_NAMES.find("Low" if ordinal == 2 else "High"))
	for frame in 12: await physics_frame
	settle_harvest_points()
	first_position = field.actor.global_position
	var previous_mine: float = field.resource_rock.get_meta(field.context.LAST_GATHER_HIT, -INF)
	var camera_start: Vector3 = field.camera.global_position
	var count := 0
	var at_peak := 0
	for frame in FRAMES:
		step_opening_frame(frame, previous_mine, camera_start)
		# The next physics tick observes the completed prior frame after the
		# tree's deletion queue was flushed, as the native post-draw probe does.
		await physics_frame
		# An opening request may still warm art in the headless renderer.
		# Measure the payment frame and the remaining route after it lands.
		if frame < OPENING_PAYMENT_FRAME: continue
		var sample := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		if sample > count:
			count = sample
			at_peak = frame
	var paid: bool = route.get("payment", false)
	# A reusable model is still scene-owned while parked. Audit ownership
	# independently of the historical ceiling for unrelated engine nodes.
	var art := preload("res://field_art.gd")
	var parked := 0
	var owned := true
	for bucket in art.pool.values():
		for item in bucket:
			parked += 1
			owned = owned and is_instance_valid(item) and item.is_inside_tree() and not item.is_visible_in_tree()
	var passed: bool = paid and count <= REVIEWED_BASE[ordinal] and owned and parked > 0
	print("PAYMENT_FLIGHT_ORPHANS ", JSON.stringify({"level": ordinal, "orphan_nodes": count,
		"parked": parked, "limit": REVIEWED_BASE[ordinal], "frame": at_peak, "payment": paid, "passed": passed}))
	field.set_physics_process(false)
	await Lifecycle.drain_field_audio(self, field)
	field.free()
	quit(int(not passed or not art.pool.is_empty()))
