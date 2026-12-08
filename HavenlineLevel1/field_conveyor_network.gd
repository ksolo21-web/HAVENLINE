extends Node3D


const Art = preload("res://field_art.gd")
const Catalog := preload("res://field_camp_catalog.gd")
const Planner = preload("res://field_conveyor_planner.gd")
const Aisles = preload("res://field_conveyor_aisles.gd")
const Crossings = preload("res://field_conveyor_crossings.gd")
const Geometry = preload("res://field_conveyor_geometry.gd")
const CounterFeed = preload("res://field_counter_feed.gd")
const ORDER:= ["meal_to_store", "stored_meal", "meal", "meat", "wood", "planks", "stone", "blocks"]
const DECK:= {"meal_to_store": 0.85, "stored_meal": 0.85, "meal": 0.85, "meat": 0.31, 
	"wood": 0.41, "stone": 0.41, "planks": 0.9, "blocks": 0.9}
const FITTED_DIRECTORY := "res://assets/conveyors/Meshy/fitted/"
const FITTED_FAMILIES := ["straight", "corner", "left_corner", "incline"]
var fitted_pending: Array[String] = []
const STANDARD_PLANS: Dictionary = {
 "2cef856c1a4c28d4c46066d92180ce1e4b7f216c1349646989bd42cf784a4fc7": "H4sIAAAAAAACA0XSC1BUVRgH8A03K1bGFhwbEVGpmaAmBHYyK7z3FkOigaxLbILaDrJQEsIiBPkqRIjlZUhCLBKVu+4FC5yBKSmN84fFqADbcgIbMR65Fk7vxplmkKl7v8tud+ab+Z2Zc8/5n++cEJVK5bdQ8rdSqkVSqaXSSFVYlL8vy2zam5WRq3pAGgdIpdNlImH6AP96zgnIbrGl8Wpjn895gVfxyqXd5GntNYQ4MsgX5n/AO8xEDnZNoVm3i1ynn0HIinSyu+lHnD1mJKdVXUf4OQN5LNQDQ+9WsnWbB+P2KEG2w+LB6Eii4D+eSVYvZJQDm4ryTZRfGsvZQ6XyH3fxjXEa3m65CIdlni/RPE4OP+cnPLlqI+9nvyjtv1hQrXuKX7fhcymXvzAoxPN5Dw3BpgsQrIbNfIHlC7SxpUKSOYk/O/+ldD6toC3ext8YGEbxpUBhrDKV7+galfoRRBmXdX3ts9wbeY7s76k3WnKr1Bt5TdmXB6ZoL9la6o2/sg71ZjE5xXqdMssuXeWhs8ieTPZgdYUGXt86uhTeOYd2BMH776xnObxrZquC4d3r5doQeDPMWkLhzRZ3cjW8mVWqNb579vqbsA/I3nehXnhD0j0Uyb3fIFX8xz1Mp+vhEqa3AF8dYcl/i+SIlkL2+7CTu/OZZ7Ek1szqHac5kyURaYFGFnXYwV17biuy2zczd6qdm5nSw/AqzwoiT3GmuRRsv/EY0971PjdS8Tz+itWx7sl3uZRdOzDXEc0MvW1cxE6Tzx92luNeewx5eLYC58sfJQ+uqMTpmCfIP0db4XpNIBc9WIWwhxPI//xRhfhf9OSP3qiGJjedfHOmGnckmckBfjXYt3Kvzy/dLiZHra3BfVwpOetwDdrbyslhQbW4UmQlOydq8VNLDTnm2zpM/FlHNt48hu7db5KTg+sRO6k4z3jc5+oXnOBvKd7T5ET++nry/SNOJL6n2DnvhCvyOHlJhIidE4rPJIrYc6qBvPZFEfr9bynrl4gY3X6C/NshEXevafS54l/FeWUicseayOcbROxvfVvJ3ykicEsz2e0WUXVF8frbIrKftpE/eaQdTUcVF2a2w2ZTbDj5vy0bP0Wou5lhys5djb2AnINNLPKeDq4tvA953Q2sNbqL++5XBnNLHfNP7+GCDvYjJ6uSlZT1csv7B1CvL2WeM59xqT0uqOMKWMrlAa4sYRCdmzJY/9wQN31gEMu6hvqONC7iZf8HHxocTwwFAAA=",
 "baf493ed0ff721842c54d7db67f90dcaa71d17c4bc3f121acbeb58bad474ca8a": "H4sIAAAAAAACA0XSC1BUVRgH8A03K1bGFhwbEVGpmaAmBHYyK7z3FkOigaxLbILaDrJQEsIiBPkqRIjlZUhCLBKVu+4FC5yBKSmN84fFqADbcgIbMR65Fk7vxplmkKl7v8tud+ab+Z2Zc8/5n++cEJVK5bdQ8rdSqkVSqaXSSFVYlL8vy2zam5WRq3pAGgdIpdNlImH6AP96zgnIbrGl8Wpjn895gVfxyqXd5GntNYQ4MsgX5n/AO8xEDnZNoVm3i1ynn0HIinSyu+lHnD1mJKdVXUf4OQN5LNQDQ+9WsnWbB+P2KEG2w+LB6Eii4D+eSVYvZJQDm4ryTZRfGsvZQ6XyH3fxjXEa3m65CIdlni/RPE4OP+cnPLlqI+9nvyjtv1hQrXuKX7fhcymXvzAoxPN5Dw3BpgsQrIbNfIHlC7SxpUKSOYk/O/+ldD6toC3ext8YGEbxpUBhrDKV7+galfoRRBmXdX3ts9wbeY7s76k3WnKr1Bt5TdmXB6ZoL9la6o2/sg71ZjE5xXqdMssuXeWhs8ieTPZgdYUGXt86uhTeOYd2BMH776xnObxrZquC4d3r5doQeDPMWkLhzRZ3cjW8mVWqNb579vqbsA/I3nehXnhD0j0Uyb3fIFX8xz1Mp+vhEqa3AF8dYcl/i+SIlkL2+7CTu/OZZ7Ek1szqHac5kyURaYFGFnXYwV17biuy2zczd6qdm5nSw/AqzwoiT3GmuRRsv/EY0971PjdS8Tz+itWx7sl3uZRdOzDXEc0MvW1cxE6Tzx92luNeewx5eLYC58sfJQ+uqMTpmCfIP0db4XpNIBc9WIWwhxPI//xRhfhf9OSP3qiGJjedfHOmGnckmckBfjXYt3Kvzy/dLiZHra3BfVwpOetwDdrbyslhQbW4UmQlOydq8VNLDTnm2zpM/FlHNt48hu7db5KTg+sRO6k4z3jc5+oXnOBvKd7T5ET++nry/SNOJL6n2DnvhCvyOHlJhIidE4rPJIrYc6qBvPZFEfr9bynrl4gY3X6C/NshEXevafS54l/FeWUicseayOcbROxvfVvJ3ykicEsz2e0WUXVF8frbIrKftpE/eaQdTUcVF2a2w2ZTbDj5vy0bP0Wou5lhys5djb2AnINNLPKeDq4tvA953Q2sNbqL++5XBnNLHfNP7+GCDvYjJ6uSlZT1csv7B1CvL2WeM59xqT0uqOMKWMrlAa4sYRCdmzJY/9wQN31gEMu6hvqONC7iZf8HHxocTwwFAAA=",
 "a7e1c70d1f22bc3679c9083243816f18864841a4a0ba72b71e988ad9759166cb": "H4sIAAAAAAACA0XSC1BUVRgH8A03K1bGFhwbEVGpmaAmBHYyK7z3FkOigaxLbILaDrJQEsIiBPkqRIjlZUhCLBKVu+4FC5yBKSmN84fFqADbcgIbMR65Fk7vxplmkKl7v8tud+ab+Z2Zc8/5n++cEJVK5bdQ8rdSqkVSqaXSSFVYlL8vy2zam5WRq3pAGgdIpdNlImH6AP96zgnIbrGl8Wpjn895gVfxyqXd5GntNYQ4MsgX5n/AO8xEDnZNoVm3i1ynn0HIinSyu+lHnD1mJKdVXUf4OQN5LNQDQ+9WsnWbB+P2KEG2w+LB6Eii4D+eSVYvZJQDm4ryTZRfGsvZQ6XyH3fxjXEa3m65CIdlni/RPE4OP+cnPLlqI+9nvyjtv1hQrXuKX7fhcymXvzAoxPN5Dw3BpgsQrIbNfIHlC7SxpUKSOYk/O/+ldD6toC3ext8YGEbxpUBhrDKV7+galfoRRBmXdX3ts9wbeY7s76k3WnKr1Bt5TdmXB6ZoL9la6o2/sg71ZjE5xXqdMssuXeWhs8ieTPZgdYUGXt86uhTeOYd2BMH776xnObxrZquC4d3r5doQeDPMWkLhzRZ3cjW8mVWqNb579vqbsA/I3nehXnhD0j0Uyb3fIFX8xz1Mp+vhEqa3AF8dYcl/i+SIlkL2+7CTu/OZZ7Ek1szqHac5kyURaYFGFnXYwV17biuy2zczd6qdm5nSw/AqzwoiT3GmuRRsv/EY0971PjdS8Tz+itWx7sl3uZRdOzDXEc0MvW1cxE6Tzx92luNeewx5eLYC58sfJQ+uqMTpmCfIP0db4XpNIBc9WIWwhxPI//xRhfhf9OSP3qiGJjedfHOmGnckmckBfjXYt3Kvzy/dLiZHra3BfVwpOetwDdrbyslhQbW4UmQlOydq8VNLDTnm2zpM/FlHNt48hu7db5KTg+sRO6k4z3jc5+oXnOBvKd7T5ET++nry/SNOJL6n2DnvhCvyOHlJhIidE4rPJIrYc6qBvPZFEfr9bynrl4gY3X6C/NshEXevafS54l/FeWUicseayOcbROxvfVvJ3ykicEsz2e0WUXVF8frbIrKftpE/eaQdTUcVF2a2w2ZTbDj5vy0bP0Wou5lhys5djb2AnINNLPKeDq4tvA953Q2sNbqL++5XBnNLHfNP7+GCDvYjJ6uSlZT1csv7B1CvL2WeM59xqT0uqOMKWMrlAa4sYRCdmzJY/9wQN31gEMu6hvqONC7iZf8HHxocTwwFAAA="
}
var world
const COLD_DOCK_Z:= 0.28
const UTILITY_IN_Z:= 0.06
const UTILITY_OUT_Z:= - 0.67
var art
var routes: Dictionary = {}
var route_signature: String = ""
var crossings
var aisles
var gauge
var lifts: Dictionary = {}


