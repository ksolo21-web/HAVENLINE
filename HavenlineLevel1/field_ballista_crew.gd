extends Node3D
## A fixed emplacement crew member operates in the turning deck's space.
const LegPose := preload("res://forester_gait.gd")
const DEFENDER = preload("res://assets/settlement_people/crew_ballista_m.glb")
var windlass: Node3D
var right_handle: Node3D
var left_handle: Node3D
var rig: Skeleton3D
var bones := {}
var leg_pose := LegPose.new()

func _ready() -> void:
	windlass = get_parent().find_child("RightWindlass",true,false)
	right_handle = windlass.find_child("RightWindlassHandle",true,false)
	left_handle = get_parent().find_child("LeftBreechControlHandle",true,false)
	var body := DEFENDER.instantiate() as Node3D
	add_child(body)
	rig = body.find_children("*", "Skeleton3D", true, false)[0]
	for index in rig.get_bone_count():
		bones[String(rig.get_bone_name(index))] = index
	leg_pose.bind(rig)

func grip_position(side: String) -> Vector3:
	return right_handle.global_position if side == "R" else left_handle.global_position

func operate(_bow: Node3D, draw: float, kick: float, breath: float) -> void:
	if not rig:
		return
	windlass.rotation.x = -1.55 * draw
	# The work stance lowers the hips to the deck controls at native scale.
	# Re-seat the feet at their unit-scale rests before solving the arms.
	var pelvis: int = bones.Pelvis
	rig.set_bone_pose_rotation(bones.Pelvis,Quaternion.from_euler(Vector3(.018,0.,0.)))
	rig.set_bone_pose_position(pelvis, rig.get_bone_rest(pelvis).origin - Vector3.UP * .60)
	for leg: Array in leg_pose.legs:
		leg_pose._seat_leg(leg, rig.get_bone_global_rest(leg[2]).origin, 0.0, 0.0)
	var lean := .075 + .025 * draw - .035 * kick
	var chest_rest := rig.get_bone_rest(bones.Chest).origin
	rig.set_bone_pose_position(bones.Chest,Basis(Vector3.RIGHT,lean)*chest_rest)
	rig.set_bone_pose_rotation(bones.Chest,Quaternion.from_euler(Vector3(lean+.013*breath,.018*draw,0.)))
	rig.set_bone_pose_rotation(bones.Head,Quaternion.from_euler(Vector3(-lean*.65,-.025,0.)))
	_place_palm("R",grip_position("R"))
	_place_palm("L",grip_position("L"))

func _place_palm(side: String, grip: Vector3) -> void:
	var arm: int = bones["UpperArm."+side]
	var forearm: int = bones["Forearm."+side]
	var hand: int = bones["Palm."+side]
	var shoulder := rig.get_bone_global_pose(arm).origin
	var upper := rig.get_bone_rest(forearm).origin
	var lower := rig.get_bone_rest(hand).origin
	var delta := rig.to_local(grip)-shoulder
	var axis := delta.normalized()
	var reach := clampf(delta.length(),.01,upper.length()+lower.length()-.001)
	var along := (upper.length_squared()-lower.length_squared()+reach*reach)/(2.*reach)
	var side_sign := 1. if side=="L" else -1.
	var bend := Vector3(side_sign*.72,-.7,-.6).slide(axis).normalized()
	var elbow := shoulder+axis*along+bend*sqrt(maxf(0.,upper.length_squared()-along*along))
	var palm := shoulder+axis*reach
	var upper_basis := Basis(Quaternion(upper.normalized(),(elbow-shoulder).normalized()))
	var lower_basis := Basis(Quaternion(lower.normalized(),(palm-elbow).normalized()))
	rig.set_bone_global_pose(arm, Transform3D(upper_basis,shoulder))
	rig.set_bone_global_pose(forearm, Transform3D(lower_basis,elbow))
	rig.set_bone_global_pose(hand, Transform3D(lower_basis,palm))
