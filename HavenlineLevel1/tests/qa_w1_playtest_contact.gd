extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
var game
var matches := 0

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_w1_playtest_contact.gd"): run.call_deferred()

func marker(action: StringName, at: Vector3) -> void:
	var kind := "impact_wood" if action == &"chop" else "impact_stone"
	var cue: Dictionary = game.events.back()
	var motion = game.character_motion
	if cue.event == kind and is_equal_approx(cue.t,snappedf(game.simulation_time,.001)) and motion.target == at and is_equal_approx(motion.seconds,motion.CLIPS[action][0]*motion.CLIPS[action][2]):
		matches += 1

func run() -> void:
	game = load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	var motion = game.character_motion
	if motion.has_signal("contact_marker"): motion.connect("contact_marker",marker)
	var accepted := 0
	for index in 50:
		var wood := index % 2 == 0
		var body = game.resource_tree if wood else game.resource_rock
		if wood: body.restore_notches(0)
		else: body.restore_strikes(0)
		game.actor.global_position = body.global_position + Vector3.BACK * 1.5
		game.simulation_time += .5
		game.character_kit.begin("axe")
		game.character_kit.hit_geometry = game.surfaces[body][0]
		game.character_kit.hit_position = body.global_position + Vector3.UP*.6
		game.character_kit.hit_travel = Vector3.RIGHT
		for tick in 30:
			if wood: body.advance(1.0/60.0,game.actor.position,game.layout.actor_radius)
			else: body.advance(1.0/60.0)
		if game.accept_contact(body): accepted += 1
	motion.cancel()
	game.character_kit.rest()
	game._step_character_motion(1.0/60.0)
	var missed: bool = not game.accept_contact(game.resource_rock) and motion.action.is_empty()
	print("Rejected contact stayed idle=",missed)
	print("Accepted contacts=",accepted," same-frame cue and pose markers=",matches)
	await Session.drain_field_audio(self,game)
	game.queue_free()
	await process_frame
	await process_frame
	quit(int(accepted!=50 or matches!=50 or not missed))
