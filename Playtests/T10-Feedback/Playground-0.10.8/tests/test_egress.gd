extends SceneTree
## 0.10.8 regression for item 3: belt/fence clearance and the walkable-route-out check.
const Aisles = preload("res://field_conveyor_aisles.gd")
var failures: Array[String] = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

class FakeEnv:
	var FENCE_DEPTH := 0.1
	func travel_clear(_a, _b, _r) -> bool: return true
class FakeHouse:
	func on_walkable_aisle(_at, _r) -> bool: return false
class FakeDepot:
	var house := FakeHouse.new()
class FakeLifecycle:
	func safe_start() -> Vector3: return Vector3(1.72, 0, 1.8)
class FakeWorld:
	var field_env := FakeEnv.new()
	var depot := FakeDepot.new()
	var lifecycle := FakeLifecycle.new()

func camp(belt_z: float) -> Aisles:
	var a := Aisles.new()
	a.world = FakeWorld.new()
	a.boundary = Rect2(-5, -4, 10, 8)
	var court := a.boundary.grow(0.4)
	a.grid.region = Rect2i(Vector2i.ZERO, Vector2i((court.size / Aisles.STEP).floor()) + Vector2i.ONE)
	a.grid.offset = court.position
	a.grid.cell_size = Vector2.ONE * Aisles.STEP
	a.grid.update()
	a.hearth = Rect2(40, 40, .2, .2)
	a.fence_panels = [Rect2(-5, -4.05, 10, .1)]
	a._index_rail(Vector3(-5.5, 0, belt_z), Vector3(5.5, 0, belt_z), .2)
	a._rasterize_obstacles()
	a._reflood_public()
	a.ready = true
	return a

func _initialize() -> void:
	var r := .31
	# Belt edge 0.75 m from the fence: lane narrower than 0.9 m.
	var tight := camp(-3.0)
	var pocket := Vector3(0, 0, -3.59)
	check(tight.grid.is_point_solid(tight._key(Vector2(0, -3.59))), "0.75 m belt/fence lane is not walkable floor (>= 0.9 m rule)")
	check(not tight.route_out_ok(pocket, r), "player in the pocket has no route out")
	var moved := tight.resume_position(pocket, r)
	check(not moved.is_equal_approx(pocket) and tight.route_out_ok(moved, r), "resume moves the player to connected floor (%s)" % moved)
	check(tight.route_out_ok(Vector3(0, 0, 1.0), r), "open camp floor has a route out")
	# Belt edge 1.2 m from the fence: lane stays walkable and connected.
	var wide := camp(-2.55)
	check(not wide.grid.is_point_solid(wide._key(Vector2(0, -3.45))), "1.2 m lane stays walkable")
	print("EGRESS ", "OK" if failures.is_empty() else "FAILED %s" % [failures])
	quit(0 if failures.is_empty() else 1)
