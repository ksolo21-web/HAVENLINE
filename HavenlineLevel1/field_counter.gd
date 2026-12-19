extends Node3D

signal served(order: int)
signal exchange_event(event: String, at: Vector3)

const Market = preload("res://field_market.gd")
const Art = preload("res://field_art.gd")
const COUNTER = preload("res://assets/customer_counter/self_service_counter.glb")
const ORDER_PLATE = preload("res://assets/customer_counter/order_plate.svg")
const ORDER_ITEM = preload("res://assets/customer_counter/roast_order.png")
const CUSTOMER_PORTRAITS := ["cust_bald_m", "cust_brown_f", "cust_bun_f"]
const CENTER_X: = 2.8
const HALF_BAY: = 0.955
const HALF_DEPTH: = 1.825
const GUARD_HEIGHT: = 2.4
const CUSTOMER_Z := 0.955
const CampCatalog := preload("res://field_camp_catalog.gd")
const CAPACITY := 6
const SPACING := 0.85
const CIVILIAN_GATE_LANDING := 1.55
const APPROACH_SPEED: = 1.65
const FOOD_TO_BOARD: = 0.36
const EXCHANGE_TIME: = 0.88
const HATCH_TOP := 1.08
const CASH_ARRIVAL := 0.48
const HATCH_CASH_ARRIVAL := 0.72

var world
var model: Node3D
var service_point: = Marker3D.new()
var customer_point: = Marker3D.new()
var food_rest: = Marker3D.new()
var payment_rest: = Marker3D.new()
var queue: Array[Dictionary] = []
var leaving: Array[Dictionary] = []
var active: = false
var make_customer: Callable
var take_payment: Callable
var freeze_order: Callable
var next_order: = 1
var arrival_clock: = 0.0
var queue_clock: = 0.0
var sale_order: = 0
var sale_elapsed: = 0.0
var sale_committed: = false
var sale_goods: Array[Dictionary] = []
var paid_amount: = 0
var meal: Node3D
var jerky_label: Label3D
var jerky_size := Vector2.ZERO
var cash: Node3D
var cash_pile: Array[Node3D] = []
var public_piles: = {}
var guard: = StaticBody3D.new()
var exterior_route := {}
var queue_axis := Vector3.BACK
var outside_arrival := Vector3.ZERO
var outside_exit := Vector3.ZERO
var hatch_shelf: Node3D
var lane_floor
var twin_lane := false

func setup(host, visitor_factory: Callable, sale_callback: Callable, order_callback: = Callable()) -> void :
	world = host
	make_customer = visitor_factory
	take_payment = sale_callback
	freeze_order = order_callback
	model = COUNTER.instantiate()
	model.name = "NorthSelfServiceCounter"
	add_child(model)

	# The fence-line counter carries its own fence-tie end posts (x = 0.045, z = +/-1.65),
	# so the donor gate posts are no longer stacked on its ends.
	_add_marker(service_point, "WorkerInside", Vector3(1.54, 0, 2.0))
	_add_marker(customer_point, "CustomerOutside", Vector3(0, 0, CUSTOMER_Z))

	_add_marker(food_rest, "MealOnBoard", Vector3(0.2, 1.08, 1.23))
	_add_marker(payment_rest, "NotesOnBoard", Vector3(0.50, 1.085, -1.16))
	var shape: = CollisionShape3D.new()
	var box: = BoxShape3D.new()
	box.size = Vector3(HALF_BAY * 2.0, GUARD_HEIGHT, HALF_DEPTH * 2.0)
	shape.shape = box
	shape.position.y = GUARD_HEIGHT * 0.5
	guard.name = "SolidCounterBody"
	guard.add_child(shape)
	guard.collision_layer = 0
	guard.collision_mask = 0
	add_child(guard)
	hide()

func _attach_to_palm(body: Node3D, bone: String) -> BoneAttachment3D:
	for rig: Skeleton3D in body.find_children("*", "Skeleton3D", true, false):
		if rig.find_bone(bone) >= 0:
			var hand: = BoneAttachment3D.new()
			hand.bone_name = bone
			rig.add_child(hand)
			return hand
	return null

