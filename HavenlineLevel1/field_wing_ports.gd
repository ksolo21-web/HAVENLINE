extends RefCounted
## XZ metres. Only fishing has an automatic unlock. Future receipts call
## attach() with a descriptor key. An alternative must not steal a live port.
const Catalog = preload("res://field_camp_catalog.gd")
const PATH = "res://levels/data/world1_wing_ports.json"
const HALF_OPENING := 0.65
const WALK := 0.66
const HALF_RAIL := 0.25
const TARGETS := {"PW":"storage_wood","PN":"storage_wood","PE":"quarry_drill","PS":"meal_conveyor"}
const GOODS := {"PW":"meat","PN":"wood","PE":"stone","PS":"meal"}
## Inventory world_state key listing wing definitions the player attached.
## Additive: saves without it restore with no bought wings.
const SAVE_KEY := "wing_ports"
var definitions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
var active := {}

static func footprint(row: Dictionary) -> Rect2:
	var b: Array = row.bounds
	return Rect2(b[0], b[1], b[2], b[3])

static func axis(row: Dictionary) -> PackedVector2Array:
	var result := PackedVector2Array([Catalog.point(row.outlet)])
	result.append_array(Catalog.polygon(Catalog.data.trunk_ports[row.port]))
	result.append_array(Catalog.polygon(row.run))
	return result

static func touches(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	var low := a.min(b)
	var high := a.max(b)
	return low.x < rect.end.x and high.x > rect.position.x and low.y < rect.end.y and high.y > rect.position.y

func reason(row: Dictionary, plan: Dictionary) -> String:
	var port: String = row.get("port", "")
	if not TARGETS.has(port) or row.get("sink") != TARGETS[port]: return "socket"
	if active.has(port): return "occupied"
	if row.get("kind") != GOODS[port]: return "goods"
	if not row.get("bounds") is Array or row.bounds.size() != 4: return "extent"
	if not row.get("outlet") is Array or row.outlet.size() != 2: return "outlet"
	if not row.get("run") is Array or row.run.is_empty(): return "axis"
	for step in row.run:
		if not step is Array or step.size() != 2: return "axis"
	var box := footprint(row)
	if not box.has_area() or not box.has_point(Catalog.point(row.outlet)): return "extent"
	match port:
		"PW":
			if box.end.x > -13.6 + 0.00001: return "queue"
		"PN":
			if box.end.y > -11: return "outside"
		"PE":
			if box.position.x < 11: return "outside"
		"PS":
			if box.position.y < 11: return "outside"
	var paths := []
	for other: Dictionary in active.values():
		if footprint(other).grow(WALK).intersects(box): return "wing_overlap"
		paths.append(axis(other))
	for points: Array in plan.spine.values(): paths.append(Catalog.polygon(points))
	var route := axis(row)
	var sink := Catalog.slot(plan, row.sink)
	if sink.is_empty(): return "sink"
	var half := Catalog.point(sink.size) * 0.5
	var destination := Rect2(Catalog.point(sink.xz) - half, half * 2)
	if not destination.grow(0.01).has_point(route[-1]) or destination.grow(-0.01).has_point(route[-1]): return "endpoint"
	var queue := Rect2(-13.4, 1.225, 1.4, 5.955)
	for gate in ["gate-east","gate-south","gate-west-civilian"]:
		var center := Catalog.gate_position(plan,gate)
		if not center.is_finite(): continue
		var gate_box := Rect2(center-Vector2.ONE*1.06,Vector2.ONE*2.12).grow(WALK)
		if gate_box.intersects(box): return "gate"
		for index in range(1,route.size()):
			if touches(route[index-1],route[index],gate_box.grow(HALF_RAIL)): return "gate"
	for i in range(1,route.size()):
		var a := route[i-1]
		var b := route[i]
		if (a.x != b.x and a.y != b.y) or a == b: return "axis"
		if touches(a,b,queue.grow(WALK+HALF_RAIL)): return "queue"
		if i > 1 and (a-b).dot(a-route[i-2]) > 0: return "reverse"
		for j in range(1,i-1):
			var near := Geometry2D.get_closest_points_between_segments(a,b,route[j-1],route[j])
			if near[0].distance_to(near[1]) < HALF_RAIL*2: return "self_cross"
		for path: PackedVector2Array in paths:
			for j in range(1,path.size()):
				var pair := Geometry2D.get_closest_points_between_segments(a,b,path[j-1],path[j])
				if pair[0].distance_to(pair[1]) < HALF_RAIL*2 + WALK: return "crossing"
		for slot: Dictionary in plan.slots:
			if slot.id == sink.id: continue
			var size := Catalog.point(slot.size)
			var solid := Rect2(Catalog.point(slot.xz)-size*0.5,size)
			if solid.intersects(box) or touches(a,b,solid.grow(HALF_RAIL+WALK)): return "station:" + slot.id
	return ""

func attach(key: String, level: int) -> String:
	if level < 11 or not definitions.has(key): return "locked"
	var row: Dictionary = definitions[key]
	if level < int(row.get("level",11)): return "locked"
	var error := reason(row, Catalog.plan(level))
	if error.is_empty(): active[row.port] = row.duplicate(true)
	return error

## Re-attach previously bought wings after unlock() (load, level change).
func restore_bought(bought: Variant, level: int) -> void:
	if level < 11 or not bought is Array: return
	for key: Variant in bought:
		if key is String and definitions.has(key) and not active.has(definitions[key].port):
			attach(key, level)

func unlock(level: int) -> void:
	if level < 11:
		active.clear()
		return
	for key: String in definitions:
		if definitions[key].has("level") and not active.has(definitions[key].port):
			attach(key, level)

func tracks() -> Dictionary:
	var result := {}
	for port: String in active:
		var path := PackedVector3Array()
		for at in axis(active[port]):
			path.append(Vector3(at.x, 0.58, at.y))
		# Preserve a full-height crossing to the counter and west pads.
		if port == "PW":
			path[1].y = 2.50
			path.insert(2, Vector3(-9.65,2.50,-3.7))
		if port == "PN":
			for i in range(1,path.size()): path[i].y = 2.50
		if port == "PE":
			path.insert(2,Vector3(9.5,2.50,-1.5))
			path.insert(3,Vector3(6.1,2.50,-1.5))
		if port == "PS":
			path.insert(2,Vector3(-6.5,2.50,7.5))
			path.insert(3,Vector3(-6.5,2.50,4.0))
		result[port] = path
	return result
