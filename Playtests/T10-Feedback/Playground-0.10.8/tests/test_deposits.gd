extends SceneTree
## 0.10.8 regression for item 2 (spec section e): reach, dead-zone, sink priority.
const Reach = preload("res://field_reach.gd")
const Context = preload("res://field_context.gd")
const Tuning = preload("res://field_progression.gd")
var failures: Array[String] = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

class FakeInventory:
	var due := {}
	func remaining(id: String) -> Dictionary: return due.get(id, {})
class FakeCarry:
	var hand := {}
	func available_to_station(kind: String) -> int: return int(hand.get(kind, 0))
class FakeWorld:
	var inventory := FakeInventory.new()
	var carry := FakeCarry.new()

func plot(bracket: Vector2, paint: Vector2) -> Node3D:
	var anchor := Node3D.new()
	var b := MeshInstance3D.new()
	b.name = "Brackets"
	var bm := BoxMesh.new()
	bm.size = Vector3(bracket.x, .01, bracket.y)
	b.mesh = bm
	anchor.add_child(b)
	var g := MeshInstance3D.new()
	g.name = "Gray"
	var gm := BoxMesh.new()
	gm.size = Vector3(paint.x, .01, paint.y)
	g.mesh = gm
	anchor.add_child(g)
	root.add_child(anchor)
	return anchor

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var r := .31
	# Painted floor larger than the brackets on one axis: reach counts from the paint.
	var a := plot(Vector2(1.6, 1.6), Vector2(2.4, 1.6))
	check(is_zero_approx(Reach.plot_distance(a, Vector3(1.1, 0, 0))), "standing on the paint beyond the brackets is on the plot")
	var centre_limit := Tuning.PAYMENT_REACH + r
	for dir: Vector3 in [Vector3(1,0,0), Vector3(-1,0,0), Vector3(0,0,1), Vector3(0,0,-1)]:
		var half: float = 1.2 if dir.x != 0 else 0.8
		var inside: Vector3 = dir * (half + centre_limit - .02)
		var outside: Vector3 = dir * (half + centre_limit + .02)
		check(Reach.payment_distance(a, inside, r) <= Reach.NEAR and Reach.payment_distance(a, outside, r) > Reach.NEAR, "side %s: payable to %.2f m from the paint edge (player centre)" % [dir, centre_limit])
	var corner := Vector3(1.2, 0, .8) + Vector3(1, 0, 1).normalized() * (centre_limit - .02)
	check(Reach.payment_distance(a, corner, r) <= Reach.NEAR, "corner approach uses the same capsule-edge rule")
	Reach.forget(a)
	a.get_node("Gray").mesh.size = Vector3(1.0, .01, 1.0)
	check(not a.has_meta(&"approach_rect") and Reach.plot_distance(a, Vector3(1.1, 0, 0)) > .25, "forget() drops the cached rect after the plot changes")
	check(Tuning.PAYMENT_REACH == 0.72 and is_equal_approx(Tuning.INTERACTION_STICK_DEAD_ZONE, 0.15), "spec values: reach 0.72 m capsule edge, stick dead-zone 0.15")
	# Warden issue 3: a built machine's footprint joins the reach area (any side).
	var m := plot(Vector2(1.6, 1.6), Vector2(1.6, 1.6))
	m.position = Vector3(0, 0, 1.0)
	var north := Vector3(0, 0, -2.3)
	check(Reach.payment_distance(m, north, r) > Reach.NEAR, "before the build, the far side of the building is out of reach")
	Reach.forget(m)
	m.set_meta(&"building_footprint", Rect2(-1.2, -1.6, 2.4, 2.0))
	check(Reach.payment_distance(m, north, r) <= Reach.NEAR, "after the build, the far side of the building is in reach")
	check(preload("res://field_context_director.gd").MOVEMENT_CANCEL_THRESHOLD == Tuning.INTERACTION_STICK_DEAD_ZONE, "context director cancels only above the 0.15 dead-zone")
	check(preload("res://field_opening.gd").RUN_STICK_DEAD_ZONE == Tuning.INTERACTION_STICK_DEAD_ZONE, "walking and interaction share the 0.15 dead zone")
	# Sink priority.
	var ctx := Context.new()
	var w := FakeWorld.new()
	w.carry.hand = {"wood": 3}
	w.inventory.due = {"stone_plot": {"stone": 4}, "wood_plot": {"wood": 2}}
	check(not ctx._needs_carried(w, "stone_plot") and ctx._needs_carried(w, "wood_plot"), "plot needs-carried check")
	var rows := []
	ctx._add(rows, "build", "pad:stone_plot", Vector3(1, 0, 0), .72)
	rows[-1][Context.SHELF_ONLY_PLOT] = true
	ctx._add(rows, "deposit", "pad:stock", Vector3(1.5, 0, 0), .72, 0.0, Context.SINK_STORE_PRIORITY)
	ctx._apply_sink_priority(rows)
	check(rows.size() == 1 and rows[0].id == "pad:stock", "wood in hand between storehouse and stone-only plot: storehouse wins")
	rows = []
	ctx._add(rows, "build", "pad:wood_plot", Vector3(1, 0, 0), .72)
	ctx._add(rows, "deposit", "pad:stock", Vector3(1.5, 0, 0), .72, 0.0, Context.SINK_STORE_PRIORITY)
	ctx._apply_sink_priority(rows)
	check(rows.size() == 2 and rows.all(func(row): return not row.has(Context.SHELF_ONLY_PLOT)), "plot needing a carried kind keeps its (higher) build band")
	rows = []
	ctx._add(rows, "build", "pad:stone_plot", Vector3(1, 0, 0), .72)
	rows[-1][Context.SHELF_ONLY_PLOT] = true
	ctx._apply_sink_priority(rows)
	check(rows.size() == 1, "shelf-only plot stays payable when nothing else accepts the load")
	var d := preload("res://field_context_director.gd").new()
	var desc := d.advance(1.0, Vector2.ZERO, Vector2(0, 1), Vector2.ZERO, Vector2.ZERO, "player_lead",
		[{"kind":"deposit","id":"work:wood","position":Vector2(.5,0),"radius":.72,"eligible":true,"priority":Context.SINK_HOPPER_PRIORITY,"capability":"deposit","progress":0.0},
		 {"kind":"deposit","id":"pad:stock","position":Vector2(.4,0),"radius":.72,"eligible":true,"priority":Context.SINK_STORE_PRIORITY,"capability":"deposit","progress":0.0}], true, true)
	check(String(desc.get("id", "")) == "work:wood", "hopper accepting a carried kind outranks the storehouse")
	print("DEPOSITS ", "OK" if failures.is_empty() else "FAILED %s" % [failures])
	quit(0 if failures.is_empty() else 1)