const Receiver = preload("res://field_conveyor_receiver.gd")
var receiver
var counter_feed: CounterFeed
var receive_from_east:= false
var stop_arm: Node3D
var red_lamp: Node3D
var green_lamp: Node3D

func install(host) -> void :
	world = host
	name = "ConnectedCampTransport"

	world.carry.unit_landed.connect(_on_material_landed)

func _on_material_landed(_kind: String, destination: String) -> void:
	if destination not in ["camp_cooker", "meal_conveyor", "supply_conveyors"]: return
	if not Art.can_stream_materials() or not fitted_pending.is_empty() or not Geometry.Fittings.library.is_empty(): return
	for family: String in FITTED_FAMILIES:
		if not ResourceLoader.exists(FITTED_DIRECTORY + family + ".res"): return
	for family: String in FITTED_FAMILIES:
		var path := FITTED_DIRECTORY + family + ".res"
		if ResourceLoader.load_threaded_request(path, "ArrayMesh") != OK: return
		fitted_pending.append(path)

func _get_fitted_resource(path: String) -> Resource:
	var start := Time.get_ticks_usec()
	var resource := ResourceLoader.load_threaded_get(path)
	Art.WaitTrace.finish(&"ConveyorNetwork.load_threaded_get", start)
	return resource

func _exit_tree() -> void:
	for path: String in fitted_pending:
		_get_fitted_resource(path)
	fitted_pending.clear()

