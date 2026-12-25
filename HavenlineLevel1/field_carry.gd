extends Node3D

signal inventory_changed
signal purchase_completed(plot_id: String)
signal unit_landed(kind: String, destination: String)
signal raw_landed(kind: String, destination: String, bundles: int, sequence: int)

const Inventory = preload("res://field_inventory.gd")
const FieldArt = preload("res://field_art.gd")
const PlotReach = preload("res://field_reach.gd")
const FRAME_PATH: = "res://assets/field_pack/carry_frame.glb"
const WORN_RESOURCE: = preload("res://assets/field_pack/worn_resource.gdshader")
const RACK_SHADER: = preload("res://assets/field_pack/portable_material.gdshader")
const WIDTH: = FieldArt.GROUND_WIDTHS



const BAY_X: = {"wood": 0.0, "slate": - 0.8, "coal": 0.78, "metal": - 0.56, "meat": 0.0, "stone": 0.53}
const OUTER_ROW: = ["metal", "meat", "stone"]
const OIL_MOUNT: = Vector3(0.40, 0.46, -0.62)
const FUEL_MOUNT: = Vector3(0.0, 0.51, - 0.68)
const INNER_Z: = - 0.585
const OUTER_Z: = -1.085

const PACK_BASE: = 1.21
const INNER_RISE: = 0.1
const TIMBER_PAIR_X: = 0.249
const MAX_LAYERS: = 24
const PAINT: = preload("res://assets/field_finishes/paint.gdshader")
const BEARER: = preload("res://assets/field_pack/pack_bearer.tres")
const SHELF_SCENE: = preload("res://assets/field_pack/expedition_shelf.glb")
const INTERVAL: = 0.16
const PAYMENT_INTERVAL: = 4.0 / 60.0
const PICKUP_TIME: = 0.29
const SEND_TIME: = 0.28


const PACK_TOP: = 1.86
const TOP_MARGIN: = 0.2
const HAND: = "carry"
const STOCK: = "storage"

var visual_top: = PACK_TOP
var fit_to_viewport: = true
var objective_card: Control
var top_status: Control
var inventory: Inventory
var actor: Node3D
var factory: Callable
var product_shelf_position: Callable
var storage_layout: Callable
var storage_anchors: = {}
var receivers: = {}
var rack: Node3D
var frame: Node3D
var fuel_bracket: Node3D
var finished_goods = preload("res://field_goods_pack.gd").new()
var worn_materials: = {}
var braces: Array[MeshInstance3D] = []
var shelves: Array[MeshInstance3D] = []
var presented: = {}
var planned_counts: = {}
var display_clearance: = {}
var pieces: = {}
var flights: Array[Dictionary] = []
var spare_flights: = {}
var flight_sequence: = 0
var cooldown: = 0.0
var measured: = {}


const RELEASE_WINDOW: = 0.59
const PLOT_RELEASE: = 0.36
const HOPPER_FLIGHT: = 0.15
const HOPPER_SPACING: = 2.0 / 60.0
const MAX_BATCH_PIECES: = 64
const LARGE_LOAD_PIECES: = 12
const BULK_SHELF_WAVE: = 3
const PICKUP_PIECES_PER_KIND: = 3
const MAX_ACTIVE_FLIGHTS: = 48

var storage_protected: = {}
var transfer_incoming: = {}
var clock: = 0.0
var visit_target: = ""
var visit_started: = 0.0
var scheduled: Array[Dictionary] = []
var next_piece: = 0
var release_group: = 1
var payment_release_window := 0.0
var worksite_demand: Callable
var worksite_land: Callable
var _landing_at_worksite: = {}
var worksite_goal: Callable
var travel_clear: Callable
var tier_height: = {"wood": 0.13, "stone": 0.11, "meat": 0.145, "coal": 0.15, "slate": 0.12, "metal": 0.16}

func setup(ledger: Inventory, character: Node3D, item_factory: Callable, objective: Control = null, status: Control = null) -> void :
	objective_card = objective
	top_status = status
	inventory = ledger
	actor = character
	factory = item_factory
	rack = Node3D.new()
	rack.name = "FieldPack"
	# P1-5: lift the carry sled/rack assembly cleanly above the snow while preserving exact brace-to-frame contact.
	rack.position.y = 0.08
	actor.add_child(rack)
	rack.child_entered_tree.connect(_dress_carried_resource)
	var scene: = load(FRAME_PATH) as PackedScene
	if scene:
		frame = scene.instantiate() as Node3D
		rack.add_child(frame)
		frame.position = Vector3(0, 0.5, -0.36)
		frame.scale = Vector3(0.76, 0.78, 0.78)
		var donor: = SHELF_SCENE.instantiate()
		var palette: = ShaderMaterial.new()
		palette.shader = RACK_SHADER
		palette.set_shader_parameter("surface_kind", 4)
		if frame is MeshInstance3D:
			frame.material_override = palette
		for part in frame.find_children("*", "MeshInstance3D", true, false):
			part.material_override = palette

		for row in 2:
			var board: = donor.get_node("MiddleSupport" if row == 0 else "RearSupport") as MeshInstance3D
			board.owner = null
			donor.remove_child(board)
			rack.add_child(board)
			board.material_override = palette
			shelves.append(board)
			for side in 2:
				var brace: = MeshInstance3D.new()
				brace.name = "ShelfBrace%d_%d" % [row, side]
				brace.mesh = BEARER
				brace.material_override = palette
				rack.add_child(brace)
				braces.append(brace)
		donor.free()
		fuel_bracket = Node3D.new()
		fuel_bracket.name = "FuelBracket"
		fuel_bracket.position = FUEL_MOUNT
		rack.add_child(fuel_bracket)
		var strap: = ShaderMaterial.new()
		strap.shader = PAINT
		strap.set_shader_parameter("pigment", Color("#674630"))
		strap.set_shader_parameter("roughness", 0.9)
		_add_fuel_strap(Vector3(0.0, 0.22, - 0.112), Vector3(0.45, 0.055, 0.024), strap)
		for side in [-1.0, 1.0]:
			_add_fuel_strap(Vector3(side * 0.21, 0.22, 0.052), Vector3(0.025, 0.055, 0.33), strap)
		# P1-5: parent finished goods & cash bundle cleanly to the sled frame bed so cash never floats detached.
		frame.add_child(finished_goods)
		finished_goods.configure(inventory, frame, shelves[0], transfer_incoming)
	sync()

