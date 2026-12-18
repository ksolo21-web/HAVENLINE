extends "res://tests/field_route.gd"

const Profile = preload("res://tests/lifecycle_test_profile.gd")
const WorkshopProfile = preload("res://tests/qa_workshop_profile.gd")
const Registry = preload("res://levels/level_registry.gd")
const Store = preload("res://field_save.gd")
const Garage := "snow_garage"
const Truck := "snow_truck"
const GARAGE_BILL := {"wood":30,"stone":20,"planks":12,"blocks":8}
const TRUCK_BILL := {"metal":32,"fuel":24,"rubber":24,"coal":12}
var tender_sequence := 0
const TestScript := "res://tests/qa_snow_truck.gd"
var checks := {}
var truck

func _initialize() -> void:
	if not Profile.isolated(self,TestScript):
		run.call_deferred()

func _assert(key:String, predicate:bool) -> void:
	checks[key] = predicate
	if not predicate: print("FAILED TRUCK: ",key)

func _heading(direction: Vector3) -> Vector2:
	var right := camera.global_basis.x
	return Vector2(direction.dot(right), direction.dot(right.cross(Vector3.UP))).normalized()

func _hold(direction: Vector3,ticks:int) -> void:
	steer(_heading(direction))
	for count in ticks:await physics_frame
	steer(Vector2.ZERO)
	for count in 23:
		await physics_frame

func _key() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_T
	event.pressed = true
	root.push_input(event,true)
	await physics_frame

func _walk_gate_layout() -> Dictionary:
	var layout := {}
	for gate in field.gates:
		layout[gate.gate_id] = [gate.global_transform, gate.active]
	return layout

func _outside_camp() -> bool:
	return not field.field_env.is_inside_camp(truck.body.global_position) and truck._hull_inside(
		func(point: Vector3) -> bool: return not field.field_env.is_inside_camp(point))

func _blade_checks() -> void:
	var center: float = truck.BLADE_DEPTH
	var pine_at: Vector3 = truck.body.to_global(Vector3(0.,0.,center-.86))
	var bank_at: Vector3 = truck.body.to_global(Vector3(0.,0.,center-1.01))
	var wolf_at: Vector3 = truck.body.to_global(Vector3(0.,0.,center-.92))
	var side_at: Vector3 = truck.body.to_global(Vector3(.99,0.,center-.68))
	var miss_at: Vector3 = truck.body.to_global(Vector3(0.,0.,center-1.06))
	var pine := field.add_resource_source("truck-center-pine","wood",Vector2(pine_at.x,pine_at.z)) as Node3D
	var bank := field.add_resource_source("truck-center-bank","stone",Vector2(bank_at.x,bank_at.z)) as Node3D
	var side := field.add_resource_source("truck-side-pine","wood",Vector2(side_at.x,side_at.z)) as Node3D
	var miss := field.add_resource_source("truck-miss-pine","wood",Vector2(miss_at.x,miss_at.z)) as Node3D
	var wolf = field.encounters._add(wolf_at,true,998,wolf_at)
	var hp: int = wolf.hp
	truck._sweep_blades()
	_assert("central leading edge chops a rooted pine",pine.strikes==3)
	_assert("central leading edge mines a bank",bank.phase=="mined" and field.lifecycle.cooling.has("truck-center-bank"))
	_assert("central leading edge damages a wolf once",wolf.hp==hp-6)
	_assert("side blade still chops and a target beyond reach stays untouched",side.strikes==3 and miss.strikes==0)
	truck._sweep_blades()
	_assert("blade cooldown prevents a duplicate hit",pine.strikes==3 and wolf.hp==hp-6)
	for id in ["truck-center-pine","truck-center-bank","truck-side-pine","truck-miss-pine"]:
		field.unload_resource_source(id)
	field.encounters._remove(wolf)

