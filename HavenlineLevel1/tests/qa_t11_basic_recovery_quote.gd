extends SceneTree

const Policy := preload("res://t11/recovery_quote.gd")
const COOKER := {"wood": 12, "stone": 8}
const TOWER_ONE := {"wood": 12, "stone": 10}
const TOWER_THREE := {"wood": 24, "stone": 18, "meat": 8}
var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)

func _initialize() -> void:
	var healthy := Policy.quote("cooker", 28, 28, COOKER, COOKER)
	check(healthy.action == "none" and healthy.bill.is_empty(), "healthy cannot repair")
	var minor := Policy.quote("tower", 31, 34, TOWER_THREE, TOWER_ONE)
	check(minor.action == "repair" and minor.bill == {"wood":1,"stone":1,"meat":1} and not minor.reset_to_level_one, "minor damage charges each current-price material and retains tier")
	check(Policy.quote("tower", 27, 30, TOWER_THREE, TOWER_ONE).bill == {"wood":1,"stone":1,"meat":1}, "exact ten percent is paid")
	check(Policy.quote("tower", 26, 30, TOWER_THREE, TOWER_ONE).bill == {"wood":2,"stone":1,"meat":1}, "just above ten percent is paid")
	var damaged := Policy.quote("tower", 20, 34, TOWER_THREE, TOWER_ONE)
	check(damaged.action == "repair" and damaged.bill == {"wood": 4, "stone": 3, "meat": 2} and not damaged.reset_to_level_one, "damaged tower uses current level price and retains tier")
	check(Policy.quote("tower", 1, 34, TOWER_THREE, TOWER_ONE).bill == {"wood": 9, "stone": 7, "meat": 3}, "HP one still repairs with rounded current level bill")
	var destroyed := Policy.quote("tower", 0, 34, TOWER_THREE, TOWER_ONE)
	check(destroyed.action == "rebuy" and destroyed.bill == TOWER_ONE and destroyed.reset_to_level_one, "zero HP is Level 1 repurchase, never upgrade-tier repair")
	destroyed.bill.wood = 999
	check(TOWER_ONE.wood == 12, "quote cannot modify caller's price")
	var cooker := Policy.quote("cooker", 0, 28, COOKER, COOKER)
	check(cooker.action == "rebuy" and cooker.bill == COOKER and not cooker.bill.has("metal"), "cooker retenders native Level 1 quote without metal")
	var saw := Policy.quote("saw", 0, 24, {"wood": 28}, {"wood": 14, "stone": 6})
	check(saw.action == "rebuy" and saw.bill == {"wood": 14, "stone": 6}, "destroyed saw uses its Level 1 offer")
	var drill := Policy.quote("drill", 0, 30, {"wood": 20}, {"wood": 10, "stone": 12})
	check(drill.action == "rebuy" and drill.bill == {"wood": 10, "stone": 12}, "destroyed drill uses its Level 1 offer")
	var gate := Policy.quote("gate-south", 0, 26, {}, {})
	check(gate.action == "repair" and gate.bill == {"wood": 7, "stone": 3} and not gate.reset_to_level_one, "gate stays repairable at zero")
	var fence := Policy.quote("fence-north", 0, 30, {}, {})
	check(fence.action == "repair" and fence.bill == {"wood": 8, "stone": 3} and not fence.reset_to_level_one, "fence stays repairable at zero")
	check(Policy.quote("fence-north", 29, 30, {}, {}).bill == {"wood": 1, "stone": 1}, "minor perimeter damage preserves existing quote")
	check(Policy.quote("furnace", 0, 36, {}, {"wood": 20}).action == "unavailable", "no furnace penalty selected")
	check(Policy.quote("truck", 0, 80, {}, {"wood": 24, "stone": 16}).action == "unavailable", "truck salvage not bypassed")
	check(Policy.quote("cooker", 0, 28, COOKER, {}).action == "unavailable", "missing rebuy price fails closed")
	check(Policy.quote("tower", 31, 34, {}, TOWER_ONE).action == "unavailable", "missing current price cannot grant free repair")
	check(Policy.quote("cooker", 10, 28, {"metal": 5}, COOKER).action == "unavailable", "unexpected quote resource rejected")
	check(Policy.quote("cooker", 10, 28, {"wood": 0}, COOKER).action == "unavailable", "zero price cannot produce a fake repair bill")
	check(Policy.quote("cooker", 29, 28, COOKER, COOKER).action == "unavailable", "invalid HP rejected")
	check(Policy.quote("cooker", -1, 28, COOKER, COOKER).action == "unavailable", "negative HP rejected")
	check(Policy.quote("gate-unknown", 0, 26, {}, {}).action == "unavailable", "unknown perimeter ID cannot get a quote")
	check(Policy.quote("furnace", 36, 36, {}, {}).action == "unavailable", "unsupported site is unavailable even at full HP")
	for hp in range(1, 28):
		var bill: Dictionary = Policy.quote("cooker", hp, 28, COOKER, COOKER).bill
		check(int(bill.get("wood", 0)) == (ceili(0.35 * 12 * (28 - hp) / 28.0)), "cooker wood HP %d" % hp)
		check(int(bill.get("stone", 0)) == (ceili(0.35 * 8 * (28 - hp) / 28.0)), "cooker stone HP %d" % hp)
	print("T11_RECOVERY_QUOTE %d/%d" % [checks - failed, checks])
	quit(0 if failed == 0 else 1)
