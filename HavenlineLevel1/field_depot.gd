extends Node3D

const House = preload("res://field_storage_house.gd")
const Rules = preload("res://field_progression.gd")
const Offer = preload("res://field_offer_floor.gd")
const LOCAL_SITE := Vector3(-3.05,0,-3.45)
const LOCAL_APRON := Vector3(-3.05,0,-1.18)
const BALANCE_PIXEL_SIZE := .0046
# The mineral and fuel fascia has room for the width of one outlined digit.
# Narrow long totals across that face while preserving the character height.
const COMPACT_BALANCE_WIDTH := .207
const Reach = preload("res://field_reach.gd")
# Outer faces of the authored storehouse walls, in its local floor plane.
const FOOTPRINT := Rect2(-1.63,-1.17,3.26,2.35)
const LOCAL_UPGRADE := Vector3(-2.18,0,.65)
const STARTER_SHELL_OFFSET := Vector3(0.0, 0.0, -0.65)
const CAMPAIGN_UPGRADE_OFFSET := Vector3(2.10, 0.0, 1.90)
var house
var refinery: Node3D
var refinery_lamp: StandardMaterial3D
var apron: Node3D
var upgrade_mark: Node3D
# World-space service points follow the storehouse when its authored slot changes.
var SITE: Vector3:
	get: return house.global_position
var APRON: Vector3:
	get: return apron.global_position
var UPGRADE_AT: Vector3:
	get: return upgrade_mark.global_position
var paused_on_upgrade := false
var shelves := Node3D.new()
var bins := {}
var labels := {}
var t2_balance_mounts := false
# Raw landing deltas belong to this stop, distinct from the lifetime stock displayed by hint().
var delivery_units:Dictionary={}
var last_delivery:=-INF
var first_visit_flight:=0
var watching_delivery:=false
var visit := ""
var offer := ""
var world

func install(host) -> void:
	world = host
	house = House.new()
	house.name = "NorthwestStorehouse"
	add_child(house)
	house.position = LOCAL_SITE
	house.configure(world.actor)
	_mount_refinery()
	house.door_motion.connect(func(opening:bool, at:Vector3):
		world._event("gate" if opening else "gate_latch",at))
	shelves.name = "StockBayContents"
	house.add_child(shelves)
	for kind: String in world.Inventory.KINDS:
		var bin := Node3D.new()
		bin.name = kind.capitalize()+"Shelf"
		shelves.add_child(bin)
		bin.global_position = house.bay_position(kind)
		bins[kind] = bin
		world.carry.define_storage(kind,bin)
		var label: Label3D = world.field_env.flat_label(bin,Vector3.ZERO,BALANCE_PIXEL_SIZE)
		label.global_transform = house.bay_label_mount(kind)
		labels[kind] = label
	apron = Offer.new()
	add_child(apron)
	apron.install(world.field_env,Rules.STORAGE[0],LOCAL_APRON)
	apron.name = "StorehouseApron"
	upgrade_mark = Offer.new()
	add_child(upgrade_mark)
	upgrade_mark.install(world.field_env,"storage_stone",upgrade_anchor())
	upgrade_mark.name = "StorehouseUpgradePlot"
	for id: String in Rules.STORAGE:
		world.carry.define_receiver(id,apron if id == Rules.STORAGE[0] else upgrade_mark)
	world.carry.set_storage_layout(landing_position)

func upgrade_anchor() -> Vector3:
	return LOCAL_SITE + CAMPAIGN_UPGRADE_OFFSET if world.inventory.campaign else LOCAL_UPGRADE

func upgrade_approach() -> Vector3:
	var pad := upgrade_mark.global_position
	# Approach the compact yard's upgrade pad from inside the palisade.
	var inward := upgrade_mark.to_global(Vector3.FORWARD * 0.60)
	if world.field_env.is_inside_camp(inward) and world.field_env.travel_clear(inward, pad, 0.20):
		return inward
	return pad

