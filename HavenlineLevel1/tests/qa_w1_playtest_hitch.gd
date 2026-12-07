extends "res://tests/perf_profile_level.gd"
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Fixtures = preload("res://tests/qa_workshop_profile.gd")
const OFFER_CHAIN := ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker","saw_bench","orbit_upgrade"]
var results := {}
var trace_errors: Array[String] = []

func _initialize() -> void:
	if "--playtest-window" in OS.get_cmdline_user_args():
		if not Profile.new().configure(OS.get_cmdline_user_args()):
			quit(2)
			return
		run.call_deferred()
	elif not Session.isolated(self,"res://tests/qa_w1_playtest_hitch.gd"):
		run.call_deferred()

func flip(id: String) -> void:
	if id == "mixed-gather":
		var bank = field.add_resource_source("trace-bank","stone",Vector2(33,30))
		field.add_resource_source("trace-pine","wood",Vector2(35,31))
		stage(bank.global_position+Vector3.BACK*1.5)
	elif id == "level-2":
		# The durable exit transaction has separate journal/receipt coverage.
		field.inventory.settlement.rescued = true
		field.inventory.settlement.worker_deliveries = 1
		field.inventory.settlement.processed_wood = 1
		field.inventory.settlement.served = 1
		if not field.enter_next_level(): trace_errors.append(id)
	else:
		if not Fixtures.fund_legacy(field.inventory,[id]):
			trace_errors.append(id)
			return
		field._finish_player_purchase(id)

func window(id: String) -> void:
	var previous := Time.get_ticks_usec()
	var worst := 0.0
	var slow_index := 0
	for frame in 120:
		if frame == 30: flip(id)
		if DisplayServer.get_name() == "headless": await process_frame
		else: await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		trace.record(frame,id)
		var elapsed := (now-previous)/1000.0
		previous = now
		trace.rows.back().wall_ms = elapsed
		if elapsed > worst:
			worst = elapsed
			slow_index = frame
	results[id] = {"worst_ms":worst,"frame":slow_index}
	# perf_budget.json has host-relative route maxima, not an offer-flip budget.
	if DisplayServer.get_name() != "headless" and worst > 1000.0 / 30.0:
		trace_errors.append("%s exceeded two 60 Hz frames: %.3f ms" % [id,worst])
	print("HITCH_WINDOW ",id," ",JSON.stringify(results[id]))

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("HITCH TRACE ONLY (headless): no rendered frame-time verdict for B7/B8. Phone capture: -- --playtest-frame-trace")
	field = Field.instantiate()
	root.add_child(field)
	for tick in 30: await physics_frame
	# Keep the timing fixture's synthetic exit evidence off disk.
	field.persist_requested = false
	start_trace()
	await window("mixed-gather")
	for id in OFFER_CHAIN: await window(id)
	await window("level-2")
	await window("quarry_drill")
	var captured := {}
	finish_trace(captured)
	var ranked: Array = captured.frame_trace.duplicate()
	ranked.sort_custom(func(a,b):return a.wall_ms > b.wall_ms)
	if OS.get_environment("HAVENLINE_PLAYTEST_TRACE") == "1" or "--playtest-window" in OS.get_cmdline_user_args():
		print("SLOWEST_PLAYTEST_FRAMES ",JSON.stringify(ranked.slice(0,20)))
	print("HITCH_ROUTE_ERRORS ",trace_errors)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(not trace_errors.is_empty()))
