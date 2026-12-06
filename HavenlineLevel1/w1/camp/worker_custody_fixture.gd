extends RefCounted
## Offline worker-local custody only. Roster and initial balances come from the
## fixture caller. Each receiver here is private, not the shared counter.

const Custody := preload("custody_fixture.gd")
const VERSION := 1
var _opening := {}
var _workers := {}


func configure(mock_roster: Dictionary) -> bool:
	if not OS.is_debug_build() or not _workers.is_empty() or mock_roster.is_empty():
		return false
	var next := {}
	for scope: Variant in mock_roster:
		var stock: Variant = mock_roster[scope]
		if not scope is String or scope.is_empty() or not stock is Dictionary:
			return false
		var ledger := Custody.new()
		if not ledger.configure(stock, Custody.MAX_UNITS):
			return false
		next[scope] = {"ledger": ledger, "paused": false}
	_opening = mock_roster.duplicate(true)
	_workers = next
	return true


func set_paused(scope: String, paused: bool) -> bool:
	if not _workers.has(scope):
		return false
	_workers[scope].paused = paused
	return true


func reserve(scope: String, operation: String, kind: String, units: int) -> bool:
	return _available(scope) and _workers[scope].ledger.reserve(operation, kind, units)


func move(scope: String, operation: String, step: String) -> bool:
	if not _available(scope):
		return false
	var ledger: RefCounted = _workers[scope].ledger
	match step:
		"dispatch": return ledger.dispatch(operation)
		"arrive": return ledger.arrive(operation)
		"credit": return ledger.credit(operation)
		"cancel": return ledger.cancel(operation)
	return false


func balances(scope: String, kind: String) -> Dictionary:
	return _workers[scope].ledger.balances(kind) if _workers.has(scope) else {}


func _available(scope: String) -> bool:
	return _workers.has(scope) and not _workers[scope].paused


func snapshot() -> Dictionary:
	var slots := {}
	for scope: String in _workers:
		var slot: Dictionary = _workers[scope]
		slots[scope] = {"scope": scope, "paused": slot.paused, "custody": slot.ledger.snapshot()}
	return {"version": VERSION, "slots": slots}


func restore(raw: Dictionary) -> bool:
	if _workers.is_empty() or raw.size() != 2 or not raw.get("version") is int or raw.version != VERSION:
		return false
	if not raw.get("slots") is Dictionary or raw.slots.size() != _opening.size():
		return false
	var next := {}
	for scope: String in _opening:
		# Restore into an empty configured fixture only; never replace in-flight stock.
		if not _workers[scope].ledger.snapshot().operations.is_empty() or _workers[scope].paused:
			return false
		var item: Variant = raw.slots.get(scope)
		if not item is Dictionary or item.size() != 3 or item.get("scope") != scope:
			return false
		if not item.get("paused") is bool or not item.get("custody") is Dictionary:
			return false
		var ledger := Custody.new()
		if not ledger.configure(_opening[scope], Custody.MAX_UNITS) or not ledger.restore(item.custody):
			return false
		next[scope] = {"ledger": ledger, "paused": item.paused}
	_workers = next
	return true