func landing_position(kind: String, index: int) -> Vector3:
	var size: Vector3 = world.FieldArt.unit_extents(kind)
	var bay: Node3D = bins[kind]
	return bay.to_global(Vector3.UP * index * size.y)

func at_apron(at: Vector3) -> bool:
	if not house.visible: return loading_distance(at) <= Reach.NEAR
	return Reach.plot_distance(apron,at) <= Reach.NEAR

func loading_distance(at: Vector3) -> float:
	if not house.visible: return Reach.payment_distance(apron,at,world.layout.actor_radius)
	var d := Reach.plot_distance(apron,at)
	var local: Vector3 = house.to_local(at)
	return minf(d,Reach.distance_to_rect(Vector2(local.x,local.z),FOOTPRINT))

func at_loading_area(at: Vector3) -> bool:
	return house.visible and loading_distance(at) <= Reach.NEAR

func on_upgrade_side(at: Vector3) -> bool:
	if not upgrade_mark.visible: return false
	var d := Reach.plot_distance(upgrade_mark,at)
	return d <= Reach.NEAR+float(world.layout.actor_radius) and d < loading_distance(at)

func _offer_needs_carried() -> bool:
	if offer.is_empty() or not world.inventory.offer_open(offer): return false
	var due: Dictionary = world.inventory.remaining(offer)
	for kind: String in due:
		if int(due[kind]) > 0 and world.carry.available_to_station(kind) > 0: return true
	return false

func on_upgrade_print(at: Vector3) -> bool:
	return upgrade_mark.visible and Reach.plot_distance(upgrade_mark,at) <= 0.0

func target_at(at: Vector3) -> String:
	if not apron.visible: return ""
	# Leave the shelf faces free for withdrawals. The center aisle and
	# doorway both accept deliveries when a carrier stops beside the racks.
	var exchange = world.settlement_loop.exchange
	# 0.10.8 (spec e.4): carrying a depositable kind, the house accepts it
	# from any side, shelf bays included. Empty-handed, a bay stays a
	# withdrawal face (taking stays instant). The upgrade pad only wins
	# while the player stands on its painted print.
	var carrying: bool = house.tier > 0 and world.context.can_unload(world, false)
	if exchange and not exchange.bay_at(at).is_empty() and not carrying: return ""
	var resting: bool = not world.runner_requested_motion and Vector2(world.actor.velocity.x,world.actor.velocity.z).length_squared() < .09
	var deposit_wins: bool = carrying and loading_distance(at) <= Reach.NEAR and not _offer_needs_carried()
	if resting and (on_upgrade_print(at) or (on_upgrade_side(at) and not deposit_wins)):
		return offer
	if loading_distance(at) <= Reach.NEAR: return world.carry.STOCK if house.tier > 0 else offer
	return ""

func refresh(active: bool) -> void:
	var ledger = world.inventory
	var tier: int = Rules.house_tier(ledger) if active else 0
	var slot: Dictionary = world.field_env.Catalog.slot(world.field_env.camp_plan(), "storage_wood") if tier > 0 and world.field_env.camp_layout_level >= 10 else {}
	var tier_two: bool = house.TierTwo.is_t2_slot(slot)
	var mount_changed := tier_two != t2_balance_mounts
	house.use_tier_two(tier_two)
	t2_balance_mounts = tier_two
	house.update_state(tier, ledger.stored)
	offer = Rules.next_storage(ledger) if active else ""
	apron.visible = active and ledger.complete(Rules.FIRST)
	upgrade_mark.visible = house.visible and not offer.is_empty()
	if upgrade_mark.visible:
		upgrade_mark.change_project(offer,ledger)
		upgrade_mark.set_due(ledger,offer,true)
		# Independent pre-tier saves can own a higher bay while the starter
		# receipt is still open. Its next missing upgrade uses this pad too.
		world.carry.define_receiver(offer,upgrade_mark)
	if apron.visible:
		apron.set_depot(ledger,offer,tier > 0)
	for kind: String in bins:
		bins[kind].visible = active and ledger.storage_open(kind)
		var label: Label3D = labels[kind]
		if mount_changed: label.global_transform = house.bay_label_mount(kind)
		var amount := shelf_quantity(ledger.display_units(kind, ledger.stored[kind]))
		if not mount_changed and label.text == amount: continue
		label.text = amount
		label.pixel_size = BALANCE_PIXEL_SIZE * minf(1.0, 3.25 / amount.length())
		if kind not in house.Kinds.ORIGINAL_KINDS:
			var font := label.font if label.font else ThemeDB.fallback_font
			var width := font.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
			width = (width + 2.0 * label.outline_size) * label.pixel_size
			label.scale.x = minf(1.0, COMPACT_BALANCE_WIDTH / maxf(0.001, width))
	_update_interior()

