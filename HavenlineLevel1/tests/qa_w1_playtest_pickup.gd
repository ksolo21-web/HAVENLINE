extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_w1_playtest_pickup.gd"): run.call_deferred()

func run() -> void:
	var world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	await physics_frame
	world.access.values.captions = true
	var drop := {"kind":"stone"}
	var initial: float = world.simulation_time
	world._refuse_pickup(drop)
	world.simulation_time = initial + 1.01
	world._refuse_pickup(drop)
	var caption = world.opening_hud.event_caption
	var ok: bool = caption != null and caption.text == "Can't reach that - walk around the fence"
	print("Sustained wall refusal explains pickup: ",ok)
	var next := {"kind":"wood"}
	world._refuse_pickup(next,"flight")
	world.simulation_time += 2.0
	world._refuse_pickup(next,"flight")
	ok = ok and caption.text == "Can't reach that - walk around the fence"
	world.simulation_time += 7.0
	world.last_flight_landing = Engine.get_physics_frames()
	world._refuse_pickup(next,"flight")
	ok = ok and caption.text == "Can't reach that - walk around the fence"
	world.last_flight_landing = -1
	world.access.values.captions = false
	world._refuse_pickup(next,"flight")
	ok = ok and caption.text == "Can't reach that - walk around the fence"
	world.access.values.captions = true
	world._refuse_pickup(next,"flight")
	ok = ok and caption.text == "Hands full - wait a moment"
	world._refuse_pickup(next, "")
	ok = ok and next.retry_at == world.simulation_time + world.PICKUP_RETRY_SECONDS
	ok = ok and next.refused == world._pickup_state("wood") and not next.has("refused_since")
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	await process_frame
	quit(int(not ok))