# The archive contains the exact output of the donor's original CPU bake. Loading
# starts on production construction payments, and a fallback to the original baker supports source checkouts.
func _install_fitted_meshes() -> void:
	if not Geometry.Fittings.library.is_empty(): return
	var specs = JSON.parse_string(FileAccess.get_file_as_string(Geometry.Fittings.BASE + "modules.json"))
	if not specs is Dictionary: return
	var result: Dictionary = {}
	for family: String in FITTED_FAMILIES:
		var entry: String = "corner" if family == "left_corner" else family
		var path := FITTED_DIRECTORY + family + ".res"
		if not ResourceLoader.exists(path): return
		var mesh: Resource
		if fitted_pending.has(path):
			fitted_pending.erase(path)
			mesh = _get_fitted_resource(path)
		else:
			mesh = ResourceLoader.load(path, "ArrayMesh")
		if not mesh is ArrayMesh or not specs.has(entry): return
		result[family] = [specs[entry], mesh]
	Geometry.Fittings.library = result

func counter_buffer_position(index: int = 0) -> Vector3:
	if receiver: return receiver.slot(index)
	var end:= Vector3( - 0.64, 0.85, 1.45) if receive_from_east else Vector3(1.12, 0.85, 1.75)
	var upstream:= Vector3.RIGHT if receive_from_east else Vector3.LEFT
	return world.counter.global_position + end + upstream * 0.51 * clampi(index, 0, 2)

func storage_port(kind: String, inbound: bool) -> Vector3:
	var local:= Vector3(-1.646, 0.45, UTILITY_IN_Z if inbound else UTILITY_OUT_Z)
	if kind in ["meal", "meal_to_store", "stored_meal", "cooked_meat", "prepared", "prepared_meals"]:
		local = Vector3(0.55 if inbound else - 0.5, 0.98, -1.188)
	elif kind == "meat":
		local = Vector3(1.646, 0.35, COLD_DOCK_Z)
	return world.depot.house.global_position + local



func local_transfer(lane: String) -> PackedVector3Array:
	if uses_catalog_tracks(): return PackedVector3Array()
	var house: Vector3 = world.depot.house.global_position
	var cooked:= Vector3(0.04, 0.98, - 0.92) + house
	var inside:= PackedVector3Array()
	match lane:
		"meal_to_store", "stored_meal":
			var mouth:= storage_port("meal", lane == "meal_to_store")
			inside = PackedVector3Array([mouth, Vector3(mouth.x, 0.98 + house.y, cooked.z), cooked])
			if lane == "stored_meal": inside.reverse()
		"planks", "blocks":
			var shelf:= house + Vector3(-1.15, 0.39, 0.25 if lane == "planks" else - 0.56)
			var mouth:= storage_port("wood", true)
			var guide:= house + Vector3(-1.4, 0.45, UTILITY_IN_Z)
			inside = PackedVector3Array([mouth, guide, Vector3(guide.x, guide.y, shelf.z), shelf])
		"wood", "stone":
			var shelf: Vector3 = world.depot.bins[lane].global_position
			var mouth:= storage_port(lane, false)
			var lift:= house + Vector3(-1.43, 0.45, UTILITY_OUT_Z)
			inside = PackedVector3Array([shelf, Vector3(lift.x, shelf.y, shelf.z), Vector3(lift.x, shelf.y, lift.z), lift, mouth])
		"meat":
			var shelf: Vector3 = world.depot.bins.meat.global_position
			var mouth:= storage_port("meat", false)
			var carrier:= house + Vector3(1.31, 0.35, - 0.92)
			inside = PackedVector3Array([shelf, Vector3(carrier.x, shelf.y, carrier.z), carrier, mouth])
	return inside


func _warehouse(kind: String, inbound: bool, deck: float) -> PackedVector3Array:
	var mouth:= storage_port(kind, inbound)
	var dir:= Vector3.LEFT if kind not in ["meat", "meal"] else Vector3.FORWARD
	if kind == "meat": dir = Vector3.RIGHT
	var reach:= 0.46 if dir == Vector3.LEFT else 0.71
	if kind == "meal" and not inbound: reach = 1.31
	var apron:= mouth + dir * reach
	apron.y = deck
	return PackedVector3Array([mouth, apron])

func _machine(kind: String, inbound: bool, deck: float) -> PackedVector3Array:
	var port: Vector3
	var dir: Vector3
	var node: Node3D
	var rect: Rect2
	if kind == "meat":
		node = world.lakeshore.cooker


		port = node.global_position + (world.lakeshore.cooker_input.position if inbound else world.lakeshore.cooker_output.position)
		dir = Vector3.LEFT if inbound else Vector3.RIGHT
		rect = world.lakeshore.BODY
	else:
		node = world.processors.machines[kind]
		port = node.global_position + (world.processors.INPUT[kind] if inbound else world.processors.OUTPUT[kind])
		dir = (Vector3.RIGHT if kind == "wood" else Vector3.LEFT) if inbound else Vector3.BACK
		rect = world.processors.FOOTPRINT[kind]
	var body:= Rect2(rect.position + Planner.xz(node.global_position), rect.size)
	var apron:= port
	if dir.x < 0: apron.x = body.position.x - 0.34
	if dir.x > 0: apron.x = body.end.x + 0.34
	if dir.z > 0: apron.z = body.end.y + 0.38
	apron.y = deck
	return PackedVector3Array([port, apron])

func _counter(lane: String, deck: float) -> PackedVector3Array:
	if receiver:
		var lip: Vector3 = receiver.inlet(lane)
		var approach: Vector3 = lip - receiver.flow * 0.44
		approach.y = deck
		return PackedVector3Array([lip, approach])
	var end:= counter_buffer_position(0)
	var apron:= end + Vector3.RIGHT * 1.17 if receive_from_east else end + Vector3.LEFT * 0.95
	return PackedVector3Array([end, apron])

