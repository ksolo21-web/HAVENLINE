extends "res://tests/qa_worker_jobs.gd"

func run() -> void:
	assert(OS.get_environment("XDG_DATA_HOME").begins_with("/run/lock/havenline-beta-t08/"))
	game=load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	game.set_physics_process(false)
	for n in 4: await process_frame
	var streamed := "streamed" in OS.get_cmdline_user_args()
	var stream_id := "pine@35400,27300"
	var planting := Vector2(35.4,27.3)
	var tree: Node3D=game.add_resource_source(stream_id,"wood",planting) if streamed else game.resource_tree
	var source_id: String=tree.get_meta("field_source_id")
	game.actor.global_position=tree.global_position+Vector3.RIGHT*1.1
	game.character_kit.equipped="axe"
	for n in 3:
		tree.cooldown=0.
		check(game.accept_contact(tree),"controlled legal cut "+str(n+1))
	game.actor.global_position=tree.global_position+Vector3.RIGHT*2.3
	for n in 18: game.step_tree(1./60.)
	var elapsed: float=tree.falling_clock
	check(tree.phase=="falling" and elapsed>0.,"app pauses mid-fall after the accepted third cut")
	game.notification(NOTIFICATION_APPLICATION_PAUSED)
	var book=game.inventory
	var reopened=game.Inventory.new()
	check(reopened.configure(book.configured_costs) and game.field_save.load_into(reopened)==OK,"a fresh inventory reads the paused save")
	var serialized: Dictionary=reopened.world_state.duplicate(true)
	await Session.drain_field_audio(self,game)
	game.queue_free()
	await process_frame
	game=load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	game.set_physics_process(false)
	if streamed:
		check(not game.lifecycle.loaded.has(source_id) and game.lifecycle.snapshot().get("falling_timber",{}).has(source_id),"pending cut is retained before its chunk source registers")
		tree=game.add_resource_source(stream_id,"wood",planting)
	else:
		tree=game.resource_tree
	check(not game.persist_blocked and game.inventory.world_state==serialized,"normal cold startup restores the paused snapshot")
	check(tree.phase=="falling" and tree.strikes==3 and is_equal_approx(tree.falling_clock,elapsed),
		"resume keeps the accepted third strike and current fall progress")
	var malformed:=serialized.duplicate(true)
	if malformed.has("falling_timber"):
		malformed.falling_timber[source_id][0]=320.0
		var before: Dictionary=game.lifecycle.snapshot()
		check(not game.lifecycle.restore(malformed) and game.lifecycle.snapshot()==before,"invalid saved fall is rejected before changing the world")
	for n in 75: game.step_tree(1./60.)
	check(game.drops.size()==3 and not game.is_source_available(source_id),"restored fall completes once with the authored three bundles")
	check(not game.lifecycle.finish_harvest(tree) and game.drops.size()==3,"completed receipt cannot repeat")
	if game.lifecycle.cooling.has(source_id):
		game.lifecycle.advance(4.99)
		check(not game.is_source_available(source_id),"tree stays unavailable through 4.99 seconds")
		game.lifecycle.advance(.01)
		check(game.is_source_available(source_id) and tree.phase=="rooted","tree is rooted again after five active seconds")
	print("TRANSFER_CLOSURE ",JSON.stringify({"checks":checks.size(),"failures":errors,"saved_fall_seconds":elapsed}))
	await Session.drain_field_audio(self,game)
	game.queue_free()
	for n in 4: await process_frame
	quit(int(not errors.is_empty()))
