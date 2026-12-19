extends "res://tests/field_route.gd"

const Scene = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Levels = preload("res://levels/level_loader.gd")
var checks := {}

func verify(id: String, correct: bool) -> void:
	checks[id] = correct
	if not correct:
		push_error(id)

func _tool_visible(person: Node3D, mining: bool) -> bool:
	return person.mining_tool.visible == mining and person.tool.visible == (not mining)

func run() -> void:
	var definition = Levels.load_level("w1_l02.json")
	var works: Dictionary = definition.offer_definition("L2_project_1")
	verify("the Level 2 works order no longer builds a log pile", works.station_kit.is_empty())
	field = Scene.instantiate()
	root.add_child(field)
	await physics_frame
	field.set_physics_process(false)
	field.persist_requested = false
	var book = field.inventory
	book.settlement.level = 2
	book.paid["L2_project_1"] = book.costs["L2_project_1"].duplicate()
	field._rebuild_campaign_pads()
	var stacks: Array = field.field_env.find_children("log_stack_storehouse", "Node3D", true, false)
	var meshes: Array = []
	for stack in stacks:
		meshes.append_array(stack.find_children("*", "MeshInstance3D", true, false))
	# Option A: the permanent storehouse is the completed works piece, so no
	# log-pile node (empty or not) is built for this receipt.
	verify("the completed east-wing works leave no log pile", stacks.is_empty() and meshes.is_empty()
		and field.campaign_pieces.get("L2_project_1") == field.depot.house)
	verify("the storehouse and saw bench offers remain", book.costs.has("storage_wood") and book.costs.has("saw_bench"))
	field.actor.global_position = field.resource_rock.global_position + Vector3(1.1, 0, 0)
	for _frame in 3:
		field._step_character(1.0 / 60.0, 0.0)
	var kit = field.character_kit
	var pick_shown := false
	var axe_shown := false
	for slot: Dictionary in kit.slots:
		pick_shown = pick_shown or slot.pickaxe.visible
		axe_shown = axe_shown or slot.axe.visible
	verify("the player shows the pickaxe while mining a rock", kit.display_tool == "pickaxe" and pick_shown and not axe_shown)
	field.character_motion.cancel()
	field.actor.global_position = field.resource_tree.global_position + Vector3(1.1, 0, 0)
	for _frame in 3:
		field._step_character(1.0 / 60.0, 0.0)
	pick_shown = false
	axe_shown = false
	for slot: Dictionary in kit.slots:
		pick_shown = pick_shown or slot.pickaxe.visible
		axe_shown = axe_shown or slot.axe.visible
	verify("the player shows the axe while chopping a tree", kit.display_tool == "axe" and axe_shown and not pick_shown)
	var person: Node3D = field.survivor.actor
	person.work_strike_point = person.global_position + Vector3(0, 0.8, 1.2)
	person.change_harvesting_grip(true, true, 1.0)
	verify("a survivor mines with the pickaxe", person.mode == "mine" and _tool_visible(person, true))
	person.change_harvesting_grip(false, true, 1.0)
	verify("a survivor chops with the axe", person.mode == "chop" and _tool_visible(person, false))
	await Session.drain_field_audio(self, field)
	field.queue_free()
	for _frame in 4:
		await process_frame
	print("CAMP_0112 ", JSON.stringify({"checks": checks}))
	quit(1 if checks.values().has(false) else 0)