func _add_fuel_strap(at: Vector3, dimensions: Vector3, strap: ShaderMaterial) -> void :
	var band: = MeshInstance3D.new()
	var bounds: = BEARER.get_aabb()
	band.mesh = BEARER
	band.scale = dimensions / bounds.size
	band.material_override = strap
	band.position = at - bounds.get_center() * band.scale
	fuel_bracket.add_child(band)



func _dress_carried_resource(unit: Node) -> void :
	if not unit.has_meta("field_material"):
		return
	for part: MeshInstance3D in unit.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var source: = part.get_active_material(i) as BaseMaterial3D
			if not source:
				continue
			if not worn_materials.has(source):
				var material: = ShaderMaterial.new()
				material.shader = WORN_RESOURCE
				material.set_shader_parameter("paint", source.albedo_texture)
				material.set_shader_parameter("tint", source.albedo_color)
				material.set_shader_parameter("roughness", source.roughness)
				material.set_shader_parameter("metalness", source.metallic)
				material.set_shader_parameter("specular", source.metallic_specular)
				if source.emission_enabled:
					material.set_shader_parameter("glow", source.emission)
					material.set_shader_parameter("glow_map", source.emission_texture)
					material.set_shader_parameter("glow_power", source.emission_energy_multiplier)
				worn_materials[source] = material
			part.set_surface_override_material(i, worn_materials[source])

func define_storage(kind: String, anchor: Node3D) -> void :
	if kind in Inventory.KINDS:
		storage_anchors[kind] = anchor
		sync()

func define_receiver(id: String, anchor: Node3D) -> void :
	if inventory.costs.has(id) and id not in [HAND, STOCK]:
		receivers[id] = anchor

func set_storage_layout(layout: Callable) -> void :
	storage_layout = layout
	sync()

func _pack_position(kind: String, index: int) -> Vector3:
	if kind == "fuel":
		return FUEL_MOUNT
	if kind == "crude_oil": return OIL_MOUNT
	var outer: = kind in OUTER_ROW
	var x: = float(BAY_X[kind])
	if kind == "wood":
		x = - TIMBER_PAIR_X if index % 2 == 0 else TIMBER_PAIR_X
		index = floori(index * 0.5)
	return Vector3(x, PACK_BASE + (0.0 if outer else INNER_RISE) + index * float(tier_height[kind]), OUTER_Z if outer else INNER_Z)

func _fit_shelves(counts: Dictionary) -> void :
	fuel_bracket.visible = counts["fuel"] > 0
	for row in shelves.size():
		var left: = INF
		var right: = - INF
		var depth: = 0.0
		for kind: String in Inventory.KINDS:
			if kind in ["crude_oil", "fuel"] or counts[kind] <= 0 or (kind in OUTER_ROW) != (row == 1):
				continue
			var unit: Vector3 = measured[kind]
			var first: = _pack_position(kind, 0).x
			var last: = _pack_position(kind, 1).x if kind == "wood" and counts[kind] > 1 else first
			left = minf(left, first - unit.x * 0.5)
			right = maxf(right, last + unit.x * 0.5)
			depth = maxf(depth, unit.z)
		var board: = shelves[row]
		board.visible = left <= right
		for side in 2:
			braces[row * 2 + side].visible = board.visible
		if not board.visible:
			continue
		var bounds: = board.mesh.get_aabb()
		board.scale = Vector3(right - left + 0.016, 0.035, depth + 0.026) / bounds.size
		var top: = Vector3((left + right) * 0.5, PACK_BASE + (INNER_RISE if row == 0 else 0.0), INNER_Z if row == 0 else OUTER_Z)
		board.position = top - Vector3(bounds.get_center().x, bounds.end.y, bounds.get_center().z) * board.scale



		var spread: = minf(0.19, (right - left) * 0.3)
		var center: = clampf(top.x, - 0.28 + spread, 0.28 - spread)
		for side in 2:
			var sign_x: = -1.0 if side == 0 else 1.0
			var heel: = Vector3(center + sign_x * spread, 0.619, - 0.505 if row == 0 else - 0.527)
			var seat: = board.transform * Vector3(sign_x * 0.28, 0.158, - 0.4 if row == 0 else - 0.82)
			var axis: = (seat - heel).normalized()
			var width_axis: = axis.cross(Vector3.UP).normalized()
			var normal_axis: = width_axis.cross(axis).normalized()
			var size: = BEARER.get_aabb().size
			var basis: = Basis(axis * heel.distance_to(seat) / size.x, normal_axis * 0.042 / size.y, width_axis * 0.052 / size.z)
			braces[row * 2 + side].transform = Transform3D(basis, (heel + seat) * 0.5)


