extends RefCounted
## On-demand projections of the live camp. Never keep references to mutable save data.

const P = preload("res://field_progression.gd")
const Rules = preload("res://field_settlement.gd")
const Logistics = preload("res://field_logistics.gd")
const Sites = preload("res://field_raid_sites.gd")
const Crew = preload("res://field_crew.gd")
const Kinds = preload("res://field_resource_kinds.gd")

const SOURCES := {
	"wood": "Chop trees", "stone": "Break rocks", "meat": "Hunt wildlife",
	"planks": "Take wood to the saw bench", "blocks": "Take stone to the quarry drill",
	"coal": "Mine coal", "metal": "Mine metal ore", "slate": "Mine slate",
	"fuel": "Bring crude oil to the storehouse refinery", "rubber": "Available in a later build"
}
const ROUTES := {
	"wood": "Storehouse to saw bench", "stone": "Storehouse to quarry drill",
	"meat": "Storehouse to cooker", "planks": "Saw bench to storehouse",
	"blocks": "Quarry drill to storehouse", "meal": "Cooker to counter",
	"stored_meal": "Storehouse to counter", "meal_to_store": "Cooker to storehouse"
}

static func station(world, raw: String, names: Array) -> Dictionary:
	var j: Dictionary = world.inventory.settlement
	var cooker := raw == "meat"
	var input := int(j.hoppers[raw])
	var output := Logistics.rack(j, raw)
	var row := {"title": names[0], "state": "Running", "hint": "", "input": input,
		"output": output, "running": false, "low": false}
	if world.encounters.is_machine_down(raw):
		row.state = "Damaged"
		row.hint = "Check Raids for the rebuild cost."
	elif cooker and world.encounters.is_structure_down("furnace"):
		row.state = "No heat"
		row.hint = "Rebuild the furnace to cook again."
	elif world.persist_blocked or not world.field_ready or world.closing:
		row.state = "Paused"
	elif cooker and world.shore_catch.recipe_can_run():
		row.state = "Cooking fish"
		row.input = world.shore_catch.raw_inlet
		row.running = true
	elif output >= Logistics.WORK_RACK or (cooker and world.shore_catch.cook_seconds > 0):
		row.state = "Waiting"
		row.hint = "Collect %s to free the output rack." % names[2]
	else:
		var inbound := int(j.line_load[raw]) + int(world.carry.incoming(raw, raw))
		var pack: int = world.carry.available_to_station(raw)
		var shelf: int = world.carry.available_on_shelf(raw)
		row.running = input > 0
		row.low = input + inbound + pack + shelf <= 1
		if not row.running:
			row.state = "Idle"
			if inbound > 0: row.hint = "A delivery is on its way."
			elif pack > 0:
				row.hint = "Load %s from your pack." % names[1]
				if not world.settlement_loop.works.automatic_handoff(raw):
					row.hint = "Use Load from pack in Workshops."
			elif shelf > 0: row.hint = "There’s %s in the storehouse." % names[1]
			else: row.hint = "%s for %s." % [SOURCES[raw], names[1]]
		elif row.low:
			row.hint = "Last load of %s. %s to restock." % [names[1], SOURCES[raw]]
	return row

static func belt(world, lane: String) -> Dictionary:
	var belts = world.settlement_loop.conveyors
	var j: Dictionary = world.inventory.settlement
	var loaded := int(j.line_load[lane]) > 0
	var reason := ""
	if belts.blocked_lane == lane:
		reason = "Route disconnected"
	elif lane in ["meal", "stored_meal"] and j.counter_stock >= belts.buffer_capacity():
		reason = "Counter full"
	elif lane in Logistics.RAW:
		if world.encounters.is_machine_down(lane): reason = "Workshop damaged"
		elif j.hoppers[lane] >= Rules.HOPPER_CAPACITY: reason = "Input full"
	elif lane in ["blocks", "planks", "meal_to_store"]:
		var product := "meal" if lane == "meal_to_store" else lane
		if j.product_store[product] >= Logistics.SPACE[product]: reason = "Storage full"
	if reason.is_empty() and loaded and j.line_progress[lane] >= 1.0:
		reason = "Delivery held"
	var state := "In transit" if loaded else "Idle"
	if loaded and not belts._can_advance(lane, j): state = "Queued"
	if not reason.is_empty(): state = "Blocked"
	return {"title": ROUTES[lane], "state": state, "hint": reason}

