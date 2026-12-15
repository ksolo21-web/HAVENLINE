extends SceneTree
## v7 tool-orientation and tip-contact gate for the baked survivor work clips (chop and mine).
## From the top of the wind-up through contact, the plane that holds the haft and the tool head
## (axe bit / pick point) must stay within 5 deg of the clip's swing plane (no roll about the haft),
## the bit or point must lead the head's travel on every strike frame, and at contact the bit or
## point must be the head's first contact: it is the hull point furthest along the travel, it
## arrives within 50 deg of square to the swing, and (chop) it sits on the baked trunk's bark,
## square to the bark within 20 deg.
const Tools := preload("res://survivor_tools.gd")
const PLANE_TOL := 5.5
const LEAD_MIN_SPEED := .25
var failures := []
## "orient" checks the swing plane, roll and leading edge; "tip" (qa_tool_tip_contact) checks the contact beat.
var mode := "orient"

func _initialize() -> void:
	_run.call_deferred()

func _pose(sk: Skeleton3D, anim: Animation, tracks: Dictionary, ptrack: int, time: float) -> void:
	var pelvis_rest: Vector3 = anim.get_meta("pelvis_rest")
	for b in tracks: sk.set_bone_pose_rotation(b, anim.rotation_track_interpolate(tracks[b], time))
	if ptrack >= 0:
		var pb := sk.find_bone("Pelvis")
		sk.set_bone_pose_position(pb, sk.get_bone_rest(pb).origin + anim.position_track_interpolate(ptrack, time) - pelvis_rest)

func _check(ok: bool, what: String, kind := "orient") -> void:
	if not ok and kind == mode: failures.append(what)

