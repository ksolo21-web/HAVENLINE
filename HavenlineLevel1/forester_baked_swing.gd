extends RefCounted

## Survivor chop and overhead mine, played from baked skeletal clips.
## v7: the clips are hand-keyed poses (wind-up, top, strike, lodged hold, recovery)
## authored in Blender on the crew_forester_m rig from the Whiteout-style swing spec:
## the tool head is held in its swing plane through the strike, the planted boots
## stay on the ground, hip travel is locked to the actor, and both gloves are
## ## IK-solved onto the haft with the tool rigid in the right palm, so the grip
## cannot slip. Each clip carries its contact phase as animation metadata.
## At runtime the only adjustment is a chest turn that aims the baked contact
## beat at the measured bark or rock face; arms and tool ride on the chest.

const CLIPS := preload("res://assets/settlement_people/survivor_work_clips.res")
const AIM_LIMIT := .70
const RIGHT_FIST := Vector3(0., -1., 0.)
const LUNGE_LIMIT := .16
## Chop finish offset from the bark along the reach (edge corner; the wider blade cheek bites ~3 cm).
const CHOP_BITE := .03
## v7 chop: the bit lands square on the trunk's right flank (bark normal this far round from the
## facing line), so the edge travels into the wood instead of glancing along the front of it.
const CHOP_FLANK_DEG := 70.0
## Trunk radius assumed for the flank strike point when only the bark face point is known.
const BARK_R := .124
## Facing offsets for the baked swings: both strike straight ahead.
const AXE_HEADING := 0.0
const PICK_HEADING := 0.0

static var _contact := {}

## Phase (0..1 of the clip) at which the blade meets the work face.
static func contact(mining: bool) -> float:
	return float(clip(mining).get_meta("contact"))

## Planar distance from the boots to the blade at the contact beat in the baked
## clip (rig metres), plus the short planted-boot lunge the runtime may add; the
## work-face solver budgets reach from it.
static func reach(mining: bool) -> float:
	var tip: Vector3 = clip(mining).get_meta("strike_tip")
	var flank := 0. if mining else BARK_R * (1. - cos(deg_to_rad(CHOP_FLANK_DEG)))
	return Vector2(tip.x, tip.z).length() - flank + LUNGE_LIMIT * .5

## Height of the blade above the boots at the contact beat.
static func strike_height(mining: bool) -> float:
	return (clip(mining).get_meta("strike_tip") as Vector3).y

static func clip(mining: bool) -> Animation:
	return CLIPS.get_animation(&"survivor_mine" if mining else &"survivor_chop")

static func _apply(actor: Node3D, anim: Animation, time: float) -> void:
	var rig: Skeleton3D = actor.skeleton
	var pelvis_rest: Vector3 = anim.get_meta("pelvis_rest")
	for track in anim.get_track_count():
		var bone := rig.find_bone(String(anim.track_get_path(track).get_concatenated_subnames()))
		if bone < 0: continue
		if anim.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			rig.set_bone_pose_rotation(bone, anim.rotation_track_interpolate(track, time))
		elif anim.track_get_type(track) == Animation.TYPE_POSITION_3D:
			rig.set_bone_pose_position(bone, rig.get_bone_rest(bone).origin + anim.position_track_interpolate(track, time) - pelvis_rest)

static func _rig_to_actor(actor: Node3D) -> Transform3D:
	var rig: Skeleton3D = actor.skeleton
	if actor.is_inside_tree() and rig.is_inside_tree():
		return actor.global_transform.affine_inverse() * rig.global_transform
	return actor.body_model.transform * rig.transform

## Tool transform in actor space, taken from the right palm.
static func held_transform(actor: Node3D, mining: bool) -> Transform3D:
	var rig: Skeleton3D = actor.skeleton
	var palm := rig.get_bone_global_pose(actor.bones["Palm.R"])
	return _rig_to_actor(actor) * palm * (clip(mining).get_meta("tool_in_palm") as Transform3D)

