extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_w1_playtest_tool_nodes.gd"): run.call_deferred()

func run() -> void:
	var field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	field.actor.global_position = Vector3(32,0,33)
	var kit = field.character_kit
	kit.set_count(3)
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var before: Array = kit.tool_parent.get_children()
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
	var stable: bool = kit.slots.size() == 3 and before == kit.tool_parent.get_children() and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == orphans
	print("Waist height: ",waist," visible trails: ",trails," stable tools and orphan count: ",stable)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(not (waist and trails and stable)))
