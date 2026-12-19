extends "res://tests/qa_world_orders_field.gd"
## Use the campaign's archived-level admission path, actual bills and live
## Build panel. The continuous field replay covers every intermediate exit.

func play() -> void:
	var world = chapter_end()
	var base := book.snapshot()
	await _fence(world,base)
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	print("YARD_UPGRADES checks=",checks," failed=",failed)
	quit(int(failed))

func _stage(world, base: Dictionary, level: int) -> void:
	check(book.restore(base.duplicate(true)), "reset isolated campaign")
	book.settlement.level = level
	book.settlement.campaign.start_served = book.settlement.served
	book.world_state[Orders.KEY] = Orders.initial(level)
	check(read(book.snapshot()) != null, "parked campaign validates")
	world.field_env.set_perimeter(book.world_transform.perimeter_stage(),false,true)
	world._refresh_field()
	await process_frame
	world.opening_hud.camp_dock.choose(Orders.KEY)
	await process_frame
	check(world.opening_hud.camp_dock.planning_open(), "open work orders")

func _tap_payment(panel) -> void:
	panel._refresh()
	for frame in 4: await process_frame
	for child in panel.rows.get_children():
		if child is Button and child.text == "Pay available bundles":
			panel.scroll.ensure_control_visible(child)
			await process_frame
			tap(panel,child)
			return
	check(false,"visible payment action")

func _pay(panel, id: String) -> void:
	var state := Orders.ledger(book)
	var level := int(book.settlement.level)
	check(Orders.current(level,state).id == id,"published receipt "+id)
	var due := Orders.due(level,state)
	for kind in due: supply(kind,due[kind])
	await _tap_payment(panel)
	check(book.work_owned(id),"paid "+id)
	check(read(book.snapshot()) != null,"cold receipt "+id)

func _fence(world, base: Dictionary) -> void:
	await _stage(world,base,13)
	var env = world.field_env
	var panel = world.opening_hud.camp_dock.planning_panel
	var before := book.snapshot()
	var walls: Array = world.layout.walls_xz.duplicate(true)
	check(env.yard_run == null,"unpaid wall")
	supply("wood",1)
	await _tap_payment(panel)
	check(env.yard_run == null and not Orders.ledger(book).partial.is_empty(),"no reinforcement on a deposit")
	for stage in [1,2]:
		await _pay(panel,"fence_segment_1_step1" if stage == 1 else "fence_segment_1")
		check(env.yard_panels.size() == stage and env.yard_run != null,"raise only the paid sections")
		if env.yard_run == null: break
		check(env.yard_run.get_child_count() == stage+1,"shared post at joint")
		check(world.layout.walls_xz == walls,"same fence and gates")
		for post in env.yard_run.get_children():
			check(is_equal_approx(post.position.x,11.0) and post.position.z < -1.5-env.FENCE_DEPTH,"east trunk stays clear")
		var row: int = env.yard_wall
		check(world.layout.walls_xz[row][5] == "fence-east-north","east wall controls the fittings")
		for broken in [false,true,false]:
			env.set_wall_breached(row,broken)
			check(env.yard_run.visible != broken and (env.polygon_walls[row].collision_layer == 0) == broken,"same breach and repair")
			for index in env.yard_panels:
				var slot: Vector2i = env.panel_draw_slots[index]
				# Godot's headless rendering server returns identity for every
				# MultiMesh readback. Check the submitted transform and both slots.
				var shown: Transform3D = env.wall_panel_transform(index,broken)
				if DisplayServer.get_name() != "headless":
					var draw: Transform3D = env.palisade_chunks[slot.x].multimesh.get_instance_transform(slot.y)
					var caster: Transform3D = env.palisade_shadow_chunks[slot.x].multimesh.get_instance_transform(slot.y)
					check(draw.is_equal_approx(shown) and caster.is_equal_approx(shown),"visible mesh matches shadow caster")
				check(slot.y < env.palisade_chunks[slot.x].multimesh.instance_count and slot.y < env.palisade_shadow_chunks[slot.x].multimesh.instance_count and (shown.origin.y < -10.0) == broken,"panel and shadow submission follows breach")
				check(shown.basis.y.length() > env.palisade_transforms[index].basis.y.length(),"reinforcement visible")
		var saved := book.snapshot()
		check(book.restore(before.duplicate(true)), "restore before purchase")
		world._refresh_field()
		check(env.yard_run == null,"rollback removes fittings")
		check(book.restore(saved),"restore paid run")
		world._refresh_field()
		env.set_perimeter(env.perimeter_stage,false,true)
		check(env.yard_panels.size() == stage and env.yard_run.get_child_count() == stage+1,"rebuild once after reload")
	panel.hide()
	await process_frame
