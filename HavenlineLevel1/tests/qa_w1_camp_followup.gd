extends SceneTree

const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const Transport := preload("res://tests/support/level_complete_session.gd")
const Catalog := preload("res://field_camp_catalog.gd")
const L2_PLOT := "L2_project_1"

class PlotBackend extends Transport.Backend:
	var last_purchase := {}
	var purchase_status := "pending"

	func quote_plot_gems(request: Dictionary) -> Dictionary:
		return {"status": "ok", "offer_id": request.offer_id, "gems": 17, "quote_id": "qa-quote"}

	func confirm_plot_gems(request: Dictionary) -> Dictionary:
		last_purchase = request
		return {"status": purchase_status, "offer_id": request.offer_id, "gems": request.gems,
			"idempotency_key": request.idempotency_key, "receipt": "qa-plot-1"}

var world
var failures := PackedStringArray()
var measurements := {}

func _initialize() -> void:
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
	check(world.plot_purchase.quote.get("gems") == 17 and not book.complete(L2_PLOT), "server quote requires a second action")
	var resource_balances: Dictionary = book.stored.duplicate()
	check(not world.plot_purchase.confirm() and not book.complete(L2_PLOT), "pending confirmation leaves the plot locked")
	var first_key: String = backend.last_purchase.idempotency_key
	var floor_before: Mesh = world.field_env.packed_floor.mesh
	backend.purchase_status = "ok"
	check(world.plot_purchase.confirm() and backend.last_purchase.idempotency_key == first_key, "retry keeps the same purchase key")
	check(book.build_order.count(L2_PLOT) == 1 and book.stored == resource_balances and book.paid[L2_PLOT].values().all(func(units): return units == 0), "Gems create one receipt without spending resources")
	check(not world.plot_purchase.confirm() and book.world_state[book.GEM_PLOTS][L2_PLOT] == "qa-plot-1", "a second tap cannot repurchase the plot")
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

func t2_supply() -> void:
	check(is_equal_approx(world.camp_layout.building_height("storage_wood"), 5.09), "T2 uses its authored pick height")
	var network = world.settlement_loop.conveyors.network
	var lanes := ["meal", "wood", "planks", "stone", "blocks"]
	var installed: Dictionary = network._catalog_plan(lanes)
	var routes: Dictionary = network.rebuild(lanes)
	check(installed.reasons.is_empty() and installed.physical.size() == 3,
		"L10 fits all three physical belts without obstructions or crossings")
	var total := 0.0
	for lane: String in installed.physical:
		var length := Catalog.path_length(network._flat_path(installed.physical[lane]))
		measurements[lane + "_m"] = snappedf(length, 0.001)
		total += length
	for pair: Array in [["wood", "planks", 7.0], ["stone", "blocks", 8.05]]:
		var outbound: PackedVector3Array = routes.get(pair[0], PackedVector3Array())
		check(is_equal_approx(Catalog.path_length(network._flat_path(outbound)), float(pair[2])),
			"L10 " + pair[0] + " follows its approved live route")
		outbound.reverse()
		check(not outbound.is_empty() and outbound == routes.get(pair[1], PackedVector3Array()),
			"L10 " + pair[1] + " returns on the same physical track")
	measurements["l10_total_m"] = snappedf(total, 0.001)
	check(absf(float(measurements.get("meal_m", 0.0)) - 6.36) <= 0.01, "L10 meal belt keeps its authored length")
	check(total <= Catalog.caps(10).y, "L10 installed belts fit the 36 m cap")


func fish_lane() -> void:
	var catch_run = world.shore_catch
	check(not catch_run.working() and not catch_run.cast_line(), "L10 has no active catch route")
	world.inventory.settlement.level = 11
	world._sync_camp_plan(false)
	check(catch_run.working() and is_equal_approx(catch_run.length, 9.10), "L11 installs the authored catch route")
	world.actor.global_position = catch_run.rack_at
	check(catch_run.cast_line() and not catch_run.cast_line(), "one cast reserves one belt slot")
	catch_run.advance(1.0)
	var checkpoint: Dictionary = catch_run.snapshot()
	check(catch_run.ready_count == 0 and catch_run.cargo.visible and catch_run.progress > 0.0, "fish rides the live belt before entering inventory")
	check(catch_run.restore({}) and catch_run.restore(checkpoint), "a catch in transit can reload")
	catch_run.advance(2.0)
	check(not catch_run.in_transit and catch_run.ready_count == 1 and catch_run.stock.visible, "fish arrives in the shore crate")
	check(not catch_run.unload(), "the crate cannot be unloaded from the rack")
	world.actor.global_position = catch_run.crate_at
	check(catch_run.unload() and not catch_run.unload() and catch_run.carried_count == 1, "one unload reserves the catch exactly once")
	check(not catch_run.deliver(), "catch cannot transfer to the cooker from the crate")
	world.actor.global_position = catch_run.delivery_at()
	check(catch_run.deliver() and not catch_run.deliver() and catch_run.landed_count == 1, "the carried catch reaches the cooker once")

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
	fish_lane()
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	print("W1_CAMP_FOLLOWUP ", JSON.stringify({"failures": failures, "measurements": measurements}))
	quit(0 if failures.is_empty() else 1)
