extends SceneTree

const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const Transport := preload("res://tests/support/level_complete_session.gd")
const Catalog := preload("res://field_camp_catalog.gd")
const L2_PLOT := "L2_project_1"
const ClassB := preload("res://field_class_b_plots.gd")

class PlotBackend extends Transport.Backend:
	var last_purchase := {}
	var purchase_status := "pending"
	var quoted_gems := 2
	var last_quote := {}

	func quote_plot_gems(request: Dictionary) -> Dictionary:
		last_quote = request
		return {"status": "ok", "offer_id": request.offer_id, "gems": quoted_gems, "quote_id": "qa-" + request.offer_id}

	func confirm_plot_gems(request: Dictionary) -> Dictionary:
		last_purchase = request
		return {"status": purchase_status, "offer_id": request.offer_id, "gems": request.gems,
			"idempotency_key": request.idempotency_key, "receipt": "qa-plot-" + request.offer_id}

var world
var failures := PackedStringArray()
var measurements := {}

func _initialize() -> void:
	var guard := preload("res://opening_save.gd").new()
	if guard.configure(OS.get_cmdline_user_args()) or not Session.isolated(self, "res://tests/qa_w1_camp_followup.gd"):
		run.call_deferred()

func check(condition: bool, label: String) -> void:
	if condition: return
	failures.append(label)
	printerr("FAIL ", label)

func fence_with_gems() -> void:
	var book = world.inventory
	check(is_equal_approx(world.camp_layout.building_height("storage_wood"), 3.20), "L1 keeps the starter storehouse pick height")
	var loop = world.settlement_loop
	var sequence = loop.completion
	var level = loop.Rules.Levels.by_ordinal(2)
	book.settlement.level = 2
	book.settlement.campaign = loop.Rules.CAMPAIGN.duplicate(true)
	book.settlement.served = level.customer_demands()
	var predecessors: Array = book._prerequisites(L2_PLOT)
	var exit_paid: Array = level.exit_conditions().paid.map(func(id): return level.purchase_key(id))
	for id: String in predecessors + exit_paid:
		if id == L2_PLOT or book.complete(id): continue
		book.paid[id] = book.costs[id].duplicate()
		book.build_order.append(id)
	world._rebuild_campaign_pads()
	world.plot_purchase.request_quote()
	check(world.plot_purchase.quote.is_empty() and not book.complete(L2_PLOT), "shipping path waits for an account quote")
	var backend := PlotBackend.new()
	sequence.backend = backend
	world.plot_purchase.request_quote()
	check(world.plot_purchase.quote.get("gems") == 2 and backend.last_quote.get("offer_id") == "east_wing" and not book.complete(L2_PLOT), "server quote requires a second action")
	var resource_balances: Dictionary = book.stored.duplicate()
	check(not world.plot_purchase.confirm() and not book.complete(L2_PLOT), "pending confirmation leaves the plot locked")
	var first_key: String = backend.last_purchase.idempotency_key
	var floor_before: Mesh = world.field_env.packed_floor.mesh
	backend.purchase_status = "ok"
	check(world.plot_purchase.confirm() and backend.last_purchase.idempotency_key == first_key, "retry keeps the same purchase key")
	check(book.build_order.count(L2_PLOT) == 1 and book.stored == resource_balances and book.paid[L2_PLOT].values().all(func(units): return units == 0), "Gems create one receipt without spending resources")
	check(not world.plot_purchase.confirm() and book.world_state[book.GEM_PLOTS][L2_PLOT] == "qa-plot-east_wing", "a second tap cannot repurchase the plot")
	check(loop.ready() and world.pending_plot_extent == 2 and world.field_env.packed_floor.mesh == floor_before, "final plot waits for the ceremony")
	var already_paid: Array = book.build_order.duplicate()
	loop.check_completion()
	sequence.advance(1.30)
	check(world.field_env.packed_floor.mesh == floor_before, "fence waits for the confirmed beat")
	world.set_physics_process(true)
	sequence.advance(0.06)
	world.set_physics_process(false)
	check(world.showing_plot and world.field_env.camp_layout_level == 1, "the lock drops before the fence moves")
	await create_timer(0.28).timeout
	check(world.field_env.camp_layout_level == 2 and world.field_env.packed_floor.mesh == floor_before, "the fence starts moving before the floor extends")
	await create_timer(0.27).timeout
	check(world.field_env.camp_layout_level == 2 and world.field_env.packed_floor.mesh != floor_before, "fence and floor open during the reveal window")
	check(world.showing_plot and not world.campaign_pieces.has(L2_PLOT), "station dressing waits for the new floor")
	await create_timer(0.40).timeout
	check(not world.showing_plot and world.campaign_pieces.has(L2_PLOT), "paid station appears after the floor")
	check(sequence.active() and sequence.duration() == 3.6 and book.build_order == already_paid, "fence reveal adds no second purchase or ceremony time")
	sequence.clear()
	book.settlement.level = 10
	book.paid.L10_project_2 = book.costs.L10_project_2.duplicate()
	world._sync_camp_plan(false)
	check(world.camp_layout.placement_footprint("storage_wood", Vector2.ZERO).size == Vector2(5.0, 4.5), "L10 reserves the chapter storehouse footprint")