func _headroom_bucket(kind: String) -> int:
	var room: = visual_top - PACK_BASE
	if not fit_to_viewport:
		return maxi(1, floori(room * 100.0))
	var camera: = get_viewport().get_camera_3d()
	if camera:
		var center: = _pack_position(kind, 0)
		center.y = PACK_BASE
		var half_size: Vector3 = measured[kind] * 0.5
		if kind == "wood":
			center.x = 0.0
			half_size.x += TIMBER_PAIR_X
		else:

			half_size += Vector3(half_size.z, 0, half_size.x) * sin(deg_to_rad(2.0))
		var base: = rack.to_global(center)
		var projected_base: = camera.unproject_position(base)
		var y: = projected_base.y
		var pixels_per_metre: = y - camera.unproject_position(base + Vector3.UP).y
		if pixels_per_metre > 0.001:
			var view_up: = camera.global_basis.y
			var rack_up: = rack.global_basis.transposed() * view_up


			var edge: = rack_up.abs().dot(Vector3(half_size.x, 0, half_size.z))
			var safe_y: = get_viewport().get_visible_rect().size.y * TOP_MARGIN
			if objective_card and top_status and objective_card.is_visible_in_tree():
				var ticket: = objective_card.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, objective_card.size)
				var right: = rack.global_basis.transposed() * camera.global_basis.x
				var pixels_per_horizontal_metre: = pixels_per_metre / view_up.y
				var center_x: = projected_base.x
				var span_x: = right.abs().dot(Vector3(half_size.x, 0, half_size.z)) * pixels_per_horizontal_metre

				if center_x - span_x > ticket.end.x or center_x + span_x < ticket.position.x:
					var status_rect: = top_status.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, top_status.size)
					safe_y = minf(safe_y, status_rect.end.y)
			room = minf(room, (y - safe_y) / pixels_per_metre - edge / maxf(0.001, view_up.y))
	return maxi(1, floori(room * 100.0))

func _layout_pack(counts: Dictionary) -> void :
	display_clearance.clear()
	for kind: String in Inventory.KINDS:
		if kind in ["crude_oil", "fuel"]:
			presented[kind] = mini(1, counts[kind])
			continue
		if counts[kind] <= 0:
			presented[kind] = 0
			continue
		var room: = _headroom_bucket(kind) / 100.0
		var units_per_layer: = 2 if kind == "wood" else 1
		var layers: = ceili(float(counts[kind]) / units_per_layer)
		var first_top: = float(measured[kind].y) + (0.0 if kind in OUTER_ROW else INNER_RISE)
		var step: = float(tier_height[kind])
		var visible_layers: = clampi(1 + floori((room - first_top) / step), 1, mini(layers, MAX_LAYERS))
		presented[kind] = mini(counts[kind], visible_layers * units_per_layer)
		var minimum: = ceili((first_top + (visible_layers - 1) * step) * 100.0) if visible_layers > 1 else 0
		var maximum: = ceili((first_top + visible_layers * step) * 100.0) - 1 if visible_layers < mini(layers, MAX_LAYERS) else 2147483647
		display_clearance[kind] = Vector2i(minimum, maximum)

func _hand_slot(kind: String, logical_index: int) -> int:
	return clampi(logical_index, 0, maxi(0, int(presented.get(kind, 0)) - 1))

func _shelf_packet_height(kind: String) -> float:

	if measured.has(kind): return measured[kind].y
	return FieldArt.unit_extents(kind).y

func _stock_capacity(kind: String) -> int:
	return maxi(1, floori(0.46 / maxf(0.02, _shelf_packet_height(kind))))

func _visible_units(kind: String, count: int, location: String) -> int:
	if count <= 0:
		return 0
	if location == STOCK:
		return mini(count, _stock_capacity(kind))
	return mini(count, int(presented.get(kind, 0)))

func _stock_slot(kind: String, index: int) -> int:
	return clampi(index, 0, _stock_capacity(kind) - 1)

func _floor_position(kind: String, index: int) -> Vector3:
	var slot: = _stock_slot(kind, index)
	if storage_layout.is_valid():
		return storage_layout.call(kind, slot)
	var anchor: Node3D = storage_anchors[kind]
	return anchor.to_global(Vector3.UP * slot * _shelf_packet_height(kind))

func _outstanding(kind: String, endpoint: String, outgoing: bool) -> int:
	var n: = 0
	var key: = "from" if outgoing else "to"
	for flight in flights:
		if flight.kind == kind and flight[key] == endpoint:
			n += int(flight.units)
	return n

func _available(kind: String, where: String) -> int:
	var counts: Dictionary = inventory.carried if where == HAND else inventory.stored
	if kind in inventory.Settlement.HAND_PRODUCTS:
		counts = inventory.settlement.hand_products if where == HAND else inventory.settlement.product_store
		var incoming := int(transfer_incoming.get(kind, 0)) if where == HAND else 0
		return maxi(0, int(counts[kind]) - _outstanding(kind, where, true) - incoming)
	var pending_pickups: = _outstanding(kind, HAND, false) if where == HAND else 0
	return maxi(0, int(counts.get(kind, 0)) - _outstanding(kind, where, true) - pending_pickups)

