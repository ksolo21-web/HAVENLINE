extends "res://tests/field_route.gd"

const Scene = preload("res://field_opening.tscn")
const Session = preload("res://tests/lifecycle_test_profile.gd")
var checks := {}
var hits := []
var miss_error := 0.
var frame := 0
var socket := StreamPeerTCP.new()
var movie := not OS.get_environment("T08_PORT").is_empty()

func check(label: String, yes: bool) -> void:
	checks[label] = yes
	if not yes: push_error(label)

func sample() -> void:
	await physics_frame
	await process_frame
	if movie and frame % 2 == 0:
		RenderingServer.force_draw(false,1. / 60.)
		var plate := root.get_texture().get_image()
		plate.convert(Image.FORMAT_RGB8)
		if socket.put_data(plate.get_data()) != OK: push_error("Cannot write native film frame")
	frame += 1

func run() -> void:
	if movie:
		socket.connect_to_host("127.0.0.1", OS.get_environment("T08_PORT").to_int())
		for i in 240:
			socket.poll()
			if socket.get_status() == StreamPeerTCP.STATUS_CONNECTED: break
			OS.delay_msec(10)
			await process_frame
	field = Scene.instantiate()
	root.add_child(field)
	current_scene = field
	camera = field.camera
	origin = Vector2(52., float(root.size.y) - 42.)
	for i in 9: await physics_frame
	if not OS.get_environment("T09_HERO").is_empty():
		check("Chosen role loads its original visible body", field.set_player_character(OS.get_environment("T09_HERO").to_int()))
	field.encounters.remaining = 180.
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	var salvage = field.fuel_salvage
	var at: Vector3 = salvage.SITE
	var start: Vector3 = at + Vector3.RIGHT * 3.3
	check("Salvage is above dry snow outside all camp perimeters", not field.river.reserves(Vector2(at.x, at.z), 1.) and at.x > field.field_env.COURTS.back().z + 1.)
	print("SITE bounds river=",field.river.banks_at(at.x)," near trees=",field.trees.filter(func(n):return n.global_position.distance_to(at)<2.6).map(func(n):return n.global_position)," near pines=",field.forest.records.filter(func(r):return r.transform.origin.distance_to(at)<2.6).size()," rocks=",field.rocks.filter(func(n):return n.global_position.distance_to(at)<2.6).map(func(n):return n.global_position))
	field.actor.global_position = start
	camera.global_position = start + field.camera_follow_offset
	field.actor.rotation.y = PI * 0.5
	for i in 18: await sample()
	check("Facing away retains ordinary orbit", not salvage.working and field.character_kit.active and salvage.supply == 10)
	var stop: Vector3 = at + Vector3.RIGHT * 1.45
	for i in 110:
		move_to([stop.x, stop.z], .17)
		await sample()
		if field.actor.global_position.distance_to(stop) < .235:
			steer(Vector2.ZERO)
			break
	print("ARRIVE ",field.actor.global_position," facing ",field.actor.global_basis.z," descriptor ",field.context.descriptor," face ",salvage.working_face(field.actor.global_position))
	for i in 50:
		await sample()
		if salvage.working and salvage.elapsed > .15: break
	check("Ordinary touch approach starts a right-hand pry", salvage.working and salvage.tool.visible and salvage.supply == 10)
	var outward := at + Vector3.RIGHT * 3.
	for i in 40:
		move_to([outward.x, outward.z], .23)
		await sample()
		if field.actor.global_position.distance_to(outward) < .25: break
	steer(Vector2.ZERO)
	for i in 12: await sample()
	check("Moving away before contact grants no can and restores the orbit", salvage.supply == 10 and not salvage.tool.visible and field.character_kit.active)
	for i in 110:
		move_to([stop.x, stop.z], .17)
		await sample()
		if field.actor.global_position.distance_to(stop) < .235:
			steer(Vector2.ZERO)
			break
	steer(Vector2.ZERO)
	var left: int = salvage.supply
	var cycles := 500 if not movie else 130
	for i in cycles:
		await sample()
		if salvage.supply < left:
			hits.append({"frame":frame,"stock":salvage.supply,"error_m":salvage.last_contact_error})
			left = salvage.supply
		if salvage.contact_spent: miss_error = salvage.last_contact_error
	print("CONTACTS ",hits, " last error=",miss_error," pose=",salvage.elapsed," select=",field.context.descriptor)
	if movie:
		var folder := OS.get_environment("T08_RECORD")
		RenderingServer.force_draw(false,1. / 60.)
		root.get_texture().get_image().save_jpg(folder.path_join("Salvage-gameplay.jpg"), .92)
		var midpoint := Vector2(root.size) * Vector2(.54, .49)
		touch(6, midpoint - Vector2.RIGHT * 25., true)
		touch(7, midpoint + Vector2.RIGHT * 25., true)
		for n in 11:
			for sign_index in [6, 7]:
				var drag := InputEventScreenDrag.new()
				drag.index = sign_index
				drag.position = midpoint + Vector2.RIGHT * (25. + 4. * (n + 1.)) * (-1. if sign_index == 6 else 1.)
				root.push_input(drag, true)
			await sample()
		touch(6, midpoint - Vector2.RIGHT * 69., false)
		touch(7, midpoint + Vector2.RIGHT * 69., false)
		for i in 25: await sample()
		RenderingServer.force_draw(false,1. / 60.)
		root.get_texture().get_image().save_jpg(folder.path_join("Salvage-pinch.jpg"), .92)
		print("NATIVE_ZOOM ", field.get_zoom_ratio())
		check("At least one credited hit during recorded approach", hits.size() >= 1)
		socket.disconnect_from_host()
		await Session.drain_field_audio(self, field)
		print("SALVAGE ", JSON.stringify(checks))
		quit(int(false in checks.values()))
		return
	check("Ten pry cycles release exactly ten fuel cans", hits.size() == 10 and salvage.supply == 0 and field.inventory.carried.fuel == 10)
	var receipt: Array = field.events.filter(func(e): return e.event == "pry_fuel")
	check("Every adjacent commit is 0.70 played seconds apart", receipt.size() == 10 and (receipt.back().t - receipt.front().t) > 6.29 and (receipt.back().t - receipt.front().t) < 6.31)
	check("Accepted tool impacts satisfy exact world model contact tolerance", hits.size() == 10 and hits.all(func(h): return h.error_m < salvage.CONTACT_TOLERANCE))
	check("Fuel and coal remain separate", field.inventory.carried.coal == 0 and field.inventory.collected.values().count("fuel") == 10)
	var restored = field.Inventory.new()
	check("Cold ledger reload keeps all ten fuel receipts and the empty donor", restored.configure(field.inventory.configured_costs) and field.field_save.load_into(restored) == OK and restored.carried.fuel == 10 and restored.world_state.fuel_salvage.stock == 0)
	check("Invalid and forged donor cooldown/count pairs reject", not salvage.valid_state({"stock":0,"return_left":0}) and not salvage.valid_state({"stock":11,"return_left":0}) and not salvage.valid_state({"stock":10,"return_left":90.}))
	field.set_physics_process(false)
	salvage.cancel()
	salvage.return_left = 90.
	salvage.advance(89.99)
	check("Fuel remains empty through 89.99 played seconds", salvage.supply == 0 and salvage.return_left > 0.)
	salvage.advance(.011)
	check("Fuel donor replenishes to ten at 90 played seconds", salvage.supply == 10 and salvage.return_left == 0.)
	await warehouse()
	field.set_physics_process(true)
	print("SALVAGE ",JSON.stringify(checks))
	await Session.drain_field_audio(self, field)
	field.queue_free()
	for i in 4: await process_frame
	quit(int(false in checks.values()))

