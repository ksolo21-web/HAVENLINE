extends SceneTree
## A8: at the farthest mining reach the palm target can sit beyond the arm.
## forester_harvest_pose._fit_arm must keep both arm segments at their rest
## lengths (no forearm stretch) and still land exactly on reachable targets.

const Pose := preload("res://forester_harvest_pose.gd")
const UPPER := 0.24
const LOWER := 0.22
var failures: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func make_actor() -> Node3D:
	var source := GDScript.new()
	source.source_code = "extends Node3D\nvar skeleton: Skeleton3D\nvar bones := {}\n"
	source.reload()
	var actor: Node3D = source.new()
	var rig := Skeleton3D.new()
	actor.add_child(rig)
	root.add_child(actor)
	for side in ["L", "R"]:
		var sign_ := 1.0 if side == "L" else -1.0
		var arm := rig.get_bone_count()
		rig.add_bone("UpperArm." + side)
		rig.set_bone_rest(arm, Transform3D(Basis(), Vector3(sign_ * 0.18, 1.42, 0.0)))
		rig.add_bone("Forearm." + side)
		rig.set_bone_parent(arm + 1, arm)
		rig.set_bone_rest(arm + 1, Transform3D(Basis(), Vector3(0.0, UPPER, 0.0)))
		rig.add_bone("Palm." + side)
		rig.set_bone_parent(arm + 2, arm + 1)
		rig.set_bone_rest(arm + 2, Transform3D(Basis(), Vector3(0.0, LOWER, 0.0)))
		for i in 3:
			actor.bones[rig.get_bone_name(arm + i)] = arm + i
	rig.reset_bone_poses()
	actor.skeleton = rig
	return actor


func run() -> void:
	var actor := make_actor()
	var rig: Skeleton3D = actor.skeleton
	var worst_stretch := 0.0
	var worst_miss := 0.0
	for side in ["L", "R"]:
		var shoulder := rig.get_bone_global_pose(actor.bones["UpperArm." + side]).origin
		for ratio: float in [0.5, 0.8, 0.95, 0.998, 1.05, 1.2, 1.5]:
			var target: Vector3 = shoulder + Vector3(0.3, -0.5, 0.8).normalized() * (UPPER + LOWER) * ratio
			Pose._fit_arm(actor, side, target, Basis(), 0.0)
			var elbow := rig.get_bone_global_pose(actor.bones["Forearm." + side]).origin
			var palm := rig.get_bone_global_pose(actor.bones["Palm." + side]).origin
			var stretch := maxf(absf(palm.distance_to(elbow) - LOWER), absf(elbow.distance_to(shoulder) - UPPER))
			worst_stretch = maxf(worst_stretch, stretch)
			if stretch > 0.001: failures.append("%s ratio %.3f stretches an arm segment by %.1f mm" % [side, ratio, stretch * 1000.0])
			if ratio < 0.99:
				worst_miss = maxf(worst_miss, palm.distance_to(target))
				if palm.distance_to(target) > 0.001: failures.append("%s ratio %.3f misses a reachable grip" % [side, ratio])
	print("A8_MINING_REACH ", JSON.stringify({"worst_segment_stretch_mm": worst_stretch * 1000.0,
		"worst_reachable_miss_mm": worst_miss * 1000.0, "failures": failures}))
	actor.free()
	quit(0 if failures.is_empty() else 1)
