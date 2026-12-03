extends RefCounted
## Single source of truth for resource kinds (M1 step 1, save format still v17).
##
## DEFS holds every attribute of every kind. GDScript cannot call functions in a
## `const` initializer and the old lists are consumed as consts (Settlement.EMPTY,
## Inventory.KINDS, ...), so the lists derived from DEFS are written out below as
## literals and validate() proves that each one equals what DEFS computes. Edit
## DEFS first, then paste `derived_source()` over the DERIVED block.
## Schema and how-to: Docs/Engineering/resource-registry.md
##
## This script is a leaf: it must not preload anything.

const CATEGORIES := ["raw", "mineral", "fuel", "product", "currency"]
## bundle: shown as bundles x Progress.UNITS_PER_BUNDLE. piece: whole pieces.
## unit: whole drums/litres (crude_oil, fuel).
const FORMS := ["bundle", "piece", "unit"]
## epoch is the save-format history of an inventory slot: 0 original three,
## 1 minerals, 2 fuel, 3 crude oil, 4 planned (no slot yet).
const MAX_STOCKED_EPOCH := 3
const STATUSES := ["live", "planned"]
## Derived dictionaries whose literal key order is historical and never iterated
## for meaning; validate() compares them as sets of pairs only.
const ORDER_FREE := ["BAYS", "LABELS", "TRANSIT", "CLOCK"]

## Defaults for every field a kind does not set.
const DEFAULTS := {
	"order": -1, "label": "", "category": "raw", "form": "bundle", "status": "live",
	"epoch": 0, "in_inventory": false, "carryable": false, "truck_cargo": false,
	"truck_load_order": -1, "bay": null, "bay_label": null, "pack_bay_x": null,
	"lane": "", "extra_lanes": [], "planned_lane": "", "inputs": {},
	"cycle_seconds": 0.0, "hand_product": false, "rack_space": 0,
	"price_order": 0, "price_word": "",
}