static func production(dock) -> Dictionary:
	var world = dock.world
	var belts = world.settlement_loop.conveyors
	var data := {"stations": [], "belts": [], "running": 0, "blocked": 0, "low": 0}
	for raw: String in dock.WORKSHOPS:
		if not world.inventory.is_machine_owned(raw): continue
		var row := station(world, raw, dock.WORKSHOPS[raw])
		data.stations.append(row)
		data.running += int(row.running)
		data.low += int(row.low)
	if world.camp_active and world.depot.house.tier > 0:
		var crude: int = world.carry.available_on_shelf("crude_oil")
		var running: bool = crude > 0 and world.settlement_loop.can_transact()
		data.refinery = {"state": ("Running" if running else "Paused") if crude > 0 else "Idle",
			"crude": crude, "fuel": world.carry.available_on_shelf("fuel")}
	var catch_run = world.shore_catch
	if catch_run.working():
		var hold := ""
		if not world.settlement_loop._producer_usable("meat"): hold = "Cooker unavailable"
		elif catch_run.raw_inlet >= Rules.HOPPER_CAPACITY: hold = "Fish inlet full"
		var state := "In transit" if catch_run.in_transit else "Idle"
		if not hold.is_empty():
			state = "Blocked"
			data.blocked += 1
		data.belts.append({"title": "Fishing dock to cooker", "state": state, "hint": hold})
	for lane: String in Logistics.LANES:
		# Catalog tracks can omit optional return routes. A disconnected
		# required track still needs an explicit warning.
		if not belts.line_live(lane): continue
		if belts.lengths.get(lane, 0.0) <= 0.0 and belts.blocked_lane != lane: continue
		var row := belt(world, lane)
		data.belts.append(row)
		data.blocked += int(row.state == "Blocked")
	return data

static func shortage(bill: Dictionary, available: Dictionary) -> Dictionary:
	var missing := {}
	for kind: String in bill:
		var amount := int(bill[kind]) - int(available.get(kind, 0))
		if amount > 0: missing[kind] = amount
	return missing

static func readiness(clock, pack: Dictionary, tower: bool) -> Dictionary:
	var status := "No active raid"
	if clock.phase != "quiet":
		var entrance: String = Sites.TITLES.get(clock.entrance, "Camp")
		if clock.phase == "warning":
			var seconds := maxi(0, ceili(clock.seconds_left))
			status = "%s in %d:%02d" % [entrance, seconds / 60, seconds % 60]
		else:
			status = entrance + (" breached" if clock.is_down(clock.entrance) else " under attack")
	var rows := []
	var total := {}
	for id: String in clock.condition:
		var bill: Dictionary = clock.repair_bill(id)
		if bill.is_empty(): continue
		for kind: String in bill:
			total[kind] = int(total.get(kind, 0)) + int(bill[kind])
		rows.append({"title": Sites.TITLES[id], "hp": clock.hp(id), "max_hp": clock.MAX_HP[id],
			"action": "Rebuild" if id in Sites.BUILDINGS and clock.is_down(id) else "Repair",
			"bill": bill, "missing": shortage(bill, pack)})
	return {"status": status, "repairs": rows, "total": total, "missing": shortage(total, pack),
		"tower": "Not built" if not tower else "%d / %d HP" % [clock.hp("tower"), clock.MAX_HP.tower]}

static func project(world, id: String, title: String, remaining: Dictionary, paid: float) -> Dictionary:
	var due := {}
	var available := {}
	for kind: String in Kinds.PRICE_KINDS:
		if remaining.get(kind, 0) <= 0: continue
		due[kind] = int(remaining[kind])
		# Already airborne payments count only toward their own destination.
		var dest := "work:survivor_plot" if id == P.SURVIVOR else id
		var count: int = world.carry.available_to_station(kind) + world.carry._outstanding(kind, dest, false)
		if world.carry._can_send_from_shelf(kind):
			count += world.carry.available_on_shelf(kind)
		available[kind] = count
	return {"title": title, "paid": paid, "due": due, "missing": shortage(due, available)}

static func planner(world) -> Dictionary:
	var book = world.inventory
	var j: Dictionary = book.settlement
	var projects := []
	for id: String in book.costs:
		if not book.offer_open(id): continue
		var row := project(world, id, P.offer_title(id), book.remaining(id), book.payment_fraction(id))
		if not row.due.is_empty(): projects.append(row)
	var rescue := Crew.survivor_due(j, book.survivor_cost)
	if world.camp_active and rescue > 0:
		var cost := Crew.survivor_bill(j, book.survivor_cost)
		projects.append(project(world, P.SURVIVOR, "Rescue survivor", {"wood": rescue}, 1.0 - float(rescue) / cost))
	var ready := 0
	for row: Dictionary in projects:
		if row.missing.is_empty(): ready += 1
	return {"projects": projects, "ready": ready}
