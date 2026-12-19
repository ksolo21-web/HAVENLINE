extends "res://tests/qa_store_field.gd"
## Both Pack actions write through the same lifecycle snapshot. Neither can
## consume the other ledger, including when JSON has decoded numbers as floats.
func run() -> void:
	var field = Scene.instantiate()
	root.add_child(field)
	Session._prime_headless_models(field.get_instance_id())
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var store := Menu.Service.new()
	var offer := store.quote("gem_pack_pocket")
	check(store.purchase("test-pack",offer),"preview receipt")
	field.inventory.world_state[Menu.Service.KEY] = store.state
	var book = field.inventory.mission_book()
	check(book.grant_reward("test",{"kind":"gems","qty":3},"earned"),"earned Gems")
	check(book.grant_purchased_gems(7,"paid"),"purchased Gems")
	var world: Dictionary = field.inventory.world_state
	var expected := {}
	for key in [Menu.Service.KEY,"missions"]:
		expected[key] = JSON.parse_string(JSON.stringify(world[key]))
	field._persist_world()
	field.flush_saves()
	var reader := preload("res://field_save.gd").new()
	var restored = field.inventory.get_script().new()
	check(reader.configure(OS.get_cmdline_user_args()),"cold reader")
	check(restored.configure(field.inventory.configured_costs) and reader.load_into(restored)==OK,"read field checkpoint")
	for key in expected:
		check(JSON.parse_string(JSON.stringify(restored.world_state.get(key))) == expected[key],"preserved " + key)
	var retry := Menu.Service.new()
	check(retry.restore(restored.world_state.get(Menu.Service.KEY,{})) and retry.purchase("test-pack",offer) and retry.state.gems==20,"one store grant")
	var again = restored.mission_book()
	check(not again.grant_purchased_gems(7,"paid") and again.gem_balance()==10,"one mission ledger grant")
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	print("STORE_MISSION_CHECKPOINT ",checks," checks ",failures)
	quit(int(not failures.is_empty()))
