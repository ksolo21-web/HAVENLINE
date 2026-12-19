extends SceneTree
const Registry = preload("res://levels/level_registry.gd")
const Inventory = preload("res://field_inventory.gd")
const Settlement = preload("res://field_settlement.gd")
const Clock = preload("res://field_raid_director.gd")
const Materials := ["wood", "stone", "meat", "planks", "blocks"]
const Bills := [
	[85,60,12,0,0], [93,77,22,0,0], [95,73,30,0,0], [94,84,34,2,2], [111,83,34,6,4],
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

func check_recruit_receipts() -> void:
	const ID := Registry.LevelDef.RECRUIT_ID
	const LEVELS := [6, 14, 22, 30, 38]
	var definitions: Array[Registry.LevelDef] = []
	# The later recruits are authored in World 1's L11–50 plan. Only L6 is playable here.
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/data/w1_l06.json"))
	var recruit: Dictionary = Registry.by_ordinal(6).offer_definition(ID)
	for ordinal: int in LEVELS:
		var data := source.duplicate(true)
		data.local_level = ordinal
		data.campaign_ordinal = ordinal
		var offer := recruit.duplicate(true)
		offer.unlock_level = ordinal
		data.offers = [offer]
		definitions.append(Registry.LevelDef.new(data))
	var index := Registry.build_offer_index(definitions)
	var keys: Array = []
	for ordinal: int in LEVELS:
		var key := "world_01/%d/%s" % [ordinal, ID]
		check(index.offers.get(key) == {"wood": 8} and index.unlocks.get(key) == ordinal, "Separate recruit bill at L%d" % ordinal)
		keys.append(key)
	check(index.offers.size() == keys.size() and not index.offers.has(ID), "Recruit receipts are never shared across levels")
	var book := Inventory.new()
	if not book.configure(index.offers):
		check(false, "Configure independent recruit bills")
		return
	var first: String = keys[0]
	for unit in 8:
		check(book.collect("recruit-tender-%d" % unit, "wood"), "Collect unique recruit tender")
	check(book.payment(first, "wood", false, 3), "Partial payment on first recruit")
	var resumed := Inventory.new()
	if not resumed.configure(index.offers) or not resumed.restore(book.snapshot()):
		check(false, "Restore partial scoped recruit receipt")
		return
	check(resumed.remaining(first) == {"wood": 5}, "Reopened bill remembers exactly three wood")
	check(resumed.payment(first, "wood", false, 5) and resumed.complete(first), "Complete only the first recruit")
	for key: String in keys.slice(1):
		check(resumed.remaining(key) == {"wood": 8} and not resumed.complete(key), "Other recruit remains unpaid: " + key)

func check_level_one_exit() -> void:
	var level: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/data/w1_l01.json"))
	var required := {"rescued":true,"worker_deliveries":1,"processed_wood":1,"served":1}
	var state := required.keys().map(func(key): return key if required[key] is bool else key + ">0")
	check(level.exit_requires == {"paid":Settlement.L1_EXIT,"state":state}, "L1 JSON exactly matches the playable exit")
	check(Settlement.l1_exit(required,Settlement.L1_EXIT), "L1 can finish without drill, tower, owl or stone output")
	for key: String in required:
		var pending := required.duplicate()
		pending[key] = false if required[key] is bool else 0
		check(not Settlement.l1_exit(pending,Settlement.L1_EXIT), "L1 exit requires " + key)
	for id: String in Settlement.L1_EXIT:
		var incomplete := Settlement.L1_EXIT.filter(func(paid): return paid != id)
		check(not Settlement.l1_exit(required,incomplete), "L1 exit requires paid " + id)

func _initialize() -> void:
	check_level_one_exit()
	check_raid_rules()
	check_recruit_receipts()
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
		if i == 0:
			var pads: Array = level.exit_conditions().paid
			var pad := [0, 0, 0]
			for id in pads:
				var offer: Dictionary = level.offers()[id]
				pad[0] += int(offer.get("wood", 0))
				pad[1] += int(offer.get("stone", 0))
				pad[2] += int(offer.get("meat", 0))
			var yields := preload("res://field_harvest_yields.gd")
			var progress := preload("res://field_progression.gd")
			var strengths := [
				progress.axe_strike_strength(1), progress.axe_strike_strength(3),
				progress.axe_strike_strength(5), progress.axe_strike_strength(7),
				progress.axe_strike_strength(9),
			]
			check(pads.size() == 9 and pad == [77, 60, 12], "Nine L1 exit pads sum wood 77, stone 60, meat 12")
			check(pad[0] + progress.SURVIVOR_BUNDLES == bill[0], "Survivor wood brings the exit pads to the L1 wood bill")
			check(29 * int(yields.DEPOSITS.wood) >= bill[0] and 10 * int(yields.DEPOSITS.stone) >= bill[1] and 6 * int(yields.WOLF) >= bill[2], "29 trees, 10 rocks, and 6 wolves cover the L1 bill")
			check(level.offers().orbit_upgrade == {"stone": 6, "meat": 4} and progress.units(6) == 60 and progress.units(4) == 40, "Extra axes stay 60 stone and 40 meat")
			check(strengths == [1, 1, 2, 2, 3], "Axe strike strength stays 1, 1, 2, 2, 3")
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
	for ordinal in range(11,51):
		check(Registry.by_ordinal(ordinal).ordinal() == ordinal,"L%d is playable" % ordinal)
	check(Registry.by_ordinal(51) == null, "World 1 ends at L50")
	print("World 1 definitions: ", total, " bundles, ", minutes, " model minutes, ", failures, " failures")
	quit(int(failures != 0))