func _terminals(lane: String, deck: float) -> Array[PackedVector3Array]:
	match lane:
		"meal_to_store": return [_machine("meat", false, deck), _warehouse("meal", true, deck)]
		"stored_meal": return [_warehouse("meal", false, deck), _counter(lane, deck)]
		"meal": return [_machine("meat", false, deck), _counter(lane, deck)]
		"planks": return [_machine("wood", false, deck), _warehouse("wood", true, deck)]
		"blocks": return [_machine("stone", false, deck), _warehouse("stone", true, deck)]
	return [_warehouse(lane, false, deck), _machine(lane, true, deck)]

func _boxes(moving := "", destination := Vector2.ZERO) -> Array[Rect2]:
	var result: Array[Rect2] = []
	var layout = world.camp_layout
	for id: String in layout.NAMES:
		if not layout.owned(id): continue
		var center: Vector2 = destination if id == moving else layout.center(id)
		result.append(layout.footprint(id, center).grow(Planner.PAD))
		if id in ["storage_wood", "camp_cooker"]:
			for aisle: Rect2 in layout.service_areas(id, center):
				result.append(aisle.grow(0.21))
	var south := Vector2(0.0, world.field_env.south_gate_z())
	result.append(Rect2(south - Vector2(1.06, 1.4), Vector2(2.12, 1.4)))
	result.append(Catalog.lane_rect())
	return result

const ROUTE_BUILDINGS := {
	"meal_to_store": ["camp_cooker", "storage_wood"],
	"stored_meal": ["storage_wood", "north_counter"],
	"meal": ["camp_cooker", "north_counter"],
	"wood": ["storage_wood", "saw_bench"],
	"planks": ["saw_bench", "storage_wood"],
	"stone": ["storage_wood", "quarry_drill"],
	"blocks": ["quarry_drill", "storage_wood"],
	"meat": ["storage_wood", "camp_cooker"],
}

func _translated_terminals(lane: String, deck: float, moving: String, delta: Vector2) -> Array[PackedVector3Array]:
	var terminals := _terminals(lane, deck)
	for i in terminals.size():
		if ROUTE_BUILDINGS[lane][i] != moving: continue
		for j in terminals[i].size():
			terminals[i][j] += Vector3(delta.x, 0.0, delta.y)
	return terminals

# The approved spine identifies the physical corridor for each paired line.
# Keep working machine ports as the terminals. The proposed runway is tried
# before the local reroute so snap geometry is stable across reloads.
func _authored_axis(lane: String, source: Vector2, destination: Vector2, boxes: Array[Rect2]) -> PackedVector2Array:
	var key: String = {"meal": "meal", "wood": "saw", "planks": "saw",
		"stone": "drill", "blocks": "drill"}.get(lane, "")
	var plan: Dictionary = world.camp_layout.plan()
	if key.is_empty() or not plan.spine.has(key): return PackedVector2Array()
	var spine := Catalog.polygon(plan.spine[key])
	if lane in ["planks", "blocks"]: spine.reverse()
	var axis := PackedVector2Array([source])
	for i in range(1, spine.size() - 1):
		if not axis[-1].is_equal_approx(spine[i]): axis.append(spine[i])
	if not axis[-1].is_equal_approx(destination): axis.append(destination)
	for i in range(1, axis.size()):
		if not Planner.clear(axis[i - 1], axis[i], boxes): return PackedVector2Array()
	return axis

func _flat_path(path: PackedVector3Array) -> PackedVector2Array:
	var flat := PackedVector2Array()
	for at in path:
		var point := Vector2(at.x, at.z)
		if flat.is_empty() or not flat[-1].is_equal_approx(point):
			flat.append(point)
	return flat

func _path_reason(path: PackedVector2Array, existing: Array) -> String:
	var fence: PackedVector2Array = world.field_env.camp_fence
	var length := Catalog.path_length(path)
	if length < float(Catalog.data.belt.min) or length > float(Catalog.data.belt.max):
		return "belt_len"
	var total := length
	var clearance := float(Catalog.data.belt.gap)
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		if not Catalog.inside(fence, a): return "belt_gap"
		for j in fence.size():
			var closest := Geometry2D.get_closest_points_between_segments(a, b, fence[j], fence[(j + 1) % fence.size()])
			if closest[0].distance_to(closest[1]) < clearance: return "belt_gap"
		for other: PackedVector2Array in existing:
			for j in range(1, other.size()):
				var collision = Geometry2D.segment_intersects_segment(a, b, other[j - 1], other[j])
				if collision == null: continue
				var terminal: bool = collision.is_equal_approx(path[0]) or collision.is_equal_approx(path[-1])
				var other_terminal: bool = collision.is_equal_approx(other[0]) or collision.is_equal_approx(other[-1])
				if not (terminal and other_terminal): return "belt_cross"
	for other: PackedVector2Array in existing: total += Catalog.path_length(other)
	if total > Catalog.caps(world.field_env.camp_layout_level).y: return "belt_cap"
	return ""

const CATALOG_TRACKS := {
	"meal": {"guide": "meal", "source": "camp_cooker", "target": "logistics.meal_receiver", "deck": 0.89},
	"wood": {"guide": "saw", "source": "storage_wood", "target": "saw_bench", "deck": 0.45},
	"stone": {"guide": "drill", "source": "storage_wood", "target": "quarry_drill", "deck": 0.45},
}
const RETURN_TRACKS := {"planks": "wood", "blocks": "stone"}

func uses_catalog_tracks() -> bool:
	# Use the installed physical corridor when old paid receipts open the
	# same authored footprint. Legacy orders still use the serial links.
	return world.field_env.camp_layout_level >= 7

