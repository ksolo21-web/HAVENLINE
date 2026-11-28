extends "res://tests/qa_worker_jobs.gd"

func run() -> void:
	assert(OS.get_environment("XDG_DATA_HOME").begins_with("/run/lock/havenline-beta-t08/"))
	var mode := OS.get_cmdline_user_args()[-1]
	assert(mode in ["first","bulk","first_busy","bulk_busy"])
	game=load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	game.set_physics_process(false)
	for tick_index in 4: await process_frame
	worker=game.survivor
	setup_camp()
	var book=game.inventory
	var first := mode.begins_with("first")
	var busy := mode.ends_with("busy")
	var kind := "wood" if first else "stone"
	var token := kind+"-7801"
	var source: Vector3 = worker.tree.global_position+Vector3.UP*.29
	var at := Vector3(source.x-.57,0.,source.z)
	worker.actor.global_position=at
	game.actor.global_position=Vector3.ZERO
	game._place_drop(token,kind,source,at,.45,.5)
	check(game.drops.has(token),"isolated fixture has actual typed loot")
	var rendered: Node3D=game.drops[token].mesh
	worker.phase="pickup"
	worker.pickup_token=token
	check(not first or worker.can_claim(token),"first timber meets native claim rules")
	game._inventory_changed()
	var before: Dictionary = book.snapshot()
	check(not game.persist_blocked and before.world.drops.any(func(row):return row[0]==token),"loose loot is durable before acquisition")
	if busy:
		# Simulate losing the write race without touching the valid save.
		game.field_save.revision = "older-writer"
	if first:
		check(game.claim_worker_wood(token)==not busy,"first pickup obeys save result")
	else:
		worker._sweep_drops()
	check(game.persist_blocked==busy,"save protection matches the actual write outcome")
	var copy=game.Inventory.new()
	check(copy.configure(book.configured_costs) and game.field_save.load_into(copy)==OK,"cold save passes full conservation validation")
	var in_disk: bool=copy.world_state.drops.any(func(row):return row[0]==token)
	if busy:
		check(book.snapshot()==before,"rejected commit restores the old journal")
		check(game.drops.has(token) and not rendered.is_queued_for_deletion() and in_disk,"a blocked pickup leaves the same loose item both live and in the save")
		check(not game.settlement_loop.exchange.flights.any(func(flight):return flight.kind==kind),"no flight after a rejected pickup")
	else:
		check(not game.drops.has(token) and rendered.is_queued_for_deletion() and not in_disk,"successful pickup clears loose custody exactly once")
		if first:
			check(copy.settlement.worker_carry_token==token and not copy.collected.has(token),"first timber saves its separate worker receipt")
		else:
			check(copy.settlement.worker_load.stone==1 and copy.collected[token]=="stone","bulk stone has its typed worker receipt")
		check(game.settlement_loop.exchange.flights.size()==1,"one path to the worker starts after save")
		check(game.lifecycle.restore(copy.world_state) and not game.drops.has(token),"successful pickup does not respawn a second copy on restore")
	print("TRANSFER_CLOSURE ",JSON.stringify({"mode":mode,"count":checks.size(),"failures":errors}))
	await Session.drain_field_audio(self,game)
	game.queue_free()
	for tick_index in 4: await process_frame
	quit(int(not errors.is_empty()))