func core_access() -> void:
	var layout = world.camp_layout
	var floor: Rect2 = layout.bounds().grow(-0.5)
	var solids: Array[Rect2] = layout.obstacles()
	var volumes := {}
	for slot: Dictionary in Catalog.plan(10).slots:
		if slot.offer.is_empty(): continue
		var size := Catalog.point(slot.size)
		var rect := Rect2(Catalog.point(slot.xz) - size * 0.5, size)
		solids.append(rect)
		var height := float(layout.HEIGHT.get(slot.offer, 1.0))
		volumes[slot.offer] = AABB(Vector3(rect.position.x, 0, rect.position.y), Vector3(size.x, height, size.y))
	for pad in [["rescue", -4.2, 7.4, 2.614, 2.158], ["axes", -8.2, 4.7, 2.158, 2.614]]:
		var size := Vector3(pad[3], 0.10, pad[4])
		volumes[pad[0]] = AABB(Vector3(pad[1], 0.05, pad[2]) - size * 0.5, size)
	var reached: Dictionary = layout._vehicle_walkable_floor(floor, solids)
	check(world.layout.actor_radius + 0.045 >= 0.33, "South approach flood reserves a 0.66 m diameter")
	for id: String in volumes:
		var box: AABB = volumes[id]
		var at := box.get_center()
		for other: String in volumes:
			if id == other: continue
			var block: AABB = volumes[other]
			check(block.intersects_segment(at, at + Vector3(7,11,11)) == null, id + " center obscured by " + other)
		var zone := Rect2(Vector2(box.position.x,box.position.z), Vector2(box.size.x,box.size.z))
		var near := INF
		for cell: Vector2i in reached:
			var p: Vector2 = floor.position + Vector2(cell) * layout.VEHICLE_WALK_STEP
			near = minf(near, p.distance_to(p.clamp(zone.position, zone.end)))
		check(near <= 0.85, "South gate route to %s ends %.3f m from footprint" % [id, near])


