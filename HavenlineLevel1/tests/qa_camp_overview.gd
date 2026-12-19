extends SceneTree

const Scene = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Save = preload("res://field_save.gd")
const Clock = preload("res://field_raid_director.gd")
const Report = preload("res://camp_overview/report.gd")
const SCREENS := [[948,1048,342], [1080,2520,422], [1968,2184,368], [1080,2520,400]]

class Display extends "res://field_hud_display.gd":
	func read(_window: Window) -> void: pass

var world
var dock
var hud
var passed := 0
var failed := 0
var shots := DisplayServer.get_name() != "headless" and OS.has_environment("CAPTURE_DIR")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		printerr("FAIL ", label)
		failed += 1

func run() -> void:
	# Seed only our own disposable child. Render runs supply a disposable L10 profile.
	if not shots and "--overview-fixture" not in OS.get_cmdline_user_args():
		var directory := Session.make_directory()
		if directory.is_empty():
			quit(2)
			return
		var payload := FileAccess.get_file_as_string("res://tests/fixtures/w1_l10_start_v18.json")
		var file := FileAccess.open(directory.path_join(Save.PRIMARY), FileAccess.WRITE)
		file.store_string(JSON.stringify({"format": 1, "payload": payload, "sha256": payload.sha256_text()}))
		file.close()
		var result := Session.child("res://tests/qa_camp_overview.gd", directory, "--overview-fixture")
		Session.remove_owned(directory)
		quit(result)
		return
	if not Session.Profile.new().configure(OS.get_cmdline_user_args()):
		quit(2)
		return
	root.gui_embed_subwindows = true
	if shots: RenderingServer.render_loop_enabled = false
	Session.prepare_headless_fields(self)
	world = Scene.instantiate()
	root.add_child(world)
	if not shots: Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	hud = world.opening_hud
	dock = hud.camp_dock
	hud.display_metrics = Display.new()
	var metrics = hud.display_metrics
	metrics.mobile = true
	if shots:
		# Wait for the shipping boot cover to drop before capturing the dock.
		while is_instance_valid(world.boot_warmup.cover):
			RenderingServer.force_draw(false)
			await process_frame
		await process_frame
	test_reports()
	var before: Dictionary = world.inventory.snapshot().duplicate(true)
	var state: Dictionary = world.encounters.raids.clock.snapshot().duplicate(true)
	for spec in SCREENS:
		if shots and spec[0] != 948: continue
		root.size = Vector2i(spec[0], spec[1])
		metrics.safe = Rect2(0, 0, spec[0], spec[1])
		metrics.density = float(spec[2]) / 160
		metrics.physical_density = metrics.density
		metrics.foldable = spec[2] in [422,368]
		await process_frame
		hud.reflow()
		for mode in ["Light", "Dark"]:
			hud.apply_aurora(mode)
			world.access.values.large_ui = mode == "Dark"
			world._apply_hud_scale()
			await process_frame
			hud.reflow()
			await exercise(mode)
			await process_frame
	check(before == world.inventory.snapshot(), "opening and inspecting never spends or changes progress")
	check(state == world.encounters.raids.clock.snapshot(), "viewing never repairs or advances the raid")
	print("Camp overview checks ", passed, " failures ", failed)
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(failed > 0))

func test_reports() -> void:
	var book = world.inventory
	check(book.settlement.level == 10, "loaded the L10 fixture")
	var clock := Clock.new()
	check(Report.readiness(clock, {}, false).repairs.is_empty(), "fresh camp has no damage")
	clock.phase = "attack"
	clock.entrance = "gate-east"
	clock.damage("gate-east", 9)
	clock.damage("tower", clock.MAX_HP.tower)
	var raid := Report.readiness(clock, {"wood": 1}, true)
	check(raid.status == "East gate under attack", "correct entrance")
	check(raid.repairs[0].bill == clock.repair_bill("gate-east"), "partial repair tariff")
	check(raid.repairs[1].action == "Rebuild" and raid.repairs[1].bill == clock.repair_bill("tower"), "rebuild tariff")
	check(raid.missing.wood == raid.total.wood - 1, "shared pack counted once")
	clock.phase = "warning"
	clock.seconds_left = 60.2
	check(Report.readiness(clock, {}, true).status == "East gate in 1:01", "warning follows HUD rounding")
	var j: Dictionary = book.settlement
	var belts = world.settlement_loop.conveyors
	var first: String = belts.blocked_lane
	belts.blocked_lane = "wood"
	check(Report.belt(world, "wood").hint == "Route disconnected", "disconnected belt")
	belts.blocked_lane = first
	var counter: int = j.counter_stock
	j.counter_stock = belts.buffer_capacity()
	check(Report.belt(world, "meal").state == "Blocked", "full counter")
	j.counter_stock = counter
	var station_data := Report.production(dock)
	check(station_data.stations.size() == 3 and station_data.has("refinery"), "owned workshops and refinery")
	check(station_data.low > 0, "L10 fixture has a low supply")
	var wood: int = j.hoppers.wood
	j.hoppers.wood = 0
	check(Report.station(world, "wood", dock.WORKSHOPS.wood).state == "Idle", "empty saw bench")
	j.hoppers.wood = 2
	check(Report.station(world, "wood", dock.WORKSHOPS.wood).running, "working saw bench")
	var produced: int = j.processed_wood
	j.processed_wood += Report.Logistics.WORK_RACK
	check(Report.station(world, "wood", dock.WORKSHOPS.wood).state == "Waiting", "full rack stops production")
	j.processed_wood = produced
	j.hoppers.wood = wood
	var id := "L10_project_1"
	var paid: int = book.paid[id].wood
	book.paid[id].wood += 1
	var row := Report.project(world, id, "Test", book.remaining(id), book.payment_fraction(id))
	check(row.due.wood == book.costs[id].wood - paid - 1 and row.paid > 0, "partial payments deducted")
	book.paid[id].wood = paid
	var stock: int = world.carry.available_to_station("wood") + world.carry.available_on_shelf("wood")
	check(Report.project(world, id, "Test", {"wood": stock + 1}, 0).missing == {"wood": 1}, "one bundle short")
	check(Report.project(world, id, "Test", {"wood": stock}, 0).missing.is_empty(), "enough on hand")
	check(Report.planner(world).projects.size() > 0, "open material projects")
	# Simulate a warning and damage for layout coverage, in memory only.
	world.encounters.raids.clock = clock
	world.encounters.raids.sites.director = clock

