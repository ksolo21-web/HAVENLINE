extends SceneTree

const Raid = preload("res://field_raid_director.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1

func _initialize() -> void:
	var raid = Raid.new()
	raid.advance(Raid.FIRST_WARNING_AFTER, true, true, func() -> String: return "gate-south")
	raid.advance(Raid.WARNING_SECONDS, true, true, func() -> String: return "gate-south")
	raid.begin_attack()
	for id in ["gate-south", "fence-north", "cooker", "saw", "drill", "tower", "furnace"]:
		var maximum: int = Raid.MAX_HP[id]
		check(raid.repair_bill(id).is_empty(), id + " no healthy charge")
		raid.damage(id, 1)
		var light: Dictionary = raid.repair_bill(id)
		raid.damage(id, maximum)
		var zero: Dictionary = raid.repair_bill(id)
		check(raid.is_down(id) and not light.is_empty() and not zero.is_empty() and light != zero, id + " distinct damaged/down quotes")
		print(JSON.stringify({"target": id, "damaged": light, "down": zero}))
		raid.finish_repair(id)
		check(raid.hp(id) == maximum and raid.repair_bill(id).is_empty(), id + " native zero-HP path restores full condition")
	var restored = Raid.new()
	check(restored.restore(raid.snapshot()) and restored.snapshot() == raid.snapshot(), "native repair and spend component round-trips")
	check(not Raid.MAX_HP.has("storehouse") and not Raid.MAX_HP.has("shelter"), "neither stockhouse nor shelter registered in this raid component")
	quit(1 if failures else 0)