func _process(_dt:float) -> void:
	if house: _update_interior()

func _update_interior() -> void:
	shelves.visible = house.is_interior_visible()

func pause_purchase(at: Vector3, paid_pad: Node3D = null) -> void:
	visit = "done"
	paused_on_upgrade = paid_pad == upgrade_mark if paid_pad else on_upgrade_side(at)

func step(at: Vector3, selected: String = "") -> void:
	if selected==world.carry.STOCK:
		watching_delivery=true
	elif watching_delivery and not at_loading_area(at):
		delivery_units.clear()
		first_visit_flight=world.carry.flight_sequence+1
		watching_delivery=false
	if visit == "done":
		# Only an exit from the paid footprint arms its next tier.
		var paid_pad: Node3D = upgrade_mark if paused_on_upgrade else apron
		if Reach.payment_distance(paid_pad,at,world.layout.actor_radius) <= Reach.NEAR:
			if selected == world.carry.STOCK and house.tier > 0:
				world.carry.visit(world.carry.STOCK)
			return
	if selected.is_empty():
		visit = ""
		return
	visit = "load" if selected == world.carry.STOCK else selected
	world.carry.visit(selected)

func record_delivery(kind:String,bundles:int,sequence:int)->void:
	if sequence<first_visit_flight or not at_loading_area(world.actor.global_position):return
	if world.simulation_time-last_delivery>2.4:delivery_units.clear()
	delivery_units[kind]=int(delivery_units.get(kind,0))+bundles
	last_delivery=world.simulation_time

func delivery_feedback()->String:
	var pending:bool=world.carry.flights.any(func(flight):return flight.to==world.carry.STOCK and flight.sequence>=first_visit_flight)
	if not pending and delivery_units.is_empty():return ""
	for kind:String in world.inventory.KINDS:
		if visit=="load" and world.carry.storage_anchors.has(kind) and world.inventory.storage_open(kind) and world.carry.available_to_station(kind)>int(world.carry.storage_protected.get(kind,0)):
			pending=true
			break
	if not pending and (delivery_units.is_empty() or world.simulation_time-last_delivery>2.4):return ""
	var exchange=world.settlement_loop.exchange
	var parts:=PackedStringArray(["Unloading" if pending or exchange.awaiting_shelf_receipt else "Delivered"])
	for kind:String in world.inventory.KINDS:
		if delivery_units.has(kind):
			parts.append("%d %s"%[world.inventory.display_units(kind,delivery_units[kind]),str(world.inventory.TITLES[kind]).to_lower()])
	return " · ".join(parts)

static func shelf_quantity(amount: int) -> String:
	if amount < 1000:
		return str(amount)
	if amount == 1000000:
		return "1M"
	# A trailing plus marks a lower bound. Never round stock up across a price.
	return "%dk%s" % [floori(amount / 1000.0), "+" if amount % 1000 else ""]