func _gate_escape() -> void:
	# The south gate is beside the garage and its parking-assist approach.
	# Use the earned east gate to exercise unassisted fence contact and retreat.
	var gate = field.gates.filter(func(candidate): return candidate.gate_id == "gate-east").front()
	var outward: Vector3 = gate.global_basis.z
	if field.field_env.is_inside_camp(gate.global_position + outward): outward = -outward
	var inward := -outward
	var start: Vector3 = gate.global_position + gate.global_basis.x * 1.14 + outward * 3.5
	truck.body.global_position = start
	truck.body.rotation.y = atan2(-inward.x, -inward.z)
	truck.drive_speed = 0.
	_assert("gate approach starts with the full truck hull outside camp",gate.active and _outside_camp())
	await _hold(inward,65)
	var corner: float = (truck.body.global_position - gate.global_position).dot(outward)
	_assert("vehicle approaches but cannot shortcut through the pedestrian gate corner",corner > .15 and corner < 3.2)
	await _hold(outward,45)
	var retreat: float = (truck.body.global_position - gate.global_position).dot(outward)
	_assert("returns steering control after contacting a gate corner",retreat > corner + 1.1)
	truck.body.position = truck.garage.to_global(Vector3(0,0,-4.8))
	truck.body.rotation.y = truck.garage.rotation.y
	truck.drive_speed = 0.

func new_campaign() -> Store.Inventory:
	var book := Store.Inventory.new()
	assert(book.configure(Registry.campaign_offers()))
	return book

func read_campaign(state: Dictionary) -> Store.Inventory:
	var book := new_campaign()
	return book if book.restore(JSON.parse_string(JSON.stringify(state))) else null

func issue_tender(book: Store.Inventory, kind: String, quantity: int) -> void:
	for index in quantity:
		tender_sequence += 1
		var token := "truck-tender-%d" % tender_sequence
		if kind in book.Settlement.HAND_PRODUCTS:
			var raw: String = book.Kinds.INPUT_FOR[kind]
			assert(book.collect(token, raw))
			book.carried[raw] -= 1
			book.settlement["processed_" + raw] += 1
			book.settlement.hand_products[kind] += 1
		elif kind == "fuel":
			assert(book.collect(token, "crude_oil"))
			book.carried.crude_oil -= 1
			book.settlement.refinery.batches += 1
			book.collected[book.Settlement.REFINERY_TOKEN + str(book.settlement.refinery.batches)] = "fuel"
			book.carried.fuel += 1
		else:
			assert(book.collect(token, kind))

func pay_bill(book: Store.Inventory, id: String) -> void:
	for kind: String in book.remaining(id):
		var amount: int = book.remaining(id)[kind]
		if amount == 0: continue
		issue_tender(book, kind, amount)
		assert(book.payment(id, kind, false, amount))

func pad_purchase(id: String) -> void:
	var pad: Node3D = field.carry.receivers[id]
	field.actor.global_position = pad.global_position.slide(Vector3.UP)
	field.actor.velocity = Vector3.ZERO
	for tick in 800:
		field._step_receivers()
		field.carry.advance(1.0 / 60.0)
		if field.inventory.complete(id): break
	field.carry.stop_visit(id)
	field.flush_saves()

func _open_field() -> void:
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	camera = field.camera
	truck = field.snow_truck
	for count in 6: await physics_frame

