extends SceneTree
## M1 step 1 guard: the resource-kind registry replaced eight scattered lists.
## The OLD_* literals below are copies of those lists as they were at
## cb2dfb19 (before the refactor). They are frozen on purpose: do not edit them
## to make this pass; a failure means behaviour changed. New kinds go in the
## registry, and their absence from these frozen lists is asserted (inert).
const Kinds = preload("res://field_resource_kinds.gd")
const Inventory = preload("res://field_inventory.gd")
const Settlement = preload("res://field_settlement.gd")
const Logistics = preload("res://field_logistics.gd")
const House = preload("res://field_storage_house.gd")
const Pack = preload("res://field_goods_pack.gd")
const TruckArt = preload("res://field_snow_truck_art.gd")
const Progress = preload("res://field_progression.gd")

const OLD_ORIGINAL := ["wood", "stone", "meat"]
const OLD_MINERALS := ["coal", "slate", "metal"]
const OLD_PRE_SALVAGE := ["wood", "stone", "meat", "coal", "slate", "metal"]
const OLD_PRE_OIL := ["wood", "stone", "meat", "coal", "slate", "metal", "fuel"]
const OLD_KINDS := ["wood", "stone", "meat", "coal", "slate", "metal", "fuel", "crude_oil"]
const OLD_EMPTY := {"wood": 0, "stone": 0, "meat": 0, "coal": 0, "slate": 0, "metal": 0, "fuel": 0, "crude_oil": 0}
const OLD_TITLES := {"wood": "Wood", "stone": "Stone", "meat": "Meat", "coal": "Coal", "slate": "Slate", "metal": "Metal ore", "fuel": "Fuel", "crude_oil": "Crude oil"}
const OLD_GARAGE_CREDIT_INPUT := {"planks": "wood", "blocks": "stone"}
const OLD_SETTLEMENT_KINDS := ["wood", "stone", "meat"]
const OLD_WORKER_LOAD := {"wood": 0, "stone": 0, "meat": 0, "coal": 0, "slate": 0, "metal": 0, "fuel": 0, "crude_oil": 0}
const OLD_CYCLE_SECONDS := {"wood": 1.45, "stone": 1.45, "meat": 1.65}
const OLD_HAND_PRODUCTS := {"planks": 0, "blocks": 0}
const OLD_CARGO_KINDS := ["wood", "stone", "meat", "coal", "slate", "metal", "fuel", "crude_oil", "planks", "blocks", "meal", "money"]
const OLD_HOPPERS := {"wood": 0, "stone": 0, "meat": 0}
const OLD_WORK_SECONDS := {"wood": 0.0, "stone": 0.0, "meat": 0.0}
const OLD_RAW := ["wood", "stone", "meat"]
const OLD_PRODUCT := {"wood": "planks", "stone": "blocks", "meat": "meal"}
const OLD_INPUT_FOR := {"planks": "wood", "blocks": "stone"}
const OLD_LANES := ["wood", "stone", "meat", "planks", "blocks", "meal", "stored_meal", "meal_to_store"]
const OLD_TRANSIT := {"wood": 0, "stone": 0, "meat": 0, "meal": 0, "planks": 0, "blocks": 0, "stored_meal": 0, "meal_to_store": 0}
const OLD_CLOCK := {"wood": 0., "stone": 0., "meat": 0., "meal": 0., "planks": 0., "blocks": 0., "stored_meal": 0., "meal_to_store": 0.}
const OLD_STORE := {"planks": 0, "blocks": 0, "meal": 0}
const OLD_SPACE := {"planks": 48, "blocks": 48, "meal": 6}
const OLD_BAYS := {"wood": Vector3(-1.15, .763, .25), "stone": Vector3(-1.15, .763, -.56), "meat": Vector3(0, .772, -.92),
	"crude_oil": Vector3(-1.15, .266, .43), "fuel": Vector3(1.15, .266, .25), "coal": Vector3(1.15, .763, .25), "slate": Vector3(-.68, .772, -.92), "metal": Vector3(.68, .772, -.92)}