static func _contact_pose(actor: Node3D, mining: bool) -> Array:
	var rig: Skeleton3D = actor.skeleton
	var key := "%d:%s" % [rig.get_instance_id(), mining]
	if not _contact.has(key):
		var anim := clip(mining)
		_apply(actor, anim, contact(mining) * anim.length)
		var palm := rig.get_bone_global_pose(actor.bones["Palm.R"])
		var tip: Vector3 = palm * (anim.get_meta("tool_in_palm") as Transform3D) * (preload("res://survivor_tools.gd").PICK_TIP if mining else preload("res://survivor_tools.gd").AXE_EDGE)
		_contact[key] = [rig.get_bone_global_pose(actor.bones.Chest).origin, tip]
	return _contact[key]

static func drive(actor: Node3D, tool: Node3D, phase: float, mining: bool) -> void:
	var rig: Skeleton3D = actor.skeleton
	var anim := clip(mining)
	var aim := Quaternion.IDENTITY
	var lunge := Vector3.ZERO
	if actor.work_strike_point.is_finite():
		var baked: Array = _contact_pose(actor, mining)
		var chest_at: Vector3 = baked[0]
		var tip_at: Vector3 = baked[1]
		var target: Vector3 = actor.actor_point_to_rig(actor.to_local(actor.work_strike_point))
		# Finish just beyond the measured surface so the swept blade crosses it. The chop
		# aims the edge corner just shy of the bark: the wider blade middle then bites
		# a few centimetres and stays lodged instead of cutting through.
		if mining:
			target += Vector3(target.x, 0., target.z).normalized() * .015
		else:
			# Move the aim from the bark face point round to the right flank, then bite along the
			# flank's inward normal so the edge enters square to the bark.
			var inward := Vector3(target.x, 0., target.z).normalized()
			var centre := target + inward * BARK_R
			var outward := Basis(Vector3.UP, deg_to_rad(CHOP_FLANK_DEG)) * (-inward)
			target = centre + outward * (BARK_R - CHOP_BITE)
		# A face beyond the baked reach gets a short weight shift over the
		# front boot; both boots stay planted and the legs re-solve.
		var short := (target - chest_at).length() - (tip_at - chest_at).length() + (.03 if mining else 0.)
		var ahead := Vector3(target.x - chest_at.x, 0., target.z - chest_at.z).normalized()
		if short > 0.: lunge = ahead * minf(short, LUNGE_LIMIT)
		var pivot: Vector3 = chest_at + lunge
		var from: Vector3 = (tip_at - chest_at).normalized()
		var to: Vector3 = (target - pivot).normalized()
		var turn := Quaternion(from, to)
		var angle := turn.get_angle()
		if angle > AIM_LIMIT: turn = Quaternion.IDENTITY.slerp(turn, AIM_LIMIT / angle)
		var p := clampf(phase, 0., 1.)
		var c := contact(mining)
		# The chop winds up over the right shoulder unaimed; the aim turn only lands on the downswing.
		# The chop lets go of the aim and lunge right after the lodged beat so the pull-free path stays the baked one (clear of the trunk).
		# v7: both clips hold the head lodged after contact (chop to ~c+.20, mine to ~c+.27), so the aim is kept through the hold.
		var weight := (smoothstep(c - .42, c - .08, p) * (1. - smoothstep(c + .28, minf(c + .42, 1.), p))) if mining else (smoothstep(c - .16, c - .04, p) * (1. - smoothstep(c + .20, minf(c + .28, 1.), p)))
		aim = Quaternion.IDENTITY.slerp(turn, weight)
		lunge *= smoothstep(c - .22, c - .02, p) * ((1. - smoothstep(c + .28, minf(c + .42, 1.), p)) if mining else (1. - smoothstep(c + .20, minf(c + .28, 1.), p)))
	rig.position = Vector3.ZERO
	_apply(actor, anim, clampf(phase, 0., 1.) * anim.length)
	actor._keep_chest_above_hips()
	if not lunge.is_zero_approx(): _lunge(actor, lunge)
	if aim != Quaternion.IDENTITY:
		var chest: int = actor.bones.Chest
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(chest))
		var turned := Basis(aim) * rig.get_bone_global_pose(chest).basis
		rig.set_bone_pose_rotation(chest, (parent.basis.inverse() * turned).get_rotation_quaternion())
	tool.transform = held_transform(actor, mining)

