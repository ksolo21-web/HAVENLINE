extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
const CompletionSession = preload("res://tests/support/level_complete_session.gd")

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_w1_playtest_tool_nodes.gd"): run.call_deferred()

func run() -> void:
	var book = preload("res://field_inventory.gd").new()
	var store = preload("res://field_save.gd").new()
	var state: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l02_start_v18.json"))
	state.settlement.level = 1
	if not store.configure(OS.get_cmdline_user_args()) or not book.configure(store.Progress.Levels.campaign_offers()) or not book.restore(state) or store.commit(book) != OK:
		quit(2)
		return
	var field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	field.actor.global_position = Vector3(32,0,33)
	var kit = field.character_kit
	kit.set_count(3)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var slot_ids: Array = kit.slots.map(func(s): return [s.axe.get_instance_id(),s.pickaxe.get_instance_id()])
	var lifecycle_ok := true
	var waist := true
	var trails := true
	for cycle in 12:
		kit.rest()
		kit.axe_ground_pass = cycle % 2 == 0
		kit.begin("axe" if cycle % 3 else "pickaxe")
		for tick in 60:
			kit.advance(1.0/60.0,field.actor.position)
			waist = waist and kit.height >= 0.8
			for slot in kit.slots:
				trails = trails and slot.trail.visible == slot.clear
	for fight in 4:
		var at: Vector3 = field.actor.global_position + Vector3.RIGHT * 3.0
		var wolf = field.encounters._add(at,false,700+fight,at)
		lifecycle_ok = wolf.receive_hit(wolf.hp) and lifecycle_ok
		field.encounters._remove(wolf)
		field.actor.position = Vector3.ZERO
		field._step_character(1./60.,0.)
		field.actor.position = Vector3(32,0,33)
		field._step_character(1./60.,0.)
		lifecycle_ok = field.player_wardrobe.choose(2,false) and field.player_wardrobe.choose(1,false) and lifecycle_ok
		await process_frame
	var stable: bool = kit.slots.size() == 3 and slot_ids == kit.slots.map(func(s):return [s.axe.get_instance_id(),s.pickaxe.get_instance_id()])
	CompletionSession.inject(field)
	var continue_ready: bool = await CompletionSession.wait_for_continue(self, field)
	lifecycle_ok = continue_ready and field.enter_next_level() and lifecycle_ok
	field.flush_saves()
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	var restored = field.character_kit
	var axes := 0
	var picks := 0
	for node in field.get_children():
		if node.scene_file_path == restored.AXE.resource_path: axes += 1
		if node.scene_file_path == restored.PICK.resource_path: picks += 1
	stable = stable and lifecycle_ok and field.inventory.settlement.level == 2 and restored.count == 3 and axes == restored.count and picks == restored.count and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) <= orphans
	print("Waist height: ",waist," visible trails: ",trails," stable tools and orphan count: ",stable)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(not (waist and trails and stable)))
