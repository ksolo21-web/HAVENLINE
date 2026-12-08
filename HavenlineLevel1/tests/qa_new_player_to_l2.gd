extends "res://tests/qa_w1_l01_to_l10_chain.gd"

const VARIANT := "--tutorial-variant="
const Guide = preload("res://field_tutorial.gd")
var variant := ""
var guided := false
var captions_seen: Dictionary = {}
var checks := 0

# Each row comes from the real single-point hits, drop creation and pickup path.
var hunt_paths := {}

func record_tutorial_hunt(alpha: bool, hits: int, drops: int, collected: int) -> void:
	var key := "%s/%d hits/%d dropped/%d collected" % ["alpha" if alpha else "ordinary", hits, drops, collected]
	hunt_paths[key] = int(hunt_paths.get(key, 0)) + 1

func require(ok: bool, label: String) -> bool:
	checks += 1
	return super.require(ok, label)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with(VARIANT): variant = arg.trim_prefix(VARIANT)
		if arg.begins_with(Store.Profile.FLAG): directory = arg.trim_prefix(Store.Profile.FLAG)
	if variant.is_empty():
		_run_variants()
		return
	if not Store.Profile.new().configure(args):
		quit(2)
		return
	phase = variant
	level = 1
	plan = json_at(PLAN)
	spec = plan.levels[0]
	if variant == "captions":
		var config := ConfigFile.new()
		for preference in ["captions", "large_ui", "reduced_motion"]:
			config.set_value("accessibility", preference, true)
		require(config.save("user://field-accessibility.cfg") == OK, "saved private accessibility preferences")
	enter_field()
	# Alpha and ordinary wolves yield different meat and take different hit
	# counts. Seeds 2 and 9 make the accessibility and cold-save replays reproducible
	# while exercising both native hunt paths (see TUTORIAL_HUNTS). The skipped child
	# must exercise the pack restored from its real skip-at-boot save.
	if variant != "skipped":
		for wolf in game.enemies.duplicate(): game.encounters._remove(wolf)
		game.encounters.rng.seed = 9 if variant == "skip-at-boot" else 2
		game.encounters.serial = 0
		game.encounters.wave = 0
		game.encounters.launch(false)
	if variant == "skip-at-boot":
		await _skip_at_boot()
	else:
		await _play_opening()
		require(hunt_paths.has("ordinary/3 hits/2 dropped/2 collected") and hunt_paths.has("alpha/8 hits/5 dropped/5 collected"),
			"both wolf types paid their full native meat drops")
	await _close_field()
	print("TUTORIAL_HUNTS ", JSON.stringify({"variant": variant, "paths": hunt_paths}))
	print("TUTORIAL_CHECKS ", JSON.stringify({"variant": variant, "checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

func _run_variants() -> void:
	var started := Time.get_ticks_msec()
	for mode in ["guided", "captions", "skipped"]:
		directory = Session.make_directory()
		if directory.is_empty():
			quit(2)
			return
		var stages := ["skip-at-boot", "skipped"] if mode == "skipped" else [mode]
		for stage: String in stages:
			if not _child(stage):
				cleanup_owned_run()
				quit(1)
				return
		cleanup_owned_run()
	print("TUTORIAL_TOTAL ", JSON.stringify({"passed": 3, "wall_seconds": (Time.get_ticks_msec() - started) / 1000.0}))
	quit()

func _child(stage: String) -> bool:
	var arguments := PackedStringArray(["-i", "PATH=/usr/local/bin:/usr/bin:/bin", "HOME=" + directory,
		"XDG_CONFIG_HOME=" + directory.path_join("config"), "XDG_DATA_HOME=" + directory.path_join("data"),
		"XDG_CACHE_HOME=" + directory.path_join("cache"), OS.get_executable_path(), "--headless",
		"--fixed-fps", "60", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"--script", get_script().resource_path, "--", Store.Profile.FLAG + directory, VARIANT + stage])
	var output: Array = []
	var code := OS.execute("/usr/bin/env", arguments, output, true)
	var engine_error := false
	for chunk in output:
		print(str(chunk).strip_edges())
		for line in str(chunk).split("\n"):
			engine_error = engine_error or line.begins_with("ERROR:") or line.begins_with("SCRIPT ERROR") or line.begins_with("Parse Error")
	return code == 0 and not engine_error

func _touch(index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	root.push_input(event, true)

func _tap(control: Control) -> void:
	var center := control.get_global_rect().get_center()
	_touch(17, center, true)
	_touch(17, center, false)

func _tap_dock_action(id: String, page_budget := 4) -> bool:
	await process_frame
	var dock = game.opening_hud.camp_dock
	var more: Control
	for command in dock.commands:
		if command[1] == id:
			_tap(command[0])
			await process_frame
			return true
		if command[1] == "list_next":
			more = command[0]
	if more != null and page_budget > 0:
		_tap(more)
		return await _tap_dock_action(id, page_budget - 1)
	require(false, "dock exposes " + id)
	return false

func _open_accessibility() -> void:
	var dock = game.opening_hud.camp_dock
	_tap(dock.tabs.Camp)
	await _tap_dock_action("accessibility")
	require(dock.tab == "Accessibility", "Camp opens Accessibility")

func _skip_at_boot() -> void:
	_check_step("move")
	var hud = game.opening_hud
	require(hud.tutorial_skip.visible and game.inventory.build_order.is_empty(), "Skip is available at the first prompt")
	var save_file := directory.path_join(Store.PRIMARY)
	var before := FileAccess.get_file_as_string(save_file) if FileAccess.file_exists(save_file) else ""
	_tap(hud.tutorial_skip)
	require(hud.camp_dock.tab == "Tutorial skip" and not game.tutorial.finished(), "touch Skip opens a confirmation without completing the guide")
	var after := FileAccess.get_file_as_string(save_file) if FileAccess.file_exists(save_file) else ""
	require(after == before, "opening confirmation does not write a save")
	await _tap_dock_action("tutorial_keep")
	_check_step("move")
	require(not game.tutorial.finished(), "Keep tips returns to the guide without skipping")
	_tap(hud.tutorial_skip)
	await _tap_dock_action("tutorial_confirm")
	await process_frame
	require(game.touch_id == -1, "Skip confirmation never captures the movement stick")
	require(game.tutorial.finished() and game.tutorial.active_step.is_empty(), "confirmed Skip dismisses the guide")
	var saved := disk_state()
	require(saved.version == 18 and saved.world.get(Guide.FINISHED_KEY) == true, "confirmed Skip persists through the v18 save path")
	require(saved.build_order.is_empty() and saved.collected.is_empty(), "the skipped save contains no seeded progress")

func _check_step(id: String) -> void:
	game.tutorial.refresh()
	var hud = game.opening_hud
	var line: String = Guide.PROMPTS[id]
	require(game.tutorial.active_step == id and hud.tutorial_prompt.visible and hud.tutorial_prompt.text == line, "HUD presents " + id)
	if variant == "captions":
		var live_caption: bool = hud.tutorial_prompt.accessibility_live == AccessibilityServer.LIVE_POLITE
		if require(live_caption and hud.tutorial_prompt.accessibility_name == line, "live-region caption presents " + id):
			captions_seen[id] = true

func _move_from_start() -> void:
	for tick in 2: await process_frame
	var stick: Control = game.opening_hud.thumbstick
	if not require(stick.is_visible_in_tree() and game.tutorial.target == stick and game.tutorial.marker.visible, "first cue highlights the real stick"):
		return
	var start: Vector2 = stick.position
	_touch(17, start, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 17
	drag.position = start + Vector2(82, 0)
	root.push_input(drag, true)
	game.set_physics_process(true)
	for tick in 30:
		await physics_frame
		simulated += DT
		if game.tutorial.learned_movement: break
	_touch(17, drag.position, false)
	for tick in 3:
		await physics_frame
		simulated += DT
	game.set_physics_process(false)
	_check_step("tree")
	require(game.tutorial.target == game.resource_tree, "chopping cue highlights the starter pine")
	if variant == "captions":
		var hud = game.opening_hud
		var concurrent_caption := "Another gameplay event"
		hud.show_event_caption(concurrent_caption)
		_check_step("tree")
		require(hud.event_caption.visible and hud.event_caption.text == concurrent_caption and
			hud.event_caption.accessibility_live == AccessibilityServer.LIVE_POLITE,
			"gameplay captions and tutorial announcements stay available together")

func _pay(id: String) -> void:
	if guided:
		_check_step(id)
		if level == 2:
			require(game.tutorial.target == game.carry.receivers.get(id) and game.tutorial.marker.visible, "guide marks the live Level 2 pad for " + id)
	for item: Dictionary in spec["items"]:
		if item.id == id:
			pay(item)
			return
	require(false, "authored bill exists for " + id)

func collect(kind: String, amount: int) -> void:
	super.collect(kind, amount)
	if guided and level == 1 and kind == "meat" and game.inventory.complete("camp_cooker") and game.inventory.settlement.served == 0:
		_check_step("cook")

func produce(raw: String, amount: int) -> void:
	super.produce(raw, amount)
	if guided and level == 1 and raw == "meat" and game.inventory.settlement.served == 0:
		_check_step("serve")

func _play_opening() -> void:
	guided = variant != "skipped"
	var book = game.inventory
	require(book.build_order.is_empty() and book.collected.is_empty() and book.settlement.level == 1, "fresh Level 1 with no paid fixture")
	if guided:
		_check_step("move")
		if variant == "captions":
			require(game.opening_hud.reduced_motion and is_equal_approx(root.content_scale_factor, 1.15), "guide inherits reduced motion and large UI")
		await _move_from_start()
		if not failures.is_empty(): return
	else:
		require(game.tutorial.finished() and not game.opening_hud.tutorial_skip.visible, "cold boot remembers Skip")
	collect("wood", 1)
	_pay("center_hearth")
	for id: String in Guide.CAMP_OFFERS:
		await process_frame
		_pay(id)
		if not failures.is_empty(): return
	if guided: _check_step("cook")
	serve_orders()
	if not failures.is_empty(): return
	_pay("survivor_plot")
	if guided: _check_step("rescue")
	place(game.survivor.RESCUE)
	require(game.rescue_survivor(), "rescued a survivor after the real wood payment")
	_pay("orbit_upgrade")
	_pay("saw_bench")
	if not failures.is_empty(): return
	if guided: _check_step("plank")
	produce("wood", 1)
	if guided: _check_step("delivery")
	_earn_delivery()
	if not failures.is_empty(): return
	require(wire(totals) == spec.bill_bundles, "paid the exact Level 1 bundle bill")
	var l1_seconds := simulated
	require(l1_seconds <= 22.4 * 60.0, "Level 1 stayed inside the simulation cap")
	await preload("res://tests/support/level_complete_session.gd").wait_for_continue(self, game)
	game.settlement_loop.sync()
	if guided: _check_step("continue")
	require(game.opening_hud.level_continue.visible, "four earned receipts expose Continue")
	game.simulation_time += game.settlement_loop.CONTINUE_DELAY + DT
	_tap(game.opening_hud.level_continue)
	game.flush_saves()
	require(book.settlement.level == 2 and not game.enter_next_level(), "native Continue enters Level 2 exactly once")
	level = 2
	spec = plan.levels[1]
	simulated = 0.0
	totals.clear()
	if variant == "skipped":
		await _open_accessibility()
		await _tap_dock_action("tutorial_replay")
		require(not game.tutorial.finished(), "Replay tips resumes the live guide even after a cold-restored Skip")
		guided = true
	for id: String in Guide.LEVEL_TWO_OFFERS:
		await process_frame
		_pay(id)
		if id == "watchtower" and variant == "captions":
			_repair_tutorial_gate()
		if not failures.is_empty(): return
	require(Guide.LEVEL_TWO_OFFERS.all(book.complete) and not game.tutorial.finished(), "guide stays active through both works orders, quarry, and watchtower")
	require(wire(totals) == spec.bill_bundles, "paid the full authored Level 2 bundle bill")
	require(not game.enter_next_level(), "Level 2 still requires its two earned customer orders")
	_check_step("L2_serve")
	serve_orders()
	if not failures.is_empty(): return
	require(int(book.settlement.served) - int(book.settlement.campaign.start_served) == 2, "earned both Level 2 customer orders")
	await preload("res://tests/support/level_complete_session.gd").wait_for_continue(self, game)
	game.settlement_loop.sync()
	_check_step("L2_continue")
	require(game.opening_hud.level_continue.visible and game.opening_hud.level_continue.text == "Continue to Level 3", "the native button leads to Level 3")
	game.simulation_time += game.settlement_loop.CONTINUE_DELAY + DT
	_tap(game.opening_hud.level_continue)
	game.flush_saves()
	game.tutorial.refresh()
	require(book.settlement.level == 3 and not game.enter_next_level(), "entered Level 3 exactly once")
	require(game.tutorial.finished() and game.tutorial.active_step.is_empty() and simulated <= 24.0 * 60.0,
		"guide finishes after reaching Level 3 within the Level 2 simulation cap")
	var durable := disk_state()
	require(durable.world.get(Guide.FINISHED_KEY) == true, "finished guide state is durable")
	if variant == "captions":
		require(captions_seen.has_all(Guide.PROMPTS.keys()), "every guide line was presented to the caption live region")
	await _open_accessibility()
	await _tap_dock_action("tutorial_replay")
	var dock = game.opening_hud.camp_dock
	require(dock.tab == "Tutorial replay" and dock.subtitle.text == Guide.PROMPTS.move, "Replay tips opens the opening recap at Level 3")
	await _tap_dock_action("tutorial_next")
	require(dock.subtitle.text == Guide.PROMPTS.tree, "replay moves to the next real tip")
	await _tap_dock_action("tutorial_previous")
	require(dock.subtitle.text == Guide.PROMPTS.move, "replay returns to the previous tip")
	await _tap_dock_action("accessibility")
	require(dock.tab == "Accessibility" and book.settlement.level == 3 and game.tutorial.finished() and disk_state() == durable,
		"viewing the Level 3 recap preserves the earned level and saved completion")
	print("TUTORIAL_PLAY ", JSON.stringify({"variant": variant, "level_1_seconds": l1_seconds, "level_2_seconds": simulated,
		"level_2_bill": totals, "level_reached": book.settlement.level, "captions": captions_seen.keys()}))

func _repair_tutorial_gate() -> void:
	var raids = game.encounters.raids
	var gate := "gate-south"
	raids.clock.begin_attack()
	require(raids.clock.damage(gate, 1), "the watchtower lesson can lead to a damaged gate")
	raids.clock.end_attack(false, 2400.0)
	var bill: Dictionary = raids.clock.repair_bill(gate)
	for kind: String in bill:
		collect(kind, maxi(0, int(bill[kind]) - int(game.inventory.carried[kind])))
	place(raids.sites.repair_position(gate))
	raids.sites.update_notice(0.0)
	_check_step("repair")
	require(game.tutorial.target == raids.sites.repair_pad, "the repair cue highlights the actual gate repair pad")
	require(raids.sites.repair(gate), "the gate repair accepts its ordinary wood and stone bill")
	raids.sites.update_notice(0.0)
	_check_step("L2_project_2")

func _earn_delivery() -> void:
	place(game.field_env.hearth_footprint.global_position)
	for tick in 6000:
		if game.inventory.settlement.worker_deliveries > 0: break
		game.lifecycle.advance(DT)
		game.step_tree(DT)
		game.step_technical_gates(DT)
		game.survivor.advance(DT)
		game._step_drops(DT)
		game.carry.advance(DT)
		simulated += DT
	require(game.inventory.settlement.worker_deliveries > 0, "worker delivered earned wood")

func _close_field() -> void:
	var held_surfaces: Array[Resource] = []
	for geom: MeshInstance3D in game.find_children("*", "MeshInstance3D", true, false):
		if geom.mesh == null: continue
		held_surfaces.append(geom.mesh)
		for i in geom.mesh.get_surface_count():
			var material := geom.get_active_material(i)
			if material: held_surfaces.append(material)
	await Session.drain_field_audio(self, game)
	game.queue_free()
	await process_frame
