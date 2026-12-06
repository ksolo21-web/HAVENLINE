extends SceneTree

const Lab = preload("res://w1/camp/receipt_projection_fixture.gd")
var passed := 0
var failed := 0


func check(label: String, ok: bool) -> void:
	passed += int(ok)
	failed += int(not ok)
	print("%s %s" % ["PASS" if ok else "FAIL", label])


func event(id: String, level: int, item: String, rev: int) -> Dictionary:
	return {"receipt_id": id, "world_id": "world_01", "local_level": level,
		"item_id": item, "status": "paid", "revision": rev}


func _initialize() -> void:
	var ordered: Array[Dictionary] = [event("rescue", 1, "survivor_plot", 1)]
	for level in [6, 14, 22, 30, 38]:
		ordered.append(event("recruit-%d" % level, level, "survivor_recruit", ordered.size() + 1))
	var duplicate := event("same-scope", 14, "survivor_recruit", 7)
	# Negative admissions are synthetic oracle entries, not published offers.
	var wrong_level := event("wrong-level", 29, "survivor_recruit", 8)
	var bank := {}
	for row in ordered + [duplicate, wrong_level]:
		bank[row.receipt_id] = row
	var model := Lab.new(bank)
	check("no paid receipts yields no roster slots", model.fixture_survivor_slots().is_empty())
	var expected: Array[String] = []
	for row in ordered:
		expected.append("world_01/%d/%s" % [row.local_level, row.item_id])
		check("paid scope adds exactly one stable slot: " + expected[-1],
			model.observe(row) == Lab.Result.ACCEPTED and model.fixture_survivor_slots() == expected)
	check("native rescue plus five hires, not six hires", model.fixture_grants().native_rescue
		and model.fixture_grants().extra_survivors == 5)
	check("replay cannot add another slot", model.observe(ordered[2]) == Lab.Result.REPLAY
		and model.fixture_survivor_slots() == expected)
	check("different receipt cannot reuse a paid hire scope", model.observe(duplicate) == Lab.Result.HELD
		and model.fixture_survivor_slots() == expected)
	model.observe(wrong_level)
	check("same item label on unrelated level does not create a roster slot",
		model.fixture_survivor_slots() == expected)
	var copy := model.fixture_survivor_slots()
	copy.clear()
	check("caller cannot mutate the projection", model.fixture_survivor_slots() == expected)
	# Reconstruct from an ordered mock accepted stream after a Variant round trip.
	# This is not a production save, and says nothing about replacement eligibility.
	var reconstructed := Lab.new(bank)
	var persisted: Variant = bytes_to_var(var_to_bytes(ordered))
	for row in persisted:
		reconstructed.observe(row)
	check("fresh projection reconstructs the exact same scope keys", reconstructed.fixture_survivor_slots() == expected)
	var first_two := Lab.new(bank)
	first_two.observe(ordered[0])
	first_two.observe(ordered[1])
	check("later receipt preserves the earlier slot key",
		first_two.observe(ordered[2]) == Lab.Result.ACCEPTED
		and first_two.fixture_survivor_slots() == expected.slice(0, 3))
	print("W1_LANE_D_ROSTER %d pass, %d fail (mock accepted stream only)" % [passed, failed])
	quit(1 if failed else 0)
