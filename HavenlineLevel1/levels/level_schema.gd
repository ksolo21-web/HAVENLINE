extends RefCounted
## The runtime format. The proposed multi-level planning document uses a separate schema.
const ID := "havenline.level.v2"
const WORLD := "world_01"
# WORLD_PROGRESSION_CONTRACT: ten worlds of fifty levels.
const LEVELS_PER_WORLD := 50
const CAMPAIGN_LEVELS := 500
const Kinds = preload("res://field_resource_kinds.gd")
const VehiclePolicy = preload("res://levels/vehicle_policy.gd")

static func _whole(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and floor(value) == value)

static func _ordinal(value: Variant, maximum: int) -> bool:
	return _whole(value) and value >= 1 and value <= maximum

static func _strings(value: Variant) -> bool:
	return value is Array and value.all(func(item): return item is String and not item.is_empty())

static func _bill(value: Variant, path: String, errors: PackedStringArray, future_materials: Dictionary = {}) -> void:
	if not value is Dictionary or value.is_empty():
		errors.append(path + ": nonempty bill required")
		return
	for kind in value:
		if (not Kinds.DEFS.has(kind) or kind == "rubber") and not future_materials.has(kind):
			errors.append("%s.%s: unknown resource kind" % [path, kind])
		elif not _whole(value[kind]) or value[kind] <= 0:
			errors.append("%s.%s: positive integer required" % [path, kind])

static func validate(data: Variant, earlier_offers: Dictionary = {}) -> PackedStringArray:
	var errors := PackedStringArray()
	if not data is Dictionary:
		return PackedStringArray(["level: object required"])
	if data.get("schema") != ID: errors.append("schema: unsupported level schema")
	if data.get("world_id") != WORLD: errors.append("world_id: expected world_01")
	for key in ["local_level", "campaign_ordinal"]:
		if not _ordinal(data.get(key), LEVELS_PER_WORLD): errors.append(key + ": expected World 1 ordinal 1 through 50")
	if data.get("local_level") != data.get("campaign_ordinal"): errors.append("campaign_ordinal: must match local_level in world_01")
	for key in ["start_state", "end_state", "raid", "minutes", "exit_requires", "pad_anchors"]:
		if not data.get(key) is Dictionary: errors.append(key + ": object required")
	if data.get("minutes") is Dictionary:
		for key in ["model","p50","p90","max_allowed"]:
			var minutes: Variant = data.minutes.get(key)
			if not (minutes is float or minutes is int) or not is_finite(minutes) or minutes <= 0:
				errors.append("minutes." + key + ": positive number required")
	if data.get("raid") is Dictionary:
		for key in ["raiders_incl_alphas","alphas","gate_hp"]:
			var amount: Variant = data.raid.get(key)
			if not _whole(amount) or amount < 0: errors.append("raid." + key + ": nonnegative integer required")
	if data.get("exit_requires") is Dictionary:
		for key in ["paid","state"]:
			if not _strings(data.exit_requires.get(key)): errors.append("exit_requires." + key + ": string array required")
	if not _whole(data.get("customer_demands")) or data.customer_demands < 0:
		errors.append("customer_demands: nonnegative integer required")
	elif not data.get("order_sizes_frozen") is Array or data.order_sizes_frozen.size() != data.customer_demands or not data.order_sizes_frozen.all(func(n): return _whole(n) and n > 0):
		errors.append("order_sizes_frozen: one positive integer per demand required")
	if not data.get("offers") is Array:
		errors.append("offers: array required")
		return errors
	var graph := {}
	for index in data.offers.size():
		var row: Variant = data.offers[index]
		var path := "offers[%d]" % index
		if not row is Dictionary or not row.get("id") is String or row.id.is_empty():
			errors.append(path + ".id: nonempty string required")
			continue
		path += "." + row.id
		if graph.has(row.id): errors.append(path + ": duplicate id")
		if not row.get("title") is String or row.title.is_empty(): errors.append(path + ".title: nonempty string required")
		# Later vehicle policy may name materials absent from the live World 1 inventory.
		var future_materials: Dictionary = VehiclePolicy.BILLS.get(row.id, {}) if row.get("unlock_level") == VehiclePolicy.UNLOCK_LEVEL else {}
		_bill(row.get("bill"), path + ".bill", errors, future_materials)
		if not _ordinal(row.get("unlock_level"), CAMPAIGN_LEVELS): errors.append(path + ".unlock_level: expected 1 through 500")
		if not _strings(row.get("prerequisites")):
			errors.append(path + ".prerequisites: string array required")
			graph[row.id] = []
		else:
			graph[row.id] = row.prerequisites
	for id in graph:
		for predecessor in graph[id]:
			if not graph.has(predecessor) and not earlier_offers.has(predecessor): errors.append("%s.prerequisites: unknown %s" % [id,predecessor])
	var done := {}
	for id in graph:
		if _cycle(id,graph,{},done):
			errors.append("%s.prerequisites: cycle" % id)
			break
	if data.get("pad_anchors") is Dictionary:
		for id in data.pad_anchors:
			var pair: Variant = data.pad_anchors[id]
			if not graph.has(id) or not pair is Array or pair.size() != 2 or not pair.all(func(n): return (n is int or n is float) and is_finite(n)):
				errors.append("pad_anchors.%s: expected offer and numeric [x,z]" % id)
	if data.get("campaign_ordinal") == 1:
		_validate_legacy(data.get("legacy_progression"), graph, errors)
	return errors

static func _cycle(id: String, graph: Dictionary, visiting: Dictionary, done: Dictionary) -> bool:
	if visiting.has(id): return true
	if done.has(id) or not graph.has(id): return false
	visiting[id] = true
	for predecessor in graph[id]:
		if _cycle(predecessor,graph,visiting,done): return true
	visiting.erase(id)
	done[id] = true
	return false

static func _validate_legacy(value: Variant, graph: Dictionary, errors: PackedStringArray) -> void:
	if not value is Dictionary:
		errors.append("legacy_progression: L1 compatibility fields required")
		return
	for key in ["prerequisite_order","title_order","storage","lines","axe_ladder"]:
		var ids: Variant = value.get(key)
		if not _strings(ids):
			errors.append("legacy_progression." + key + ": string array required")
			continue
		var seen := {}
		for id in ids:
			if not graph.has(id) or seen.has(id): errors.append("%s: unknown or duplicate %s" % [key,id])
			seen[id] = true
		if key in ["prerequisite_order","title_order"] and seen.size() != graph.size():
			errors.append(key + ": must cover every offer")
	if not value.get("machines") is Dictionary or not value.machines.keys().all(func(kind): return Kinds.DEFS.has(kind)) or not value.machines.values().all(func(id): return graph.has(id)):
		errors.append("legacy_progression.machines: expected offer mapping")
	if not value.get("old_offers") is Dictionary:
		errors.append("legacy_progression.old_offers: object required")
	else:
		for id in value.old_offers:
			if not graph.has(id): errors.append("old_offers: unknown " + id)
			_bill(value.old_offers[id], "old_offers." + id, errors)
