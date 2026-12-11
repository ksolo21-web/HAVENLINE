extends SceneTree

const Art := preload("res://field_art.gd")

class Host:
	var camp_active := false
	var camera_follow_offset := Vector3(4, 5, 6)
	var resource_tree: Node3D
	var resource_rock: Node3D
	var hud_danger := false
	var showing_plot := false
	var payment_in_flight := false
	var enemies := []

	func _transfer_in_flight() -> bool:
		return payment_in_flight

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var warmup := Art.Warmup.new()
	var world := Host.new()
	var failures: Array[String] = []
	if not warmup.has_method("background_load_allowed"):
		failures.append("Optional threaded art has no gameplay guard")
	else:
		if not warmup.background_load_allowed(): failures.append("A standalone warmup can stream its queue without a camp")
		warmup.world = world
		if not warmup.background_load_allowed(): failures.append("The quiet camp warms its art")
		world.enemies = [{"raid_member": false, "hp": 12}]
		if not warmup.background_load_allowed(): failures.append("An ambient wolf does not stop quiet camp warming")
		world.enemies = [{"raid_member": true, "hp": 12}]
		if warmup.background_load_allowed(): failures.append("No new optional request while a raider is approaching")
		world.enemies[0].hp = 0
		if not warmup.background_load_allowed(): failures.append("The finished raid releases the art queue")
		world.payment_in_flight = true
		if warmup.background_load_allowed(): failures.append("No new optional request while a payment is in flight")
		world.payment_in_flight = false
		world.showing_plot = true
		if warmup.background_load_allowed(): failures.append("No new optional request while a plot reveals")
		world.showing_plot = false
		world.hud_danger = true
		if warmup.background_load_allowed(): failures.append("No new optional request during immediate danger")
		world.hud_danger = false
		if not warmup.background_load_allowed(): failures.append("The queue resumes after the camp settles")
	world.resource_tree = Node3D.new()
	world.resource_rock = Node3D.new()
	world.resource_tree.position = Vector3(1, 0, 10)
	world.resource_rock.position = Vector3(-1, 0, 12)
	root.add_child(world.resource_tree)
	root.add_child(world.resource_rock)
	var spawn := Vector3(3, 5, 9)
	var expected: Array[Vector3] = [spawn, Vector3(5, 5, 16), Vector3(3, 5, 18)]
	if not warmup.has_method("_visibility_warm_origins") or warmup.call("_visibility_warm_origins", spawn) != expected:
		failures.append("The opening warms the chop and mine views before the camp is active")
	world.resource_tree.free()
	world.resource_rock.free()
	warmup.free()
	print("FIELD_ART_BACKGROUND ", JSON.stringify({"failures": failures}))
	quit(int(not failures.is_empty()))