const DEFS := {
	"wood": {"order": 0, "label": "Wood", "category": "raw", "form": "bundle", "epoch": 0, "in_inventory": true,
		"carryable": true, "truck_cargo": true, "truck_load_order": 0,
		"bay": Vector3(-1.15, .763, .25), "bay_label": Vector3(-1.10, 1.52, .66),
		"lane": "wood", "cycle_seconds": 1.45, "price_order": 1, "price_word": "wood"},
	"stone": {"order": 1, "label": "Stone", "category": "raw", "form": "bundle", "epoch": 0, "in_inventory": true,
		"carryable": true, "truck_cargo": true, "truck_load_order": 1,
		"bay": Vector3(-1.15, .763, -.56), "bay_label": Vector3(-1.09, 1.52, -.36),
		"lane": "stone", "cycle_seconds": 1.45, "price_order": 2, "price_word": "stone"},
	"meat": {"order": 2, "label": "Meat", "category": "raw", "form": "bundle", "epoch": 0, "in_inventory": true,
		"carryable": true, "truck_cargo": true, "truck_load_order": 7,
		"bay": Vector3(0, .772, -.92), "bay_label": Vector3(0, 1.60, -.73),
		"lane": "meat", "cycle_seconds": 1.65, "price_order": 3, "price_word": "meat"},
	"coal": {"order": 3, "label": "Coal", "category": "mineral", "form": "bundle", "epoch": 1, "in_inventory": true,
		"carryable": true, "truck_cargo": true, "truck_load_order": 5,
		"bay": Vector3(1.15, .763, .25), "bay_label": Vector3(.89, 1.52, .68),
		"price_order": 4, "price_word": "coal"},
	"slate": {"order": 4, "label": "Slate", "category": "mineral", "form": "bundle", "epoch": 1, "in_inventory": true,
		"carryable": true, "truck_cargo": true, "truck_load_order": 6,
		"bay": Vector3(-.68, .772, -.92), "bay_label": Vector3(-.68, 1.60, -.73),
		"price_order": 5, "price_word": "slate"},
	"metal": {"order": 5, "label": "Metal ore", "category": "mineral", "form": "bundle", "epoch": 1, "in_inventory": true,
		"carryable": true, "truck_cargo": true, "truck_load_order": 2,
		"bay": Vector3(.68, .772, -.92), "bay_label": Vector3(.68, 1.60, -.73),
		"price_order": 6, "price_word": "metal"},
	"fuel": {"order": 6, "label": "Fuel", "category": "fuel", "form": "unit", "epoch": 2, "in_inventory": true,
		"carryable": true, "truck_cargo": true, "truck_load_order": 11,
		"bay": Vector3(1.15, .266, .25), "bay_label": Vector3(1.09, .71, .73),
		"inputs": {"crude_oil": 1}, "price_order": 9, "price_word": "fuel"},
	"crude_oil": {"order": 7, "label": "Crude oil", "category": "fuel", "form": "unit", "epoch": 3, "in_inventory": true,
		"carryable": true, "truck_cargo": true, "truck_load_order": 10,
		"bay": Vector3(-1.15, .266, .43), "bay_label": Vector3(-1.10, .70, .82)},
	"planks": {"order": 8, "label": "Planks", "category": "product", "form": "piece", "epoch": 0,
		"carryable": true, "truck_cargo": true, "truck_load_order": 3,
		"pack_bay_x": -.738, "lane": "planks", "inputs": {"wood": 1}, "hand_product": true,
		"rack_space": 48, "price_order": 7, "price_word": "planks"},
	"blocks": {"order": 9, "label": "Blocks", "category": "product", "form": "piece", "epoch": 0,
		"carryable": true, "truck_cargo": true, "truck_load_order": 4,
		"pack_bay_x": -.246, "lane": "blocks", "inputs": {"stone": 1}, "hand_product": true,
		"rack_space": 48, "price_order": 8, "price_word": "blocks"},
	"meal": {"order": 10, "label": "Meal", "category": "product", "form": "piece", "epoch": 0,
		"carryable": true, "truck_cargo": true, "truck_load_order": 8,
		"pack_bay_x": .246, "lane": "meal", "extra_lanes": ["stored_meal", "meal_to_store"],
		"inputs": {"meat": 1}, "rack_space": 6},
	"money": {"order": 11, "label": "Money", "category": "currency", "form": "piece", "epoch": 0,
		"truck_cargo": true, "truck_load_order": 9, "pack_bay_x": .738},
	## Planned, inert (Compass T85 rev 4 @75c1089e): no producer, no inventory slot,
	## no lane, no bay. Ids are final so ports and recipes can already name them.
	"steel": {"order": 12, "label": "Steel", "category": "product", "form": "bundle", "status": "planned", "epoch": 4,
		"planned_lane": "steel", "inputs": {"metal": 2, "coal": 1}},
	"frame": {"order": 13, "label": "Reinforced frame", "category": "product", "form": "piece", "status": "planned", "epoch": 4,
		"planned_lane": "frame", "inputs": {"steel": 1, "planks": 2, "blocks": 1}},
	# The vehicle ledger recognizes this tender. Its drop and carry art are
	# supplied with the later material rollout.
	"rubber": {"order": 14, "label": "Rubber", "category": "raw", "form": "piece",
		"price_order": 10, "price_word": "rubber"},
}