func _moved_guide_end(plan: Dictionary, slot: String, moving: String, delta: Vector2) -> Vector2:
	if not world.camp_layout.NAMES.has(slot): return Vector2.ZERO
	var authored := Catalog.slot(plan, slot)
	if authored.is_empty(): return Vector2.ZERO
	var motion: Vector2 = world.camp_layout.center(slot) - Catalog.point(authored.xz)
	return motion + delta if slot == moving else motion

func _guide_hits_footprint(a: Vector2, b: Vector2, footprint: Rect2, gap: float) -> bool:
	if footprint.has_point(a) or footprint.has_point(b): return true
	var corners := PackedVector2Array([footprint.position, Vector2(footprint.end.x, footprint.position.y),
		footprint.end, Vector2(footprint.position.x, footprint.end.y)])
	for i in corners.size():
		var closest := Geometry2D.get_closest_points_between_segments(a, b, corners[i], corners[(i + 1) % corners.size()])
		if closest[0].distance_to(closest[1]) < gap: return true
	return false

func _catalog_plan(live: Array, moving := "", delta := Vector2.ZERO) -> Dictionary:
	var plan: Dictionary = world.camp_layout.plan()
	var physical := {}
	var axes: Array[PackedVector2Array] = []
	if plan.spine.has("catch"):
		axes.append(Catalog.polygon(plan.spine.catch))
	var reasons := {}
	var kitchen_receiver
	for lane: String in CATALOG_TRACKS:
		if lane not in live and not (lane == "meal" and "stored_meal" in live): continue
		var track: Dictionary = CATALOG_TRACKS[lane]
		if not plan.spine.has(track.guide): continue
		var axis := Catalog.polygon(plan.spine[track.guide])
		var from_delta := _moved_guide_end(plan, track.source, moving, delta)
		var to_delta := _moved_guide_end(plan, track.target, moving, delta)
		axis[0] += from_delta
		axis[-1] += to_delta
		if lane == "meal":
			var machine := Receiver.new()
			if not machine.position_for(world, Vector3.LEFT):
				reasons[lane] = "belt_gap"
				continue
			kitchen_receiver = machine
			# Fit the designated guide to the east inlet of the authored receiver.
			# Extending the bend compensates for the length of the inlet fitting.
			axis[1].x += 0.495
			axis[2] = Vector2(axis[1].x, machine.inlet(lane).z)
			axis[-1] = Planner.xz(machine.inlet(lane))
		var reason := _path_reason(axis, axes)
		var clearance := float(Catalog.data.belt.gap)
		if reason.is_empty():
			for slot: Dictionary in plan.slots:
				if slot.id in [track.source, track.target] or slot.offer in [track.source, track.target]: continue
				var size := Catalog.point(slot.size)
				var center := Catalog.point(slot.xz) + _moved_guide_end(plan, slot.offer, moving, delta)
				var rectangle := Rect2(center - size * 0.5, size)
				for i in range(1, axis.size()):
					if _guide_hits_footprint(axis[i - 1], axis[i], rectangle, clearance):
						reason = "belt_gap"
						break
				if not reason.is_empty(): break
		if not reason.is_empty():
			reasons[lane] = reason
			continue
		axes.append(axis)
		var rail := PackedVector3Array()
		for point in axis:
			rail.append(Vector3(point.x, float(track.deck), point.y))
		physical[lane] = rail
	if "meat" in live:
		var food := _food_shuttle(axes, moving, delta)
		if food.is_empty(): reasons.meat = "belt_gap"
		else: physical.meat = food
	return {"physical": physical, "reasons": reasons, "receiver": kitchen_receiver if physical.has("meal") else null}

func _food_shuttle(occupied: Array[PackedVector2Array], moving: String, delta: Vector2) -> PackedVector3Array:
	var food := PackedVector3Array()
	var axes := occupied.duplicate()
	var house: Rect2 = world.camp_layout.placement_footprint("storage_wood", world.camp_layout.center("storage_wood"))
	var cooker: Rect2 = world.camp_layout.footprint("camp_cooker", world.camp_layout.center("camp_cooker"))
	if moving == "storage_wood": house.position += delta
	if moving == "camp_cooker": cooker.position += delta
	# The cold dock shares its reversible west aisle with prepared-food carts.
	# A longer hall uses two coupled conveyor sections with a transfer roller.
	var dock := Vector2(house.position.x + .35, house.position.y)
	var intake := Vector2(cooker.position.x, cooker.get_center().y)
	var spine_x := minf(dock.x, intake.x) - .6
	if dock.y - intake.y < 5.: spine_x -= .75
	var points := PackedVector2Array([dock, Vector2(spine_x, dock.y), Vector2(spine_x, intake.y), intake])
	for row: Dictionary in world.camp_layout.plan().slots:
		if row.offer in ["storage_wood","camp_cooker"]: continue
		var size := Catalog.point(row.size)
		var center := Catalog.point(row.xz) + _moved_guide_end(world.camp_layout.plan(), row.offer, moving, delta)
		var obstacle := Rect2(center - size * .5, size)
		for i in range(1, points.size()):
			if _guide_hits_footprint(points[i-1], points[i], obstacle, float(Catalog.data.belt.gap)):
				return PackedVector3Array()
	var sections: Array[PackedVector2Array] = [points]
	if Catalog.path_length(points) > float(Catalog.data.belt.max):
		var mid := points[1].lerp(points[2], .5)
		sections = [PackedVector2Array([points[0], points[1], mid]), PackedVector2Array([mid, points[2], points[3]])]
	for section in sections:
		var reason := _path_reason(section, axes)
		if not reason.is_empty():
			return PackedVector3Array()
		axes.append(section)
		for p in section:
			var foot := Vector3(p.x, .58, p.y)
			if food.is_empty() or foot != food[-1]: food.append(foot)
	# On the established hall, the reversible line separates the entire
	# south-gate approach from the east courtyard. Lift the shared straight
	# span over the public aisle without moving its docks or its plan axis.
	if dock.y - intake.y >= 9.0:
		var middle := (dock.y + intake.y) * 0.5
		food = PackedVector3Array([
			food[0], food[1], Vector3(spine_x, Geometry.Fittings.PUBLIC_AISLE_SPAN_Y, middle + 1.25),
			Vector3(spine_x, Geometry.Fittings.PUBLIC_AISLE_SPAN_Y, middle - 1.25), food[-2], food[-1],
		])
	return food


