extends SceneTree
const Opening = preload("res://opening.tscn")
const Select = preload("res://tool_select.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, desc: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(desc)

func face(actor: Node3D, direction: Vector3) -> void:
	actor.rotation.y = atan2(direction.x, direction.z)

func run() -> void:
	check(Select.for_target("tree") == "axe", "tree resolves to the two-handed axe")
	check(Select.for_target("rock") == "pickaxe", "rock resolves to the two-handed pickaxe")
	check(Select.for_target("gate") == "", "unrelated targets do not invent a tool")
	var game = Opening.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	check(game.character_kit.ready, "character kit bound the tall rig and shared locomotion")
	check(is_instance_valid(game.resource_rock), "stone node is in the level")
	var kit = game.character_kit
	var motion = kit._motion
	check(game.opening_character_scene().resource_path.ends_with("/Character1CoatA190.glb"), "rehearsal uses the approved C1 scene")
	check(kit.locomotion.current == "idle", "tall rig binds the idle gait")
	check(motion.rig != null and motion.arms.size() == 2
		and motion.rig.get_bone_name(motion.arms[0][2]) == "Hand.L"
		and motion.rig.get_bone_name(motion.arms[1][2]) == "Hand.R",
		"procedural harvest binds the tall rig hands")
	check(is_equal_approx(game.actor_collider.shape.height, 1.90), "rehearsal uses the 1.90 m actor capsule")

	game.actor.position = Vector3(-0.52, 0, 6)
	face(game.actor, Vector3.LEFT)
	check(game.resource_tree.can_address(game.actor.global_position, game.tree_facing()), "actor is in chop range")
	check(not game._rock_is_target(), "the stone is not the tree target")
	check(game.active_tool() == "axe", "auto-select equips the axe at the tree")
	game.request_tree_contact()
	check(game.resource_tree.strikes == 1, "chop contact reaches the tree")
	game._step_character(1.0 / 60.0, 0.0)
	check(game.active_tool() == "axe" and kit.action == "chop" and motion.action == &"chop"
		and kit._axe.visible and not kit._pick.visible, "chop poses the tall rig with the visible two-handed axe")

	game.actor.position = game.resource_rock.global_position + Vector3(1.1, 0, 0)
	face(game.actor, Vector3.LEFT)
	check(game.resource_rock.can_address(game.actor.global_position, game.tree_facing()), "actor is in mine range")
	check(not game._tree_is_target(), "the tree is not the stone target")
	# The chop timer is still running; a new target must retarget once that swing is not forced.
	game.character_kit.action = ""
	game.character_kit.action_left = 0.0
	check(game.active_tool() == "pickaxe", "auto-select equips the pickaxe at the rock")
	game.request_rock_contact()
	check(game.resource_rock.strikes == 1 and game.resource_rock.phase == "seated", "first mine strike counts and leaves the rock")
	game._step_character(1.0 / 60.0, 0.0)
	check(kit.action == "mine" and motion.action == &"mine" and game.active_tool() == "pickaxe"
		and kit._pick.visible and not kit._axe.visible, "mine poses the tall rig with the visible two-handed pickaxe")
	check(game.ledger.stock.wood == 0, "mining does not grant wood")
	print("Tool autoselect checks: ", checks, ", failures: ", failures)
	quit(0 if failures == 0 else 1)
