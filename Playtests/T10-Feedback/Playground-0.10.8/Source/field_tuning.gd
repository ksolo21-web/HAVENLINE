extends RefCounted
## 0.10.8 playground balance and feel values, in one place.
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
## Bump when a playground save from an older build must not be loaded.
const PLAYGROUND_SAVE_SCHEMA := 1088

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
