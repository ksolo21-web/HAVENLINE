extends "res://tests/qa_world_orders.gd"
## Keep the same game instance for all transitions. The ledger suite separately
## validates cold snapshots. Here the live UI and default offline adapter own Continue.
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Scene = preload("res://field_opening.tscn")
const OrdersPanel = preload("res://levels/world_orders_panel.gd")
const Grants = preload("res://field_level_complete_grants.gd")

func reload_book() -> void:
	check(book.restore(book.snapshot()),"restore in place")

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	play.call_deferred()

func play() -> void:
	var world = Scene.instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	book = world.inventory
	check(book.restore(JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l10_start_v18.json"))),"L10 stage")
	# The live lifecycle writes repair spending from the raid clock. Seed it
	# alongside the inventory, exactly as a field restore does.
	check(world.encounters.raids.clock.restore(book.world_state.pack.raid),"L10 raid receipts")
	for id in Levels.by_ordinal(10).exit_conditions().paid:
		if not book.complete(id): native(id)
	var journal := book.settlement
	for portions in Levels.by_ordinal(10).order_sizes_frozen():
		supply("meat",portions)
		book.carried.meat -= portions
		journal.cooked += portions
		journal.counter_stock += portions
		var order := int(journal.served)+1
		journal.market.order = Market.new_order(order,portions)
		check(Market.sell(journal,order),"L10 sale")
	var sequence = world.settlement_loop.completion
	check(sequence.backend.get_script() == Grants,"real offline adapter")
	for level in range(10,51):
		if failed: break
		if level >= 11:
			check(book.settlement.level == level,"admitted")
			if level in [11,27,41]:
				var dock = world.opening_hud.camp_dock
				dock.choose(Orders.KEY)
				await process_frame
				var panel = dock.get_child(-1)
				check(panel is OrdersPanel and panel.visible and panel.rows.get_child_count() > 5,"open work orders from dock")
				if panel is OrdersPanel:
					if level == 11:
						supply("wood",1)
						var before := int(book.stored.wood + book.carried.wood)
						panel._fund("smokehouse_step1")
						var paid := int(Orders.ledger(book).partial.get("wood",0))
						check(paid > 0 and before-paid == int(book.stored.wood+book.carried.wood),"live Build payment debits stock")
						check(read(world._capture_save().state) != null,"field snapshot with partial order")
					panel.hide()
				await process_frame
			if level in [15,25,35,45]:
				check(world.defense_tower.tier() == floori(level / 10.0),"tower tier needs payment")
			run_level(level)
			if level in [15,25,35,45]:
				check(world.defense_tower.tier() == 1 + floori(level / 10.0),"paid tower tier active")
		if failed: break
		check(world.settlement_loop.ready(),"eligible for offline Continue")
		world.settlement_loop.check_completion()
		for i in 400:
			sequence.advance(1.0/60.0)
			if sequence.can_admit(): break
			if i%60==0: await process_frame
		check(sequence.can_admit() and sequence.grants.is_empty(),"admission without unconfirmed rewards")
		check(world.enter_next_level(),"Continue")
		check(book.settlement.level == mini(level+1,50),"destination")
		check(book.world_state.get(sequence.PENDING_REWARDS,{}).has(str(level)),"pending offline reward")
		await process_frame
	if not failed:
		check(book.works_finished() and not world.settlement_loop.ready(),"final receipt suppresses repeat completion")
		var saved: Dictionary = world._capture_save().state
		check(read(saved) != null,"reload the final field snapshot")
		check(saved.settlement.level == 50 and saved.world[Orders.KEY].finished,"final snapshot")
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	print("WORLD_ORDERS_FIELD checks=",checks," failed=",failed)
	quit(int(failed))