func _departure_room() -> int:
	var occupied: = 0
	var incoming_kinds: = {}
	for flight in flights:
		if flight.to == HAND:
			incoming_kinds[flight.kind] = true
		else:
			occupied += 1

	var missing_kinds: = Inventory.KINDS.size() - incoming_kinds.size()
	var room: = MAX_ACTIVE_FLIGHTS - flights.size() - missing_kinds
	var outbound_room: = MAX_ACTIVE_FLIGHTS - Inventory.KINDS.size() * PICKUP_PIECES_PER_KIND - occupied
	return mini(room, outbound_room)

func _take_flight(kind: String) -> Node3D:
	var spare: Array = spare_flights.get(kind, [])
	if not spare.is_empty():
		return spare.pop_back() as Node3D
	return _piece(kind)

func _payment_at_capacity(kind: String) -> bool:
	if kind == "rubber": return false
	var active := 0
	for flight in flights:
		if flight.kind != kind: continue
		active += 1
		if active == PICKUP_PIECES_PER_KIND: return true
	return false

func _release_flight(kind: String, unit: Node3D) -> void :
	if not spare_flights.has(kind):
		spare_flights[kind] = []
	var spare: Array = spare_flights[kind]
	if spare.size() >= PICKUP_PIECES_PER_KIND:
		# These are visual-only models. Release them when their flight ends so
		# a bulk delivery cannot leave a second cleanup batch for the tree.
		unit.free()
		return
	unit.hide()
	if unit.get_parent() == null:
		add_child(unit)
	spare.append(unit)

func _piece(kind: String) -> Node3D:
	var node: Node3D = factory.call(kind, float(FieldArt.WIDTHS[kind]))
	if node:
		node.set_meta("field_material", kind)
		if not measured.has(kind):
			var boxes: Array[AABB] = []
			_sample_bounds(node, Transform3D.IDENTITY, boxes)
			if not boxes.is_empty():
				var bounds: = boxes[0]
				for box in boxes:
					bounds = bounds.merge(box)
				tier_height[kind] = maxf(0.02, bounds.size.y)
				measured[kind] = bounds.size
	return node

func _sample_bounds(node: Node, parent_xform: Transform3D, output: Array[AABB]) -> void :
	var xform: = parent_xform
	if node is Node3D:
		xform *= (node as Node3D).transform
	if node is MeshInstance3D and node.mesh:
		output.append(xform * node.mesh.get_aabb())
	for child in node.get_children():
		_sample_bounds(child, xform, output)

func _tier_yaw(kind: String, index: int) -> float:

	var turn: = PI if posmod(index, 2) == 1 else 0.0
	return turn + deg_to_rad(float(posmod(index * 7 + Inventory.KINDS.find(kind) * 5, 5) - 2))

func _pack_yaw(kind: String, index: int) -> float:
	if kind == "wood":
		return PI if posmod(floori(index * 0.5), 2) == 1 else 0.0
	return _tier_yaw(kind, index)

func _heading(endpoint: String, kind: String, index: int) -> float:
	if kind in inventory.Settlement.HAND_PRODUCTS: return actor.global_rotation.y if endpoint == HAND else 0.0
	if endpoint == HAND:
		return actor.global_rotation.y + _pack_yaw(kind, _hand_slot(kind, index))
	return _tier_yaw(kind, _stock_slot(kind, index)) if endpoint == STOCK else 0.0

func _place(position_id: String, kind: String, n: int) -> Vector3:
	if kind in inventory.Settlement.HAND_PRODUCTS:
		if position_id == HAND: return finished_goods.transfer_point(kind, n + 1)
		if position_id == STOCK: return product_shelf_position.call(kind)
	if position_id == HAND:
		return rack.to_global(_pack_position(kind, _hand_slot(kind, n)))
	if position_id == STOCK:
		return _floor_position(kind, maxi(0, n))
	if position_id.begins_with("work:"): return worksite_goal.call(position_id.trim_prefix("work:"))
	return (receivers[position_id] as Node3D).global_position + Vector3.UP * 0.1

func carried_raw() -> Dictionary:
	var counts := inventory.carried.duplicate()
	# Pickups enter the ledger before the visual arrives. Departures leave
	# the visible pack at launch, with the debit committed when they land.
	for flight in flights:
		if flight.from == HAND and counts.has(flight.kind):
			counts[flight.kind] = maxi(0, int(counts[flight.kind]) - int(flight.units))
	return counts