func warehouse() -> void:
	var ledger = field.inventory
	var fuel_count: int = ledger.carried.fuel
	var unlock := true
	for id in [field.Progress.HEARTH, field.Progress.FIRST, "storage_wood"]:
		var bill: Dictionary = ledger.remaining(id)
		for kind in bill:
			for i in int(bill[kind]):
				unlock = ledger.collect("test-camp-%s-%s-%d" % [id,kind,i], kind) and unlock
			unlock = ledger.payment(id, kind, false, int(bill[kind])) and unlock
	check("Starter house purchase opens a dedicated fuel shelf", unlock and ledger.storage_open("fuel"))
	field.actor.global_position = Vector3(0,0,1.4)
	field._apply_hearth(true,false)
	field._inventory_changed()
	field.set_physics_process(true)
	field.actor.global_position = field.depot.apron.global_position
	steer(Vector2.ZERO)
	for i in 160:
		await sample()
		if ledger.stored.fuel == fuel_count: break
	check("Standard loading apron stores all fuel with its typed transfer", fuel_count == 10 and ledger.stored.fuel == fuel_count and ledger.carried.fuel == 0 and not field.persist_blocked)
	var exchange = field.settlement_loop.exchange
	field.actor.global_position = exchange.pickup_position("fuel")
	for i in 92:
		await sample()
		if ledger.carried.fuel == fuel_count: break
	check("Fuel can be withdrawn from its shelf with standard proximity controls", fuel_count == 10 and ledger.carried.fuel == fuel_count and ledger.stored.fuel == 0 and not field.persist_blocked)
	check("Fuel captions and sounds are registered", field.access.CAPTIONS.has("pry_fuel") and field.sound.rejected_event_count == 0)