func relocation_reason(id: String, at: Vector2) -> String:
	var delta: Vector2 = at - world.camp_layout.center(id)
	if uses_catalog_tracks():
		var active: Array[String] = []
		var plan: Dictionary = world.camp_layout.plan()
		if plan.spine.has("catch"):
			var catch_axis := Catalog.polygon(plan.spine.catch)
			var body: Rect2 = world.camp_layout.placement_footprint(id, at)
			for i in range(1, catch_axis.size()):
				if _guide_hits_footprint(catch_axis[i - 1], catch_axis[i], body, float(Catalog.data.belt.gap)):
					return "belt_gap"
		for lane: String in ["meat", "meal", "wood", "stone"]:
			if world.settlement_loop.conveyors.line_live(lane): active.append(lane)
		var candidate := _catalog_plan(active, id, delta)
		for lane: String in active:
			if candidate.reasons.has(lane): return candidate.reasons[lane]
			if not candidate.physical.has(lane): return "belt_gap"
		return ""
	var boxes := _boxes(id, at)
	if receiver: boxes.append(receiver.shell.grow(Planner.PAD))
	var active: Array[String] = []
	for lane: String in ORDER:
		if world.settlement_loop.conveyors.line_live(lane): active.append(lane)
	if active.is_empty(): return ""
	var trial := _plan(active, ORDER, boxes, world.camp_layout.bounds().grow(-0.245), id, delta)
	if trial[0].size() == active.size(): return ""
	for lane: String in ORDER:
		if lane in trial[2]: return trial[2][lane]
	return "belt_gap"

func _plan(live_lanes: Array, ordering: Array, boxes: Array[Rect2], court: Rect2, moving := "", delta := Vector2.ZERO) -> Array:
	var check = Crossings.new()
	var result: Dictionary = {}
	var occupied: Array = []
	var flatten: Array[PackedVector2Array] = []
	var rejected := {}
	for lane: String in ordering:
		if not lane in live_lanes: continue
		var path: PackedVector3Array = PackedVector3Array()
		var start:= PackedVector3Array()
		var end:= PackedVector3Array()
		var attempted_empty_decks: Array[float] = []
		for trial in [[0.0, 1.0], [0.0, 8.0], [0.27, 3.0], [ - 0.22, 4.0], [0.54, 5.0], [0.0, 0.0]]:
			var deck:= clampf(float(DECK[lane]) + float(trial[0]), 0.24, 1.48)
			if occupied.is_empty():
				if attempted_empty_decks.has(deck): continue
				attempted_empty_decks.append(deck)
			var pair := _translated_terminals(lane, deck, moving, delta)
			start = pair[0]
			end = pair[1]
			var lane_court:= court
			if lane in ["meal_to_store", "stored_meal", "meal"]:


				var edge:= maxf(start[-1].z, end[-1].z) + 0.05
				if receiver and lane != "meal_to_store" and receiver.flow.x < 0:
					edge = maxf(edge, receiver.shell.end.y + 0.42)
				lane_court.end = Vector2(court.end.x, minf(court.end.y, edge))
			var source:= Planner.xz(start[-1])
			var destination:= Planner.xz(end[-1])
			if not lane_court.has_point(source) or not lane_court.has_point(destination): continue
			if not Planner.clear(source, source, boxes) or not Planner.clear(destination, destination, boxes): continue
			var leave:= Planner.xz(start[-1] - start[-2]).normalized()
			var arrive:= Planner.xz(end[-1] - end[-2]).normalized()
			var axes: Array[PackedVector2Array] = []
			var spine := _authored_axis(lane, source, destination, boxes)
			if not spine.is_empty(): axes.append(spine)
			var alternate := Planner.route(source, destination, lane_court, boxes, occupied, deck, trial[1], leave, arrive)
			if not alternate.is_empty() and alternate != spine: axes.append(alternate)
			end.reverse()
			for axis in axes:
				var shaped := Planner.shaped(start, axis, end, deck)
				var flat := _flat_path(shaped)
				var reason := _path_reason(flat, flatten)
				if not reason.is_empty():
					rejected[lane] = reason
					continue
				path = check.fit(lane, shaped)
				if not path.is_empty(): break
			if not path.is_empty():
				check.failures.erase(lane)
				break
		if path.is_empty(): continue
		result[lane] = path
		flatten.append(_flat_path(path))
		Planner.mark(path, occupied)
	return [result, check, rejected]


func _signature(lanes: Array) -> String:
	var ids:= lanes.duplicate()
	ids.sort()
	var fields: Array = [ids, world.field_env.camp_layout_level, world.camp_layout.bounds(), world.counter.active]
	for id: String in world.camp_layout.NAMES:
		if world.camp_layout.owned(id): fields.append([id, world.camp_layout.center(id)])
	return str(fields)