# ---- DERIVED (paste `derived_source()` here; validate() proves equality) ----
const ORIGINAL_KINDS := ["wood", "stone", "meat"]
const MINERALS := ["coal", "slate", "metal"]
const PRE_SALVAGE_KINDS := ["wood", "stone", "meat", "coal", "slate", "metal"]
const PRE_OIL_KINDS := ["wood", "stone", "meat", "coal", "slate", "metal", "fuel"]
const KINDS := ["wood", "stone", "meat", "coal", "slate", "metal", "fuel", "crude_oil"]
const EMPTY := {"wood": 0, "stone": 0, "meat": 0, "coal": 0, "slate": 0, "metal": 0, "fuel": 0, "crude_oil": 0}
const WORKER_LOAD := {"wood": 0, "stone": 0, "meat": 0, "coal": 0, "slate": 0, "metal": 0, "fuel": 0, "crude_oil": 0}
const TITLES := {"wood": "Wood", "stone": "Stone", "meat": "Meat", "coal": "Coal", "slate": "Slate", "metal": "Metal ore", "fuel": "Fuel", "crude_oil": "Crude oil"}
const STATION_KINDS := ["wood", "stone", "meat"]
const HOPPERS_EMPTY := {"wood": 0, "stone": 0, "meat": 0}
const WORK_SECONDS_EMPTY := {"wood": 0.0, "stone": 0.0, "meat": 0.0}
const CYCLE_SECONDS := {"wood": 1.45, "stone": 1.45, "meat": 1.65}
const HAND_PRODUCTS := {"planks": 0, "blocks": 0}
const CARGO_KINDS := ["wood", "stone", "meat", "coal", "slate", "metal", "fuel", "crude_oil", "planks", "blocks", "meal", "money"]
const TRUCK_LOAD_KINDS := ["wood", "stone", "metal", "planks", "blocks", "coal", "slate", "meat", "meal", "money", "crude_oil", "fuel"]
const PRODUCT := {"wood": "planks", "stone": "blocks", "meat": "meal"}
const INPUT_FOR := {"planks": "wood", "blocks": "stone"}
const LANES := ["wood", "stone", "meat", "planks", "blocks", "meal", "stored_meal", "meal_to_store"]
const TRANSIT := {"wood": 0, "stone": 0, "meat": 0, "meal": 0, "planks": 0, "blocks": 0, "stored_meal": 0, "meal_to_store": 0}
const CLOCK := {"wood": 0., "stone": 0., "meat": 0., "meal": 0., "planks": 0., "blocks": 0., "stored_meal": 0., "meal_to_store": 0.}
const STORE := {"planks": 0, "blocks": 0, "meal": 0}
const SPACE := {"planks": 48, "blocks": 48, "meal": 6}
const BAYS := {"wood": Vector3(-1.15, .763, .25), "stone": Vector3(-1.15, .763, -.56), "meat": Vector3(0, .772, -.92),
	"crude_oil": Vector3(-1.15, .266, .43), "fuel": Vector3(1.15, .266, .25), "coal": Vector3(1.15, .763, .25), "slate": Vector3(-.68, .772, -.92), "metal": Vector3(.68, .772, -.92)}
const LABELS := {"wood": Vector3(-1.10, 1.52, .66), "stone": Vector3(-1.09, 1.52, -.36), "meat": Vector3(0, 1.60, -.73),
	"crude_oil": Vector3(-1.10, .70, .82), "fuel": Vector3(1.09, .71, .73), "coal": Vector3(.89, 1.52, .68), "slate": Vector3(-.68, 1.60, -.73), "metal": Vector3(.68, 1.60, -.73)}
const PACK_BAYS := {"planks": -.738, "blocks": -.246, "meal": .246, "money": .738}
const PRICE_KINDS := ["wood", "stone", "meat", "coal", "slate", "metal", "planks", "blocks", "fuel", "rubber"]
# ---- END DERIVED ----

static func ids() -> Array:
	var list: Array = DEFS.keys()
	list.sort_custom(func(a, b): return int(DEFS[a].order) < int(DEFS[b].order))
	return list

static func has_kind(id: String) -> bool:
	return DEFS.has(id)

## One attribute of one kind, with the default filled in.
static func attr(id: String, field: String) -> Variant:
	var def: Dictionary = DEFS.get(id, {})
	return def[field] if def.has(field) else DEFAULTS.get(field)

static func label(id: String) -> String:
	return str(attr(id, "label"))

static func form(id: String) -> String:
	return str(attr(id, "form"))

## True for crude_oil and fuel, whose counts are shown as-is, not x10 bundles.
static func is_fluid(id: String) -> bool:
	return DEFS.has(id) and DEFS[id].get("form", "") == "unit"

## 1:1 conversions only. Planned multi-input kinds return "".
static func processed_from(id: String) -> String:
	var inputs: Dictionary = attr(id, "inputs")
	if inputs.size() != 1: return ""
	var source: String = inputs.keys()[0]
	return source if int(inputs[source]) == 1 else ""

