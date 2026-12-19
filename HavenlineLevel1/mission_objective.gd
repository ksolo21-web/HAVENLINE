extends RefCounted
## Read the same purchase keys, prerequisites, unit conversions and exit state as the field.
const Progress = preload("res://field_progression.gd")
const Settlement = preload("res://field_settlement.gd")
const Book = preload("res://mission_book.gd")

static func current(inv) -> Dictionary:
	var state: Dictionary = inv.settlement
	var level := int(state.level)
	var definition := Progress.Levels.current(state)
	if not definition: return task("Continue the campaign")
	if level >= 11:
		if Settlement.current_exit_met(state, inv.build_order, inv.world_state): return task("Level complete")
		return task(load("res://levels/world_orders.gd").objective(inv))
	var pending: Array[String] = []
	for base in definition.exit_conditions().paid:
		var id := definition.purchase_key(base)
		if not inv.complete(id): pending.append(id)
	# An expansion may temporarily hide later payment pads.
	var target := ""
	for id in pending:
		if not inv.offer_open(id): continue
		if target.is_empty(): target = id
		if inv.payment_fraction(id) > 0:
			target = id
			break
	if not target.is_empty():
		var group: Dictionary = Book.catalog.sets.get(str(level),{})
		var title := Progress.offer_title(target)
		if target in group.get("pads",[]):
			title = group.name + " " + str(group.pads.find(target)+1)
			if target == "L3_project_2": title = "Firewood ring"
		return {"id":target,"title":title,"bill":inv.remaining(target),"last":pending.size()==1}
	if not pending.is_empty(): return task("Continue building the camp")
	if Settlement.current_exit_met(state, inv.build_order): return task("Level complete")
	if level == 1:
		if not state.rescued: return task("Rescue the survivor")
		if state.worker_deliveries < 1: return task("Wait for the first crew delivery")
		if state.processed_wood < 1: return task("Cut the first plank")
		return task("Serve the first order")
	return task("Orders served   %d / %d" % [state.served-state.campaign.start_served, definition.customer_demands()])

static func task(title: String) -> Dictionary:
	return {"id":"","title":title,"bill":{},"last":false}

static func bill_text(bill: Dictionary) -> String:
	return Progress.price_text(bill)

static func segments(group: Dictionary, inv, book: Book) -> int:
	var filled := int(Book.catalog.initial_segments)
	for pad in group.pads:
		if pad in book.state.pads or pad in inv.build_order: filled += 1
	return filled
