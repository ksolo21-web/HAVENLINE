extends RefCounted
## Two-handed axe and pickaxe on the existing Character 1 rig.
const Select = preload("res://tool_select.gd")
const Locomotion = preload("res://orbit_locomotion.gd")
const Motion = preload("res://field_character_motion.gd")
const AXE_SCENE = preload("res://assets/tools/axe.glb")
const PICK_SCENE = preload("res://assets/tools/pickaxe.glb")
const MOVE_MIN := 0.08

var ready := false
var equipped := ""
var action := ""
var action_left := 0.0
var locomotion := Locomotion.new()
var _motion := Motion.new()
var _axe: Node3D
var _pick: Node3D
var _sheath: BoneAttachment3D
var _sockets: Dictionary = {}
var _actor: Node3D
var _host: Node

func install(host: Node, visual: Node3D, _unused) -> bool:
	if ready or not is_instance_valid(visual):
		return ready
	_actor = visual.get_parent() as Node3D
	_host = host
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/character1_sockets.json"))
	if _actor == null or typeof(parsed) != TYPE_DICTIONARY:
		return false
	if not locomotion.bind(visual) or not _motion.bind(_actor, visual, null):
		return false
	# The grip distances are measurements on the unchanged axe and pick meshes.
	_sockets = parsed
	_sheath = BoneAttachment3D.new()
	_sheath.name = "RehearsalToolSheath"
	_sheath.bone_name = "Spine"
	_motion.rig.add_child(_sheath)
	var offset: Array = _sockets.sheath_local
	_sheath.position = Vector3(float(offset[0]), float(offset[1]), float(offset[2]))
	_axe = _host_tool(host, AXE_SCENE, "TwoHandAxe")
	_pick = _host_tool(host, PICK_SCENE, "TwoHandPickaxe")
	ready = _axe != null and _pick != null
	return ready

func resolve_tool(tree_ready: bool, rock_ready: bool) -> String:
	if action == "mine" or (rock_ready and not tree_ready and action != "chop"):
		return Select.for_target("rock")
	if action == "chop" or tree_ready:
		return Select.for_target("tree")
	if action == "carry":
		return Select.for_target("tree")
	return ""

func begin_action(name: String, at := Vector3.INF) -> void:
	if not ready or name not in ["chop", "mine"]:
		return
	action = name
	action_left = float(Motion.CLIPS[StringName(name)][0])
	if not at.is_finite():
		at = _actor.to_global(Vector3(0.0, 0.0, 1.0))
	_motion.contact(StringName(name), at)

func drive(dt: float, speed: float, grounded: bool, tree_ready: bool, rock_ready: bool, carrying: bool) -> void:
	if not ready:
		return
	_motion.clear_pose()
	locomotion.observe(speed, grounded, dt)
	action_left = maxf(action_left - dt, 0.0)
	var moving := grounded and speed >= MOVE_MIN
	if action_left == 0.0:
		if not moving and tree_ready and is_instance_valid(_host.resource_tree):
			_hold("chop", &"chop", _host.resource_tree.global_position)
		elif not moving and rock_ready and is_instance_valid(_host.resource_rock):
			_hold("mine", &"mine", _host.resource_rock.global_position)
		elif not moving and carrying:
			_hold("carry", &"deposit", _actor.to_global(Vector3(0.0, 0.95, 0.4)))
		else:
			action = ""
			_motion.cancel()
	_motion.advance(dt, speed, not action.is_empty())
	equipped = resolve_tool(tree_ready, rock_ready)
	_place(action.is_empty())

func _hold(name: String, pose: StringName, target: Vector3) -> void:
	if _motion.has_contact:
		_motion.cancel()
	action = name
	_motion.aim(pose, target, name, Vector2(0.0, 1.0), 1.0)

func _place(sheathed: bool) -> void:
	_axe.hide()
	_pick.hide()
	var tool: Node3D = _axe if equipped == "axe" else (_pick if equipped == "pickaxe" else null)
	if tool == null:
		return
	if sheathed or action.is_empty():
		_stick(tool, _sheath.global_transform, 0.72)
		tool.show()
		return
	var hands := _motion.sockets()
	var lower: Vector3 = hands.right_hand
	var upper: Vector3 = hands.left_hand
	if lower.y > upper.y:
		var swap := lower
		lower = upper
		upper = swap
	var span := upper - lower
	if span.length() < 0.05:
		_stick(tool, _sheath.global_transform, 0.95)
		tool.show()
		return
	var axis := span.normalized()
	# Keep a readable tool length. The haft still runs through both palms.
	var scale := 0.95 / 0.70
	var grips: Array = _sockets.axe_grip_y if equipped == "axe" else _sockets.pick_grip_y
	var grip_mid := (float(grips[0]) + float(grips[1])) * 0.5
	var hands_mid := (lower + upper) * 0.5
	var side := axis.cross(Vector3.FORWARD)
	if side.length() < 0.001:
		side = axis.cross(Vector3.RIGHT)
	side = side.normalized()
	tool.top_level = true
	tool.global_position = hands_mid - axis * grip_mid * scale + side * 0.08
	tool.global_basis = _basis_y(axis)
	tool.scale = Vector3.ONE * scale
	_lift_clear_of_snow(tool)
	tool.show()

func _stick(tool: Node3D, xform: Transform3D, length: float) -> void:
	tool.top_level = true
	tool.global_position = xform.origin
	var up := xform.basis.y.normalized()
	if up.length() < 0.2:
		up = Vector3.UP
	tool.global_basis = _basis_y(up)
	tool.scale = Vector3.ONE * (length / 0.70)
	_lift_clear_of_snow(tool)

func _lift_clear_of_snow(tool: Node3D) -> void:
	# A shaft that follows a low or sideways bone leaves only the head above
	# the snow. Raise the whole mesh so the haft is visible with the head.
	if not is_instance_valid(_actor): return
	var box := _mesh_bounds(tool)
	if not box.has_volume(): return
	var world_box := tool.global_transform * box
	var floor_y := _actor.global_position.y + 0.12
	if world_box.position.y < floor_y:
		tool.global_position.y += floor_y - world_box.position.y

func _mesh_bounds(tool: Node3D) -> AABB:
	var combined := AABB()
	var first := true
	var parts := tool.find_children("*", "MeshInstance3D", true, false)
	if tool is MeshInstance3D: parts.append(tool)
	for part: MeshInstance3D in parts:
		var local := tool.global_transform.affine_inverse() * part.global_transform
		var box := local * part.get_aabb()
		combined = box if first else combined.merge(box)
		first = false
	return combined

func _basis_y(y_axis: Vector3) -> Basis:
	var x_axis := y_axis.cross(Vector3.FORWARD)
	if x_axis.length() < 0.001:
		x_axis = y_axis.cross(Vector3.RIGHT)
	x_axis = x_axis.normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	return Basis(x_axis, y_axis.normalized(), z_axis)

func _host_tool(host: Node, scene: PackedScene, node_name: String) -> Node3D:
	var tool := scene.instantiate() as Node3D
	if tool == null:
		return null
	tool.name = node_name
	host.add_child(tool)
	tool.top_level = true
	tool.hide()
	return tool