func t2_supply() -> void:
	check(is_equal_approx(world.camp_layout.building_height("storage_wood"), 5.09), "T2 uses its authored pick height")
	var network = world.settlement_loop.conveyors.network
	var lanes := ["meat", "meal", "wood", "planks", "stone", "blocks"]
	var installed: Dictionary = network._catalog_plan(lanes)
	var routes: Dictionary = network.rebuild(lanes)
	core_access()
	check(installed.reasons.is_empty() and installed.physical.size() == 4,
		"L10 fits all four physical belts without obstructions or crossings")
	var total := 0.0
	for lane: String in installed.physical:
		var length := Catalog.path_length(network._flat_path(installed.physical[lane]))
		measurements[lane + "_m"] = snappedf(length, 0.001)
		total += length
	for pair: Array in [["wood", "planks", 11.35], ["stone", "blocks", 10.16]]:
		var outbound: PackedVector3Array = routes.get(pair[0], PackedVector3Array())
		check(is_equal_approx(Catalog.path_length(network._flat_path(outbound)), float(pair[2])),
			"L10 " + pair[0] + " follows its approved live route")
		outbound.reverse()
		check(not outbound.is_empty() and outbound == routes.get(pair[1], PackedVector3Array()),
			"L10 " + pair[1] + " returns on the same physical track")
	measurements["l10_total_m"] = snappedf(total, 0.001)
	check(absf(float(measurements.get("meal_m", 0.0)) - 11.27) <= 0.01, "L10 meal belt keeps its authored length")
	check(is_equal_approx(measurements.get("meat_m", 0.0), 1.75), "Short cold feed")
	check(total <= Catalog.caps(10).y, "L10 installed belts fit the 36 m cap")


func _level_fixture(ordinal: int) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l%02d_start_v18.json" % ordinal))

func class_b_checkout() -> void:
	var book = world.inventory
	var purchase = world.plot_purchase
	var backend := PlotBackend.new()
	backend.purchase_status = "ok"
	world.settlement_loop.completion.backend = backend
	var matrix := {8: ["shore_approach", "south_timber"], 9: ["east_logistics", "north_lot"]}
	for ordinal: int in matrix:
		if not book.restore(_level_fixture(ordinal)):
			check(false, "earned L%d start fixture restores" % ordinal)
			continue
		world._sync_camp_plan(false)
		world._refresh_field()
		var bills: Dictionary = book.costs.duplicate(true)
		var balances: Dictionary = book.stored.duplicate()
		var labels := []
		world.opening_hud.camp_dock._plot_options(labels)
		check(labels.size() == 2 and labels.all(func(row): return row[0].ends_with("resources, or Gems")), "both L%d options use the dual-price copy" % ordinal)
		for index in 2:
			var name: String = matrix[ordinal][index]
			var receipt_id: String = ClassB.by_id(name).receipt_id
			# 67c8f4f3 moved the copy onto the pad's camera-facing readout, so the
			# label is a descendant of the offer floor, not a direct child.
			var label := world.offer_floors[receipt_id].find_child("DualPrice", true, false) as Label3D
			check(label != null and label.visible and label.text == "resources, or Gems", name + " shows its actual physical dual-price label")
			backend.quoted_gems = 4 if index == 0 else 5
			purchase.request_quote(name)
			check(backend.last_quote.get("offer_id") == name and purchase.quote.get("gems") == backend.quoted_gems, name + " displays the authoritative public-offer quote")
			if index == 1:
				backend.quoted_gems = 6
				purchase.request_quote(name)
				check(purchase.quote.get("gems") == 6, name + " accepts a higher authoritative server quote")
				backend.quoted_gems = 5
				purchase.request_quote(name)
			check(purchase.confirm() and not purchase.confirm(), name + " confirms exactly once")
			check(book.complete(receipt_id) and book.build_order.count(receipt_id) == 1 and book.world_state[book.GEM_PLOTS].get(receipt_id) == "qa-plot-" + name,
				name + " stores the existing local receipt and no public alias")
		check(book.costs == bills and book.stored == balances and book.restore(book.snapshot()), "both L%d Gems receipts reload with the original resource bills and balances" % ordinal)

	var pilot := _level_fixture(10)
	var pilot_receipts := {}
	for pilot_id: String in ["meal_conveyor", "supply_conveyors"]:
		for kind: String in pilot.paid[pilot_id]:
			pilot.stored[kind] += pilot.paid[pilot_id][kind]
			pilot.paid[pilot_id][kind] = 0
		pilot_receipts[pilot_id] = "pilot-" + pilot_id
	pilot.world[book.GEM_PLOTS] = pilot_receipts
	check(book.restore(pilot) and book.complete("meal_conveyor") and book.complete("supply_conveyors"), "v18 pilot belt receipt IDs still restore")
	check(book.restore(_level_fixture(10)), "restore the earned L10 start for the shoreline checks")
	world._sync_camp_plan(false)
	world._refresh_field()

