extends "res://tests/qa_storage_stream.gd"

var evidence := {}

func stop_and_wait(seconds: float) -> void:
	steer(Vector2.ZERO)
	for i in ceili(seconds*60.): await physics_frame

func approach(key: String, start: Vector3, goal: Vector3, kind: String, dest: String) -> void:
	field.actor.position = start
	field.previous_dry_position = start
	field.actor.velocity = Vector3.ZERO
	await stop_and_wait(.15)
	var inv = field.inventory
	var before: int = inv.stored[kind] if dest == "storage" else inv.paid[dest][kind]
	var starting_load: int = inv.carried[kind]
	supply(kind, 3)
	field.carry.sync(true)
	var launch_at := Vector3.INF
	var launch_speed := 0.
	var paid_while_moving := false
	for i in 150:
		var arrived := move_to([goal.x,goal.z],.105)
		await physics_frame
		if not launch_at.is_finite() and field.carry.flights.any(func(f): return f.to == dest):
			launch_at = field.actor.global_position
			launch_speed = field.actor.velocity.slide(Vector3.UP).length()
		if field.runner_requested_motion:
			var current: int = inv.stored[kind] if dest == "storage" else inv.paid[dest][kind]
			paid_while_moving = paid_while_moving or launch_at.is_finite() or current != before
		if arrived: break
	steer(Vector2.ZERO)
	for tick in 150:
		await physics_frame
		if not launch_at.is_finite() and field.carry.flights.any(func(f): return f.to == dest):
			launch_at = field.actor.global_position
			launch_speed = field.actor.velocity.slide(Vector3.UP).length()
	var after: int = inv.stored[kind] if dest == "storage" else inv.paid[dest][kind]
	var delta := after - before
	verify(key+" transfers only after stopping",not paid_while_moving and launch_at.is_finite() and launch_speed < field.Progress.STOP_SPEED)
	verify(key+" commits the available load",delta >= 3 and delta <= 3 + starting_load)
	evidence[key]={"first_takeoff":str(launch_at),"speed":launch_speed,"deposited":delta,"target":dest,"end":str(field.actor.global_position)}

func run() -> void:
	field = Scene.instantiate()
	root.add_child(field)
	current_scene = field
	camera = field.camera
	await physics_frame
	origin = root.get_visible_rect().size * Vector2(.30,.72)
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	field.encounters.remaining = 600.0
	var pad: Node3D = field.field_env.buy_anchor
	var bounds: Rect2 = field.Reach.approach_bounds(pad)
	var sides := {"east":Vector2.RIGHT, "west":Vector2.LEFT, "north":Vector2.UP, "south":Vector2.DOWN}
	for edge in sides:
		var side: Vector2 = sides[edge]
		var lip := bounds.get_center() + side * bounds.size * .5
		var goal := pad.to_global(Vector3(lip.x, 0, lip.y))
		await approach("Hearth "+edge+" lip",goal+Vector3(side.x,0,side.y)*2,goal,"wood","center_hearth")
	# Pay the last instalment facing the deck from inside the future furnace.
	var hearth: Vector3 = field.point(field.layout.furnace_xz)
	field.actor.position = hearth.move_toward(pad.global_position.slide(Vector3.UP),.85)
	var due: int = field.inventory.remaining("center_hearth").wood
	supply("wood",due)
	field.carry.sync(true)
	await stop_and_wait(1.5)
	verify("North-side payer remains clear of the solid furnace",field.camp_active and field.actor.position.distance_to(hearth)>1.0)
	var restored: Vector3 = field.field_env.clear_hearth_footprint(hearth)
	verify("Exact-center legacy position resolves onto walkable camp ground",restored.distance_to(hearth)>1.0 and field.field_env.is_inside_camp(restored))
	for id in ["expansion_1","storage_wood"]: open_site(id)
	var site: Vector3 = field.depot.SITE
	await approach("Storehouse right wall",site+Vector3(3.5,0,-.48),site+Vector3(2.05,0,-.48),"meat","storage")
	await approach("Storehouse left wall",site+Vector3(-2.12,0,3.80),site+Vector3(-2.04,0,.52),"meat","storage")
	await approach("Storehouse front",site+Vector3(-3.4,0,1.95),field.depot.APRON,"meat","storage")
	field.actor.position = Vector3(-11.5,0,-7.0)
	await stop_and_wait(.2)
	supply("meat",1)
	field.carry.sync(true)
	var prev: int = field.inventory.stored.meat
	await stop_and_wait(.75)
	verify("Outside palisade cannot feed through wall",prev==field.inventory.stored.meat)
	var up: Vector3 = field.depot.UPGRADE_AT
	await approach("Storehouse upgrade east lip",up+Vector3(2.95,0,-.6),up+Vector3(1.05,0,-.16),"stone","storage_stone")
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 3: await process_frame
	print("APPROACH7 ",JSON.stringify({"checks":checks,"measurements":evidence}))
	quit(1 if checks.values().has(false) else 0)