func sync(_animate: = false) -> void :
	if not inventory or not rack:
		return
	var loaded: = false
	var seated: = {}
	var counts := carried_raw()
	for kind: String in Inventory.KINDS:
		if counts[kind] > 0 and not measured.has(kind):
			var unit: = _piece(kind)
			if unit:
				unit.visible = false
				rack.add_child(unit)
				pieces[HAND + "/" + kind] = [unit]
	_layout_pack(counts)
	planned_counts = counts
	for kind: String in Inventory.KINDS:
		for location: String in [HAND, STOCK]:
			if location == STOCK and not storage_anchors.has(kind):
				continue
			var key: = location + "/" + kind
			var pool: Array = pieces.get(key, [])
			var n: = 0 if location == STOCK and not inventory.storage_open(kind) else _available(kind, location)


			if n > 0 and not measured.has(kind):
				var first: = _piece(kind)
				if first:
					var parent: Node3D = rack if location == HAND else storage_anchors[kind]
					parent.add_child(first)
					pool.append(first)

			if location == HAND:
				n = maxi(0, n - int(transfer_incoming.get(kind, 0)))
			n = _visible_units(kind, n, location)
			if location == HAND:
				seated[kind] = n
			while pool.size() < n:
				var unit: = _piece(kind)
				if not unit:
					break
				var parent: Node3D = rack if location == HAND else storage_anchors[kind]
				unit.visible = false
				parent.add_child(unit)
				pool.append(unit)
			for i in pool.size():
				var unit: Node3D = pool[i]
				unit.visible = i < n
				if i < n:
					if location == HAND:
						loaded = true
						unit.position = _pack_position(kind, i)
						unit.rotation.y = _pack_yaw(kind, i)
					else:
						unit.global_position = _floor_position(kind, i)
						unit.global_rotation.y = _heading(STOCK, kind, i)
			pieces[key] = pool
	if frame:
		finished_goods.raw_frame_loaded = loaded
		frame.visible = loaded or finished_goods.visible
		_fit_shelves(seated)

func _clear_segment(start: Vector3, end: Vector3, kind: String) -> bool:
	return not travel_clear.is_valid() or travel_clear.call(start, end, float(FieldArt.WIDTHS[kind]) * 0.38)

func pickup(token: String, kind: String, start: Vector3, start_yaw: = 0.0) -> bool:
	var accepted: = pickup_nearby([{"token": token, "kind": kind, "at": start, "yaw": start_yaw}])
	if accepted.is_empty(): return false
	inventory_changed.emit()
	return true

func pickup_nearby(candidates: Array) -> Array[String]:


	var families: = {}
	for item: Dictionary in candidates:
		var kind: String = item.kind
		if kind not in Inventory.KINDS or item.token.is_empty() or inventory.collected.has(item.token):
			continue
		var destination: = _place(HAND, kind, int(inventory.carried[kind]))
		if not _clear_segment(item.at, destination, kind):
			item.refusal = "wall"
			continue
		if not families.has(kind): families[kind] = []
		families[kind].append(item)
	var accepted: Array[String] = []
	var arrivals: = {}
	var slots_needed: = 0
	for kind: String in families:
		slots_needed += families[kind].size()
	for flight in flights:
		if flight.to != HAND: continue
		if not arrivals.has(flight.kind): arrivals[flight.kind] = []
		arrivals[flight.kind].append(flight)
	for kind: String in Inventory.KINDS:
		if not families.has(kind) and not arrivals.has(kind):
			slots_needed += 1
	var individual_paths: = flights.size() + slots_needed <= MAX_ACTIVE_FLIGHTS
	for kind: String in families:
		var items: Array = families[kind]
		var group_size: = 1 if individual_paths else ceili(float(items.size()) / PICKUP_PIECES_PER_KIND)
		var incoming: Array = arrivals.get(kind, [])
		var reserved: = Inventory.KINDS.size() - arrivals.size() - int(incoming.is_empty())
		for offset in range(0, items.size(), group_size):
			var visual: = _take_flight(kind) if flights.size() + reserved < MAX_ACTIVE_FLIGHTS else null
			if not visual and incoming.is_empty():
				for i in range(offset, mini(offset + group_size, items.size())):
					items[i].refusal = "flight"
				continue
			var count: = 0
			var first: Dictionary = items[offset]
			for i in range(offset, mini(offset + group_size, items.size())):
				var token: String = items[i].token
				if inventory.collect(token, kind):
					accepted.append(token)
					count += 1
			if count == 0:
				if visual: _release_flight(kind, visual)
				continue
			if visual:
				var idx: = int(inventory.carried[kind]) - count - _outstanding(kind, HAND, true)
				_start(visual, kind, "", HAND, first.at, idx, PICKUP_TIME, first.yaw, count, false)
				incoming.append(flights.back())
				arrivals[kind] = incoming
			else:


				var packet: Dictionary = incoming[floori(float(offset) / group_size) % incoming.size()]
				packet.units += count
	if not accepted.is_empty(): sync(true)
	return accepted

func deposit_storage(kind: String) -> bool:
	if cooldown > 0 or not inventory.storage_open(kind) or not storage_anchors.has(kind) or _available(kind, HAND) <= int(storage_protected.get(kind, 0)):
		return false
	var idx: = int(inventory.stored[kind]) + _outstanding(kind, STOCK, false) - _outstanding(kind, STOCK, true)
	return _send(kind, HAND, STOCK, idx)

func contribute(id: String) -> bool:
	if cooldown > 0 or not receivers.has(id) or not inventory.offer_open(id):
		return false
	var needs: = inventory.remaining(id)
	for kind: String in Inventory.PAYMENT_KINDS + inventory.Settlement.HAND_PRODUCTS.keys():
		if needs.get(kind, 0) <= _outstanding(kind, id, false) or _payment_at_capacity(kind):
			continue
		for origin: String in [HAND, STOCK]:
			if origin == STOCK and not _can_send_from_shelf(kind):
				continue
			if _available(kind, origin) > 0:
				return _send(kind, origin, id, 0)
	return false

