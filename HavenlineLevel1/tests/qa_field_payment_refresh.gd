extends SceneTree

const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const Workshop := preload("res://tests/qa_workshop_profile.gd")
const TEST := "res://tests/qa_field_payment_refresh.gd"

func _initialize() -> void:
	if not Session.isolated(self, TEST): run.call_deferred()

func run() -> void:
	var world = Scene.instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	while not world.get_node("BootWarmup").finished: await process_frame
	world.persist_requested = false
	world.set_physics_process(true)
	var id: String = world.HEARTH_OFFER
	var book = world.inventory
	var paid_before: int = book.paid[id].wood
	var ink: ShaderMaterial = world.field_env.payment_ink.buy
	var initial: float = ink.get_shader_parameter("paid")
	var valid := true
	for index in 3:
		valid = book.collect("batch-wood-%d" % index, "wood") and valid
		valid = book.payment(id, "wood", false) and valid
		world.carry._payment_landed("wood", id)
	var checks := {
		"the ledger immediately records every landing": valid and book.paid[id].wood == paid_before + 3,
		"the three landings wait for the same presentation frame": is_equal_approx(
			float(ink.get_shader_parameter("paid")), initial),
	}
	world._process(0.0)
	var fraction := float(book.paid[id].wood) / float(book.costs[id].wood)
	checks["the presentation reads the latest balance before drawing"] = is_equal_approx(
		float(ink.get_shader_parameter("paid")), fraction)
	ink.set_shader_parameter("paid", 0.1)
	world._process(0.0)
	checks["another idle frame does no presentation work"] = is_equal_approx(
		float(ink.get_shader_parameter("paid")), 0.1)
	var completed := Workshop.fund_legacy(book, [id])
	world.carry._payment_landed("wood", id)
	checks["a final receipt starts the purchase reveal immediately"] = (
		completed and book.complete(id) and world.reveal_countdown >= 0.0 and is_equal_approx(
			float(ink.get_shader_parameter("paid")), 1.0))
	world.set_physics_process(false)
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	print("FIELD_PAYMENT_REFRESH ", JSON.stringify(checks))
	quit(int(checks.values().has(false)))
