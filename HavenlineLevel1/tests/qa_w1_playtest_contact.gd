extends SceneTree

const Session = preload("res://tests/lifecycle_test_profile.gd")
const DT := 1.0 / 60.0
var game
var matching_impacts := 0
var stood_through_transfer := 0

func _initialize() -> void:
	if not Session.isolated(self, "res://tests/qa_w1_playtest_contact.gd"):
		run.call_deferred()

func gather_marker(clip: StringName, at: Vector3) -> void:
	var motion = game.character_motion
	var expected := "impact_wood" if clip == &"chop" else "impact_stone"
	var event: Dictionary = game.events.back()
	if event.event == expected and is_equal_approx(event.t, snappedf(game.simulation_time, .001)) and motion.target == at:
		if is_equal_approx(motion.seconds, motion.CLIPS[clip][0] * motion.CLIPS[clip][2]):
			matching_impacts += 1
			game.present_character_contact(&"deposit", game.actor.global_position)
			if motion.action == clip: stood_through_transfer += 1

func step() -> void:
	game.simulation_time += DT
	game.step_tree(DT)
	game._step_character(DT, 0.0)
	game._step_character_motion(DT)

func setup_stroke(target: Node3D, wood: bool) -> void:
	game.character_motion.cancel()
	game.character_kit.rest()
	target.cooldown = 0.0
	if wood: target.restore_notches(0)
	else: target.restore_strikes(0)
	game.actor.global_position = target.global_position + Vector3.BACK * 1.5

func run() -> void:
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.set_physics_process(false)
	var motion = game.character_motion
	# Swirl hits emit impact_wood / impact_stone directly on the blade-contact tick.
	var by_clip := {"chop":[], "mine":[]}
	var lead_ins := 0
	for trial in 50:
		var wood := trial % 2 == 0
		var target: Node3D = game.resource_tree if wood else game.resource_rock
		var clip := "chop" if wood else "mine"
		setup_stroke(target, wood)
		for frame in range(1,61):
			step()
			if target.strikes > 0:
				by_clip[clip].append(frame)
				var expected := "impact_wood" if wood else "impact_stone"
				var ev: Dictionary = game.events.back()
				if ev.event == expected and is_equal_approx(ev.t, snappedf(game.simulation_time, .001)):
					matching_impacts += 1
				break
			if frame == 10 and String(motion.action) == clip: lead_ins += 1
	var rock: Node3D = game.resource_rock
	setup_stroke(rock, false)
	for tick in 12: step()
	game.actor.global_position = Vector3(42,0,25)
	for tick in 45: step()
	var cancelled: bool = rock.strikes == 0 and motion.action.is_empty()
	print("GATHER_STRIKE ", JSON.stringify({"contact_frames":by_clip, "matched_tick_events":matching_impacts,
		"visible_windups":lead_ins,"same_tick_pose_owned":stood_through_transfer,"out_of_reach_cancelled":cancelled}))
	var ok: bool = by_clip.chop.size() == 25 and by_clip.mine.size() == 25
	ok = ok and by_clip.chop.all(func(frame):return frame == by_clip.chop[0])
	ok = ok and by_clip.mine.all(func(frame):return frame == by_clip.mine[0])
	ok = ok and matching_impacts == 50 and cancelled
	# Populate a distant cell, then acquire on every tick in empty ground.
	# Only the two movable starter sources should be visited here.
	for i in 24:
		game.add_resource_source("scan-far-%d" % i, "stone", Vector2(70+i,70))
	var visited := 0
	for tick in 60:
		game._step_gather_stroke(DT)
		visited += int(game.gather_scan_count)
	print("GATHER_EMPTY_CELL scanned=", visited, " over 60 ticks sources=",game.trees.size()+game.rocks.size())
	ok = ok and visited == 120
	var swirl_list = game.swirl_candidates()
	ok = ok and game.resource_tree in swirl_list and game.resource_rock in swirl_list
	await Session.drain_field_audio(self,game)
	game.queue_free()
	await process_frame
	await process_frame
	quit(int(not ok))