func run() -> void:
	for id: String in [Garage, Truck]:
		_assert(id+" is locked through L26",range(1,27).all(func(level):return not Registry.offer_available(id,level)))
		_assert(id+" unlocks at L27",Registry.offer_available(id,27))
	var legacy := ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",Garage,Truck]
	if not WorkshopProfile.install_legacy_start(OS.get_cmdline_user_args(),legacy):
		push_error("Could not create the pre-L27 vehicle fixture")
		quit(1)
		return
	await _open_field()
	origin = root.get_visible_rect().size * Vector2(.30,.72)
	_assert("legacy camp boots with both pre-L27 vehicles removed",not field.persist_blocked
		and field.inventory.build_order == legacy.slice(0, 6) and not field.inventory.complete(Garage)
		and not field.inventory.complete(Truck) and not truck.garage.visible and not truck.body.visible)
	_assert("a locked hidden truck does not enter physics pairs", truck.body.collision_layer == 0 and truck.body.collision_mask == 0)
	_assert("legacy tender is still accounted for without returning it to stock",
		field.inventory.carried.wood == 0 and field.inventory.carried.stone == 0
		and field.inventory.settlement.retired_vehicle.tender == {"wood":42,"stone":28})
	await _close_field()
	await _open_field()
	_assert("the removal survives a second cold load",not field.persist_blocked and field.inventory.paid[Truck].values().all(func(n):return n == 0))
	await _close_field()

	var l10: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l10_start_v18.json"))
	var lower := read_campaign(l10)
	_assert("Level 10 fixture restores with registry bills",lower != null)
	if lower == null:
		quit(1)
		return
	_assert("live prices are the exact registry bills below unlock",lower.costs[Garage] == GARAGE_BILL and lower.costs[Truck] == TRUCK_BILL)
	issue_tender(lower,"wood",1)
	_assert("normal payment cannot debit the locked garage",not lower.payment(Garage,"wood",false) and not lower.offer_open(Truck))
	var partial := lower.snapshot()
	partial.carried.wood -= 1
	partial.paid[Garage].wood = 1
	var restored := read_campaign(partial)
	_assert("Level 10 garage partial is rejected as payment with no added refund",restored != null
		and restored.paid[Garage].wood == 0 and restored.carried.wood == partial.carried.wood)
	partial.collected.erase("truck-tender-%d" % tender_sequence)
	_assert("an unbacked Level 10 garage partial is rejected as a save",read_campaign(partial) == null)

	var forged := l10.duplicate(true)
	forged.paid[Garage] = {"wood":18,"stone":12}
	forged.paid[Truck] = {"wood":30,"stone":20}
	forged.build_order.append_array([Garage,Truck])
	forged.settlement.truck_quote = "automated"
	forged.settlement.vehicle.hp = 80
	forged.settlement.vehicle.purchases = 1
	for kind in ["wood","stone"]:
		for index in int(forged.paid[Garage][kind]) + int(forged.paid[Truck][kind]):
			forged.collected["locked-truck-%s-%d" % [kind,index]] = kind
	forged.collected["locked-truck-cargo"] = "stone"
	forged.settlement.vehicle.cargo.stone = 1
	restored = read_campaign(forged)
	_assert("forged full Level 10 truck ownership and its cargo are removed",restored != null
		and not restored.complete(Truck) and not restored.complete(Garage) and restored.vehicle_state().purchases == 0
		and restored.vehicle_state().cargo.is_empty() and restored.settlement.retired_vehicle.cargo == {"stone":1}
		and read_campaign(restored.snapshot()) != null)
	var converted := l10.duplicate(true)
	converted.paid[Garage] = {"wood":9,"stone":9,"planks":12,"blocks":5}
	converted.build_order.append(Garage)
	converted.settlement.truck_quote = "automated"
	for product in ["planks","blocks"]:
		var raw: String = lower.Kinds.INPUT_FOR[product]
		var amount: int = converted.paid[Garage][product]
		converted.settlement["processed_" + raw] += amount
		converted.settlement.market.construction_products[product] += amount
		for index in amount + int(converted.paid[Garage][raw]):
			converted.collected["converted-garage-%s-%d" % [raw,index]] = raw
	restored = read_campaign(converted)
	_assert("a previously converted mixed garage is retired with its construction history",
		restored != null and not restored.complete(Garage) and restored.settlement.retired_vehicle.tender == converted.paid[Garage]
		and read_campaign(restored.snapshot()) != null)

	# Issue the published Level 10 exit tenders before constructing an earned
	# future-level test save. The shipped registry still ends at Level 10.
	var level_ten := Registry.by_ordinal(10)
	for offer in level_ten.exit_conditions().paid:
		var key := level_ten.purchase_key(offer)
		if not lower.complete(key): pay_bill(lower,key)
	lower.settlement.level = 27
	var unopened := lower.snapshot()
	var calendar := preload("res://store/store_service.gd").new()
	calendar.state.day = 29
	var reward = read_campaign(unopened)
	_assert("day 30 grants the collection truck",calendar.claim() and calendar.state.owned.has(Truck))
	reward.world_state[calendar.KEY] = calendar.state.duplicate(true)
	_assert("calendar bonus never builds the campaign truck",not reward.complete(Truck) and not reward.offer_open(Truck))
	pay_bill(reward,Garage)
	_assert("day 30 leaves the entire L27 truck bill due",reward.offer_open(Truck) and reward.remaining(Truck)==TRUCK_BILL and not reward.complete(Truck))
	var restored_reward = read_campaign(reward.snapshot())
	_assert("calendar entitlement restores with exact bills",restored_reward != null and not restored_reward.complete(Truck) and restored_reward.remaining(Truck)==TRUCK_BILL and restored_reward.world_state[calendar.KEY].owned.has(Truck))
	var waived: Dictionary = reward.snapshot()
	waived.build_order.append(Truck)
	waived.settlement.vehicle.hp = 80
	waived.settlement.vehicle.purchases = 1
	waived.settlement.vehicle.park = [0,0,0]
	waived.settlement.vehicle.cargo.wood = 1
	waived.collected["calendar-cargo"] = "wood"
	for missing in [false,true]:
		if missing: waived.world.erase(calendar.KEY)
		var migrated = read_campaign(waived)
		_assert("former waiver removed, missing store %s"%missing,migrated != null and Truck not in migrated.build_order and migrated.remaining(Truck)==TRUCK_BILL and migrated.vehicle_state().purchases==0 and migrated.settlement.retired_vehicle.cargo.wood==1 and read_campaign(migrated.snapshot())!=null and (missing or migrated.world_state[calendar.KEY].owned.has(Truck)))
	reward.settlement.level = 26
	_assert("even a completed garage cannot unlock a calendar truck early",not reward.offer_open(Truck) and not reward.complete(Truck))
	var historical := unopened.duplicate(true)
	historical.carried.wood -= 1
	historical.paid[Garage] = {"wood":1,"stone":0}
	_assert("Level 27 rejects the old wood and stone bill",read_campaign(historical) == null)
	pay_bill(lower,Garage)
	issue_tender(lower,"rubber",1)
	_assert("registry rubber can fund a Level 27 partial",lower.payment(Truck,"rubber",false))
	var partial_reward = read_campaign(lower.snapshot())
	partial_reward.world_state[calendar.KEY] = calendar.state.duplicate(true)
	var former_partial: Dictionary = partial_reward.snapshot()
	former_partial.build_order.append(Truck)
	for missing in [false,true]:
		if missing: former_partial.world.erase(calendar.KEY)
		var migrated = read_campaign(former_partial)
		_assert("waived partial keeps rubber, missing store %s"%missing,migrated != null and migrated.paid[Truck].rubber==1 and migrated.remaining(Truck).rubber==23 and not migrated.complete(Truck) and read_campaign(migrated.snapshot())!=null)
	restored = read_campaign(lower.snapshot())
	_assert("valid Level 27 partial restores at exact registry price",restored != null
		and restored.paid[Truck].rubber == 1 and restored.remaining(Truck).rubber == 23)

	var late := read_campaign(unopened)
	if late == null:
		quit(1)
		return
	for bill in [GARAGE_BILL,TRUCK_BILL]:
		for kind in bill: issue_tender(late,kind,bill[kind])
	var store := Store.new()
	if not store.configure(OS.get_cmdline_user_args()) or store.load_into(new_campaign()) != OK or store.commit(late) != OK:
		push_error("Could not install the valid Level 27 ledger")
		quit(1)
		return
	await _open_field()
	_assert("the Level 27 live field exposes the registry garage and truck bills",not field.persist_blocked
		and field.inventory.remaining(Garage) == GARAGE_BILL and field.inventory.remaining(Truck) == TRUCK_BILL
		and field.inventory.offer_open(Garage))
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var pedestrian_gates := _walk_gate_layout()
	var intact_wall_count: int = field.layout.walls_xz.size()
	await pad_purchase(Garage)
	var price: Node3D = field.offer_floors[Truck].price
	_assert("the truck pad displays its fuel and rubber prices",
		price.get_node("fuel").text == "24" and price.get_node("rubber").text == "24 rubber")
	await pad_purchase(Truck)
	_assert("the native pad payments charge exactly the Level 27 registry bills",
		field.inventory.complete(Garage) and field.inventory.complete(Truck)
		and field.inventory.paid[Garage] == GARAGE_BILL and field.inventory.paid[Truck] == TRUCK_BILL)
	_assert("canonical Level 27 full ownership survives reload",read_campaign(field.inventory.snapshot()) != null)
	var later: Dictionary = field.inventory.snapshot()
	var later_level := later.duplicate(true)
	later_level.settlement.level = 28
	var reopened := read_campaign(later_level)
	_assert("a valid later save keeps the registry vehicle ownership",reopened != null and reopened.complete(Garage) and reopened.complete(Truck))
	if "--pack-owner-fixture" in OS.get_cmdline_user_args():
		# The offline export checks boot from this earned save. Vehicle
		# handling and salvage remain covered by the normal suite.
		var owner := later.duplicate(true)
		owner.settlement.vehicle.hp = 40
		var fixture := FileAccess.open(field.field_save.directory.path_join("pack-owner.json"), FileAccess.WRITE)
		_assert("write the earned owner fixture for the offline pack boot", fixture != null and read_campaign(owner) != null)
		if fixture:
			fixture.store_string(JSON.stringify(owner))
			fixture.close()
		await _close_field()
		print("SNOW_TRUCK_NATIVE ", JSON.stringify({"checks": checks}))
		quit(0 if checks.values().all(func(p): return p) else 1)
		return
	field.set_physics_process(true)
	field.carry.set_physics_process(true)
	var actor_shape: CapsuleShape3D = field.actor_collider.shape
	_assert("truck dismount probes use the full live actor capsule",
		is_equal_approx(actor_shape.height, 1.90) and truck.eject_probe.shape == actor_shape)
	_assert("the garage and truck retain their distinct paid receipts",field.inventory.complete("snow_garage") and field.inventory.complete("snow_truck"))
	_assert("earned garage splits one wall span and preserves every pedestrian gate",
		field.layout.walls_xz.size() == intact_wall_count + 1 and _walk_gate_layout() == pedestrian_gates and truck.garage.visible)
	for count in 5:await physics_frame
	_assert("durable owned truck starts at full health",truck.state().purchases==1 and truck.state().hp==truck.MAX_HP and not field.persist_blocked)
	_assert("owning the truck restores its full driving mask", truck.body.collision_mask == truck.collision_probe.collision_mask and truck.body.collision_mask != 0)
	_assert("whole new truck is parked in the bay",truck.parked())
	field.actor.global_position = truck.body.position + Vector3(0,0,-1.9)
	await physics_frame
	await _key()
	_assert("mounted using player input",truck.mounted)
	await _hold(Vector3.BACK,100)
	print("SNOW TRUCK OUT ",truck.body.position, " door=",truck.opening, " hp=",truck.state().hp)
	_assert("normal thumbstick drives the full truck hull out through the garage",_outside_camp())
	var tire_prints := 0
	for chunk in field.tracks.chunks.values():
		for mark in chunk.marks:
			if mark.tire and not field.field_env.is_inside_camp(mark.p):tire_prints+=1
	_assert("moving truck leaves paired treads outside camp",tire_prints>=4)
	_blade_checks()
	var wood_before: int = truck.state().cargo.get("wood",0)
	var packed_wood: int = field.inventory.carried.wood
	var drop_id := "truck-native-wood-1"
	field._place_drop(drop_id,"wood",truck.body.position,truck.body.position,0.,0.)
	for count in 23:await physics_frame
	_assert("ground pickup goes into truck, not player pack",truck.state().cargo.get("wood",0)==wood_before+1 and field.inventory.carried.wood==packed_wood and not field.drops.has(drop_id))
	var source_at := Vector2(truck.body.position.x,truck.body.position.z+3.32)
	var ore: Node3D = field.add_resource_source("truck-test-ore","metal",source_at)
	steer(_heading(Vector3.BACK))
	for count in 114:
		await physics_frame
		if field.lifecycle.cooling.has("truck-test-ore"):break
	steer(Vector2.ZERO)
	for count in 29:await physics_frame
	_assert("driven blades break a real metal bank",is_instance_valid(ore) and field.lifecycle.cooling.has("truck-test-ore"))
	_assert("all eight metal bundles go to truck exactly once",truck.state().cargo.get("metal",0)==8)
	steer(_heading(Vector3.FORWARD))
	for count in 260:
		await physics_frame
		if truck.parked(): break
	steer(Vector2.ZERO)
	# Isolate the truck's timed unload from the already-earned Level 27
	# conveyor network, which also spends warehouse stock while we drive.
	field.set_physics_process(false)
	var stock_before: Dictionary = field.inventory.stored.duplicate()
	var inbound: Dictionary = truck.state().cargo.duplicate()
	for count in 46: truck.step(1.0 / 60.0)
	print("SNOW TRUCK IN ",truck.body.position, " parked=",truck.parked()," door=",truck.opening)
	_assert("reverse returns into garage and parks",truck.parked())
	_assert("park transfers the entire cargo once",not inbound.is_empty() and truck.state().cargo.is_empty()
		and stock_before.keys().all(func(kind):return field.inventory.stored[kind]==stock_before[kind]+inbound.get(kind,0)) and not field.persist_blocked)
	for count in 46: truck.step(1.0 / 60.0)
	_assert("remaining docked cannot credit the same cargo again",stock_before.keys().all(func(kind):return field.inventory.stored[kind]==stock_before[kind]+inbound.get(kind,0)))
	field.set_physics_process(true)
	await _hold(Vector3.FORWARD,125)
	var limit: Rect2 = truck._garage_hull(truck.body.position,truck.body.basis)
	_assert("held throttle docks fully and stops at rear while mounted",truck.mounted and truck.parked() and limit.end.y <= truck.BAY_DEPTH+.002 and limit.end.y>=truck.BAY_DEPTH-.08)
	_assert("shutter closes after the entire vehicle clears the opening",is_zero_approx(truck.opening) and truck.door.collision_layer!=0)
	await _key()
	_assert("restored player controls and backpack",not truck.mounted and field.hero_model.visible and field.carry.rack.visible and field.actor.collision_layer!=0)
	field.inventory.vehicle_collect("truck-native-salvage","stone")
	var stock_stone: int=field.inventory.carried.stone
	truck.receive_damage(truck.MAX_HP)
	_assert("interior wreck retains salvage",truck.state().wreck=="inside" and truck.state().salvage.get("stone",0)==1)
	_assert("a wreck does not enter physics pairs", truck.body.collision_layer == 0 and truck.body.collision_mask == 0)
	field.actor.global_position=truck.body.position+Vector3(0,0,-1.83)
	await physics_frame
	await _key()
	_assert("recover interior cargo exactly once",truck.state().salvage.is_empty() and field.inventory.carried.stone==stock_stone+1 and not field.persist_blocked)
	for kind in field.inventory.costs.snow_truck:
		issue_tender(field.inventory, kind, field.inventory.costs.snow_truck[kind])
	_assert("affordable replacement at the garage",truck.repair_or_replace() and truck.state().hp==truck.MAX_HP and truck.state().purchases==2)
	_assert("replacement charges the same registry bill",truck.state().spent == TRUCK_BILL)
	field.actor.global_position=truck._exit_position()
	field.actor.velocity=Vector3.ZERO
	for frame in 4:await physics_frame
	await _key()
	_assert("can drive the replacement truck",truck.mounted)
	await _hold(Vector3.BACK,104)
	_assert("replacement is completely outside camp",_outside_camp())
	await _gate_escape()
	_assert("replacement takes cargo before wreck",field.inventory.vehicle_collect("truck-native-lost","coal"))
	var fatal_contact := false
	for count in 48:
		if truck.damage_grace <= 0. and truck.receive_damage(truck.MAX_HP):
			fatal_contact = true
			break
		await physics_frame
	_assert("lethal contact applies after damage cooldown",fatal_contact)
	_assert("outside wreck loses cargo without salvage",truck.state().wreck=="outside" and truck.state().cargo.is_empty() and truck.state().salvage.is_empty() and truck.state().lost.get("coal",0)==1)
	_assert("save remains usable after all truck operations",not field.persist_blocked and not truck.mounted)
	field.flush_saves()
	var wreck_position:Vector3 = truck.body.position
	await _close_field()
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	camera = field.camera
	truck = field.snow_truck
	for count in 6:await physics_frame
	_assert("outside loss survives cold reload",not field.persist_blocked and truck.state().wreck=="outside" and truck.state().lost.get("coal",0)==1 and truck.state().cargo.is_empty())
	_assert("outside wreck position survives cold reload",truck.body.position.distance_to(wreck_position)<.012 and not truck.mounted and field.hero_model.visible)
	await _close_field()
	print("SNOW_TRUCK_NATIVE ",JSON.stringify({"checks":checks}))
	quit(0 if checks.values().all(func(p):return p) else 1)

func _close_field() -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	await Profile.drain_field_audio(self,field)
	field.queue_free()
	for count in 3:await process_frame
