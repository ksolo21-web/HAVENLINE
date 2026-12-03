extends RefCounted
## All distances and the returned surface point/normal are in world metres.
const TOOL_REACH := .95 * .50
const ResourceRules = preload("res://resource_tree.gd")

static func profile(height: float, rig: Skeleton3D = null, feet := Vector3.ZERO) -> Dictionary:
	var result := {"height":height, "shoulder":height * .81, "arm":height * .34}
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
	var reach := arm + TOOL_REACH
	var bottom := maxf(.02,world_bounds.position.y - feet.y + .005)
	var top := minf(world_bounds.end.y - feet.y - .005, shoulder - arm * (.43 if mining else .23))
	if top < bottom: return rejected("target above comfortable reach")
	var inverse := transform.affine_inverse()
	for index in 17:
		var level := lerpf(top,bottom,float(index)/16.)
		var start := feet + Vector3.UP * level
		var hit := faces.intersect_segment(inverse*start,inverse*(start+toward*(distance+world_bounds.size.length())))
		if hit.is_empty(): continue
		var point: Vector3 = transform * hit.position
		var depth := (point-feet).slide(Vector3.UP).length()
		# A low rock permits a lowered shoulder; a high face never demands a crouch.
		var available_shoulder := maxf(level,shoulder-minf(height*.22,maxf(0.,shoulder-level-arm*.45)))
		if Vector2(depth,available_shoulder-level).length() > reach: continue
		var normal: Vector3 = (inverse.basis.transposed() * hit.normal).normalized()
		return {"ok":true, "reason":"", "point":point, "normal":normal, "height":level, "depth":depth}
	return rejected("no reachable front surface")
