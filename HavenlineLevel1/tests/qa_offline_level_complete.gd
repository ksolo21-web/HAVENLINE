extends SceneTree

const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const Grants := preload("res://field_level_complete_grants.gd")
const Transport := preload("res://tests/support/level_complete_session.gd")
var failures: Array[String] = []

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok: failures.append(label)

func ready_at(world, ordinal: int) -> void:
	var rules = world.settlement_loop.Rules
	var book = world.inventory
	book.settlement.level = ordinal
	book.settlement.rescued = true
	book.settlement.served = 5
	book.settlement.worker_deliveries = 1
	book.settlement.processed_wood = 1
	if ordinal == 1:
		book.build_order.assign(rules.L1_EXIT)
		for id: String in book.build_order: book.paid[id] = book.costs[id].duplicate()
		world._apply_hearth(true, false)
	else:
		var definition = rules.Levels.by_ordinal(ordinal)
		book.build_order.assign(definition.exit_conditions().paid.map(func(id): return definition.purchase_key(id)))
		book.settlement.campaign = rules.CAMPAIGN.duplicate(true)

func run() -> void:
	check(not ProjectSettings.get_setting("havenline/build/allow_local_continue", false) and not OS.has_feature(Grants.TEST_FEATURE), "default factory without debug flags")
	for ordinal in [1, 5, 9]:
		var world = Scene.instantiate()
		root.add_child(world)
		Session._prime_headless_models(world.get_instance_id())
		world.set_physics_process(false)
		world.carry.set_physics_process(false)
		world.persist_requested = false
		ready_at(world, ordinal)
		var sequence = world.settlement_loop.completion
		var hud = world.opening_hud
		check(sequence.backend.get_script() == Grants and sequence.backend.confirm_level_complete({}).error == "transport_unavailable", "released transport at L%d" % ordinal)
		check(not world.enter_next_level(), "normal timeline applies at L%d" % ordinal)
		world.settlement_loop.check_completion()
		var clean := true
		for frame in 600:
			sequence.advance(1.0 / 60.0)
			clean = clean and sequence.retry.is_empty() and hud.level_continue.text != "Retry" and not hud.complete_caption.text.contains("Couldn’t confirm") and sequence.grants.is_empty()
			if frame % 6 == 0: await process_frame
		check(clean, "no blocking banner, retry or grants at L%d" % ordinal)
		check(not hud.level_continue.disabled and hud.level_continue.text == "Continue to Level %d" % (ordinal + 1), "Continue enables at L%d" % ordinal)
		var hash: String = sequence.request.get("exit_receipt_hash", "")
		check(world.enter_next_level() and world.inventory.settlement.level == ordinal + 1, "live Continue transitions L%d" % ordinal)
		var pending: Dictionary = world._capture_save().state.world.get(sequence.PENDING_REWARDS,{})
		check(not hash.is_empty() and pending.get(str(ordinal), {}).get("exit_receipt_hash") == hash, "save snapshot retains pending L%d reward" % ordinal)
		await Session.drain_field_audio(self, world)
		world.queue_free()
		await process_frame
	print("OFFLINE_LEVEL_COMPLETE ", JSON.stringify(failures))
	quit(int(not failures.is_empty()))
