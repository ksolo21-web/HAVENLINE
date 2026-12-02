extends RefCounted
const Kinds = preload("res://field_resource_kinds.gd")

## 0.10.8 playground balance and feel values, in one place (folded into
## field_progression.gd so prepare_runtime.py can rebuild the shipped pack).
## Source: Compass, Docs/Design/0107-playground-fix-spec.md (finalised with
## Kaleb's 30 Nov 2026 08:50 ET decisions). Change values here only.

# --- Axe ladder (Kaleb: 1-3-5-7-9, orbit_upgrade_10 removed) -------------
const AXE_LADDER_START := 1
const AXE_LADDER_STEP := 2
const AXE_LADDER_MAX := 9
## Bundles (x10 units). 1->3, 3->5, 5->7, 7->9.
const AXE_LADDER_COSTS := {
	"orbit_upgrade": {"stone": 6, "meat": 4},
	"orbit_upgrade_5": {"stone": 12, "meat": 4},
	"orbit_upgrade_7": {"stone": 12, "meat": 6},
	"orbit_upgrade_9": {"stone": 18, "meat": 8},
}

# --- Playground save (Kaleb: stale saves are reset, not migrated) --------
## Playground profiles below v17 are renamed to
## PLAYGROUND_RESET_BACKUP and the game starts fresh (field_save.load_into).
const PLAYGROUND_RESET_BACKUP := "field-inventory-v1.pre-v17.json"
const PLAYGROUND_RESET_NOTICE := "Playground reset for this test build."
const PLAYGROUND_RESET_NOTICE_SECONDS := 8.0

# --- Truck ----------------------------------------------------------------
## Strikes per blade contact on a tree or rock: 3 = one contact fells/breaks.
const TRUCK_RESOURCE_STRENGTH := 3
## Blade cutting line covers the full chassis (= field_snow_truck HALF_WIDTH).
const TRUCK_BLADE_HALF_SPAN := 1.18
## Blade vs enemies: wolf (3 HP) 1 hit, boss (8 HP) 2 hits.
const TRUCK_BLADE_DAMAGE := 6
const TRUCK_BLADE_BOSS_HIT_INTERVAL := 0.9
const TRUCK_BLADE_HIT_INTERVAL := 0.28
## Character hits (player, companion) for the "truck clearly stronger" check.
const CHARACTER_HIT_DAMAGE := 1
## Compass name for the same rule: BLADE_DAMAGE must stay above it.
const MAX_CHARACTER_HIT := CHARACTER_HIT_DAMAGE

# --- Guard tower (Kaleb: 3 damage every 1.65 s) ---------------------------
const TOWER_BOLT_DAMAGE := 3
const TOWER_RELOAD_SECONDS := 1.65

# --- Deposits and plots (spec section e) ----------------------------------
## Capsule-edge reach from the union of the painted floor and Brackets rects.
const PAYMENT_REACH := 0.72
## Stick magnitude under this does not count as moving for interactions.
const INTERACTION_STICK_DEAD_ZONE := 0.15
const STOP_SPEED := 0.20
## Garage footprint grown by this before the vehicle plot search.
const VEHICLE_PLOT_GARAGE_MARGIN := 0.9
## Fallback vehicle plot in the garage frame: the court in front of the door.
const VEHICLE_PLOT_FALLBACK_LOCAL := Vector3(0, 0, -3.68)

# --- Fence and conveyor (brief item 3) ------------------------------------
const BELT_FENCE_CLEARANCE := 0.9

# --- Survivor first job (spec U2) ------------------------------------------
const SURVIVOR_FIRST_JOB_ORDER := ["repair", "assist", "feed", "collect", "serve", "wood"]
const SURVIVOR_FIRST_JOB_TREE_RADIUS := 6.0
const SURVIVOR_FIRST_JOB_TIE_METRES := 0.5
const SURVIVOR_ASSIST_FOLLOW_DISTANCE := 2.0
const SURVIVOR_RETARGET_SECONDS := 0.5
## Window after recruit/replacement in which a waiting_* phase is replaced by
## a first-job retarget in the same frame (spec U2 acceptance d: 120 s).
const SURVIVOR_FIRST_JOB_GUARD_SECONDS := 120.0