# Some old saves keep an exterior plot beside a new wall. Preserve the
# protected plot centre; only a real, clear part of its printed mat may
# receive a carried bundle if the centre itself cannot take it.
func _legacy_exterior_landing(pad: Node3D, start: Vector3, nominal: Vector3, kind: String) -> Vector3:
	if inventory.campaign or not is_instance_valid(pad) or not pad.get_meta(&"outside_camp_payment",false):
		return Vector3.INF
	if PlotReach.plot_distance(pad,actor.global_position) > PlotReach.NEAR:
		return Vector3.INF
	var footprint := PlotReach.approach_bounds(pad).grow(-.12)
	if not footprint.has_area(): return Vector3.INF
	var best := Vector3.INF
	var best_distance := INF
	for u: float in [0.,.25,.5,.75,1.]:
		for v: float in [0.,.25,.5,.75,1.]:
			var point := footprint.position + footprint.size * Vector2(u,v)
			var world_point := pad.to_global(Vector3(point.x,0.,point.y))
			world_point.y = nominal.y
			var toward := world_point.distance_squared_to(nominal)
			if toward >= best_distance or not _clear_segment(start,world_point,kind): continue
			best = world_point
			best_distance = toward
	return best

func _send(kind: String, source: String, dest: String, dest_index: int, amount: = 1) -> bool:
	if kind == "rubber":
		# Late vehicle tender has no physical carry piece in this build.
		if not inventory.payment(dest, kind, source == STOCK, amount): return false
		cooldown = PAYMENT_INTERVAL
		_payment_landed(kind, dest)
		return true
	if _departure_room() <= 0: return false
	var unit: = _take_flight(kind)
	if not unit:
		return false


	var crafted := kind in inventory.Settlement.HAND_PRODUCTS
	if source == HAND and not crafted and int(planned_counts.get(kind, 0)) != _available(kind, HAND) + _outstanding(kind, HAND, false):
		sync(true)
	var source_index: = _available(kind, source) - 1
	var start: = _place(source, kind, source_index)
	var start_yaw: = _heading(source, kind, source_index)
	if source == HAND and not crafted:
		var pool: Array = pieces[HAND + "/" + kind]
		var carried_unit: Node3D = pool[_hand_slot(kind, source_index)]
		start = carried_unit.global_position
		start_yaw = carried_unit.global_rotation.y
	var landing := _place(dest, kind, dest_index)
	var alternate_landing := Vector3.INF
	if not _clear_segment(start, landing, kind):
		var pad: Node3D = receivers.get(dest)
		var from_pack_at_wall: bool = source == HAND and (dest == STOCK or (is_instance_valid(pad)
			and (pad.get_meta(&"outside_camp_payment", false) or PlotReach.plot_distance(pad, actor.global_position) <= PlotReach.NEAR)))
		# A pack mesh can overhang the palisade while the player stands clear.
		# Use the displayed payment footprint rather than its origin; a wide
		# pad must still pass the same body-to-destination collision guard.
		var centered := Vector3(actor.global_position.x, start.y, actor.global_position.z)
		if not from_pack_at_wall:
			_release_flight(kind, unit)
			return false
		if not _clear_segment(centered,landing,kind):
			alternate_landing = _legacy_exterior_landing(pad,centered,landing,kind)
			if not alternate_landing.is_finite():
				_release_flight(kind, unit)
				return false
		start = centered
	cooldown = INTERVAL if dest == STOCK else PAYMENT_INTERVAL
	var duration: = HOPPER_FLIGHT if dest in ["work:wood", "work:stone", "work:meat"] else SEND_TIME
	_start(unit, kind, source, dest, start, dest_index, duration, start_yaw, amount)
	if alternate_landing.is_finite(): flights[-1]["landing_override"] = alternate_landing
	return true

func _start(unit: Node3D, kind: String, source: String, dest: String, start: Vector3, index: int, duration: float, start_yaw: float, amount: = 1, refresh: = true) -> void :
	if unit.get_parent() == null:
		add_child(unit)
	unit.global_position = start
	unit.global_rotation.y = start_yaw
	unit.show()
	flight_sequence += 1
	var arc: = 0.2 if dest == HAND else 0.4
	flights.append({"sequence": flight_sequence, "units": amount, "mesh": unit, "kind": kind, "from": source, "to": dest, "start": start, "index": index, "resolved_index": index, "t": 0.0, "prev_t": 0.0, "duration": duration, "start_yaw": start_yaw, "sim_pos": start, "arc": arc})
	if refresh: sync(true)

func cancel_transfers() -> void :
	stop_visit(visit_target)
	for flight in flights:
		_release_flight(flight.kind, flight.mesh)
	flights.clear()
	cooldown = 0
	sync()

static func _ease_flight(t: float) -> float:
	return smoothstep(0.0, 1.0, t)

func _process(_delta: float) -> void :
	if flights.is_empty(): return
	var frac: = clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	for flight in flights:
		var unit: Node3D = flight.mesh
		if not is_instance_valid(unit) or not unit.visible: continue
		var prev_t: = float(flight.get("prev_t", flight.t))
		var cur_t: = float(flight.t)
		var vis_t: = clampf(lerpf(prev_t, cur_t, frac), 0.0, 1.0)
		var eased: = _ease_flight(vis_t)
		var index: int = int(flight.get("resolved_index", flight.index))
		var dest: Vector3 = flight["landing_override"] if flight.has("landing_override") else _place(flight.to, flight.kind, index)
		var arc: = float(flight.get("arc", 0.2 if flight.to == HAND else 0.4))
		unit.global_position = (flight.start as Vector3).lerp(dest, eased) + Vector3.UP * (4.0 * vis_t * (1.0 - vis_t) * arc)
		unit.global_rotation.y = lerp_angle(float(flight.start_yaw), _heading(flight.to, flight.kind, index), eased)