static func _lunge(actor: Node3D, shift: Vector3) -> void:
	var rig: Skeleton3D = actor.skeleton
	var planted := {}
	for side in ["L", "R"]:
		planted[side] = [rig.get_bone_global_pose(actor.bones["Foot." + side]), rig.get_bone_global_pose(actor.bones["Shin." + side]).origin - rig.get_bone_global_pose(actor.bones["Thigh." + side]).origin]
	var pelvis: int = actor.bones.Pelvis
	rig.set_bone_pose_position(pelvis, rig.get_bone_pose_position(pelvis) + shift)
	for side in ["L", "R"]:
		var thigh: int = actor.bones["Thigh." + side]
		var shin: int = actor.bones["Shin." + side]
		var foot: int = actor.bones["Foot." + side]
		var ankle: Vector3 = planted[side][0].origin
		var hip := rig.get_bone_global_pose(thigh).origin
		var upper := rig.get_bone_rest(shin).origin.length()
		var lower := rig.get_bone_rest(foot).origin.length()
		var reach := ankle - hip
		var distance := clampf(reach.length(), .05, upper + lower - .001)
		var axis := reach.normalized()
		var along := (upper * upper - lower * lower + distance * distance) / (2. * distance)
		var bend: Vector3 = planted[side][1].slide(axis).normalized()
		var knee := hip + axis * along + bend * sqrt(maxf(0., upper * upper - along * along))
		var thigh_pose := rig.get_bone_global_pose(thigh)
		var turn := Quaternion((rig.get_bone_global_pose(shin).origin - hip).normalized(), (knee - hip).normalized())
		rig.set_bone_global_pose(thigh, Transform3D(Basis(turn) * thigh_pose.basis, hip))
		var shin_pose := rig.get_bone_global_pose(shin)
		turn = Quaternion((rig.get_bone_global_pose(foot).origin - shin_pose.origin).normalized(), (hip + axis * distance - shin_pose.origin).normalized())
		rig.set_bone_global_pose(shin, Transform3D(Basis(turn) * shin_pose.basis, shin_pose.origin))
		rig.set_bone_global_pose(foot, Transform3D(planted[side][0].basis, rig.get_bone_global_pose(foot).origin))

## Largest distance between a gloved fist and its haft point (metres).
static func grip_error(actor: Node3D, mining: bool) -> float:
	var rig: Skeleton3D = actor.skeleton
	var anim := clip(mining)
	var to_actor := _rig_to_actor(actor)
	var reach: float = anim.get_meta("hand_length")
	var held := held_transform(actor, mining)
	var right := rig.get_bone_global_pose(actor.bones["Palm.R"])
	var left := rig.get_bone_global_pose(actor.bones["Palm.L"])
	var right_haft := held * ((anim.get_meta("tool_in_palm") as Transform3D).affine_inverse() * (RIGHT_FIST * reach))
	var left_haft := held * (anim.get_meta("left_grip") as Vector3)
	if anim.has_meta("left_grip_near"):
		var near: Vector3 = anim.get_meta("left_grip_near")
		var far: Vector3 = anim.get_meta("left_grip_far")
		# Use the nearest point on the allowed slide segment (near..far) so a top hand that travels is not a grip failure.
		var axis := (far - near).normalized()
		var fist_actor: Vector3 = to_actor * (left * (RIGHT_FIST * reach))
		var along: float = clampf((held.affine_inverse() * fist_actor - near).dot(axis), 0., near.distance_to(far))
		left_haft = held * (near + axis * along)
	return maxf((to_actor * (right * (RIGHT_FIST * reach))).distance_to(right_haft), (to_actor * (left * (RIGHT_FIST * reach))).distance_to(left_haft))
