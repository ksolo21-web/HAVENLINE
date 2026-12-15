extends Node3D
## Settlement bodies share the authored 1.90 m skeleton.
const PORTRAITS := {
	"crew_forester_m": preload("res://assets/settlement_people/crew_forester_m.glb"),
	"crew_hauler_f": preload("res://assets/settlement_people/crew_hauler_f.glb"),
	"crew_ballista_m": preload("res://assets/settlement_people/crew_ballista_m.glb"),
	"cust_bald_m": preload("res://assets/settlement_people/cust_bald_m.glb"),
	"cust_brown_f": preload("res://assets/settlement_people/cust_brown_f.glb"),
	"cust_bun_f": preload("res://assets/settlement_people/cust_bun_f.glb"),
}
const WORK_SPACE_SCALE := 1.90 / 1.50
const CHOP_SECONDS := 1.0
## v7 hand-keyed clips: chop loop 1.0 s (contact 0.50 s, lodged to 0.70 s), mine loop 1.1 s (contact 0.53 s, lodged to 0.83 s).
const MINE_SECONDS := 1.1
const CHOP_HIT_FROM := .40
const CHOP_HIT_TO := .75
const MINE_HIT_FROM := .43
const MINE_HIT_TO := .85
const EQUIP_SECONDS := .54
const STOW_SECONDS := .48
const PARKED_TOOL := Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP)
const RESTING_SLEEVE := .27
const ApprovedTools := preload("res://weapon_orbit.gd")
const ToolStaging := preload("res://forester_tool_staging.gd")
const HarvestPose := preload("res://forester_harvest_pose.gd")
const BakedSwing := preload("res://forester_baked_swing.gd")
const WorkSwing := preload("res://forester_work_swing.gd")
const ToolContacts := preload("res://orbit_head_contacts.gd")
const SurvivorTools := preload("res://survivor_tools.gd")
var skeleton: Skeleton3D
var mining_tool: Node3D
var tool: Node3D
var bundle: Node3D
var bones := {}
var mode := ""
var pose_progress := 0.0
var body_model: Node3D
var identity := ""
var forester_gait: RefCounted
var work_strike_point := Vector3.INF
var tool_pose: Callable
var harvest_transition := ""
var harvest_from: Array[Transform3D]
var harvest_to: Array[Transform3D]
var harvest_from_origin: Vector3
var harvest_to_origin: Vector3

func configure(id: String) -> void:
	if not PORTRAITS.has(id) or skeleton: return
	identity = id
	var model: Node3D = PORTRAITS[id].instantiate()
	add_child(model)
	body_model = model
	skeleton = model.find_children("*","Skeleton3D",true,false)[0]
	var surface: MeshInstance3D = model.find_children("*","MeshInstance3D",true,false)[0]
	for i in skeleton.get_bone_count():
		bones[String(skeleton.get_bone_name(i))] = i
	if id.begins_with("crew_"):
		forester_gait=preload("res://forester_gait.gd").new()
		forester_gait.bind(skeleton)
		forester_gait.calibrate_soles(surface)
		forester_gait.tread.bind(surface,skeleton)
		tool = SurvivorTools.AXE.instantiate()
		add_child(tool)
		tool.hide()
		mining_tool = SurvivorTools.PICK.instantiate()
		add_child(mining_tool)
		mining_tool.hide()
		bundle = preload("res://field_art.gd").make("wood")
		add_child(bundle)
		bundle.position = Vector3(0,.735,.30)
		bundle.hide()
	pose("idle",0)

func actor_point_to_rig(point: Vector3) -> Vector3:
	return skeleton.to_local(to_global(point))

func rig_point_to_actor(point: Vector3) -> Vector3:
	return to_local(skeleton.to_global(point))

func rig_length_scale() -> float:
	return (global_transform.affine_inverse() * skeleton.global_transform).basis.y.length()

