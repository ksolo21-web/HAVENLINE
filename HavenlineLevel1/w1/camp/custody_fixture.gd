extends RefCounted
## Inert World 1 stock projection. No runtime wiring, disk writes, wallet or receipt authority.
## One isolated source and receiver per ledger. Resource balances are derived from operations.

enum Stage { RESERVED, TRANSIT, INTAKE, CREDITED, CANCELLED }
const SNAPSHOT_VERSION := 1
const MAX_UNITS := 1_000_000_000
const MAX_OPERATIONS := 4096

var _initial: Dictionary = {}
var _operations: Dictionary = {}
var _capacity: int = 0
var _ready := false


static func _valid_id(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length() > 96:
		return false
	for code in value.to_ascii_buffer():
		if not (code >= 48 and code <= 57 or code >= 97 and code <= 122 or code == 95 or code == 45):
			return false
	return true


func configure(initial: Dictionary, capacity: int) -> bool:
	if _ready or capacity < 1 or capacity > MAX_UNITS or initial.is_empty():
		return false
	for resource_id: Variant in initial:
		var amount: Variant = initial[resource_id]
		if not _valid_id(resource_id) or not amount is int or amount < 0 or amount > MAX_UNITS:
			return false
	_initial = initial.duplicate()
	_capacity = capacity
	_ready = true
	return true


func reserve(operation_id: String, resource_id: String, units: int) -> bool:
	if not _ready or not _valid_id(operation_id) or not _initial.has(resource_id) or units <= 0:
		return false
	if _operations.has(operation_id):
		var previous: Dictionary = _operations[operation_id]
		return previous.resource_id == resource_id and previous.units == units and previous.stage != Stage.CANCELLED
	if _operations.size() >= MAX_OPERATIONS or units > _source_for(resource_id, _operations):
		return false
	_operations[operation_id] = {"resource_id": resource_id, "units": units, "stage": Stage.RESERVED}
	return true


func dispatch(operation_id: String) -> bool:
	return _move(operation_id, Stage.RESERVED, Stage.TRANSIT)


func arrive(operation_id: String) -> bool:
	return _move(operation_id, Stage.TRANSIT, Stage.INTAKE)


func credit(operation_id: String) -> bool:
	return _move(operation_id, Stage.INTAKE, Stage.CREDITED)


func cancel(operation_id: String) -> bool:
	if not _operations.has(operation_id):
		return false
	var op: Dictionary = _operations[operation_id]
	if op.stage == Stage.CREDITED:
		return false
	op.stage = Stage.CANCELLED
	return true


func _move(operation_id: String, expected: int, target: int) -> bool:
	if not _operations.has(operation_id):
		return false
	var op: Dictionary = _operations[operation_id]
	if op.stage == target:
		return true
	if op.stage != expected:
		return false
	if target == Stage.INTAKE and op.units > _capacity - _intake_used(_operations):
		return false
	op.stage = target
	return true


func _source_for(resource_id: String, operations: Dictionary) -> int:
	var on_hand: int = _initial[resource_id]
	for op: Dictionary in operations.values():
		if op.resource_id == resource_id and op.stage != Stage.CANCELLED:
			on_hand -= op.units
	return on_hand


static func _intake_used(operations: Dictionary) -> int:
	var used := 0
	for op: Dictionary in operations.values():
		if op.stage == Stage.INTAKE:
			used += op.units
	return used


func balances(resource_id: String) -> Dictionary:
	if not _initial.has(resource_id):
		return {}
	var result := {"source": _source_for(resource_id, _operations), "reserved": 0, "transit": 0,
		"intake": 0, "credited": 0}
	for op: Dictionary in _operations.values():
		if op.resource_id != resource_id:
			continue
		match op.stage:
			Stage.RESERVED: result.reserved += op.units
			Stage.TRANSIT: result.transit += op.units
			Stage.INTAKE: result.intake += op.units
			Stage.CREDITED: result.credited += op.units
	return result


func stage(operation_id: String) -> int:
	var op: Dictionary = _operations.get(operation_id, {})
	return op.get("stage", -1)


func snapshot() -> Dictionary:
	if not _ready:
		return {}
	return {"version": SNAPSHOT_VERSION, "initial": _initial.duplicate(), "capacity": _capacity,
		"operations": _operations.duplicate(true)}


func restore(checkpoint: Dictionary) -> bool:
	# The fixture caller supplies configured stock and capacity. This checks shape and
	# conservation, not authenticity. Only the accepted-save owner may publish a save.
	if not _ready or not _operations.is_empty() or checkpoint.size() != 4 or not checkpoint.get("version") is int 			or checkpoint.version != SNAPSHOT_VERSION or not checkpoint.get("initial") is Dictionary 			or checkpoint.initial.size() != _initial.size() or not checkpoint.get("capacity") is int 			or checkpoint.capacity != _capacity or not checkpoint.get("operations") is Dictionary:
		return false
	for resource_id: String in _initial:
		var amount: Variant = checkpoint.initial.get(resource_id)
		if not amount is int or amount != _initial[resource_id]:
			return false
	var candidate: Dictionary = checkpoint.operations
	if candidate.size() > MAX_OPERATIONS:
		return false
	for operation_id: Variant in candidate:
		var op: Variant = candidate[operation_id]
		if not _valid_id(operation_id) or not op is Dictionary or op.size() != 3 				or not op.get("resource_id") is String or not _initial.has(op.resource_id) 				or not op.get("units") is int or op.units <= 0 or op.units > _initial[op.resource_id] 				or not op.get("stage") is int or op.stage < Stage.RESERVED or op.stage > Stage.CANCELLED:
			return false
	for resource_id: String in _initial:
		if _source_for(resource_id, candidate) < 0:
			return false
	if _intake_used(candidate) > _capacity:
		return false
	_operations = candidate.duplicate(true)
	return true