func _add_marker(marker: Marker3D, label: String, point: Vector3) -> void :
	marker.name = label
	marker.position = point
	add_child(marker)

func set_active(enabled: bool, last_served: int) -> void :
	if enabled == active:
		return
	active = enabled
	visible = enabled
	guard.collision_layer = 1 if enabled else 0
	if enabled:
		var bay := CampCatalog.slot(world.field_env.camp_plan(), "north_counter")
		var at := CampCatalog.point(bay.xz)
		var layout = world.get("camp_layout")
		if layout and layout.positions.has("north_counter"):
			at = layout.center("north_counter")
		move_to_civilian_lane(at)
		next_order = last_served + 1
		arrival_clock = 0.0
		return
	for group: Array in [queue, leaving]:
		for visitor: Dictionary in group:
			visitor.body.hide()
			visitor.body.queue_free()
		group.clear()
	_clear_presentations()
	sync_lane()
	world.field_env.set_counter_hatch(Vector2.INF)



func move_to_civilian_lane(at: Vector2) -> void:
	# Visitors hold their world-space feet on a camp move; persistent
	# order IDs, food and cash belong to the existing counter.
	var saved_feet := {}
	for visitors in [queue, leaving]:
		for entry: Dictionary in visitors:
			var guest := entry.body as Node3D
			if is_instance_valid(guest):
				saved_feet[guest] = guest.global_position
	global_position = Vector3(at.x, 0.0, at.y)

	var lane := CampCatalog.counter_lane(world.field_env.camp_plan(), at)
	customer_point.position = Vector3(float(lane.x) - at.x, 0.0, CUSTOMER_Z)
	service_point.position = Vector3(1.54, 0.0, 2.0)
	var route := CampCatalog.exterior_counter_service(maxi(1, world.field_env.camp_layout_level), at)
	var changed := exterior_route != route
	exterior_route = route
	var sill := Vector2.INF
	if not route.is_empty():
		var front := CampCatalog.point(route.front)
		customer_point.global_position = Vector3(front.x, 0.0, front.y)
		var entry := CampCatalog.point(route.enter)
		var exit := CampCatalog.point(route.exit)
		outside_arrival = to_local(Vector3(entry.x, 0.0, entry.y))
		outside_exit = to_local(Vector3(exit.x, 0.0, exit.y))
		queue_axis = customer_point.position.direction_to(outside_arrival)
		sill = at
		_place_hatch_shelf(sill)
	elif is_instance_valid(hatch_shelf):
		hatch_shelf.hide()
	world.field_env.set_counter_hatch(sill if active else Vector2.INF)
	if changed:
		# Fence growth can claim the old lane. Commit the new route and
		# visitor positions in the same tick as the new camp polygon.
		while queue.size() > queue_capacity():
			var tail: Dictionary = queue.pop_back()
			next_order = int(tail.order)
			tail.body.hide()
			tail.body.queue_free()
		for i in queue.size():
			queue[i].body.position = _slot(i) if not route.is_empty() else arrival_position()
			queue[i].entering = route.is_empty()
		for visitor in leaving:
			visitor.body.hide()
			visitor.body.queue_free()
		leaving.clear()
	else:
		for guest: Node3D in saved_feet:
			guest.global_position = saved_feet[guest]
	world.field_env.counter_center_x = at.x
	sync_lane()

func sync_lane() -> void:
	var paid := 0
	if active and not exterior_route.is_empty() and world.inventory.settlement.get("level",1) >= 14:
		var book = world.inventory
		if book.work_owned("customer_lane_2"): paid = 3
		elif book.work_owned("customer_lane_2_step2"): paid = 2
		elif book.work_owned("customer_lane_2_step1"): paid = 1
	if lane_floor:
		if paid == lane_floor.stage:
			lane_floor.position = customer_point.position
			return
		lane_floor.free()
		lane_floor = null
	twin_lane = paid == 3
	if paid > 0:
		lane_floor = load("res://levels/customer_lane.gd").new()
		lane_floor.install(self,paid)

