extends SceneTree
## Exact Feed.step/ready with synthetic counter nodes and tracks. No market.
const Feed = preload("res://field_counter_feed.gd")
const SOLD := 10
const AVAILABLE := 8
var assertions := 0
var fails := 0

class MockCounter extends Node3D:
	var pieces := {}
	func stock_position(_kind: String, rank: int) -> Vector3:
		return Vector3(-float(rank) * 0.8, 0, 0)
	func meal_pile_piece(id: int) -> Node3D:
		return pieces.get(id)

class MockReceiver extends RefCounted:
	func position_in_queue(rank: int, _sold: int) -> int:
		return rank

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		fails += 1
		printerr(label)

func run() -> void:
	for wide in [false, true]:
		var expected := 4 if wide else 2
		var counter := MockCounter.new()
		root.add_child(counter)
		for rank in AVAILABLE:
			var node := Node3D.new()
			counter.add_child(node)
			node.global_position = counter.stock_position("meal", rank)
			counter.pieces[SOLD + rank] = node
		var feed := Feed.new()
		feed.counter = counter
		if wide: feed.receiver = MockReceiver.new()
		for column in (2 if wide else 1):
			var track := Curve3D.new()
			track.add_point(Vector3.ZERO)
			track.add_point(Vector3(4, 0, 0))
			feed.tracks.append(track)
		feed.step(SOLD, AVAILABLE, 0.016, 4.0, false)
		check(feed.runs.is_empty(), "no request does not stage")
		for frame in 300:
			feed.step(SOLD, AVAILABLE, 0.016, 4.0, true)
		check(feed.runs.size() == expected, "staging runs match the exact ceiling")
		check(feed.ready(SOLD, expected), "positive control at the ceiling")
		check(not feed.ready(SOLD, expected + 1), "one over the ceiling is not ready")
		if wide:
			check(not feed.ready(SOLD, 6), "six meals not ready even with eight supplied")
		check(feed.ready(SOLD, 0), "zero meal component does not need a feed run")
		counter.free()
	print("Meal feed boundaries: %d/%d PASS" % [assertions - fails, assertions])
	quit(1 if fails else 0)