func snap(label: String) -> void:
	for i in 4: await process_frame
	if shots:
		RenderingServer.force_draw(false)
		var path := OS.get_environment("CAPTURE_DIR").path_join(label + ".png")
		var image := root.get_texture().get_image()
		if not label.ends_with("-Camp"):
			var x := image.get_width() - 1
			var y := image.get_height() / 2
			check(image.get_pixel(x, y) == image.get_pixel(x - 2, y), "right edge covers the field")
		check(image.save_png(path) == OK, "captured " + label)

func tap_dock(control: Control) -> void:
	var event := InputEventScreenTouch.new()
	event.position = control.get_global_rect().get_center()
	event.index = 1
	event.pressed = true
	check(dock.handle(event), "dock received touch")
	event.pressed = false
	dock.handle(event)

func exercise(mode: String) -> void:
	dock.toggle("Camp")
	check(dock.sheet.z_index > hud.get_node("HomeCompass").z_index, "compass stays behind the Camp menu")
	for i in 8:
		var more: Button
		for pair in dock.commands:
			if pair[1] == "overview":
				await snap(mode + "-Camp")
				tap_dock(pair[0])
				break
			if pair[1] == "list_next": more = pair[0]
		if not dock.sheet.visible or not more: break
		await process_frame
		tap_dock(more)
	var panel = dock.get_node_or_null("CampOverview")
	check(is_instance_valid(panel), "opened via Camp")
	if not panel: return
	check(panel.colors == dock.Aurora.palette(mode), "follows " + mode)
	for i in panel.tabs.size():
		var tab: Button = panel.tabs[i]
		tab.pressed.emit()
		await snap(mode + "-" + tab.text)
		check(panel.selected == i and panel.body.get_child_count() > 0, "selected " + tab.text)
		var pane: Rect2 = hud.dock_pane(hud.hud_pane(hud._safe_rect(), false))
		check(panel.scroll.size.y > 0 and pane.encloses(panel.page.get_rect()), "page fits " + tab.text)
		for button: Button in panel.tabs + [panel.close]:
			var pixels := button.size * Vector2(root.size) / root.get_visible_rect().size
			check(minf(pixels.x, pixels.y) + 0.01 >= 48 * hud.display_metrics.physical_density, "48 dp " + button.text)
		for line: Label in panel.body.find_children("*", "Label", true, false):
			check(line.get_visible_line_count() >= line.get_line_count(), "fits " + line.text)
		if i == 1:
			var clock = world.encounters.raids.clock
			var seconds: float = clock.seconds_left
			clock.seconds_left = 4.0
			panel.refresh()
			check(panel.current.status.ends_with("0:04"), "raid warning refreshes live")
			clock.seconds_left = seconds
		if i == 0:
			var heading = panel.body.get_node_or_null("Conveyors")
			check(heading != null, "L10 conveyor routes")
			if heading:
				panel.scroll.scroll_vertical = roundi(heading.position.y)
				await snap(mode + "-Conveyors")
			panel.scroll.scroll_vertical = 100000
			await process_frame
			check(panel.body.position.y + panel.body.size.y <= panel.scroll.size.y + 1, "can reach last belt")
	panel.close.pressed.emit()
	await process_frame
	check(not is_instance_valid(panel), "Close frees panel and refresh timer")