func travel_pose(phase: float, pace: float, loaded: bool) -> void:
	if not forester_gait: return
	pose("travel",phase)
	var u := phase*TAU
	# The wrist trails the upper arm as the elbow passes the ribcage.
	var stride := cos(u)
	var run := smoothstep(.85,5.8,pace)
	var power := smoothstep(0.,.8,pace)
	var forward := (lerpf(.008,.016,run) + (.005 if loaded else 0.)) * power
	_bend("Pelvis",forward*.4,-.105*stride*power,.017*sin(u)*power)
	_bend("Chest",forward,.15*stride*power,-.025*sin(u)*power)
	_keep_chest_above_hips()
	_bend("Head",-forward*.57,-.055*stride*power)
	for side in ["L","R"]:
		var sign_x := 1. if side == "L" else -1.
		var sweep := stride*sign_x
		var arm_swing := lerpf(.32,.72,run)*(.78 if loaded else 1.)
		var rest_roll := -.06 if tool_pose.is_valid() else RESTING_SLEEVE
		_bend("UpperArm."+side, arm_swing*sweep*power, -.035*sign_x, lerpf(rest_roll, -.06, power)*sign_x)
		var elbow := cos(u-.27)*sign_x
		var rest_flex := -.21 if tool_pose.is_valid() else -.13
		_bend("Forearm."+side, lerpf(rest_flex, -.21, power) - run*.50 + .16*elbow*power)
	# Start from the planted work stance. At low speed a full stride would
	# teleport both boots to their walk-cycle positions on the first tick.
	var stride_weight := 1. if tool_pose.is_valid() else smoothstep(.035, 1.05, pace)
	forester_gait.update(phase, pace > .035, pace, stride_weight)
	if not tool_pose.is_valid() and power < 1.:
		_relax_right_glove(1. - power)

func _bend(bone: String, x: float, y: float = 0, z: float = 0) -> void:
	skeleton.set_bone_pose_rotation(bones[bone],Quaternion.from_euler(Vector3(x,y,z)))

func _relax_right_glove(weight: float) -> void:
	var right: int = bones["Palm.R"]
	var hand := skeleton.get_bone_global_pose(right)
	hand.basis = hand.basis.orthonormalized().slerp(Basis.IDENTITY, weight)
	skeleton.set_bone_global_pose(right, hand)

func _harvest_bone_poses() -> Array[Transform3D]:
	var joints: Array[Transform3D] = []
	for joint in skeleton.get_bone_count():
		joints.append(skeleton.get_bone_pose(joint))
	return joints

func change_harvesting_grip(mining: bool, drawing: bool, amount: float) -> void:
	var action := "mine" if mining else "chop"
	var held := mining_tool if mining else tool
	var transition := action if drawing else "stow"
	if harvest_transition != transition:
		harvest_from = _harvest_bone_poses()
		harvest_from_origin = skeleton.position
		pose(action if drawing else "idle", 0., drawing)
		harvest_to = _harvest_bone_poses()
		harvest_to_origin = skeleton.position
		harvest_transition = transition

	var stage_edge := .16 / EQUIP_SECONDS if drawing else .34 / STOW_SECONDS
	var stage := clampf(inverse_lerp(stage_edge, 1., amount), 0., 1.) if drawing else clampf(amount/stage_edge, 0., 1.)
	var grasp_weight := smoothstep(0., stage_edge, amount) if drawing else 1. - smoothstep(stage_edge, 1., amount)
	var progress := smoothstep(0., 1., stage)
	skeleton.position = harvest_from_origin.lerp(harvest_to_origin, progress)
	for joint in skeleton.get_bone_count():
		skeleton.set_bone_pose(joint, harvest_from[joint].interpolate_with(harvest_to[joint], progress))

	# Both tools move on their measured staging paths. The wrist follows
	# the shaft, and eases into its grip while the tool is still parked.
	var grip_pose := ToolStaging.at(stage, mining, drawing)
	var tool_transform: Transform3D = grip_pose[0]
	tool_transform.origin *= WORK_SPACE_SCALE
	if not mining and work_strike_point.is_finite():
		# Keep the drawn axe behind the trunk face until the strike starts.
		var bark := to_local(work_strike_point).slide(Vector3.UP)
		var direction := bark.normalized()
		var edge := -INF
		for vertex: Vector3 in axe_hull():
			edge = maxf(edge, (tool_transform * vertex).dot(direction))
		tool_transform.origin -= direction * maxf(0.0, edge - bark.length() + .06)
	var gear_axis := tool_transform.basis.orthonormalized()
	var turn: Vector3 = grip_pose[2]
	var anchor: Vector3 = grip_pose[1]
	var glove := Basis(gear_axis.y, -gear_axis.z, -gear_axis.x) * Basis(Vector3.RIGHT, turn.y)
	var marker: Vector3 = HarvestPose.PICK_GRIPS[1] if mining else HarvestPose.AXE_GRIPS[1]
	var engaged := smoothstep(0., 1., stage) if drawing else 1. - smoothstep(0., 1., stage)
	if mining:
		marker.y = lerpf(-.93, marker.y, engaged)
	else:
		marker.y += .31 * smoothstep(.46, .73, engaged) * (1. - smoothstep(.93, 1., engaged))
	marker.y += turn.z
	var wrist := actor_point_to_rig(tool_transform * marker) - glove * anchor
	var joints := [int(bones["UpperArm.R"]), int(bones["Forearm.R"]), int(bones["Palm.R"])]
	var ordinary: Array[Transform3D] = []
	for joint in joints:
		ordinary.append(skeleton.get_bone_pose(joint))
	HarvestPose._fit_arm(self, "R", wrist, glove, turn.x)
	for i in joints.size():
		var joint: int = joints[i]
		skeleton.set_bone_pose(joint, ordinary[i].interpolate_with(skeleton.get_bone_pose(joint), grasp_weight))
	held.transform = tool_transform
	held.visible = amount >= stage_edge if drawing else amount < stage_edge
	if tool and tool != held: tool.visible = false
	if mining_tool and mining_tool != held: mining_tool.visible = false
	if amount >= 1.:
		pose(action if drawing else "idle", 0., drawing)

