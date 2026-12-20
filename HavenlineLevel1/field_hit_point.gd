extends RefCounted
## All distances and the returned surface point/normal are in world metres.
const TOOL_REACH := .95 * .50
const ResourceRules = preload("res://resource_tree.gd")

static func profile(height: float, rig: Skeleton3D = null, feet := Vector3.ZERO) -> Dictionary:
	var result := {"height":height, "shoulder":height * .81, "arm":height * .34, "hip":height * .53}
	if not rig: return result
	var upper := rig.find_bone("UpperArm.R")
	var lower := rig.find_bone("Forearm.R")
	var hand := rig.find_bone("Hand.R")
	if hand < 0: hand = rig.find_bone("Palm.R")
	if upper < 0 or lower < 0 or hand < 0: return result
	var shoulder := rig.to_global(rig.get_bone_global_rest(upper).origin)
	var elbow := rig.to_global(rig.get_bone_global_rest(lower).origin)
	var wrist := rig.to_global(rig.get_bone_global_rest(hand).origin)
	result.shoulder = shoulder.y - feet.y
	result.arm = shoulder.distance_to(elbow) + elbow.distance_to(wrist)
	var pelvis := rig.find_bone("Pelvis")
	if pelvis >= 0: result.hip = rig.to_global(rig.get_bone_global_rest(pelvis).origin).y - feet.y
	return result

static func rejected(reason: String) -> Dictionary:
	return {"ok":false, "reason":reason, "point":Vector3.INF, "normal":Vector3.ZERO, "height":0., "depth":0.}

static func solve(actor_profile: Dictionary, feet: Vector3, facing: Vector3, target_geometry: Dictionary, mining: bool) -> Dictionary:
	var faces: TriangleMesh = target_geometry.get("faces")
	var bounds: AABB = target_geometry.get("bounds", AABB())
	var transform: Transform3D = target_geometry.get("transform", Transform3D.IDENTITY)
	if not faces or not bounds.has_volume() or not transform.is_finite() or is_zero_approx(transform.basis.determinant()):
		return rejected("invalid geometry")
	var height := float(actor_profile.get("height",0.))
	var shoulder := float(actor_profile.get("shoulder",0.))
	var arm := float(actor_profile.get("arm",0.))
	if not feet.is_finite() or not facing.is_finite() or not is_finite(height+shoulder+arm) or minf(height,minf(shoulder,arm)) <= 0.:
		return rejected("invalid actor")
	var world_bounds := transform * bounds
	var center := world_bounds.get_center()
	var toward := (center-feet).slide(Vector3.UP).normalized()
	var distance := (center-feet).slide(Vector3.UP).length()
	if distance < ResourceRules.MIN_REACH or distance > ResourceRules.MAX_REACH:
		return rejected("target outside strike reach")
	if toward.dot(facing.slide(Vector3.UP).normalized()) < ResourceRules.MIN_FACING_DOT:
		return rejected("target outside facing gate")
	# The rear hand must remain on the shaft. Reserve elbow bend and use
	# the shorter pick lever rather than budgeting the full tool for both palms.
	var reach := arm * .90 + float(actor_profile.get("tool_reach",TOOL_REACH * (.74 if mining else .95)))
	var bottom := maxf(.02,world_bounds.position.y - feet.y + .005)
	# 'strike_drop' lets a caller aim lower on the target, in arm lengths below the shoulder.
	var top := minf(world_bounds.end.y - feet.y - .005, shoulder - arm * float(actor_profile.get("strike_drop", .43 if mining else .23)))
	if top < bottom: return rejected("target above comfortable reach")
	var inverse := transform.affine_inverse()
	var across := toward.cross(Vector3.UP)
	var width := absf(across.x)*world_bounds.size.x + absf(across.z)*world_bounds.size.z
	for index in 17:
		var level := lerpf(top,bottom,float(index)/16.)
		var start := feet + Vector3.UP * level
		var best := rejected("no reachable surface at this height")
		for offset: float in [0.,-.20,.20,-.40,.40]:
			# Irregular mineral clusters need more than one ray through the centre.
			var aim := Vector3(center.x,start.y,center.z) + across * width * offset
			var direction := start.direction_to(aim)
			if direction.dot(facing.slide(Vector3.UP).normalized()) < ResourceRules.MIN_FACING_DOT: continue
			var hit := faces.intersect_segment(inverse*start,inverse*(start+direction*(distance+world_bounds.size.length())))
			if hit.is_empty(): continue
			var point: Vector3 = transform * hit.position
			var depth := (point-feet).slide(Vector3.UP).length()
			var hip := float(actor_profile.get("hip",height*.53))
			var available_shoulder := maxf(level,shoulder - hip * (.30 if level < .45 else .15))
			if Vector2(depth,available_shoulder-level).length() > reach: continue
			if best.ok and best.depth <= depth: continue
			var normal: Vector3 = (inverse.basis.transposed() * hit.normal).normalized()
			best = {"ok":true, "reason":"", "point":point, "normal":normal, "height":level, "depth":depth}
		if best.ok: return best
	return rejected("no reachable front surface")