const HEARTH := "center_hearth"
const FIRST := "expansion_1"
const SECOND := "expansion_2"
const TOWER := "watchtower"
const AXES := "orbit_upgrade"
const ADDITIONAL_AXES := ["orbit_upgrade_5", "orbit_upgrade_7", "orbit_upgrade_9"]
const MACHINES := {"wood":"saw_bench", "stone":"quarry_drill", "meat":"camp_cooker"}
const FOOD_LINE := "meal_conveyor"
const SUPPLY_LINE := "supply_conveyors"
const LINES := [FOOD_LINE,SUPPLY_LINE]
const WORLD_ONE_MAX_LEVEL := 10
const TRUCK_UNLOCK_LEVEL := 10
const GARAGE := "snow_garage"
const TRUCK := "snow_truck"
const STORAGE := ["storage_wood", "storage_stone", "storage_meat"]
const PREREQUISITES := {
	"orbit_upgrade_5":["orbit_upgrade"], "orbit_upgrade_7":["orbit_upgrade_5"],
	"orbit_upgrade_9":["orbit_upgrade_7"],
	"center_hearth": [], "expansion_1": ["center_hearth"],
	"storage_wood": ["expansion_1"], "storage_stone": ["expansion_1"], "storage_meat": ["expansion_1"],
	"expansion_2": STORAGE, "watchtower": ["expansion_2"], "orbit_upgrade": ["expansion_2"],
	"camp_cooker": ["expansion_2"], "saw_bench": ["camp_cooker"], "quarry_drill": ["saw_bench"],
	"meal_conveyor": ["camp_cooker"], "supply_conveyors": ["camp_cooker","storage_meat"],
	"snow_garage": ["expansion_2","storage_meat"], "snow_truck": ["snow_garage"]
}
const TITLES := {
	"orbit_upgrade_5":"Equip 2 axes (5 total)", "orbit_upgrade_7":"Equip 2 axes (7 total)",
	"orbit_upgrade_9":"Equip 2 axes (9 total)",
	"center_hearth":"Build hearth", "expansion_1":"Expand camp", "expansion_2":"Expand east",
	"storage_wood":"Build storehouse", "storage_stone":"Reinforce storehouse", "storage_meat":"Advance storehouse",
	"watchtower":"Build watchtower", "orbit_upgrade":"Equip extra axes",
	"camp_cooker":"Build cooker", "saw_bench":"Build saw bench", "quarry_drill":"Build quarry drill",
	"meal_conveyor":"Automate meal service", "supply_conveyors":"Connect storehouse supply",
	"snow_garage":"Build snow garage", "snow_truck":"Buy snow truck"
}
const POSITIONS := {
	"orbit_upgrade_5":Vector2(7.6,2.9), "orbit_upgrade_7":Vector2(7.6,2.9),
	"orbit_upgrade_9":Vector2(7.6,2.9),
	"expansion_1":Vector2(2.6,-1.5), "expansion_2":Vector2(2.6,-1.5),
	"watchtower":Vector2(8.1,-2.4), "orbit_upgrade":Vector2(7.6,2.9),
	"camp_cooker":Vector2(.55,-5.22), "saw_bench":Vector2(-8.55,-5.05), "quarry_drill":Vector2(-7.15,.70),
	"meal_conveyor":Vector2(3.65,-5.30), "supply_conveyors":Vector2(.25,-3.85),
	"snow_garage":Vector2(4.2,4.0), "snow_truck":Vector2(3.0,2.8)}

# Receipts, carry meshes and machine inputs are physical bundles. Each bundle
# contains ten raw units. The source sets how many bundles it awards.
const UNITS_PER_BUNDLE := 10
const SURVIVOR := "survivor_plot"
const SURVIVOR_BUNDLES := 8
const OLD_SURVIVOR_BUNDLES := 2
const OFFERS := {
	"orbit_upgrade_5":AXE_LADDER_COSTS.orbit_upgrade_5, "orbit_upgrade_7":AXE_LADDER_COSTS.orbit_upgrade_7,
	"orbit_upgrade_9":AXE_LADDER_COSTS.orbit_upgrade_9,
	"center_hearth":{"wood":20}, "expansion_1":{"wood":12,"stone":6},
	"storage_wood":{"wood":10}, "storage_stone":{"wood":8,"stone":6}, "storage_meat":{"wood":7,"meat":5},
	"expansion_2":{"wood":15,"stone":10},
	"camp_cooker":{"wood":12,"stone":8}, "saw_bench":{"wood":14,"stone":6}, "quarry_drill":{"wood":10,"stone":12},
	"watchtower":{"wood":12,"stone":10}, "orbit_upgrade":AXE_LADDER_COSTS.orbit_upgrade,
	"meal_conveyor":{"wood":10,"stone":6}, "supply_conveyors":{"wood":16,"stone":12},
	"snow_garage":{"wood":18,"stone":12},
	"snow_truck":{"wood":24,"stone":16}
}

static func units(bundles: int) -> int:
	return bundles * UNITS_PER_BUNDLE

static func offers(_opening_cost: Dictionary = {}) -> Dictionary:
	return OFFERS.duplicate(true)

# Recipes printed in v1–v5. A previously offered price becomes a contract on
# its first committed payment. Unfunded offers use the current recipes.
static func old_offers() -> Dictionary:
	return {HEARTH:{"wood":3}, FIRST:{"wood":3,"stone":1},
		"storage_wood":{"wood":2}, "storage_stone":{"wood":2,"stone":1}, "storage_meat":{"wood":2,"meat":1},
		SECOND:{"wood":3,"stone":2}, TOWER:{"wood":3,"stone":2}, AXES:{"stone":2,"meat":1}}

static func stage(ledger) -> int:
	if ledger.complete(SECOND): return 3
	if ledger.complete(FIRST): return 2
	return 1 if ledger.complete(HEARTH) else 0

static func price_text(remaining: Dictionary) -> String:
	var words := PackedStringArray()
	for kind in Kinds.PRICE_KINDS:
		var quantity := int(remaining.get(kind,0))
		if quantity<=0:continue
		var displayed:int = quantity if Kinds.form(kind) == "piece" else units(quantity)
		words.append("%d %s" % [displayed, Kinds.attr(kind, "price_word")])
	return " · ".join(words)


static func house_tier(ledger) -> int:
	for i in range(STORAGE.size()-1,-1,-1):
		if ledger.complete(STORAGE[i]): return i+1
	return 0

static func next_storage(ledger) -> String:
	if not ledger.complete(FIRST): return ""
	for id: String in STORAGE:
		if not ledger.complete(id): return id
	return ""


static func next_build(ledger) -> String:
	var first := ""
	for id: String in OFFERS:
		if id in LINES or id in ADDITIONAL_AXES or not ledger.offer_open(id): continue
		if first.is_empty(): first = id
		for paid in ledger.paid[id].values():
			if paid > 0: return id
	return first