func _place_hatch_shelf(sill: Vector2) -> void:
	if not is_instance_valid(hatch_shelf):
		hatch_shelf = Marker3D.new()
		hatch_shelf.name = "CounterDeckHandoff"
		add_child(hatch_shelf)
	hatch_shelf.global_position = Vector3(sill.x - 0.75, HATCH_TOP - 0.10, sill.y + 1.25)
	hatch_shelf.show()

func transfer_focus() -> Vector3:
	if not exterior_route.is_empty() and is_instance_valid(hatch_shelf):
		return hatch_shelf.global_position + Vector3.UP * 0.10
	return food_rest.global_position

func queue_capacity() -> int:
	return CAPACITY if exterior_route.is_empty() else int(exterior_route.slots)

func arrival_position() -> Vector3:
	if exterior_route.is_empty():
		return to_local(civilian_gate_position() + Vector3.LEFT * CIVILIAN_GATE_LANDING)
	return outside_arrival

func civilian_gate_position() -> Vector3:
	var at := CampCatalog.gate_position(world.field_env.camp_plan(), "gate-west-civilian")
	return Vector3(at.x, 0, at.y)

func gate_visitors() -> Array[Vector4]:
	var feet: Array[Vector4] = []
	if not exterior_route.is_empty(): return feet
	for group in [queue, leaving]:
		for entry: Dictionary in group:
			var at: Vector3 = entry.body.global_position
			feet.append(Vector4(at.x, at.y, at.z, 0.21))
	return feet

func _clear_presentations() -> void :
	for entry in sale_goods:
		if is_instance_valid(entry.item): entry.item.queue_free()
	sale_goods.clear()
	if is_instance_valid(cash): cash.queue_free()
	meal = null
	jerky_label = null
	cash = null
	sale_order = 0
	sale_elapsed = 0.0
	sale_committed = false
	paid_amount = 0



func constrain_actor(from: Vector3, to: Vector3, radius: float) -> Vector3:
	if not active: return to
	var start: = to_local(from)
	var finish: = to_local(to)
	var span: = HALF_BAY + radius
	var depth: = HALF_DEPTH + radius
	var in_board: = absf(finish.x) < span and absf(finish.z) < depth
	var crossed: = false
	if start.x * finish.x < 0.0:
		var crossing_z: = lerpf(start.z, finish.z, - start.x / (finish.x - start.x))
		crossed = absf(crossing_z) < depth
	if not in_board and not crossed: return to
	var side: = -1.0 if start.x < - 0.001 else 1.0
	finish.x = side * (span + 0.006)
	finish.y = 0.0
	return to_global(finish)

func at_service(at: Vector3) -> bool:
	if active and world.settlement_loop and world.settlement_loop.conveyors:
		var network = world.settlement_loop.conveyors.network
		if network and network.receiver and network.receiver.at_pickup(at): return true
	if not active:
		return false
	var local: = to_local(at)

	var along: = clampf(local.z, - HALF_DEPTH + 0.16, HALF_DEPTH - 0.16)
	return local.x >= 0.955 and Vector2(local.z - along, local.x - 1.12).length() <= 1.3 and absf(local.y) < 0.65

func front_ready(order: int) -> bool:
	if not active or queue.is_empty() or int(queue[0].order) != order:
		return false
	return (queue[0].body as Node3D).position.distance_to(customer_point.position) < 0.035

func awaiting_payment(order: int) -> bool:
	return order == sale_order and not sale_committed and sale_elapsed >= FOOD_TO_BOARD and front_ready(order)

func _slot(i: int) -> Vector3:
	if twin_lane:
		var order: int = queue[i].order if i < queue.size() else next_order + i - queue.size()
		return lane_floor.slot(self,i,order)
	var direction := Vector3.BACK if exterior_route.is_empty() else queue_axis
	return customer_point.position + direction * (i * SPACING)