func hint() -> String:
	var stock := PackedStringArray()
	for kind: String in world.Inventory.KINDS:
		if world.inventory.storage_open(kind):
			stock.append("%d %s" % [world.inventory.display_units(kind,world.inventory.stored[kind]),world.Inventory.TITLES[kind].to_lower()])
	var amounts := "Stored · " + " · ".join(stock) if not stock.is_empty() else ""
	if house.tier == 0 or (upgrade_mark.visible and on_upgrade_side(world.actor.position)):
		if visit == "done": return "Step off the plot to start the next upgrade."
		if offer.is_empty(): return amounts
		return "%s · %s" % [Rules.TITLES[offer],Rules.price_text(world.inventory.remaining(offer))] + ("\nStop beside the upgrade plot to pay" if house.tier > 0 else "")
	if house.tier > 0 and not offer.is_empty():
		return "Unload beside the storehouse · Next: " + Rules.TITLES[offer] + " on the nearby plot" + ("\n"+amounts if not amounts.is_empty() else "")
	return amounts

func _mount_refinery() -> void:
	refinery = Node3D.new()
	refinery.name = "CampOilRefinery"
	house.add_child(refinery)
	refinery.position = Vector3(-1.31, .30, .14)
	_refinery_part(Vector3(0., .18, 0.), Vector3(.28, .36, .31), Color("#314c61"))
	_refinery_part(Vector3(0., .38, 0.), Vector3(.30, .05, .34), Color("#a98150"))
	_refinery_part(Vector3(0., .47, -.08), Vector3(.09, .24, .10), Color("#556c7b"))
	refinery_lamp = _refinery_part(Vector3(.148, .24, 0.), Vector3(.031, .07, .12), Color("#548e88"))
	refinery_lamp.emission_enabled = true
	refinery_lamp.emission = Color("#7be9b2")
	refinery_lamp.emission_energy_multiplier = 0.0

func _refinery_part(center: Vector3, size: Vector3, color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = .48
	material.roughness = .52
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = center
	refinery.add_child(part)
	return material

func advance_refinery(dt: float) -> void:
	if not world.camp_active or house.tier == 0 or not world.settlement_loop.can_transact(): return
	var ledger = world.inventory
	if ledger.settlement.level >= 27:
		var recipe: String = ledger.world_state.get("world_01_works",{}).get("recipe","")
		if not recipe.is_empty():
			if load("res://levels/world_orders.gd").produce(ledger,world.carry,dt):
				ledger.mission_event("craft")
				load("res://campaign/milestones.gd").first(ledger.mission_book(),recipe)
				world._checkpoint_lifecycle()
				world.carry.sync()
			if recipe == "rubber": return
	var state: Dictionary = ledger.settlement.refinery
	if world.carry.available_on_shelf("crude_oil") <= 0:
		state.seconds = 0.0
		refinery_lamp.emission_energy_multiplier = 0.0
		return
	var seconds: float = state.seconds + dt
	if seconds < ledger.Settlement.REFINERY_SECONDS:
		state.seconds = seconds
		refinery_lamp.emission_energy_multiplier = .4 if world.access.values.reduced_motion else lerpf(.15, .85, seconds / ledger.Settlement.REFINERY_SECONDS)
		return

	# Commit input and output in one inventory write. The world restores the
	# previous receipt if the save fails.
	state.seconds = 0.0
	state.batches += 1
	ledger.collected[ledger.Settlement.REFINERY_TOKEN + str(state.batches)] = "fuel"
	ledger.stored.crude_oil -= 1
	ledger.stored.fuel += 1
	world._checkpoint_lifecycle()
	world.carry.sync()
	if not world.persist_blocked:
		world._event("refine_fuel", refinery.global_position, "deposit_fuel")

func refinery_hint(feet: Vector3) -> String:
	if world.inventory.carried.crude_oil > 0:
		if house.tier == 0: return "Build the storehouse to refine crude oil"
		return "Bring crude oil to the storehouse refinery"
	if house.tier > 0 and world.field_env.is_inside_camp(feet) and at_loading_area(feet):
		if world.inventory.stored.crude_oil > 0: return "Refining crude oil · fuel goes to storage"
	return ""
