extends "res://tests/perf_profile_level.gd"
const Observations = preload("res://tests/cold_trace.gd")

func draw_interval() -> Dictionary:
	var before := Observations.snapshot()
	await RenderingServer.frame_post_draw
	var after := Observations.snapshot()
	return {"ms": (after.us - before.us) / 1000.0, "static_bytes":after.static,
		"video_bytes":after.video}

func run() -> void:
	var guard := Profile.new()
	if not guard.configure(OS.get_cmdline_user_args()) or DisplayServer.get_name() == "headless":
		stop("Cold probe requires a private native viewport")
		return
	var start := Time.get_ticks_usec()
	ordinal = 9
	seed(113009)
	field = Field.instantiate()
	root.add_child(field)
	field.encounters.rng.seed = 113009
	field.graphics.set_preset(Quality.PRESET_NAMES.find("Ultra"))
	var first := await draw_interval()
	for i in 11: await RenderingServer.frame_post_draw
	var boot_ms := (Time.get_ticks_usec() - start) / 1000.0
	Observations.phase = "first_gameplay"
	var gameplay := await draw_interval()
	# First visible warning from the L09 pressure scheduler. The legacy quiet
	# clock jump never reaches the surge: advance() only consumes one 0.25 s
	# tick. Step until the 20 s surge warning is actually up (spec §2).
	var raids = field.encounters.raids
	stage(field.gates[0].global_position + Vector3(0,0,35))
	if not raids.has_method("drive_profile_warning") or not raids.drive_profile_warning():
		stop("Missing first raid warning")
		return
	var message: String = raids.sites.raid_label
	if not message.begins_with("Raid ·"):
		stop("Missing first raid warning")
		return
	await RenderingServer.frame_post_draw
	var flips := []
	for size in [Vector2i(1080,2520), Vector2i(1968,2184)]:
		Observations.phase = "fold" if flips.is_empty() else "unfold"
		var before := Time.get_ticks_usec()
		root.size = size
		for i in 3: await RenderingServer.frame_post_draw
		flips.append({"window":str(root.size),"three_draw_ms":(Time.get_ticks_usec()-before)/1000.,
			"static_bytes":OS.get_static_memory_usage(),"video_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)})
	var receipt := {"boot_12_draw_ms":boot_ms,"first_draw":first,"first_gameplay":gameplay,
		"first_raid_text":message,"flips":flips,"events":Observations.events}
	print("COLD_PROBE ", JSON.stringify(receipt))
	field.set_physics_process(false)
	await preload("res://tests/lifecycle_test_profile.gd").drain_field_audio(self,field)
	field.get_window().close_requested.emit()