func _order_request(visitor: Node3D) -> Node3D:
	var card: = Node3D.new()
	card.name = "OrderRequest"
	visitor.add_child(card)
	card.position.y = 1.9
	for layer in [ORDER_PLATE, ORDER_ITEM]:
		var art: = Sprite3D.new()
		art.texture = layer
		art.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		art.pixel_size = 0.0065
		art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if layer == ORDER_ITEM:
			art.offset = Vector2(0, 9)
			art.render_priority = 2
		else: art.render_priority = 1
		card.add_child(art)
	var label: = Label3D.new()
	label.name = "OrderBasket"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size = 9
	label.font_size = 39
	label.pixel_size = 0.009
	label.modulate = Color("#fff3d2")
	label.outline_modulate = Color("#173754")
	label.render_priority = 4
	label.position = Vector3(0, 0.44, 0)
	card.add_child(label)
	return card

func _admit() -> void :

	if queue.size() + leaving.size() >= queue_capacity():
		return
	var entrance := arrival_position()
	if twin_lane: entrance.x += lane_floor.offset(next_order)
	for other: Dictionary in queue:
		if (other.body as Node3D).position.distance_to(entrance) < SPACING:
			return
	var asset: String = CUSTOMER_PORTRAITS[next_order % CUSTOMER_PORTRAITS.size()]
	var visitor: Node3D = make_customer.call(asset)
	if not visitor:
		return
	visitor.name = "Customer%d" % next_order
	visitor.add_to_group("snow_track_survivors")
	visitor.position = entrance
	add_child(visitor)
	queue.append({"order": next_order, "body": visitor, "phase": 0.0, "request": _order_request(visitor), 
		"right": _attach_to_palm(visitor, "Palm.R"), "left": _attach_to_palm(visitor, "Palm.L"), "entering": exterior_route.is_empty()})
	next_order += 1

func _step_visitor(entry: Dictionary, target: Vector3, dt: float) -> bool:
	var visitor: Node3D = entry.body
	var old: = visitor.position
	var next: = old.move_toward(target, APPROACH_SPEED * dt)
	if world.field_env.travel_clear(to_global(old), to_global(next), 0.21):
		visitor.position = next
	var step: = visitor.position - old
	var moving: = step.length_squared() > 1e-06
	if moving:
		visitor.rotation.y = lerp_angle(visitor.rotation.y, atan2(step.x, step.z), clampf(dt * 13.0, 0, 1))
		entry.phase = fposmod(float(entry.phase) + step.length() / 1.4, 1.0)
	else:
		var facing := 0.0 if exterior_route.is_empty() else PI * 0.5
		visitor.rotation.y = lerp_angle(visitor.rotation.y, facing, clampf(dt * 9.0, 0, 1))
	if visitor.has_method("pose"):
		if not moving and int(entry.order) == sale_order:
			visitor.pose("receive", clampf(sale_elapsed / (FOOD_TO_BOARD + EXCHANGE_TIME), 0, 1))
		else:
			visitor.pose("walk" if moving else "idle", entry.phase if moving else fposmod(queue_clock * 0.55 + 0.17 * int(entry.order), 1.0))
	if entry.has("food"):
		for i in entry.food.size():
			var food: Node3D = entry.food[i]
			food.global_position = _buyer_food_position(entry, food)
	return visitor.position.is_equal_approx(target)

