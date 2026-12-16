extends SceneTree
## Human joint-limit gate for the baked survivor work clips (chop and mine), both arms, every frame.
## Fails on forearm pronation/supination beyond +-90 deg from neutral (rest), elbow hyperextension
## (< 0 deg) or flexion beyond 150 deg, wrist flexion/extension beyond +-70 deg or radial/ulnar
## deviation beyond +-30 deg, upper-arm twist beyond +-90 deg, and candy-wrapper twist (any single
## arm bone twisting more than 90 deg about its own axis, or the forearm+wrist chain beyond 90 deg).
## LOOM_CLIPS overrides the clip library path (used to audit older bakes).
## survivor_mine is audited (worst values reported) but not yet enforced: its Mixamo retarget keeps the
## pick path Kaleb approved and cannot pass these limits without changing that swing. Set
## Both clips are enforced (the mine was re-solved on the survivor pick); LOOM_AUDIT_MINE=1 reports mine failures without failing.
const LIMITS := {"pron": 90., "bone_twist": 90., "elbow_min": 0., "elbow_max": 150., "flex": 70., "dev": 30., "ua_twist": 90.}
const FWD := Vector3(0, 0, 1)

func _initialize() -> void:
	_run.call_deferred()

static func twist(delta: Quaternion, axis: Vector3) -> float:
	var t := 2. * atan2(Vector3(delta.x, delta.y, delta.z).dot(axis), delta.w)
	return rad_to_deg(wrapf(t, -PI, PI))

static func ang(v: Vector3, a: Vector3, b: Vector3) -> float:
	return rad_to_deg(atan2(v.dot(a), v.dot(b)))

func _run() -> void:
	var path := OS.get_environment("LOOM_CLIPS")
	if path == "": path = "res://assets/settlement_people/survivor_work_clips.res"
	var lib: AnimationLibrary = load(path)
	var body: Node = (load("res://assets/settlement_people/crew_forester_m.glb") as PackedScene).instantiate()
	root.add_child(body)
	var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var report := {}
	var failures := []
	var audit := []
	for clip in ["survivor_chop", "survivor_mine"]:
		var anim := lib.get_animation(clip)
		var tracks := {}
		for t in anim.get_track_count():
			if anim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				tracks[sk.find_bone(String(anim.track_get_path(t).get_concatenated_subnames()))] = t
		var frames := int(round(anim.length * 60.)) + 1
		var worst := {}
		for side in ["L", "R"]:
			var ua := sk.find_bone("UpperArm." + side); var fa := sk.find_bone("Forearm." + side); var pa := sk.find_bone("Palm." + side)
			var med := Vector3(-1, 0, 0) if side == "L" else Vector3(1, 0, 0)
			for b in sk.get_bone_count(): sk.set_bone_pose_rotation(b, sk.get_bone_rest(b).basis.get_rotation_quaternion())
			var rua := sk.get_bone_global_rest(ua); var rfa := sk.get_bone_global_rest(fa); var rpa := sk.get_bone_global_rest(pa)
			var ua_dir := (rfa.origin - rua.origin).normalized(); var fa_dir := (rpa.origin - rfa.origin).normalized()
			var h_l := rua.basis.inverse() * ua_dir.cross(FWD).normalized()
			var bend0 := ang(fa_dir, ua_dir.cross(FWD).normalized().cross(ua_dir), ua_dir)
			var n_f := rfa.basis.inverse() * med; var t_f := rfa.basis.inverse() * FWD; var ax_f := rfa.basis.inverse() * fa_dir
			var v0 := rfa.basis.inverse() * (rpa.basis * Vector3(0, -1, 0)).normalized()
			var flex0 := ang(v0, n_f, ax_f); var dev0 := ang(v0, t_f, ax_f)
			var ax_ua := sk.get_bone_rest(fa).origin.normalized(); var ax_fa := sk.get_bone_rest(pa).origin.normalized(); var ax_pa := Vector3(0, -1, 0)
			var qr := {}
			for b in [ua, fa, pa]: qr[b] = sk.get_bone_rest(b).basis.get_rotation_quaternion()
			for i in frames:
				var time := minf(i / 60., anim.length)
				for b in tracks: sk.set_bone_pose_rotation(b, anim.rotation_track_interpolate(tracks[b], time))
				var gua := sk.get_bone_global_pose(ua); var gfa := sk.get_bone_global_pose(fa); var gpa := sk.get_bone_global_pose(pa)
				var u := (gfa.origin - gua.origin).normalized(); var f := (gpa.origin - gfa.origin).normalized()
				var hw := (gua.basis * h_l).normalized()
				var v := (gfa.basis.inverse() * (gpa.basis * Vector3(0, -1, 0))).normalized()
				var tw_ua := twist(qr[ua].inverse() * sk.get_bone_pose_rotation(ua), ax_ua)
				var tw_fa := twist(qr[fa].inverse() * sk.get_bone_pose_rotation(fa), ax_fa)
				var tw_pa := twist(qr[pa].inverse() * sk.get_bone_pose_rotation(pa), ax_pa)
				var m := {
					"elbow": ang(f, hw.cross(u), u) - bend0,
					"flex": ang(v, n_f, ax_f) - flex0,
					"dev": ang(v, t_f, ax_f) - dev0,
					"pron": wrapf(tw_fa + tw_pa, -180., 180.),
					"forearm_twist": tw_fa, "wrist_twist": tw_pa, "ua_twist": tw_ua}
				for k in m:
					var key: String = k + "." + side
					if k == "elbow":
						if not worst.has(key + ".min") or m[k] < worst[key + ".min"][0]: worst[key + ".min"] = [m[k], i]
						if not worst.has(key + ".max") or m[k] > worst[key + ".max"][0]: worst[key + ".max"] = [m[k], i]
					elif not worst.has(key) or absf(m[k]) > absf(worst[key][0]): worst[key] = [m[k], i]
		for key: String in worst:
			var val: float = worst[key][0]; var kind := key.get_slice(".", 0)
			var bad := false
			match kind:
				"elbow": bad = (key.ends_with(".min") and val < LIMITS.elbow_min) or (key.ends_with(".max") and val > LIMITS.elbow_max)
				"flex": bad = absf(val) > LIMITS.flex
				"dev": bad = absf(val) > LIMITS.dev
				"pron": bad = absf(val) > LIMITS.pron
				"forearm_twist", "wrist_twist": bad = absf(val) > LIMITS.bone_twist
				"ua_twist": bad = absf(val) > LIMITS.ua_twist
			worst[key] = [snappedf(val, .1), worst[key][1]]
			if bad:
				var line := "%s %s=%.1f@f%d" % [clip, key, val, worst[key][1]]
				if clip == "survivor_mine" and OS.get_environment("LOOM_AUDIT_MINE") == "1": audit.append(line)
				else: failures.append(line)
		report[clip] = worst
	print("ARM_LIMITS ", JSON.stringify({"clips": path, "worst_deg_frame": report, "failures": failures, "mine_audit_not_enforced": audit}))
	quit(1 if failures.size() > 0 else 0)