func pose(action: String, phase: float, harvesting := false) -> void:
	if not skeleton: return
	harvest_transition = ""
	pose_progress = phase
	if action != mode:
		skeleton.reset_bone_poses()
		mode = action
	if tool: tool.visible = mode == "chop"
	if mining_tool: mining_tool.visible = mode == "mine"
	if bundle: bundle.visible = mode == "carry"
	var angle := fposmod(phase,1.0)*TAU
	if mode in ["chop","mine"]:
		if not forester_gait: return
		var mining := mode == "mine"
		var held := mining_tool if mining else tool
		if harvesting and not tool_pose.is_valid():
			BakedSwing.drive(self, held, phase, mining)
		else:
			if not work_strike_point.is_finite(): return
			var target := to_local(work_strike_point)
			WorkSwing.drive(self, held, phase, mining, target)
			if tool_pose.is_valid(): tool_pose.call(held, mining, phase)
		return
	if mode == "receive":
		var reach := sin(clampf(phase,0.,1.)*PI)
		skeleton.position = Vector3.ZERO
		_bend("Chest",0.0 if identity.begins_with("cust_") else .0175*reach)
		_keep_chest_above_hips()
		_bend("Head",.165*reach)
		for side in ["L","R"]:
			var sign_x := 1. if side == "L" else -1.
			_bend("UpperArm."+side,-.92*reach,.09*sign_x*reach,-.14*sign_x*reach)
			_bend("Forearm."+side,-.18-.63*reach,-.24*sign_x*reach,.11*sign_x*reach)
		return
	if mode == "travel": return
	var moving := mode in ["walk","carry"]
	var stride := sin(angle) if moving else 0.
	var sway := cos(angle) if moving else 0.
	var lift := .018*(1.-cos(angle*2.)) if moving else .006*sin(angle)
	skeleton.position = Vector3(.013*sway,lift,0)
	var guest := identity.begins_with("cust_")
	_bend("Pelvis",.012,-.095*stride,.025*sway)
	_bend("Chest",0.0 if guest else .010+.008*cos(angle),.16*stride,-.035*sway)
	_keep_chest_above_hips()
	_bend("Head",-.02,-.055*stride,.018*sway)
	for side in ["L","R"]:
		var sign_x := 1. if side == "L" else -1.
		var step := stride*sign_x
		var recovery := maxf(0.,cos(angle)*sign_x)
		_bend("Thigh."+side,-.56*step-.11*recovery,.012*sign_x,0)
		_bend("Shin."+side,.10+.74*recovery if moving else .025)
		_bend("Foot."+side,.34*step-.35*recovery if moving else -.022)
		if mode == "carry":
			_bend("UpperArm."+side,-.68,.06*sign_x,-.22*sign_x)
			_bend("Forearm."+side,-.79,-.60*sign_x,.24*sign_x)
		else:
			var resting_sleeve := RESTING_SLEEVE if forester_gait and mode == "idle" and not tool_pose.is_valid() else -.015
			_bend("UpperArm."+side,.34*step,-.03*sign_x,resting_sleeve*sign_x)
			_bend("Forearm."+side,-.13-.17*maxf(-step,0.))

	if forester_gait:
		forester_gait.update(phase,moving)
		if mode == "idle" and not tool_pose.is_valid():
			_relax_right_glove(1.)
		if mode == "carry":
			_hold_bundle()