func _walk_queue(dt: float) -> void :
	var encounters = world.get("encounters")
	var evacuating: bool = not exterior_route.is_empty() and encounters != null and encounters.raids.clock.phase in ["warning", "attack"]
	if twin_lane:
		if evacuating:
			lane_floor.reset()
		elif lane_floor.waiting > 0 and queue.size() + leaving.size() < queue_capacity():
			var previous := next_order
			_admit()
			if next_order > previous: lane_floor.waiting -= 1
	else:
		arrival_clock -= dt
		if arrival_clock <= 0 and not evacuating:
			_admit()
			arrival_clock = 1.4
	queue_clock += dt
	if not exterior_route.is_empty():
		_walk_exterior_queue(dt, evacuating)
		return
	var gate_open: bool = world.field_env.perimeter_stage < 1
	if not gate_open:
		for gate in world.gates:
			if gate.gate_id != "gate-west-civilian": continue
			gate_open = gate.breached or gate.angle >= PI * 0.5 - 0.01
			break
	for i in queue.size():
		queue[i].request.visible = i == 0 and not sale_committed
		var entry := queue[i]
		var target := _slot(i)
		if entry.get("entering", false):
			# Guests wait outside the sweep before they walk through the opening.
			if not gate_open: continue
			var threshold := to_local(civilian_gate_position())
			threshold.x = target.x
			if _step_visitor(entry, threshold, dt): entry.entering = false
			continue
		if i > 0:
			target.z = maxf(target.z, queue[i - 1].body.position.z + SPACING)
		_step_visitor(entry, target, dt)
	for i in range(leaving.size() - 1, -1, -1):
		var entry := leaving[i]
		if entry.leg == 1 and not gate_open: continue
		var threshold := to_local(civilian_gate_position())
		var target := Vector3(customer_point.position.x, 0, threshold.z) if entry.leg == 0 else threshold + Vector3.LEFT * CIVILIAN_GATE_LANDING
		if _step_visitor(entry, target, dt):
			if entry.leg == 0:
				entry.leg = 1
			else:
				entry.body.queue_free()
				leaving.remove_at(i)

func _walk_exterior_queue(dt: float, evacuating: bool) -> void:
	if evacuating and sale_order == 0 and not queue.is_empty():
		next_order = int(queue[0].order)
		for entry in queue:
			entry.request.hide()
			if twin_lane:
				# On warning both lines take shelter outside, without
				# crossing the occupied departure strip or the palisade.
				entry.body.hide()
				entry.body.queue_free()
			else:
				entry.leg = 0
				leaving.append(entry)
		queue.clear()
	for i in queue.size():
		var entry := queue[i]
		entry.request.visible = i == 0 and not sale_committed
		var target := _slot(i)
		var ahead := i - (2 if twin_lane else 1)
		if ahead >= 0:
			var gap: float = (target - queue[ahead].body.position).dot(queue_axis)
			if gap < SPACING: target += queue_axis * (SPACING - gap)
		_step_visitor(entry, target, dt)
	for i in range(leaving.size() - 1, -1, -1):
		var entry := leaving[i]
		var exit := outside_exit
		if twin_lane: exit.x = customer_point.position.x - lane_floor.EXIT_OFFSET
		if not entry.has("turn"):
			entry.turn = entry.body.position + exit - outside_arrival
		var target: Vector3 = entry.turn if entry.leg == 0 else exit
		if _step_visitor(entry, target, dt):
			if entry.leg == 0:
				entry.leg = 1
			else:
				entry.body.hide()
				entry.body.queue_free()
				leaving.remove_at(i)

func delivery_position(slot: int = 0) -> Vector3:
	return stock_position("meal", slot)

func _has_serving_belt() -> bool:
	return _serving_feed() != null

func _serving_feed():
	var loop = world.get("settlement_loop")
	if not loop or not loop.conveyors or not loop.conveyors.network:
		return null
	return loop.conveyors.network.counter_feed

func meal_pile_piece(id: int) -> Node3D:
	var pile: Array = public_piles.get("meal", [])
	var feed = _serving_feed()
	var capacity: int = feed.receiver.CAPACITY if feed and feed.receiver else 4
	var index: = posmod(id, capacity)
	return pile[index] if index < pile.size() else null

func stock_position(kind: String, slot: int = 0) -> Vector3:
	if kind == "meal" and _has_serving_belt():
		var network = world.settlement_loop.conveyors.network
		if network.receiver:
			return network.counter_buffer_position(network.receiver.position_in_queue(slot, world.inventory.settlement.market.sold.meal))
		var slot_at: Vector3 = network.counter_buffer_position(slot % 2)
		return slot_at + Vector3.UP * 0.24 * floori(slot / 2.0)
	return _board_stock(kind, slot)