static func _where(field: String, wanted: Variant = true) -> Array:
	var out: Array = []
	for id in ids():
		if attr(id, field) == wanted: out.append(id)
	return out

static func _zeros(list: Array, zero: Variant) -> Dictionary:
	var out := {}
	for id in list: out[id] = zero
	return out

## The derived block exactly as DEFS computes it, in the same shape as the consts.
static func computed() -> Dictionary:
	var stocked: Array = _where("in_inventory")
	var out := {}
	out.ORIGINAL_KINDS = stocked.filter(func(id): return int(attr(id, "epoch")) == 0)
	out.MINERALS = stocked.filter(func(id): return attr(id, "category") == "mineral")
	out.PRE_SALVAGE_KINDS = stocked.filter(func(id): return int(attr(id, "epoch")) <= 1)
	out.PRE_OIL_KINDS = stocked.filter(func(id): return int(attr(id, "epoch")) <= 2)
	out.KINDS = stocked
	out.EMPTY = _zeros(stocked, 0)
	out.WORKER_LOAD = _zeros(stocked, 0)
	var titles := {}
	for id in stocked: titles[id] = label(id)
	out.TITLES = titles
	var station: Array = ids().filter(func(id): return float(attr(id, "cycle_seconds")) > 0.0)
	out.STATION_KINDS = station
	out.HOPPERS_EMPTY = _zeros(station, 0)
	out.WORK_SECONDS_EMPTY = _zeros(station, 0.0)
	var cycles := {}
	for id in station: cycles[id] = float(attr(id, "cycle_seconds"))
	out.CYCLE_SECONDS = cycles
	var hand: Array = _where("hand_product")
	out.HAND_PRODUCTS = _zeros(hand, 0)
	out.CARGO_KINDS = _where("truck_cargo")
	var load: Array = _where("truck_cargo")
	load.sort_custom(func(a, b): return int(attr(a, "truck_load_order")) < int(attr(b, "truck_load_order")))
	out.TRUCK_LOAD_KINDS = load
	var product := {}
	for id in ids():
		var source := processed_from(id)
		if source != "" and source in station: product[source] = id
	out.PRODUCT = product
	var input_for := {}
	for id in hand: input_for[id] = processed_from(id)
	out.INPUT_FOR = input_for
	var lanes: Array = []
	for id in ids():
		if str(attr(id, "lane")) == "": continue
		lanes.append(attr(id, "lane"))
		lanes.append_array(attr(id, "extra_lanes"))
	out.LANES = lanes
	out.TRANSIT = _zeros(lanes, 0)
	out.CLOCK = _zeros(lanes, 0.0)
	var store := {}
	var space := {}
	for id in ids():
		if int(attr(id, "rack_space")) > 0:
			store[id] = 0
			space[id] = int(attr(id, "rack_space"))
	out.STORE = store
	out.SPACE = space
	var bays := {}
	var labels := {}
	for id in ids():
		if attr(id, "bay") != null: bays[id] = attr(id, "bay")
		if attr(id, "bay_label") != null: labels[id] = attr(id, "bay_label")
	out.BAYS = bays
	out.LABELS = labels
	var pack := {}
	for id in ids():
		if attr(id, "pack_bay_x") != null: pack[id] = float(attr(id, "pack_bay_x"))
	out.PACK_BAYS = pack
	var priced: Array = ids().filter(func(id): return int(attr(id, "price_order")) > 0)
	priced.sort_custom(func(a, b): return int(attr(a, "price_order")) < int(attr(b, "price_order")))
	out.PRICE_KINDS = priced
	return out

## The literal derived block, ready to paste. Not used at runtime.
static func derived_source() -> String:
	var lines := PackedStringArray(["# ---- DERIVED (paste `derived_source()` here; validate() proves equality) ----"])
	var data := computed()
	for key in data:
		lines.append("const %s := %s" % [key, var_to_str(data[key]).replace("\n", " ")])
	lines.append("# ---- END DERIVED ----")
	return "\n".join(lines)

