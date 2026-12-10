extends SceneTree

const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const TruckArt := preload("res://field_snow_truck_art.gd")
const MATERIALS := ["wood", "stone", "meat"]
var failures: Array[String] = []

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok: failures.append(label)

func compare(world, expected: int, phase: String) -> void:
	world._refresh_hud_field(false)
	var hud = world.opening_hud
	var dock = hud.camp_dock
	if dock.tab != "Pack": dock.toggle("Pack")
	dock.refresh()
	var pack_section := String(dock.subtitle.text).get_slice("Truck cargo", 0)
	for kind: String in MATERIALS:
		var units: int = world.inventory.display_units(kind, expected)
		var pool: Array = world.carry.pieces.get(world.carry.HAND + "/" + kind, [])
		var pieces := pool.filter(func(node): return node.visible).size()
		for flight: Dictionary in world.carry.flights:
			if flight.kind == kind and flight.to == world.carry.HAND: pieces += int(flight.units)
		check(pieces == expected, phase + " " + kind + " meshes and arrivals")
		check(int(hud.numbers[kind].text) == units and pack_section.contains("%d %s" % [units, kind]), phase + " " + kind + " rail and pack")

func run() -> void:
	var world = Scene.instantiate()
	root.add_child(world)
	Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	var carry = world.carry
	for kind: String in MATERIALS:
		check(carry.pickup("cargo-" + kind, kind, world.actor.global_position), "launch real " + kind + " pickup")
	compare(world, 1, "incoming")
	for i in 30: carry.advance(1.0 / 60.0)
	compare(world, 1, "settled")
	for kind: String in MATERIALS:
		var unit: Node3D = carry._take_flight(kind)
		carry._start(unit, kind, carry.HAND, carry.STOCK, world.actor.global_position, 0, carry.SEND_TIME, 0.0)
	compare(world, 0, "outbound while the debit is pending")
	carry.cancel_transfers()
	world.inventory.vehicle_state().hp = 100
	for kind: String in MATERIALS:
		check(world.inventory.vehicle_load_from_player(kind, 1), "load real " + kind + " cargo transaction")
	carry.sync()
	world.snow_truck.mounted = true
	compare(world, 0, "mounted pack")
	var truck: String = world.opening_hud.camp_dock.subtitle.text.get_slice("Truck cargo", 1)
	var vehicle := Node3D.new()
	root.add_child(vehicle)
	TruckArt.set_load(vehicle, world.inventory.vehicle_state().cargo)
	check(vehicle.get_node("CargoPreview").get_child_count() == MATERIALS.size(), "real bed art shows all three parcels")
	for kind: String in MATERIALS:
		check(truck.contains("%d %s" % [world.inventory.display_units(kind, 1), kind]), "labelled truck " + kind)
	world.snow_truck.mounted = false
	vehicle.queue_free()
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	print("CARRIED_CARGO_HUD ", JSON.stringify(failures))
	quit(int(not failures.is_empty()))