func _board_stock(kind: String, slot: int) -> Vector3:
	var x: = -1.16
	if kind == "planks": x = - 0.52
	elif kind == "blocks": x = 0.14
	var size: = Art.unit_extents(kind)
	return to_global(Vector3(0.075, 1.088 + size.y * slot, -x))

func _guest_palm(entry: Dictionary, side: String) -> Vector3:
	var palm: = entry[side] as BoneAttachment3D
	if palm:
		var rig := palm.get_parent() as Skeleton3D
		var bone := palm.get_bone_idx()
		if rig and bone >= 0:
			rig.force_update_all_bone_transforms()
			return rig.to_global(rig.get_bone_global_pose(bone).origin)
	return (entry.body as Node3D).to_global(Vector3( - 0.25 if side == "right" else 0.25, 0.86, 0.24))

func _buyer_food_position(entry: Dictionary, food: Node3D) -> Vector3:
	var rise := 0.01 + float(food.get_meta("buyer_stack", 0.0))
	return _guest_palm(entry, "right") + Vector3.UP * rise

static func _arc(a: Vector3, b: Vector3, t: float, lift: float) -> Vector3:
	var u: = clampf(t, 0, 1)
	return a.lerp(b, smoothstep(0, 1, u)) + Vector3.UP * (4.0 * u * (1.0 - u) * lift)

func _through_hatch(origin: Vector3, sill: Vector3, target: Vector3, progress: float) -> Vector3:
	if progress < 0.60:
		return _arc(origin, sill, progress / 0.60, 0.22)
	return _arc(sill, target, (progress - 0.60) / 0.40, 0.12)

# Standalone and pre-campaign markets sell normal goods without a level.
func _trade_kind() -> String:
	if world.inventory.settlement.get("level", 1) < 11: return ""
	return world.inventory.world_state.get("world_01_works", {}).get("trade", "")

func _show_order(card: Node3D, order: Dictionary) -> void :
	if order.is_empty():
		card.hide()
		return
	card.show()
	var trade := _trade_kind()
	var single_meal: bool = trade != "jerky" and order.goods.size() == 1 and order.goods.get("meal", 0) == 1
	for i in 2:
		card.get_child(i).visible = single_meal
	var label: = card.get_node("OrderBasket") as Label3D
	label.visible = not single_meal
	if single_meal: return
	var groups: = PackedStringArray()
	for kind: String in Market.PRODUCTS:
		var count: = int(order.goods.get(kind, 0))
		if count == 0: continue
		var word: = "Meal" if kind == "meal" and count == 1 else ("Meals" if kind == "meal" else kind.capitalize())
		if trade == "jerky": word = "Jerky"
		if trade in ["caravan","contract"]: word = trade.capitalize() + " " + word
		groups.append("%d %s" % [count, word])
	var text := "  +  ".join(groups)
	if trade == "jerky":
		if jerky_label != label or label.text != text:
			var size := ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size)
			jerky_size = (size + Vector2.ONE * 2 * label.outline_size) * label.pixel_size
			jerky_label = label
		_place_jerky_label()
	label.text = text

# A sale can stay on screen while the player pinches. Keep the basket by
# the customer's head, using the vacant side if the objective covers it.
func _place_jerky_label() -> void:
	var camera: Camera3D = world.camera
	var anchor: Vector3 = jerky_label.get_parent().global_position + Vector3.UP * 0.44
	var center := camera.unproject_position(anchor)
	var pixels := camera.unproject_position(anchor + camera.global_basis.x).distance_to(center)
	var size := jerky_size * pixels
	var hud = world.opening_hud
	var objective: Rect2 = hud.objective.get_global_rect()
	var rect := Rect2(center-size*0.5,size)
	if pixels > 0 and hud.objective.visible and rect.intersects(objective):
		var margin := pixels * 0.06
		var down := objective.end.y - rect.position.y + margin
		var safe: Rect2 = hud._safe_rect()
		for side in [-1.0,1.0]:
			var across: float = side * (size.x * 0.5 + 0.31 * pixels)
			var target := Rect2(rect.position + Vector2(across,down),size)
			if safe.encloses(target):
				anchor += (camera.global_basis.x * across - camera.global_basis.y * down) / pixels
				break
	jerky_label.global_position = anchor

