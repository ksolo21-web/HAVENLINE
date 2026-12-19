extends RefCounted
const Kinds = preload("res://field_resource_kinds.gd")

const Levels = preload("res://levels/level_registry.gd")
static var _l1 := Levels.by_ordinal(1)

## 0.10.8 playground balance and feel values, in one place (folded into
## field_progression.gd so prepare_runtime.py can rebuild the shipped pack).
## Source: Compass, Docs/Design/0107-playground-fix-spec.md (finalised with
## Kaleb's 30 Nov 2026 08:50 ET decisions). Change values here only.

# --- Axe ladder (Kaleb: 1-3-5-7-9, orbit_upgrade_10 removed) -------------
const AXE_LADDER_START := 1
const AXE_LADDER_STEP := 2
const AXE_LADDER_MAX := 9
## Bundles (x10 units). 1->3, 3->5, 5->7, 7->9.
static var AXE_LADDER_COSTS: Dictionary = _l1.axe_ladder_costs()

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
## Damage from an unupgraded character hit.
const CHARACTER_HIT_DAMAGE := 1
## Keep truck blade damage above every axe rung.
const MAX_CHARACTER_HIT := 5

static func axe_hit_damage(axe_count: int) -> int:
	var rung := floori(float(clampi(axe_count, AXE_LADDER_START, AXE_LADDER_MAX) - AXE_LADDER_START) / AXE_LADDER_STEP)
	return mini(CHARACTER_HIT_DAMAGE + rung, MAX_CHARACTER_HIT)

static func axe_strike_strength(axe_count: int) -> int:
	return ceili(axe_hit_damage(axe_count) / 2.0)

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
## Full receipts issued before the 2026-12-11 Level 1 demand shift.
## A save that paid one of these exactly still owns that plot.
const PREVIOUS_L1_BILLS := {
	"expansion_1": {"wood": 12, "stone": 6},
	"storage_stone": {"wood": 8, "stone": 6},
	"storage_meat": {"wood": 7, "meat": 5},
	"expansion_2": {"wood": 15, "stone": 10},
}
static var MACHINES: Dictionary = _l1.legacy_progression().machines
const FOOD_LINE := "meal_conveyor"
const SUPPLY_LINE := "supply_conveyors"
static var LINES: Array = _l1.legacy_progression().lines
const WORLD_ONE_PLAYABLE_LEVELS := Levels.LAST_LEVEL
const WORLD_ONE_MAX_LEVEL := WORLD_ONE_PLAYABLE_LEVELS
const GARAGE := "snow_garage"
const TRUCK := "snow_truck"
static var STORAGE: Array = _l1.legacy_progression().storage
static var PREREQUISITES: Dictionary = _l1.prerequisites()
static var TITLES: Dictionary = _l1.titles()
static var POSITIONS: Dictionary = _l1.pad_anchors()

# Receipts, carry meshes and machine inputs are physical bundles. Each bundle
# contains ten raw units. The source sets how many bundles it awards.
const UNITS_PER_BUNDLE := 10
const SURVIVOR := "survivor_plot"
const SURVIVOR_BUNDLES := 8
const OLD_SURVIVOR_BUNDLES := 2
static var OFFERS: Dictionary = historical_ledger_offers()

static func historical_ledger_offers() -> Dictionary:
	# Archived preview decoders and fixture helpers use the bills they issued.
	# The live field configures its ledger through Levels.campaign_offers().
	var bills := _l1.offers().duplicate()
	bills.merge(Levels.VehiclePolicy.HISTORICAL_BILLS, true)
	bills.make_read_only()
	return bills

static func units(bundles: int) -> int:
	return bundles * UNITS_PER_BUNDLE

static func offers(_opening_cost: Dictionary = {}) -> Dictionary:
	return OFFERS.duplicate(true)

# Recipes printed in v1–v5. A previously offered price becomes a contract on
# its first committed payment. Unfunded offers use the current recipes.
static func old_offers() -> Dictionary:
	return _l1.legacy_progression().old_offers.duplicate(true)

static func stage(ledger) -> int:
	if ledger.complete(SECOND): return 3
	if ledger.complete(FIRST): return 2
	return 1 if ledger.complete(HEARTH) else 0

static func offer_title(id: String) -> String:
	return TITLES.get(id, Levels.offer_definition(id).get("title", "Camp works"))

static func price_units(kind: String, quantity: int) -> int:
	return quantity if Kinds.form(kind) in ["piece", "unit"] else units(quantity)

static func price_text(remaining: Dictionary) -> String:
	var words := PackedStringArray()
	for kind in Kinds.PRICE_KINDS:
		var quantity := int(remaining.get(kind,0))
		if quantity<=0:continue
		var displayed := price_units(kind, quantity)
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