func rebuild(live_lanes: Array) -> Dictionary:
	var signature:= _signature(live_lanes)
	if signature == route_signature: return routes
	route_signature = signature
	for child in get_children():
		remove_child(child)
		child.queue_free()
	routes = {}
	lifts.clear()
	var previous_feed:= counter_feed
	receiver = null
	counter_feed = null
	crossings = null
	aisles = null
	stop_arm = null
	green_lamp = null
	red_lamp = null
	world.depot.house.configure_connections(live_lanes)
	if live_lanes.is_empty(): return routes
	art = Geometry.new()
	add_child(art)
	_install_fitted_meshes()
	art.setup()
	var installed: Dictionary
	if uses_catalog_tracks():
		var plan := _catalog_plan(live_lanes)
		installed = plan.physical
		receiver = plan.receiver
		receive_from_east = receiver != null
		routes = installed.duplicate()
		if installed.has("meat"):
			var trunk: PackedVector3Array = installed.meat
			var raw_path := trunk.duplicate()
			raw_path.append(world.lakeshore.cooker_input.global_position)
			routes.meat = raw_path
			var prepared := trunk.duplicate()
			prepared.reverse()
			prepared.insert(0, world.lakeshore.cooker_output.global_position)
			if "meal_to_store" in live_lanes: routes.meal_to_store = prepared
			if "stored_meal" in live_lanes and installed.has("meal"):
				var serving := trunk.duplicate()
				var finish: PackedVector3Array = installed.meal.duplicate()
				finish[-1] = receiver.inlet("stored_meal")
				finish[-2].z = finish[-1].z
				serving.append_array(finish)
				routes.stored_meal = serving
		if "meal" not in live_lanes: routes.erase("meal")
		for lane: String in RETURN_TRACKS:
			var physical_lane: String = RETURN_TRACKS[lane]
			if lane not in live_lanes or not installed.has(physical_lane): continue
			var returning: PackedVector3Array = installed[physical_lane].duplicate()
			returning.reverse()
			routes[lane] = returning
	else:
		_build_legacy_routes(live_lanes)
		installed = routes
	gauge = preload("res://field_conveyor_gauge.gd").new()
	gauge.receiver = receiver
	gauge.setup(world, routes, counter_buffer_position(0))
	art.gauge = gauge
	art.fitted.gauge = gauge
	aisles = Aisles.new()
	var serving_guides: Array[PackedVector3Array] = []
	if routes.has("meal") or routes.has("stored_meal"):
		counter_feed = CounterFeed.new()
		counter_feed.install(self)
		counter_feed.retain_if_unchanged(previous_feed)
		serving_guides = counter_feed.guide_paths()
	aisles.install(world, installed, gauge, serving_guides)
	art.survey(installed)
	var modeled_ports: Dictionary = {}
	for lane: String in installed:
		var path: PackedVector3Array = installed[lane]
		var start:= PackedVector3Array([path[0], path[1]])
		var end:= PackedVector3Array([path[-2], path[-1]])
		art.track(path)
		for terminal in [start, [end[-1], end[-2]]]:
			var mouth: Vector3 = terminal[0]
			if modeled_ports.has(mouth): continue
			modeled_ports[mouth] = true
			if mouth.is_equal_approx(counter_buffer_position(0)): continue
			if receiver and (mouth.is_equal_approx(receiver.inlet("meal")) or mouth.is_equal_approx(receiver.inlet("stored_meal"))): continue
			var outward: Vector3 = terminal[1] - mouth
			outward.y = 0
			if mouth.distance_to(world.depot.house.global_position) < 2.2:
				var inbound: bool = mouth.is_equal_approx(storage_port("meal", true)) or mouth.is_equal_approx(storage_port("wood", true))
				if mouth.is_equal_approx(storage_port("meat", false)):
					art.dock(mouth, Vector3.RIGHT, false)
				else:
					var prepared:= mouth.is_equal_approx(storage_port("meal", true)) or mouth.is_equal_approx(storage_port("meal", false))


					outward = Vector3.FORWARD if prepared else Vector3.LEFT
					var frame: MeshInstance3D = world.depot.house.connection_frame(prepared, inbound)
					art.add_child(frame)
					frame.transform = Transform3D(Geometry.direction(outward), mouth)
					art.component("Socket", mouth + outward.normalized() * 0.27, outward)
			else:
				art.socket(mouth, outward)
		var local:= local_transfer(lane)
		for i in range(1, local.size()):
			art.local_guide(local[i - 1], local[i])
			var a:= local[i - 1]
			var b:= local[i]
			if absf(a.y - b.y) < 0.17 or Planner.xz(a).distance_to(Planner.xz(b)) > 0.04: continue
			var key:= "cold" if lane == "meat" else "utility"
			if lifts.has(key): continue
			var base:= a if a.y < b.y else b
			lifts[key] = [art.movable("LiftTray", base, Vector3.BACK), base, maxf(a.y, b.y)]


	if not uses_catalog_tracks() and "wood" in routes and "stone" in routes:
		var stem:= _warehouse("wood", false, DECK.wood)
		art.component("Diverter", stem[-1], Vector3.LEFT)
	if not uses_catalog_tracks() and "planks" in routes and "blocks" in routes:
		var stem:= _warehouse("wood", true, DECK.planks)
		art.component("Diverter", stem[-1], Vector3.RIGHT)
	if uses_catalog_tracks() and installed.has("meat"):
		var cold_lip: Vector3 = installed.meat[-1]
		art.local_guide(cold_lip, world.lakeshore.cooker_input.global_position)
		art.local_guide(cold_lip, world.lakeshore.cooker_output.global_position)
		if installed.has("meal"):
			art.local_guide(cold_lip, installed.meal[0])
			if routes.has("stored_meal"):
				var fork: PackedVector3Array = routes.stored_meal
				art.local_guide(fork[-3], fork[-2])
				art.local_guide(fork[-2], fork[-1])
	if "meal" in routes and "meal_to_store" in routes:
		var junction:= _machine("meat", false, 0.85)
		art.component("Diverter", junction[-1], Vector3.RIGHT)

	if receiver:
		receiver.build(art)
		for lane: String in ["meal", "stored_meal"]:
			if not routes.has(lane): continue
			var complete: PackedVector3Array = routes[lane]
			complete.append_array(receiver.travel(lane).slice(1))
			routes[lane] = complete
	if "stored_meal" in routes or "meal" in routes:
		for guide in serving_guides:
			art.counter_guide(guide)
		var pickup:= counter_buffer_position(0)
		var flow:= Vector3.LEFT if receive_from_east else Vector3.RIGHT
		if not receiver: art.component("Pickup", pickup, flow, Vector3(gauge.fitted_width(pickup) / Geometry.Fittings.WIDTH, 1.0, 1.0))
		var distance_to_gate:= 1.01 if receive_from_east else 0.82
		var gate:= pickup - flow * distance_to_gate
		if receiver:
			pickup = receiver.point(receiver.LENGTH, 0.68)
			gate = receiver.point(2.46, receiver.STOCK_Y)
			flow = receiver.flow
		var width_scale: float = gauge.fitted_width(gate) / Geometry.Fittings.WIDTH
		art.component("StopPost", gate, flow, Vector3(width_scale, 1.0, 1.0))
		green_lamp = art.movable("ClearLamp", gate, flow, width_scale)
		red_lamp = art.movable("HoldLamp", gate, flow, width_scale)
		var hinge:= gate - Geometry.direction(flow).x * 0.198 * width_scale + Vector3.UP * 0.13
		stop_arm = art.movable("GateArm", hinge, flow, width_scale)
		set_buffer_full(false)
	art.finish()
	return routes