func _prepare_sale(order: Dictionary) -> void :
	sale_order = int(order.id)
	sale_elapsed = 0.0
	paid_amount = int(order.price)
	var stack_height: = 0.0
	var feed = _serving_feed()
	var sold: int = world.inventory.settlement.market.sold.meal
	var jerky := _trade_kind() == "jerky"
	if jerky: world._sync_smokehouse()
	for kind: String in Market.PRODUCTS:
		for slot in int(order.goods.get(kind, 0)):
			var staged: Dictionary = feed.runs[sold + slot] if kind == "meal" and feed and not feed.receiver else {}
			var item: Node3D = world.smokehouse.portion() if jerky and kind == "meal" else Art.make(kind)
			item.set_meta("buyer_stack", stack_height)
			stack_height += Art.unit_extents(kind).y
			item.hide()
			add_child(item)
			item.global_position = stock_position(kind, slot) if staged.is_empty() else staged.position
			if not staged.is_empty():
				item.global_rotation.y = staged.yaw
			elif kind == "meal" and feed and feed.receiver:
				item.rotation.y = -PI * 0.5
			sale_goods.append({"source": item.global_position, "item": item, "staged": not staged.is_empty()})
			if kind == "meal" and meal == null: meal = item

func _serve(dt: float) -> void :
	if is_instance_valid(jerky_label) and jerky_label.is_visible_in_tree(): _place_jerky_label()
	sale_elapsed += dt
	if not sale_committed:
		if not front_ready(sale_order):
			_clear_presentations()
			return
		if sale_elapsed < FOOD_TO_BOARD:
			return
		if not take_payment.call(sale_order):
			_clear_presentations()
			return
		sale_committed = true
		cash = Art.make("money")
		add_child(cash)
		exchange_event.emit("counter_trade", food_rest.global_position)
	var t: = clampf((sale_elapsed - FOOD_TO_BOARD) / EXCHANGE_TIME, 0, 1)
	var buyer: Dictionary = queue[0]
	var body: Node3D = buyer.body
	for i in sale_goods.size():
		var visual: Dictionary = sale_goods[i]
		var piece: Node3D = visual.item
		piece.show()
		var destination := _buyer_food_position(buyer, piece)
		var stock: Vector3 = visual.source
		var reach: = (t - 0.12 - i * 0.065) / 0.49
		if not exterior_route.is_empty():
			var sill := hatch_shelf.global_position + Vector3(0.0, 0.10, 0.05)
			piece.global_position = _through_hatch(stock, sill, destination, reach)
		elif visual.staged:
			reach = (t - 0.08 - i * 0.3) / 0.52
			piece.global_position = _arc(stock, destination, reach, 0.16)
		else:
			piece.global_position = _arc(stock, destination, reach, 0.23)
		piece.global_rotation.y = lerp_angle(piece.global_rotation.y, body.global_rotation.y, clampf(10.0 * dt, 0, 1))
	var cash_arrival := CASH_ARRIVAL if exterior_route.is_empty() else HATCH_CASH_ARRIVAL
	var hand := _guest_palm(buyer, "left")
	if exterior_route.is_empty():
		cash.global_position = _arc(hand, payment_rest.global_position, t / cash_arrival, 0.27)
	else:
		var sill := hatch_shelf.global_position + Vector3(0.0, 0.10, -0.05)
		cash.global_position = _through_hatch(hand, sill, payment_rest.global_position, t / cash_arrival)
	cash.visible = t < cash_arrival
	if t < 1.0: return
	var receipt: = sale_order
	queue.pop_front()
	buyer.request.hide()
	buyer.leg = 0
	buyer.food = []
	for visual in sale_goods:
		var piece: Node3D = visual.item
		piece.reparent(body)
		buyer.food.append(piece)
	sale_goods.clear()
	leaving.append(buyer)
	_clear_presentations()
	served.emit(receipt)

