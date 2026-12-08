extends SceneTree

const Session = preload("res://tests/lifecycle_test_profile.gd")
var checks := {}

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_material_fence.gd"): run.call_deferred()

func run() -> void:
	var world = load("res://field_opening.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	for index in world.inventory.costs.center_hearth.wood:
		world.inventory.collect("setup-%d" % index,"wood")
	world.inventory.payment("center_hearth","wood",false,world.inventory.carried.wood)
	world._apply_hearth(true,false)
	var anchor: Node3D = world.carry.receivers.expansion_1
	# The polygon's northmost extent is no longer an actual cross-wall
	# surface at this X. Use the center of a real long west wall run.
	var wall: Array = []
	for row: Array in world.layout.walls_xz:
		if row[5] == "fence-west" and (wall.is_empty() or row[2] > wall[2]):
			wall = row
	if wall.is_empty():
		push_error("Missing authored west fence")
		quit(1)
		return
	var face := Vector3(wall[0], 0, wall[1])
	var inward := Basis(Vector3.UP, wall[4]).z
	if not world.field_env.is_inside_camp(face + inward * 1.30): inward = -inward
	world.actor.position = face + inward * 1.30
	world.inventory.collect("owned-1","wood")
	world.carry.sync()
	var exterior := face - inward
	checks["closed timber blocks loose pickup before credit"] = not world.carry.pickup("loose-1","wood",exterior) and not world.inventory.collected.has("loose-1")
	anchor.global_position = exterior
	checks["cross-wall purchase cannot reserve stock"] = not world.carry.contribute("expansion_1") and world.carry.flights.is_empty()
	anchor.global_position = world.actor.position + inward * .90
	checks["same-side payment launches"] = world.carry.contribute("expansion_1")
	world.carry.advance(.03)
	anchor.global_position = exterior
	world.carry.advance(1.)
	checks["new wall in a shipment path cancels its debit"] = world.carry.flights.is_empty() and world.inventory.carried.wood==1 and world.inventory.paid.expansion_1.wood==0
	anchor.global_position = world.actor.position + inward * .90
	checks["same-side payment can retry"] = world.carry.contribute("expansion_1")
	world.carry.advance(1.)
	checks["single receipt lands"] = world.inventory.carried.wood==0 and world.inventory.paid.expansion_1.wood==1
	print(JSON.stringify({"checks":checks,"passed":not checks.values().has(false)}))
	await Session.drain_field_audio(self,world)
	world.free()
	quit(int(checks.values().has(false)))