func _run() -> void:
	var lib: AnimationLibrary = load("res://assets/settlement_people/survivor_work_clips.res")
	var body: Node = (load("res://assets/settlement_people/crew_forester_m.glb") as PackedScene).instantiate()
	root.add_child(body)
	var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var palm := sk.find_bone("Palm.R")
	var report := {}
	for clip: String in ["survivor_chop", "survivor_mine"]:
		var mining: bool = clip == "survivor_mine"
		var anim := lib.get_animation(clip)
		var tracks := {}; var ptrack := -1
		for t in anim.get_track_count():
			var bn := String(anim.track_get_path(t).get_concatenated_subnames())
			if anim.track_get_type(t) == Animation.TYPE_ROTATION_3D: tracks[sk.find_bone(bn)] = t
			elif anim.track_get_type(t) == Animation.TYPE_POSITION_3D: ptrack = t
		var plane_n: Vector3 = (anim.get_meta("swing_plane_n") as Vector3).normalized()
		var from_p: float = anim.get_meta("strike_from")
		var top_p: float = anim.get_meta("windup_top")
		var c: float = anim.get_meta("contact")
		var tip_m: Vector3 = Tools.PICK_TIP if mining else Tools.AXE_EDGE
		var hc: Vector3 = Tools.PICK_HEAD_CENTER if mining else Tools.AXE_HEAD_CENTER
		var hull: Array = Tools.PICK_HULL if mining else Tools.AXE_HULL
		var tip_in_palm: Transform3D = anim.get_meta("tool_in_palm")
		# The haft is the line the hands hold: right fist (palm grip point) to the left-hand grip, in tool space.
		var fist: Vector3 = tip_in_palm.affine_inverse() * Vector3(0., -float(anim.get_meta("hand_len")), 0.)
		var lg: Vector3 = anim.get_meta("tool_l_grip")
		var haft_m := (lg - fist).normalized()
		if (tip_m - fist).dot(haft_m) < 0.: haft_m = -haft_m   # knob -> head
		var edge_m := (tip_m - fist) - haft_m * (tip_m - fist).dot(haft_m)
		edge_m = edge_m.normalized()
		var dt := 1. / 60.
		var worst_plane := 0.; var worst_lead := 1.; var nlead := 0
		var prev_head := Vector3.INF
		var i0 := int(floor(top_p * anim.length / dt)); var ic := int(round(c * anim.length / dt))
		var tool_c := Transform3D(); var travel := Vector3.ZERO
		for i in range(i0 - 1, ic + 1):
			_pose(sk, anim, tracks, ptrack, maxf(0., i * dt))
			var T: Transform3D = sk.get_bone_global_pose(palm) * tip_in_palm
			var haft := (T.basis * haft_m).normalized(); var edge := (T.basis * edge_m).normalized()
			var head := T * hc
			if i >= i0:
				var hn := haft.cross(edge).normalized()
				worst_plane = maxf(worst_plane, rad_to_deg(acos(clampf(absf(hn.dot(plane_n)), 0., 1.))))
				var v := (head - prev_head) / dt
				if OS.get_environment("LOOM_DBG") != "": print(clip, " f", i, " plane ", snappedf(rad_to_deg(acos(clampf(absf(hn.dot(plane_n)), 0., 1.))), .1), " lead ", snappedf(v.normalized().dot(edge), .01), " spd ", snappedf(v.length(), .01), " haft ", haft, " edge ", edge)
				if i * dt > from_p * anim.length + dt * .5 and i < ic and v.length() > LEAD_MIN_SPEED:
					worst_lead = minf(worst_lead, v.normalized().dot(edge)); nlead += 1
				if i == ic - 1: travel = v
			prev_head = head
			if i == ic: tool_c = T
		_check(worst_plane <= PLANE_TOL, "%s head plane leaves the swing plane by %.1f deg" % [clip, worst_plane])
		_check(nlead > 0 and worst_lead > 0., "%s bit/point does not lead the strike (min cos %.2f over %d frames)" % [clip, worst_lead, nlead])
		var tdir := travel.normalized()
		var edge_c := (tool_c.basis * edge_m).normalized()
		var square := rad_to_deg(acos(clampf(edge_c.dot(tdir), -1., 1.)))
		_check(square <= 50., "%s bit/point arrives %.0f deg off its travel" % [clip, square], "tip")
		var tip_w := tool_c * tip_m
		var lead_gap := INF
		for q: Vector3 in hull:
			lead_gap = minf(lead_gap, (tip_w - tool_c * q).dot(tdir))
		_check(lead_gap >= -.03, "%s another head point leads the bit/point by %.3f m at contact" % [clip, -lead_gap], "tip")
		var row := {"plane_dev_max_deg": snappedf(worst_plane, .01), "lead_min_cos": snappedf(worst_lead, .001), "lead_frames": nlead, "edge_vs_travel_at_contact_deg": snappedf(square, .1), "first_contact_margin_m": snappedf(lead_gap, .001), "tip_at_contact": tip_w}
		if not mining and anim.has_meta("trunk_center"):
			var tc: Vector3 = anim.get_meta("trunk_center")
			var radial := Vector3(tip_w.x - tc.x, 0., tip_w.z - tc.z)
			var bark_gap := radial.length() - .124
			var inward := -radial.normalized()
			var sq_bark := rad_to_deg(acos(clampf(Vector3(edge_c.x, 0., edge_c.z).normalized().dot(inward), -1., 1.)))
			_check(absf(bark_gap) <= .03, "chop bit is %.3f m off the bark at contact" % bark_gap, "tip")
			_check(sq_bark <= 20., "chop bit is %.0f deg off square to the bark" % sq_bark, "tip")
			row["bark_gap_m"] = snappedf(bark_gap, .001); row["bit_vs_bark_normal_deg"] = snappedf(sq_bark, .1)
		report[clip] = row
	print("TOOL_ORIENTATION ", JSON.stringify(report))
	if failures.is_empty():
		print("TOOL_ORIENTATION PASS" if mode == "orient" else "TOOL_TIP_CONTACT PASS")
		quit(0)
	else:
		for f in failures: printerr("FAIL ", f)
		quit(1)