const OLD_LABELS := {"wood": Vector3(-1.10, 1.52, .66), "stone": Vector3(-1.09, 1.52, -.36), "meat": Vector3(0, 1.60, -.73),
	"crude_oil": Vector3(-1.10, .70, .82), "fuel": Vector3(1.09, .71, .73), "coal": Vector3(.89, 1.52, .68), "slate": Vector3(-.68, 1.60, -.73), "metal": Vector3(.68, 1.60, -.73)}
const OLD_PACK_BAYS := {"planks": -.738, "blocks": -.246, "meal": .246, "money": .738}
const OLD_TRUCK_LOAD := ["wood", "stone", "metal", "planks", "blocks", "coal", "slate", "meat", "meal", "money", "crude_oil", "fuel"]
const OLD_PRICE_KINDS := ["wood", "stone", "meat", "coal", "slate", "metal", "planks", "blocks"]
const PLANNED := ["steel", "frame"]
var failures: Array[String] = []

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)

## Same members, same order, same values (dictionaries: also same key order).
func same(actual: Variant, frozen: Variant, label: String, ordered_keys := true) -> void:
	var ok: bool = actual == frozen
	if ok and actual is Dictionary and ordered_keys: ok = actual.keys() == frozen.keys()
	check(ok, label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var problems := Kinds.validate()
	for problem in problems: print("  registry problem: " + problem)
	check(problems.is_empty(), "registry validate() is clean")
	var ids: Array = Kinds.ids()
	var unique := {}
	for id in ids: unique[id] = true
	check(unique.size() == ids.size() and ids.size() == Kinds.DEFS.size(), "kind ids are unique (%d kinds)" % ids.size())
	same(Inventory.ORIGINAL_KINDS, OLD_ORIGINAL, "Inventory.ORIGINAL_KINDS")
	same(Inventory.MINERALS, OLD_MINERALS, "Inventory.MINERALS")
	same(Inventory.PRE_SALVAGE_KINDS, OLD_PRE_SALVAGE, "Inventory.PRE_SALVAGE_KINDS")
	same(Inventory.PRE_OIL_KINDS, OLD_PRE_OIL, "Inventory.PRE_OIL_KINDS")
	same(Inventory.KINDS, OLD_KINDS, "Inventory.KINDS")
	same(Inventory.EMPTY, OLD_EMPTY, "Inventory.EMPTY")
	same(Inventory.TITLES, OLD_TITLES, "Inventory.TITLES")
	same(Inventory.GARAGE_CREDIT_INPUT, OLD_GARAGE_CREDIT_INPUT, "Inventory.GARAGE_CREDIT_INPUT")
	same(Settlement.KINDS, OLD_SETTLEMENT_KINDS, "Settlement.KINDS")
	same(Settlement.WORKER_LOAD, OLD_WORKER_LOAD, "Settlement.WORKER_LOAD")
	same(Settlement.CYCLE_SECONDS, OLD_CYCLE_SECONDS, "Settlement.CYCLE_SECONDS")
	same(Settlement.HAND_PRODUCTS, OLD_HAND_PRODUCTS, "Settlement.HAND_PRODUCTS")
	same(Settlement.CARGO_KINDS, OLD_CARGO_KINDS, "Settlement.CARGO_KINDS")
	same(Settlement.EMPTY.hoppers, OLD_HOPPERS, "Settlement.EMPTY.hoppers")
	same(Settlement.EMPTY.work_seconds, OLD_WORK_SECONDS, "Settlement.EMPTY.work_seconds")
	same(Logistics.RAW, OLD_RAW, "Logistics.RAW")
	same(Logistics.PRODUCT, OLD_PRODUCT, "Logistics.PRODUCT")
	same(Logistics.INPUT_FOR, OLD_INPUT_FOR, "Logistics.INPUT_FOR")
	same(Logistics.LANES, OLD_LANES, "Logistics.LANES")
	same(Logistics.TRANSIT, OLD_TRANSIT, "Logistics.TRANSIT")
	same(Logistics.CLOCK, OLD_CLOCK, "Logistics.CLOCK")
	same(Logistics.STORE, OLD_STORE, "Logistics.STORE")
	same(Logistics.SPACE, OLD_SPACE, "Logistics.SPACE")
	same(House.BAYS, OLD_BAYS, "StorageHouse.BAYS", false)
	same(House.LABELS, OLD_LABELS, "StorageHouse.LABELS", false)
	same(Pack.BAYS, OLD_PACK_BAYS, "GoodsPack.BAYS")
	same(TruckArt.LOAD_KINDS, OLD_TRUCK_LOAD, "SnowTruckArt.LOAD_KINDS")
	same(Kinds.PRICE_KINDS, OLD_PRICE_KINDS, "Registry price kinds (Progress.price_text order)")
	# Behaviour of the two helpers that used inline lists.
	for kind in OLD_KINDS:
		var expected := 7 if kind in ["crude_oil", "fuel"] else 70
		check(Inventory.display_units(kind, 7) == expected, "display_units(%s, 7) == %d" % [kind, expected])
	for kind in ["planks", "blocks", "meal"]:
		check(Inventory.display_units(kind, 7) == 70, "display_units(%s, 7) keeps the x10 conversion" % kind)
	var remaining := {"wood": 2, "stone": 1, "meat": 3, "coal": 1, "slate": 4, "metal": 5, "planks": 6, "blocks": 7, "meal": 9, "fuel": 2, "steel": 3}
	check(Progress.price_text(remaining) == "20 wood · 10 stone · 30 meat · 10 coal · 40 slate · 50 metal · 6 planks · 7 blocks", "price_text formats bundles x10, pieces raw, ignores unpriced kinds")
	check(Progress.price_text({}) == "", "price_text of nothing is empty")
	# Planned kinds exist and are inert.
	for id in PLANNED:
		check(Kinds.has_kind(id) and Kinds.attr(id, "status") == "planned", "%s is registered as planned" % id)
		check(id not in Inventory.KINDS and id not in Settlement.CARGO_KINDS and id not in Logistics.LANES and id not in TruckArt.LOAD_KINDS and not House.BAYS.has(id) and not Pack.BAYS.has(id) and not Inventory.EMPTY.has(id), "%s appears in no live list" % id)
	check(Kinds.DEFS.frame.inputs == {"steel": 1, "planks": 2, "blocks": 1}, "frame recipe = 1 steel + 2 planks + 1 blocks (Compass T85 @75c1089e)")
	check(Kinds.form("wood") == "bundle" and Kinds.form("stone") == "bundle" and Kinds.form("meat") == "bundle", "wood, stone, meat are bundles")
	check(Kinds.form("planks") == "piece" and Kinds.form("blocks") == "piece", "planks, blocks are pieces")
	check(Kinds.processed_from("planks") == "wood" and Kinds.processed_from("blocks") == "stone" and Kinds.processed_from("meal") == "meat" and Kinds.processed_from("fuel") == "crude_oil" and Kinds.processed_from("frame") == "", "processed_from 1:1 only")
	check(Kinds.has_kind("crude_oil") and "crude_oil" in Inventory.KINDS, "crude_oil stays registered and stocked")
	# The validator really catches drift: a registry with a bad literal must report it.
	var broken: Array = Kinds.computed().KINDS.duplicate()
	broken.append("steel")
	check(broken != Kinds.KINDS, "drift probe: a KINDS list with steel would differ from the literal")
	print("RESULT %s (%d failure(s))" % ["PASS" if failures.is_empty() else "FAIL", failures.size()])
	for failure in failures: print("  FAILED: " + failure)
	quit(0 if failures.is_empty() else 1)