func _build_legacy_routes(live_lanes: Array) -> void:
	var boxes:= _boxes()
	var court: Rect2 = world.camp_layout.bounds().grow( - 0.245)


	var priorities:= [["stored_meal", "meal_to_store", "meal", "stone", "wood", "planks", "blocks", "meat"],
		["stone", "wood", "meat", "meal_to_store", "stored_meal", "meal", "planks", "blocks"],
		["planks", "blocks", "stone", "wood", "stored_meal", "meal_to_store", "meal", "meat"],
		ORDER, ["blocks", "planks", "stone", "wood", "meat", "meal", "stored_meal", "meal_to_store"]]
	# Empty lanes cannot affect route selection. Try each distinct active priority once.
	var active_orders: Array = []
	for order: Array in priorities:
		var active: Array = []
		for lane: String in order:
			if lane in live_lanes: active.append(lane)
		if not active_orders.has(active): active_orders.append(active)
	var work_area:= Rect2()
	for id: String in ["north_counter", "storage_wood", "camp_cooker", "saw_bench", "quarry_drill"]:
		if not world.camp_layout.owned(id): continue
		var rect: Rect2 = world.camp_layout.footprint(id, world.camp_layout.center(id))
		work_area = rect if not work_area.has_area() else work_area.merge(rect)
	work_area = work_area.grow(0.83).intersection(court)
	var best_from_east:= false
	var needs_pickup:= "meal" in live_lanes or "stored_meal" in live_lanes
	var best_receiver
	var options: Array = []
	if needs_pickup:
		for direction: Vector3 in [Vector3.LEFT, Vector3.RIGHT]:
			var machine := Receiver.new()
			if machine.position_for(world, direction): options.append(machine)
	options.append_array([false, true])
	var fingerprint: Array = [route_signature, live_lanes, boxes, court, work_area]
	for option in options:
		receiver = option if option is Receiver else null
		receive_from_east = option == true if option is bool else false
		fingerprint.append([receiver.shell, receiver.flow] if receiver else option)
		for lane: String in live_lanes: fingerprint.append(_terminals(lane, DECK[lane]))
	var plan_key:= var_to_bytes(fingerprint).hex_encode().sha256_text()
	if STANDARD_PLANS.has(plan_key):
		var data: Array = bytes_to_var(Marshalls.base64_to_raw(STANDARD_PLANS[plan_key]).decompress_dynamic(1048576, FileAccess.COMPRESSION_GZIP))
		var choice = options[data[0]]
		best_receiver = choice if choice is Receiver else null
		best_from_east = choice == true if choice is bool else false
		crossings = Crossings.new()
		for lane: String in data[1]: routes[lane] = crossings.fit(lane, data[1][lane])
	for option in options:
		if routes.size() == live_lanes.size(): break
		receiver = option if option is Receiver else null
		receive_from_east = option == true if option is bool else false
		var obstacles:= boxes.duplicate()
		if receiver: obstacles.append(receiver.shell.grow(Planner.PAD))

		for allowed: Rect2 in [work_area, court]:
			for order: Array in active_orders:
				var candidate:= _plan(live_lanes, order, obstacles, allowed)
				if not crossings or candidate[0].size() > routes.size():
					routes = candidate[0]
					crossings = candidate[1]
					best_from_east = receive_from_east
					best_receiver = receiver
				if routes.size() == live_lanes.size(): break
			if routes.size() == live_lanes.size(): break
		if routes.size() == live_lanes.size() or not needs_pickup: break
	receive_from_east = best_from_east
	receiver = best_receiver

func set_buffer_full(full: bool) -> void :
	if not is_instance_valid(stop_arm): return
	stop_arm.rotation.z = 0.0 if full else 1.12
	red_lamp.visible = full
	green_lamp.visible = not full




func present_lifts(goods: Dictionary) -> void :
	for key: String in lifts:
		var item: Array = lifts[key]
		var base: Vector3 = item[1]
		var y:= base.y
		for lane: String in (["meat"] if key == "cold" else ["wood", "stone"]):
			var model: Node3D = goods.get(lane)
			if model and model.visible:
				var at:= model.global_position
				if Planner.xz(base).distance_to(Planner.xz(at)) < 0.14: y = clampf(at.y, base.y, item[2])
		item[0].position.y = y - base.y

func accessible_service(kind: String) -> Vector3:
	if not aisles: return Vector3.INF
	if kind in ["cooker", "cooker_input"]: kind = "meat"
	if kind in ["storage", "warehouse"]: kind = "store"
	return aisles.services.get(kind, Vector3.INF)

func walker_waypoint(from: Vector3, to: Vector3) -> Vector3:
	return aisles.waypoint(from, to) if aisles else world.camp_layout.next_waypoint(from, to)

func pedestrian_clear(from: Vector3, to: Vector3, radius: float = 0.31) -> bool:
	return not aisles or aisles.line_clear(Planner.xz(from), Planner.xz(to), radius, true)

func constrain_motion(from: Vector3, to: Vector3, radius: float) -> Vector3:
	return aisles.constrain(from, to, radius) if aisles else to
