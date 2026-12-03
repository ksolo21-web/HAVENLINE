extends SceneTree

const OPENING := "res://field_opening.tscn"
var field: Node3D
var results := {}

func _initialize() -> void:
	run.call_deferred()

func check(label: String, condition: bool) -> void:
	results[label] = condition
	if not condition: printerr("FAILED ", label)

func frames(count: int) -> void:
	for frame in count:
		await physics_frame

func open_field() -> void:
	field = load(OPENING).instantiate()
	root.add_child(field)
	current_scene = field
	await frames(3)
	field.encounters.remaining = 180.
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)

func aim(point: Vector3, angle: float) -> void:
	field.actor.global_position = point
	field.actor.rotation.y = angle
	field.camera.global_position = point + field.camera_follow_offset

func fund(plot: String) -> bool:
	var book = field.inventory
	for kind: String in book.remaining(plot):
		var required: int = book.remaining(plot)[kind]
		for n in required:
			if not book.collect("%s-%s-test-%d" % [plot, kind, n], kind): return false
		if not book.payment(plot, kind, false, required): return false
	field._inventory_changed()
	return book.complete(plot) and not field.persist_blocked

func run() -> void:
	await open_field()
	check("fresh field opens with Aurora HUD and working save journal", field.field_ready and field.opening_hud.aurora.size() > 0 and not field.persist_blocked)
	var book = field.inventory
	var old: Dictionary = book.snapshot()
	old.version = 15
	old.carried.erase("crude_oil")
	old.stored.erase("crude_oil")
	old.settlement.worker_load.erase("crude_oil")
	old.settlement.erase("refinery")
	old.carried.fuel = 1
	old.collected["fuel-888"] = "fuel"
	check("historical fuel remains in the pack when migrating a v15 save", book.restore(old) and book.carried.fuel == 1 and book.carried.crude_oil == 0)
	check("ordinary pickups cannot credit finished fuel", not book.collect("fabricated-fuel", "fuel"))
	book.carried.fuel = 0
	book.collected.erase("fuel-888")
	var well = field.fuel_salvage
	var work: Vector3 = well.SITE + Vector3.RIGHT * 1.37
	aim(work, PI * .5)
	await frames(16)
	check("facing away from the oil well yields nothing", book.carried.crude_oil == 0 and well.supply == well.MAX_STOCK)
	aim(work, -PI * .5)
	await frames(118)
	var drums: int = book.carried.crude_oil
	print("EXTRACTION ", field.context.descriptor, " face=", well.working_face(field.actor.global_position), " stock=", well.supply, " drum=", drums, " fuel=", book.carried.fuel, " contact=", well.last_contact_error)
	check("normal world selection, lever contact, and automatic pickup yield crude only", drums >= 2 and book.carried.fuel == 0 and well.supply < well.MAX_STOCK)
	check("crude oil is visible and labeled separately", field.opening_hud.cells.crude_oil.visible and field.opening_hud.cells.crude_oil.accessibility_name.begins_with("Crude oil"))
	check("the site is outside the final camp bounds and above dry snow", well.SITE.x > field.field_env.COURTS.back().z and not field.river.reserves(Vector2(well.SITE.x,well.SITE.z),1.0))
	check("no processing before the camp storehouse exists", book.settlement.refinery.batches == 0 and book.stored.fuel == 0)
	aim(Vector3(1.72,0,1.8),0.)
	var built: bool = fund(field.Progress.HEARTH) and fund(field.Progress.FIRST) and fund("storage_wood")
	field._apply_hearth(true, false)
	await frames(5)
	check("funding the normal storehouse unlocks the refinery inside camp", built and field.depot.house.tier > 0 and field.field_env.is_inside_camp(field.depot.refinery.global_position))
	aim(field.depot.apron.global_position, 0.)
	await frames(65)
	var mid: Dictionary = book.settlement.refinery
	print("DELIVERY ", field.context.descriptor, " stored=", book.stored, " carry=", book.carried, " refinery=", mid)
	check("normal proximity unloading delivers oil to camp storage", book.carried.crude_oil == 0 and book.stored.crude_oil == drums and mid.seconds > 0.0 and mid.batches == 0)
	field._persist_world()
	var elapsed: float = mid.seconds
	field.queue_free()
	await process_frame
	await process_frame
	await open_field()
	book = field.inventory
	print("REOPEN ", field.persist_error, " paused=", field.persist_blocked, " stock=", book.stored, " progress=", book.settlement.refinery, " prior=", elapsed)
	check("cold reopen resumes work already started", not field.persist_blocked and book.stored.crude_oil == drums and book.settlement.refinery.seconds >= elapsed)
	aim(Vector3(22,0,10), 0.)
	await frames(150 + 100 * drums)
	check("refines one oil into one fuel while the player is away", book.stored.crude_oil == 0 and book.stored.fuel == drums and book.settlement.refinery.batches == drums)
	check("each conversion has a distinct durable fuel receipt", book.collected.keys().filter(func(token): return token.begins_with("refinery-fuel-")).size() == drums)
	var saved = field.Inventory.new()
	check("fresh journal reader verifies and conserves the refined batch", saved.configure(field.Progress.offers()) and field.field_save.load_into(saved) == OK and saved.stored.fuel == drums and saved.stored.crude_oil == 0)
	var forged: Dictionary = book.snapshot()
	forged.stored.fuel += 1
	check("invented fuel balance is rejected", not saved.restore(forged))
	var exchange = field.settlement_loop.exchange
	aim(exchange.pickup_position("fuel"), 0.)
	await frames(60)
	check("refined fuel withdraws through the normal shelf", book.carried.fuel == drums and book.stored.fuel == 0 and not field.persist_blocked)
	check("extraction and refining registered distinct events with working audio", field.sound.rejected_event_count == 0 and field.access.CAPTIONS.has("refine_fuel") and field.events.any(func(event): return event.event == "refine_fuel"))
	print("OIL_QA ", JSON.stringify(results))
	field.set_physics_process(false)
	field.sound.stop_playback()
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(false in results.values()))