# Keep the two gloved palms on opposite lower log ends as the torso rises
# and falls. Grip positions are in the character's space, like the bundle.
func _hold_bundle() -> void:
	for side in ["L","R"]:
		var sign_x := 1.0 if side=="L" else -1.0
		var arm: int = bones["UpperArm."+side]
		var forearm: int = bones["Forearm."+side]
		var hand: int = bones["Palm."+side]
		var shoulder := skeleton.get_bone_global_pose(arm).origin
		var upper := skeleton.get_bone_rest(forearm).origin
		var lower := skeleton.get_bone_rest(hand).origin
		var palm := actor_point_to_rig(Vector3(sign_x*.235,.823,.293))
		var reach := palm-shoulder
		var distance := clampf(reach.length(),.001,upper.length()+lower.length()-.001)
		var axis := reach.normalized()
		var along := (upper.length_squared()-lower.length_squared()+distance*distance)/(2.*distance)
		var bend := Vector3(sign_x*.65,-.65,-.55).slide(axis).normalized()
		var elbow := shoulder+axis*along+bend*sqrt(maxf(0.,upper.length_squared()-along*along))
		var arm_basis := Basis(Quaternion(upper.normalized(),(elbow-shoulder).normalized()))
		var fore_basis := Basis(Quaternion(lower.normalized(),(palm-elbow).normalized()))
		skeleton.set_bone_global_pose(arm,Transform3D(arm_basis,shoulder))
		skeleton.set_bone_global_pose(forearm,Transform3D(fore_basis,elbow))
		skeleton.set_bone_global_pose(hand,Transform3D(fore_basis,palm))

func _keep_chest_above_hips() -> void:
	if not is_inside_tree(): return
	var hips: int = bones.get("Pelvis", -1)
	var chest: int = bones.get("Chest", -1)
	if hips < 0 or chest < 0: return
	# The imported bodies have different rest offsets along the torso. Align
	# the chest pivot while preserving its authored shoulder rotations and
	# the leg chain driven by the pelvis.
	var pelvis_axes := skeleton.global_basis * Basis(skeleton.get_bone_pose_rotation(hips))
	var direction := pelvis_axes * skeleton.get_bone_rest(chest).origin
	var up := maxf(0.001, direction.y)
	var span := up * tan(deg_to_rad(1.95))
	var forward := global_basis.z.slide(Vector3.UP).normalized()
	var right := Vector3.UP.cross(forward)
	var pivot := Vector3.UP * up
	pivot += forward * clampf(direction.dot(forward), -span, span)
	pivot += right * clampf(direction.dot(right), -span, span)
	var offset := pelvis_axes.inverse() * pivot
	if not skeleton.get_bone_pose_position(chest).is_equal_approx(offset):
		skeleton.set_bone_pose_position(chest, offset)

func blade_points() -> PackedVector3Array:
	var result := PackedVector3Array()
	if mode=="mine" and mining_tool:
		for vertex: Vector3 in pick_hull(): result.append(mining_tool.global_transform*vertex)
	elif mode=="chop" and tool:
		for vertex: Vector3 in axe_hull(): result.append(tool.global_transform*vertex)
	return result

## Survivors hold the survivor-sized tools; the Character 1 companion display swaps in the player's approved tools.
func use_player_tools(enabled: bool) -> void:
	if not tool or not mining_tool: return
	var axe_scene: PackedScene = ApprovedTools.AXE if enabled else SurvivorTools.AXE
	if tool.scene_file_path == axe_scene.resource_path: return
	for pair in [["tool", axe_scene], ["mining_tool", ApprovedTools.PICK if enabled else SurvivorTools.PICK]]:
		var previous: Node3D = get(pair[0])
		var fresh: Node3D = (pair[1] as PackedScene).instantiate()
		add_child(fresh)
		fresh.transform = previous.transform
		fresh.visible = previous.visible
		set(pair[0], fresh)
		previous.queue_free()

func axe_hull() -> Array:
	return ToolContacts.AXE if tool and tool.scene_file_path == ApprovedTools.AXE.resource_path else SurvivorTools.AXE_HULL

func pick_hull() -> Array:
	return ToolContacts.PICKAXE if mining_tool and mining_tool.scene_file_path == ApprovedTools.PICK.resource_path else SurvivorTools.PICK_HULL