func _physics_process(delta: float) -> void :
	advance(delta)

func advance(delta: float) -> void :
	clock += delta


	if frame and frame.visible and fit_to_viewport:
		for kind: String in display_clearance:
			var room: = _headroom_bucket(kind)
			var limits: Vector2i = display_clearance[kind]
			if room < limits.x or room > limits.y:
				sync()
				break
	cooldown = maxf(0.0, cooldown - delta)
	if flights.is_empty(): return
	var rack_changed: = false
	var shelf_landings: Array[Dictionary] = []
	var next_pickup_slot: = {}
	for flight in flights.duplicate():
		if not flights.has(flight):
			continue
		flight["prev_t"] = float(flight.t)
		flight.t = minf(1.0, float(flight.t) + delta / float(flight.duration))
		var t: = float(flight.t)
		var eased: = _ease_flight(t)
		var index: int = flight.index
		if flight.to == HAND:


			if not next_pickup_slot.has(flight.kind):
				index = _available(flight.kind, HAND)
				for earlier in flights:
					if earlier.mesh == flight.mesh:
						break
					if earlier.to == HAND and earlier.kind == flight.kind:
						index += int(earlier.units)
			else:
				index = next_pickup_slot[flight.kind]
			next_pickup_slot[flight.kind] = index + int(flight.units)
		flight["resolved_index"] = index
		var dest: Vector3 = flight["landing_override"] if flight.has("landing_override") else _place(flight.to,flight.kind,index)
		var arc: = 0.2 if flight.to == HAND else 0.4
		flight["arc"] = arc
		var unit: Node3D = flight.mesh
		var prev_sim: Vector3 = flight.get("sim_pos", unit.global_position)
		var next: = (flight.start as Vector3).lerp(dest, eased) + Vector3.UP * (4.0 * t * (1.0 - t) * arc)
		if not _clear_segment(prev_sim, next, flight.kind):


			next_pickup_slot.clear()
			flights.erase(flight)
			_release_flight(flight.kind, unit)
			sync(true)
			continue
		flight["sim_pos"] = next
		unit.global_position = next
		unit.global_rotation.y = lerp_angle(flight.start_yaw, _heading(flight.to, flight.kind, index), eased)
		if t >= 1.0:

			next_pickup_slot.clear()
			if flight.to == HAND or flight.to == STOCK:
				flights.erase(flight)
				_release_flight(flight.kind, unit)
				rack_changed = true
				if flight.to == STOCK:
					if not inventory.deposit(flight.kind, flight.units): continue
					shelf_landings.append({"kind": flight.kind, "units": flight.units, "sequence": flight.sequence})
				else:
					unit_landed.emit(flight.kind, HAND)
					raw_landed.emit(flight.kind, HAND, int(flight.units), flight.sequence)
			else:
				_land(flight)
	if rack_changed: sync(true)
	if not shelf_landings.is_empty():
		inventory_changed.emit()
		for arrival in shelf_landings:
			unit_landed.emit(arrival.kind, STOCK)
			raw_landed.emit(arrival.kind, STOCK, arrival.units, arrival.sequence)

func _land(flight: Dictionary) -> void :
	var kind: String = flight.kind
	var dest: String = flight.to
	flights.erase(flight)
	_release_flight(kind, flight.mesh)
	if dest.begins_with("work:"):
		sync(true)
		_landing_at_worksite = flight
		worksite_land.call(dest.trim_prefix("work:"), kind, int(flight.units))
		_landing_at_worksite = {}
		return
	var accepted: = inventory.payment(dest, kind, flight.from == STOCK, flight.units)
	sync(true)
	if accepted: _payment_landed(kind, dest)

func _payment_landed(kind: String, dest: String) -> void:
	inventory_changed.emit()
	unit_landed.emit(kind, dest)
	if dest not in [HAND, STOCK] and inventory.complete(dest):
		purchase_completed.emit(dest)

func available_to_station(kind: String) -> int:
	return _available(kind, HAND)

func available_on_shelf(kind: String) -> int:
	return _available(kind, STOCK)


func stop_visit(dest: String) -> void :
	if dest != visit_target: return
	scheduled.clear()
	next_piece = 0
	visit_target = ""

func cancel_worksite(site: String) -> void :
	var dest: = "work:" + site
	stop_visit(dest)
	var changed: = false
	for flight in flights.duplicate():
		if flight.to != dest: continue
		flights.erase(flight)
		_release_flight(flight.kind, flight.mesh)
		changed = true
	if changed: sync(true)

func take_worksite_receipt(site: String, kind: String, amount: int) -> bool:
	if _landing_at_worksite.is_empty() or _landing_at_worksite.to != "work:" + site or _landing_at_worksite.kind != kind or _landing_at_worksite.units != amount: return false
	_landing_at_worksite = {}
	return true

func incoming(site: String, kind: String) -> int:
	return _outstanding(kind, "work:" + site, false)