## Returns a list of problems; empty means the registry is consistent.
static func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var seen_order := {}
	var seen_lane := {}
	for id in DEFS:
		var def: Dictionary = DEFS[id]
		if not id is String or id.is_empty() or id != id.to_lower() or " " in id:
			errors.append("bad id %s" % str(id))
		for field in def:
			if not DEFAULTS.has(field): errors.append("%s: unknown field %s" % [id, field])
		var order := int(attr(id, "order"))
		if order < 0 or seen_order.has(order): errors.append("%s: order %d missing or duplicate" % [id, order])
		seen_order[order] = id
		if label(id).is_empty(): errors.append("%s: empty label" % id)
		if attr(id, "category") not in CATEGORIES: errors.append("%s: bad category" % id)
		if form(id) not in FORMS: errors.append("%s: bad form" % id)
		if attr(id, "status") not in STATUSES: errors.append("%s: bad status" % id)
		if bool(attr(id, "in_inventory")) and int(attr(id, "epoch")) > MAX_STOCKED_EPOCH: errors.append("%s: stocked kind has epoch > %d" % [id, MAX_STOCKED_EPOCH])
		if attr(id, "status") == "planned":
			for field in ["in_inventory", "carryable", "truck_cargo", "hand_product"]:
				if attr(id, field): errors.append("%s: planned kind must be inert (%s)" % [id, field])
			if str(attr(id, "lane")) != "" or attr(id, "bay") != null: errors.append("%s: planned kind has a lane or bay" % id)
		var inputs: Dictionary = attr(id, "inputs")
		for source in inputs:
			if not DEFS.has(source) or int(inputs[source]) < 1: errors.append("%s: bad input %s" % [id, str(source)])
		for lane in [attr(id, "lane")] + attr(id, "extra_lanes"):
			if lane == "": continue
			if seen_lane.has(lane): errors.append("%s: lane %s already owned by %s" % [id, lane, seen_lane[lane]])
			seen_lane[lane] = id
		if attr(id, "bay_label") != null and attr(id, "bay") == null: errors.append("%s: bay_label without bay" % id)
		if int(attr(id, "price_order")) > 0 and str(attr(id, "price_word")).is_empty(): errors.append("%s: price_order without price_word" % id)
	var expected := computed()
	var literal := {
		"ORIGINAL_KINDS": ORIGINAL_KINDS, "MINERALS": MINERALS, "PRE_SALVAGE_KINDS": PRE_SALVAGE_KINDS,
		"PRE_OIL_KINDS": PRE_OIL_KINDS, "KINDS": KINDS, "EMPTY": EMPTY, "WORKER_LOAD": WORKER_LOAD,
		"TITLES": TITLES, "STATION_KINDS": STATION_KINDS, "HOPPERS_EMPTY": HOPPERS_EMPTY,
		"WORK_SECONDS_EMPTY": WORK_SECONDS_EMPTY, "CYCLE_SECONDS": CYCLE_SECONDS, "HAND_PRODUCTS": HAND_PRODUCTS,
		"CARGO_KINDS": CARGO_KINDS, "TRUCK_LOAD_KINDS": TRUCK_LOAD_KINDS, "PRODUCT": PRODUCT, "INPUT_FOR": INPUT_FOR,
		"LANES": LANES, "TRANSIT": TRANSIT, "CLOCK": CLOCK, "STORE": STORE, "SPACE": SPACE, "BAYS": BAYS,
		"LABELS": LABELS, "PACK_BAYS": PACK_BAYS, "PRICE_KINDS": PRICE_KINDS,
	}
	for key in expected:
		if not literal.has(key):
			errors.append("derived const %s is not listed in validate()" % key)
		elif literal[key] != expected[key]:
			errors.append("derived const %s differs from DEFS" % key)
		elif literal[key] is Dictionary and literal[key].keys() != expected[key].keys() and key not in ORDER_FREE:
			errors.append("derived const %s has a different key order" % key)
	for key in literal:
		if not expected.has(key): errors.append("derived const %s has no computation" % key)
	return errors