func _dock_gap(dock: Rect2) -> float:
	var corners := [dock.position, Vector2(dock.end.x, dock.position.y), dock.end, Vector2(dock.position.x, dock.end.y)]
	var shore: PackedVector2Array = world.lakeshore.shore
	var distance := INF
	for i in corners.size():
		for j in shore.size():
			var pair := Geometry2D.get_closest_points_between_segments(corners[i], corners[(i + 1) % corners.size()], shore[j], shore[(j + 1) % shore.size()])
			distance = minf(distance, pair[0].distance_to(pair[1]))
	return distance

func fish_lane() -> void:
	var catch_run = world.shore_catch
	var book = world.inventory
	var loop = world.settlement_loop
	var journal: Dictionary = book.settlement
	var counter = world.counter
	check(not catch_run.working() and not catch_run.cast_line(), "L10 has no active catch route")
	check(not journal.has(loop.Rules.FISH_MEAL), "older states do not gain a fish ledger")
	for id: String in ["camp_cooker", "meal_conveyor"]:
		if book.complete(id): continue
		book.paid[id] = book.costs[id].duplicate()
		book.build_order.append(id)
	journal.level = 11
	world._sync_camp_plan(false)
	world._refresh_field()
	# Set the earlier chapter's counter stock aside without changing the
	# amount cooked or sold, so the next customer receives the caught fish.
	journal.product_store.meal += int(journal.counter_stock)
	journal.counter_stock = 0
	counter.set_active(false, int(journal.served))
	counter.set_active(true, int(journal.served))
	loop.conveyors.layout_rebuild_now = true
	loop.conveyors.refresh_paths()
	check(catch_run.working() and absf(catch_run.length - 9.10) <= 0.05, "L11 installs one 9.10 m crate-to-cooker route")
	var cooker_seat: Vector2 = world.CampCatalog.point(world.CampCatalog.slot(world.CampCatalog.plan(7), "camp_cooker").xz)
	var cooker_at: Vector3 = world.lakeshore.guard.global_position
	var dock: Dictionary = world.CampCatalog.slot(world.CampCatalog.plan(11), "shore.dock")
	var dock_size: Vector2 = world.CampCatalog.point(dock.size)
	var dock_center: Vector2 = world.CampCatalog.point(dock.xz)
	var dock_bounds := Rect2(dock_center - dock_size * 0.5, dock_size)
	var bank_gap := _dock_gap(dock_bounds)
	check(bank_gap >= 1.60 and dock_bounds.position.x >= -22.50, "the existing dock clears the actual bank by at least 1.60 m and stays east of the build line")
	print("L11_FISH_GEOMETRY ", JSON.stringify({"belt_m": catch_run.length, "dock_bank_gap_m": bank_gap}))
	check(Vector2(cooker_at.x, cooker_at.z).is_equal_approx(cooker_seat), "the existing cooker keeps its L7 seat")
	check(catch_run.path[0].distance_to(catch_run.crate_at) < 0.65 and catch_run.path[-1].distance_to(catch_run.inlet_at) < 0.65, "the connected feeder begins in the crate and ends in the shared cooker's west inlet")
	world.actor.global_position = catch_run.rack_at
	check(catch_run.cast_line() and not catch_run.cast_line() and catch_run.hand.visible, "one cast puts one fish on the character for the walk to the crate")
	check(not catch_run.unload() and not catch_run.in_transit, "the cast cannot activate a rack-to-crate belt")
	world.actor.global_position = catch_run.crate_at
	check(catch_run.unload() and not catch_run.unload() and catch_run.ready_count == 1 and catch_run.stock.visible, "the actual crate accepts the carried fish once")
	catch_run.advance(0.0)
	catch_run.advance(1.0)
	var checkpoint: Dictionary = catch_run.snapshot()
	check(catch_run.raw_inlet == 0 and catch_run.cargo.visible and catch_run.progress > 0.0, "one physical fish rides the live belt toward the same cooker's inlet")
	check(catch_run.restore({}) and catch_run.restore(checkpoint), "an in-transit catch can reload once")
	catch_run.advance(2.0)
	check(not catch_run.in_transit and catch_run.raw_inlet == 1 and catch_run.landed_count == 1, "the belt lands one unprocessed fish at the west inlet")
	var raw_meat: int = journal.hoppers.meat
	var cooked: int = journal.cooked
	loop._advance_production(1.64)
	check(catch_run.raw_inlet == 1 and journal.cooked == cooked and is_equal_approx(catch_run.cook_seconds, 1.64), "the normal cooker keeps the fish until the 1.65 s recipe ends")
	check(catch_run.restore(catch_run.snapshot()), "inlet stock and a partial cooking cycle can reload")
	loop._advance_production(0.01)
	var fish: Dictionary = journal.get(loop.Rules.FISH_MEAL, {})
	check(catch_run.raw_inlet == 0 and fish.get("ready") == 1 and journal.cooked == cooked + 1 and journal.hoppers.meat == raw_meat, "one raw fish cooks exactly one typed fish meal at 1.65 s")
	check(loop.Rules.waiting_roasts(journal) == 0 and not loop.exchange._pickup_machine("meat") and journal.held_meal == 0 and journal.worker_meal == 0, "the fish result cannot enter ordinary meat, work or hand meals")
	check(loop.conveyors.lengths.get("meal", 0.0) > 0.0, "the existing purchased meal belt is connected")
	loop.conveyors.advance(0.0)
	check(fish.get("on_belt") == true and journal.line_load.meal == 1, "the fish meal uses the existing meal lane")
	# The longer core feed includes the receiver ramp. Advance one full transit at shipping speed.
	loop.conveyors.advance(loop.conveyors.lengths.meal / loop.conveyors.SPEED)
	check(fish.get("counter", []).size() == 1 and journal.counter_stock == 1, "the existing lane places one bound fish meal at the west counter")

	# This branch's live registry ends at L10. Freeze one ordinary order at
	# the admission boundary and exercise the normal counter and sale code.
	var id := int(journal.served) + 1
	if loop.Rules.Levels.by_ordinal(11) == null:
		check(loop.prepare_order(id).is_empty(), "L11 order admission is pending the published campaign loader")
	journal.market.order = loop.Market.new_order(id, 1)
	counter.freeze_order = func(_id: int) -> Dictionary: return journal.market.order
	counter.next_order = id
	counter._admit()
	check(not counter.queue.is_empty(), "normal west counter admits a customer for the frozen meal order")
	if counter.queue.is_empty(): return
	counter.queue[0].body.position = counter.customer_point.position
	counter.queue[0].entering = false
	counter.arrival_clock = INF
	var earned: int = journal.market.earned
	var expected_price: int = loop.Market.PRICES.meal
	for frame in range(360):
		counter.advance(1.0 / 60.0)
		counter.show_goods(journal)
		if journal.served == id: break
	check(journal.served == id and fish.get("sold") == 1 and fish.get("counter", []).is_empty() and journal.counter_stock == 0, "the real west counter sells the fish once for one meal order")
	check(journal.market.earned == earned + expected_price and not loop.serve(id) and journal.market.earned == earned + expected_price, "exact normal cash amount is recorded and repeat payment is rejected")

func run() -> void:
	Session.prepare_headless_fields(self)
	world = Scene.instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	world.camp_active = true
	world._apply_hearth(true, false)
	world.encounters.raids.clock.phase = "quiet"
	await fence_with_gems()
	t2_supply()

	class_b_checkout()
	fish_lane()
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	print("W1_CAMP_FOLLOWUP ", JSON.stringify({"failures": failures, "measurements": measurements}))
	quit(0 if failures.is_empty() else 1)
