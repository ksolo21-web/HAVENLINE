extends RefCounted
## Visual-only carryover for cases in which old cargo is already on the new belt.
## Reject offset or duplicate/ambiguous centerline positions; do not interpolate
## through camp geometry. Does not change authoritative progress or receipts.
const ALIGNMENT_M := .025
const MAX_GAP_M := .50

static func candidate(route:PackedVector3Array, prior:Vector3, logical_fraction:float) -> Dictionary:
	if route.size()<2 or not prior.is_finite() or not is_finite(logical_fraction) or logical_fraction<0. or logical_fraction>=1.:
		return {}
	var total:=0.
	var closest:=INF
	var points:Array[Vector2]=[]
	for i in range(1,route.size()):
		var a:=route[i-1]
		var step:=route[i]-a
		if not a.is_finite() or not step.is_finite(): return {}
		var length:=step.length()
		if length<=.00001: continue
		var blend:=clampf((prior-a).dot(step)/(length*length),0.,1.)
		var error:=prior.distance_to(a+step*blend)
		if error <= ALIGNMENT_M:
			points.append(Vector2(total+length*blend,error))
			closest=minf(closest,error)
		total+=length
	if points.is_empty(): return {}
	var anchor:=-1.
	for hit in points:
		if hit.y>closest+.001: continue
		if anchor>=0. and absf(anchor-hit.x)>.025: return {}
		anchor=hit.x
	var gap:=total*logical_fraction-anchor
	# No visual rewind or presentation beyond the remaining route.
	if absf(gap)>MAX_GAP_M or anchor>=total-.10: return {}
	return {"anchor_m":anchor,"logical_m":total*logical_fraction,"length_m":total,"offset_m":gap,"alignment_error_m":closest}

static func offset_after(initial_offset_m:float, elapsed_s:float, catchup_mps:=.9) -> float:
	return maxf(0.,initial_offset_m-maxf(0.,elapsed_s)*maxf(0.,catchup_mps))


static func visual_distance(join:Dictionary,current_logical_m:float,elapsed_s:float) -> float:
	var anchor:float=join.anchor_m
	var gap:float=join.offset_m
	# If the reroute would move cargo backward, stay on the shared point
	# until the real belt reaches it. Behind cases catch up on the new track.
	var sampled:=maxf(anchor,current_logical_m) if gap<0. else current_logical_m-offset_after(gap,elapsed_s)
	return clampf(sampled,0.,float(join.length_m))