func cash_in_exchange() -> int:
	if sale_order == 0 or not sale_committed: return 0
	var cash_arrival := CASH_ARRIVAL if exterior_route.is_empty() else HATCH_CASH_ARRIVAL
	return paid_amount if (sale_elapsed - FOOD_TO_BOARD) / EXCHANGE_TIME < cash_arrival else 0

func show_cash(balance: int) -> void :
	var visible_count: = clampi(balance - cash_in_exchange(), 0, 2) if active else 0
	while cash_pile.size() < visible_count:
		var note: = Art.make("money")
		note.name = "CounterCash"
		add_child(note)
		cash_pile.append(note)
	for i in cash_pile.size():
		var note: Node3D = cash_pile[i]
		note.visible = i < visible_count
		if note.visible:
			var size: = Art.unit_extents("money")
			note.position = payment_rest.position + Vector3(0.0, size.y * i, 0.0)

func show_goods(journal: Dictionary) -> void :
	var feed = _serving_feed()
	var station = feed.receiver if feed else null
	var sold: int = journal.market.sold.meal
	for kind: String in Market.PRODUCTS:
		var belt_stock: bool = kind == "meal" and feed != null
		var wide: bool = belt_stock and station != null
		var capacity: int = station.CAPACITY if wide else 4
		var incoming: int = world.settlement_loop.exchange.incoming_at("counter", kind)
		var count: = clampi(Market.available(journal, kind) - incoming, 0, capacity) if active else 0
		var pile: Array = public_piles.get_or_add(kind, [])


		var needed: int = capacity if belt_stock and count > 0 else count
		while pile.size() < needed:
			var resource: = Art.make(kind)
			resource.name = "Counter" + kind.capitalize()
			resource.hide()
			add_child(resource)
			pile.append(resource)
		for index in pile.size():
			var piece: Node3D = pile[index]
			var rank: = posmod(index - sold, capacity) if belt_stock else index
			var visible_piece: = rank < count and index < capacity
			if visible_piece:
				var staged: Dictionary = feed.runs.get(sold + rank, {}) if belt_stock and not wide else {}
				if not staged.is_empty():
					piece.global_position = staged.position
					piece.global_rotation.y = staged.yaw
				else:
					var target: = stock_position(kind, rank)
					var recent: bool = piece.get_meta("meal_sequence", -1) == sold + rank
					if belt_stock and piece.visible and recent and piece.global_position.distance_to(target) < 1.26:
						piece.global_position = piece.global_position.move_toward(target, get_physics_process_delta_time() * 3.6)
					else:
						piece.global_position = target
					piece.rotation.y = - PI * 0.5 if wide else 0.0
				if belt_stock: piece.set_meta("meal_sequence", sold + rank)
			piece.visible = visible_piece

func _order_on_board(order: Dictionary) -> bool:
	if order.is_empty(): return false
	var ledger: Dictionary = world.inventory.settlement
	for kind: String in order.goods:
		var landing: int = world.settlement_loop.exchange.incoming_at("counter", kind)
		if Market.available(ledger, kind) - landing < int(order.goods[kind]): return false
	return true

func advance(dt: float) -> void :
	if not active:
		return
	_walk_queue(dt)
	var feed = _serving_feed()
	var journal: Dictionary = world.inventory.settlement
	if feed and not feed.receiver:
		var belts = world.settlement_loop.conveyors
		feed.step(journal.market.sold.meal, journal.counter_stock, dt, belts.SPEED, not queue.is_empty())
	if sale_order != 0:
		_serve(dt)
		return
	if queue.is_empty() or not freeze_order.is_valid(): return
	var id: = int(queue[0].order)
	var order: Dictionary = freeze_order.call(id)
	_show_order(queue[0].request, order)
	if front_ready(id) and _order_on_board(order) and ( not feed or feed.ready(journal.market.sold.meal, int(order.goods.get("meal", 0)))):
		_prepare_sale(order)
