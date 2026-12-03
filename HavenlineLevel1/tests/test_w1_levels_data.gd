extends SceneTree
const Registry = preload("res://levels/level_registry.gd")
const Clock = preload("res://field_raid_director.gd")
const Materials := ["wood", "stone", "meat", "planks", "blocks"]
const Bills := [
	[106,42,9,0,0], [93,77,22,0,0], [95,73,30,0,0], [94,84,34,2,2], [111,83,34,6,4],
	[123,88,38,9,6], [131,98,40,13,9], [120,103,46,17,11], [134,101,41,20,14], [158,115,40,24,16]
]
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func check_raid_rules() -> void:
	var clock := Clock.new()
	var entrance := func(): return "gate-south"
	check(clock.advance(2400.0, false, true, entrance).is_empty() and clock.seconds_left == 1200.0, "Unarmed raid clock stays at the first delay")
	check(clock.advance(1199.0, true, true, entrance).is_empty(), "No early warning")
	check(clock.advance(1.0, true, true, entrance) == "warning" and clock.seconds_left == 300.0, "First warning after 1200 s")
	check(not clock.damage("cooker", 1), "Warning cannot damage camp")
	check(clock.advance(300.0,true,true,entrance) == "launch", "Full five-minute warning")
	clock.begin_attack()
	check(clock.hp("gate-south") == 26 and clock.hp("gate-east") == 26, "Both gates retain 26 HP")
	check(clock.damage("cooker",1) and clock.repair_bill("cooker") == {"wood":1,"stone":1}, "Light damage always costs both ingredients")
	check(clock.damage("cooker",5) and clock.repair_bill("cooker") == {"wood":1,"stone":1}, "Cooker partial repair rounds up per ingredient")
	check(clock.damage("cooker",22) and clock.repair_bill("cooker") == {"wood":12,"stone":8}, "Destroyed cooker rebuys at its actual purchase bill")
	clock.end_attack(false,2400.0)
	var restored := Clock.new()
	check(restored.restore(clock.snapshot()) and restored.seconds_left == 2400.0, "Quiet gap restored without redrawing")
	check(restored.advance(2399.0,true,true,entrance).is_empty() and restored.advance(1.0,true,true,entrance) == "warning", "Quiet gap measured in simulation seconds")

func _initialize() -> void:
	check_raid_rules()
	var canonical: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/data/world1_l01_l10.json"))
	var total := 0
	var minutes := 0.0
	for i in Bills.size():
		var level := Registry.by_ordinal(i+1)
		check(level != null, "Missing level %d" % (i+1))
		if level == null: continue
		var planned: Dictionary = canonical.levels[i]
		var bill := [0,0,0,0,0]
		for item: Dictionary in planned.items:
			var id: String = item.id
			check(not id.contains("owl") and not id.contains("pet") and not id.contains("truck") and id != "snow_garage", "Optional or L27 purchase in bill: " + id)
			var runtime: Dictionary = level.offers().get(id, {})
			if i == 0 and id == "survivor_plot":
				runtime = {"wood":preload("res://field_progression.gd").SURVIVOR_BUNDLES}
			check(runtime.size() == item.bill.size() and item.bill.keys().all(func(k): return runtime.get(k) == item.bill[k]), "Payment differs from design: " + id)
			for k in Materials.size(): bill[k] += int(runtime.get(Materials[k],0))
			if item.has("visible_piece"): check(level.offer_definition(id).visible_piece == item.visible_piece, "Visible piece differs: " + id)
		check(bill == Bills[i], "Incorrect stored bundle bill for level %d" % (i+1))
		check(level.start_state() == planned.start_state and level.end_state() == planned.end_state, "Start/end state for level %d" % (i+1))
		check(level.order_sizes_frozen() == planned.order_sizes_frozen.map(func(n): return int(n)) and level.customer_demands() == planned.customer_demands, "Customer sequence for level %d" % (i+1))
		if i > 0:
			check(level.raid() == planned.raid and is_equal_approx(level.demand_arrival_s(), 70.0), "Raid or demand cadence for level %d" % (i+1))
		minutes += float(level.minutes().model)
		for n: int in bill: total += n
		print("W1 L%02d bill=%s demands=%s" % [i+1, bill, level.order_sizes_frozen()])
	check(total == 2516 and is_equal_approx(minutes,157.4), "Full World 1 bill and model time")
	for id: String in Registry.VEHICLE_BILLS:
		for ordinal in range(1,27): check(not Registry.offer_available(id,ordinal), "%s open at %d" % [id,ordinal])
		check(Registry.offer_available(id,27), id + " missing at 27")
	check(Registry.by_ordinal(11) == null, "L11 is pending")
	print("World 1 definitions: ", total, " bundles, ", minutes, " model minutes, ", failures, " failures")
	quit(int(failures != 0))