func visit(dest: String) -> void :
	if visit_target != dest:
		stop_visit(visit_target)
		visit_target = dest
	if next_piece >= scheduled.size():
		_plan_visit(dest)
	var interval: = _release_interval(dest)
	var payment := dest != STOCK and not dest.begins_with("work:")
	while next_piece < scheduled.size():
		if _departure_room() <= 0: break
		var wave: = floori(float(next_piece) / release_group)
		if clock - visit_started + 1e-05 < wave * interval: break
		var row: = scheduled[next_piece]
		var qty: = mini(int(row.units), _available(row.kind, row.source))
		if dest == STOCK:
			qty = mini(qty, _available(row.kind, HAND) - int(storage_protected.get(row.kind, 0)))
		elif dest.begins_with("work:"):
			qty = mini(qty, int(worksite_demand.call(dest.trim_prefix("work:"), row.kind)) - _outstanding(row.kind, dest, false))
		elif dest != STOCK:
			qty = mini(qty, int(inventory.remaining(dest).get(row.kind, 0)) - _outstanding(row.kind, dest, false)) if inventory.offer_open(dest) else 0
		if payment and qty > 0 and _payment_at_capacity(row.kind): break
		next_piece += 1
		if qty <= 0: continue
		var index: = int(inventory.stored[row.kind]) + _outstanding(row.kind, STOCK, false) if dest == STOCK else 0
		_send(row.kind, row.source, dest, index, qty)

func _last_release_wave() -> int:
	return ceili(float(scheduled.size()) / release_group) - 1

func _release_interval(dest: String) -> float:
	if dest in ["work:wood", "work:stone", "work:meat"]:
		return HOPPER_SPACING
	if payment_release_window > 0.0:
		return payment_release_window / maxi(1, _last_release_wave())
	var window: = RELEASE_WINDOW if dest == STOCK else PLOT_RELEASE
	var interval: = window / maxi(1, _last_release_wave())
	return minf(0.1, interval) if release_group == 1 else interval

func gesture_window(flight: Dictionary) -> Vector2:
	var duration: float = flight.duration
	var start: = clock - float(flight.t) * duration
	var arrival: = start + duration
	if visit_target == flight.to and next_piece < scheduled.size():
		arrival = maxf(arrival, visit_started + _last_release_wave() * _release_interval(flight.to) + duration)
	return Vector2(start, arrival)

func _can_send_from_shelf(kind: String) -> bool:
	if not inventory.storage_open(kind): return false
	if kind == "rubber": return true
	if kind in inventory.Settlement.HAND_PRODUCTS: return product_shelf_position.is_valid()
	return storage_anchors.has(kind)

func _plan_visit(dest: String) -> void :
	scheduled.clear()
	next_piece = 0
	release_group = 1
	payment_release_window = 0.0
	visit_started = clock
	var rows: Array[Dictionary] = []
	var total: = 0
	var work: = dest.begins_with("work:")
	if not work and dest != STOCK and not inventory.offer_open(dest): return
	var needs: = inventory.remaining(dest) if not work and dest != STOCK else {}
	var kinds: Array = Inventory.KINDS
	if not work and dest != STOCK: kinds = Inventory.PAYMENT_KINDS + inventory.Settlement.HAND_PRODUCTS.keys()
	for kind: String in kinds:
		var available: = _available(kind, HAND)
		var due: = available
		if work:
			due = maxi(0, int(worksite_demand.call(dest.trim_prefix("work:"), kind)) - _outstanding(kind, dest, false))
		elif dest == STOCK:
			if not storage_anchors.has(kind) or not inventory.storage_open(kind): continue
			due = maxi(0, available - int(storage_protected.get(kind, 0)))
		else:
			due = maxi(0, int(needs.get(kind, 0)) - _outstanding(kind, dest, false))
		var from_hand: = mini(available, due)
		var from_shelf := 0
		var shelf_funded := (not work and dest != STOCK) or dest == "work:survivor_plot"
		if shelf_funded and _can_send_from_shelf(kind):
			from_shelf = mini(due - from_hand, _available(kind, STOCK))
		var hand_pieces := from_hand
		var shelf_pieces := from_shelf
		if shelf_funded and kind != "rubber" and (dest != "work:survivor_plot" or from_shelf > 0):
			# Keep pack and shelf debits separate and fit their models in the reusable pool.
			hand_pieces = mini(from_hand, PICKUP_PIECES_PER_KIND - mini(from_shelf, 1))
			shelf_pieces = mini(from_shelf, PICKUP_PIECES_PER_KIND - hand_pieces)
		if from_hand > 0: rows.append({"kind": kind, "source": HAND, "units": from_hand, "pieces": hand_pieces})
		if from_shelf > 0: rows.append({"kind": kind, "source": STOCK, "units": from_shelf, "pieces": shelf_pieces})
		total += from_hand + from_shelf
	if total == 0: return



	var group: = 1
	if total > MAX_BATCH_PIECES:
		var budget: = LARGE_LOAD_PIECES if dest == STOCK else MAX_BATCH_PIECES
		group = ceili(float(total) / maxi(1, budget - rows.size() + 1))


		if dest == STOCK: release_group = BULK_SHELF_WAVE

	var remaining: = total
	while remaining > 0:
		for row in rows:
			if row.units == 0: continue
			var amount := mini(row.units, maxi(group, ceili(float(row.units) / int(row.pieces))))
			scheduled.append({"kind": row.kind, "source": row.source, "units": amount})
			row.units -= amount
			row.pieces -= 1
			remaining -= amount
	if not work and dest != STOCK and scheduled.size() < total:
		# Preserve the original first release and total stream window for grouped payments.
		payment_release_window = minf(PLOT_RELEASE, 0.1 * (total - 1))
