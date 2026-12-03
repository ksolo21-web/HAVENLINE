extends RefCounted

# A wire number must be exactly representable in JSON's binary64 representation.
const MAX_EXACT := 9007199254740991

static func version_of(value: Variant) -> int:
	if not (value is int or value is float):
		return -1
	if not is_finite(float(value)) or value < 1 or value > MAX_EXACT or value != floor(value):
		return -1
	return int(value)

static func finite_tree(value: Variant, depth := 0) -> bool:
	if depth > 128: return false
	if value is int or value is float:
		return is_finite(float(value)) and absf(float(value)) <= MAX_EXACT
	if value is Dictionary:
		for key in value:
			if not (key is String or key is StringName) or not finite_tree(value[key], depth + 1): return false
	elif value is Array:
		for item in value:
			if not finite_tree(item, depth + 1): return false
	return true

# Check fixed fields before passing Variant values to typed domain helpers.
# Empty collections in the template have dynamic keys, validated by their owners.
static func matches_shape(value: Variant, template: Variant) -> bool:
	if template is Dictionary:
		if not value is Dictionary or not value.has_all(template.keys()): return false
		for key in template:
			if not matches_shape(value[key], template[key]): return false
		return true
	if template is int or template is float:
		return value is int or value is float
	return typeof(value) == typeof(template)

static func _promote_campaign(state: Dictionary) -> Dictionary:
	state.version = 18
	return state

static func _check_campaign(state: Dictionary) -> Array:
	var settlement: Variant = state.get("settlement")
	if not settlement is Dictionary or version_of(settlement.get("level")) not in [1, 2]:
		return ["v17 campaign levels are 1 and 2"]
	return []

static func steps() -> Array:
	return [{"from":17, "to":18, "name":"World 1 campaign levels", "apply":_promote_campaign, "validate":_check_campaign}]

# Each validator checks its input schema. Inventory.restore checks complete
# conservation and target-domain validity before a result can reach the player.
static func migrate(payload: Dictionary, target: int, registry: Array) -> Dictionary:
	var current := version_of(payload.get("version"))
	if current < 1 or current > target: return {}
	var previous := -1
	for step in registry:
		if not step is Dictionary or not step.has_all(["from","to","name","apply","validate"]): return {}
		if version_of(step.from) < 1 or version_of(step.to) != int(step.from) + 1: return {}
		if previous != -1 and previous != step.from: return {}
		if not step.name is String or step.name.is_empty(): return {}
		if not step.apply is Callable or not step.validate is Callable or not step.apply.is_valid() or not step.validate.is_valid(): return {}
		previous = int(step.to)
	var state := payload.duplicate(true)
	for step in registry:
		if current == target: break
		if step.from != current: continue
		var problems: Variant = step.validate.call(state)
		if not problems is Array or not problems.is_empty(): return {}
		var next: Variant = step.apply.call(state)
		if not next is Dictionary or version_of(next.get("version")) != step.to: return {}
		state = next
		current = int(step.to)
	return state if current == target else {}
