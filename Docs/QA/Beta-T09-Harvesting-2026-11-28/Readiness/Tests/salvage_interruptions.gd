extends "res://tests/field_route.gd"

const Session := preload("res://tests/lifecycle_test_profile.gd")
var checks := {}
var stages := []

func hold(ticks: int) -> void:
	for tick in ticks:
		await physics_frame
		await process_frame

func await_pry() -> bool:
	var donor = field.fuel_salvage
	for tick in 90:
		if donor.working and donor.tool.visible and donor.elapsed < donor.CYCLE*donor.CONTACT_PHASE:
			return true
		await hold(1)
	return false

func run() -> void:
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene = field
	camera = field.camera
	await hold(10)
	origin = field.opening_hud.get_node("MovementThumbstick").position
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	field.encounters.remaining = 600.
	var donor = field.fuel_salvage
	var at: Vector3 = donor.SITE
	var far := at + Vector3.RIGHT * 2.7
	var near := at + Vector3.RIGHT * 1.45
	field.actor.global_position = far
	camera.global_position = far + field.camera_follow_offset
	field.actor.rotation.y = -PI * .5
	checks["Character 4 selected"] = field.set_player_character(4)
	await hold(8)
	for tick in 80:
		var there := move_to([near.x,near.z],.18)
		await hold(1)
		if there:break
	steer(Vector2.ZERO)
	var starting: int = donor.supply
	checks["Pry visible before authoritative impact"] = await await_pry()
	field.actor.hide()
	await hold(1)
	checks["Hiding the actor cancels and detaches the pry"] = not donor.tool.visible and not donor.working
	await hold(55)
	checks["A hidden actor receives no impact or fuel"] = donor.supply==starting and not donor.impact.visible and field.inventory.carried.fuel==0
	stages.append({"phase":"hidden","stock":donor.supply,"fuel":field.inventory.carried.fuel})
	field.actor.show()
	checks["Showing the actor permits a fresh approach"] = await await_pry()
	var old: Skeleton3D = donor.alternative_motion.rig
	var changed: bool = field.set_player_character(2)
	checks["Lead switch immediately clears the prior pry"] = changed and not donor.tool.visible and not donor.working and donor.elapsed==0. and donor.supply==starting
	donor.restore({"stock":1,"return_left":0.})
	checks["Character 2 starts a new supported cycle"] = await await_pry() and donor.alternative_motion.rig != old and donor.alternative_motion.rig == field.player_wardrobe.target
	for tick in 125:
		if field.inventory.carried.fuel == 1 and not donor.working:break
		await hold(1)
	checks["Last valid impact credits exactly one can and starts the refill timer"] = field.inventory.carried.fuel==1 and donor.supply==0 and donor.return_left>89.0
	var stock: Dictionary = donor.snapshot()
	checks["Empty donor remains a rejected work face"] = not donor.working_face(field.actor.global_position).is_finite()
	var credited := ""
	for token: String in field.inventory.collected:
		if field.inventory.collected[token]=="fuel":
			credited=token
			break
	var carried_before: int = field.inventory.carried.fuel
	var rejected: Array = field.carry.pickup_nearby([
		{"token":credited,"kind":"fuel","at":at,"yaw":0.},
		{"token":"","kind":"fuel","at":at,"yaw":0.},
		{"token":"unknown-kind","kind":"bad_kind","at":at,"yaw":0.},
	])
	checks["Replayed and invalid typed pickup inputs leave inventory unchanged"] = not credited.is_empty() and rejected.is_empty() and field.inventory.carried.fuel==carried_before
	checks["Invalid donor snapshots are rejected"] = not donor.valid_state({"stock":-1,"return_left":0}) and not donor.valid_state({"stock":.5,"return_left":0}) and not donor.valid_state({"stock":1,"return_left":1}) and not donor.valid_state({"stock":0,"return_left":91})
	stages.append({"phase":"last credit","snapshot":stock,"fuel":field.inventory.carried.fuel})
	await follow_out(far + Vector3.RIGHT)
	# Load a valid snapshot near the refill boundary to preserve the normal timer path.
	donor.restore({"stock":0,"return_left":.20})
	await hold(28)
	checks["A resumed countdown restores the source once without granting cargo"] = donor.supply==donor.MAX_STOCK and donor.return_left==0. and field.inventory.carried.fuel==1 and not field.persist_blocked
	stages.append({"phase":"refill","stock":donor.supply,"fuel":field.inventory.carried.fuel})
	print("SALVAGE_BOUNDARIES ",JSON.stringify({"checks":checks,"stages":stages}))
	await Session.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	quit(int(checks.values().has(false)))

func follow_out(far: Vector3) -> void:
	for tick in 100:
		var there := move_to([far.x,far.z],.18)
		await hold(1)
		if there:break
	steer(Vector2.ZERO)
