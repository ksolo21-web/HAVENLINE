extends SceneTree

const Art := preload("res://field_art.gd")

class Host:
	var hud_danger := false
	var showing_plot := false
	var payment_in_flight := false
	var enemies := []

	func _transfer_in_flight() -> bool:
		return payment_in_flight

func _initialize() -> void:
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
	warmup.free()
	print("FIELD_ART_BACKGROUND ", JSON.stringify({"failures": failures}))
	quit(int(not failures.is_empty()))
