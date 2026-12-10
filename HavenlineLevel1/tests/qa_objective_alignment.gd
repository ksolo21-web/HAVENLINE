extends SceneTree

const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")
var failures: Array[String] = []

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	run.call_deferred()

func sample(world, id: String, heading: String) -> void:
	var hud = world.opening_hud
	world.tutorial.refresh()
	world._refresh_hud_field(false)
	if world.tutorial.active_step != id or hud.ticket.heading != heading:
		failures.append("one offer for heading and body: " + id + " / " + hud.ticket.heading)
	if world.tutorial.target != world.carry.receivers.get(id) or not world.tutorial.marker.visible:
		failures.append("one tutorial mark for " + id)
	if hud.tutorial_prompt.accessibility_name != world.tutorial.PROMPTS[id]:
		failures.append("accessible same-offer instructions for " + id)
	if hud.objective_message == "Defending": failures.append("combat replaces the objective")

func run() -> void:
	var world = Scene.instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	world.inventory.collect("alignment-hearth", "wood")
	world.context.descriptor = {"id":"enemy:fixture", "kind":"enemy", "state":"active"}
	sample(world, "center_hearth", "Build hearth")
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l02_start_v18.json"))
	if not world.inventory.restore(fixture): failures.append("L2 fixture restores")
	world._apply_hearth(true, false)
	world._rebuild_campaign_pads()
	world.context.descriptor = {"id":"enemy:fixture", "kind":"enemy", "state":"active"}
	var title: String = world.Progress.Levels.offer_definition("L2_project_1").title
	sample(world, "L2_project_1", title)
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	print("OBJECTIVE_ALIGNMENT ", JSON.stringify(failures))
	quit(int(not failures.is_empty()))
