extends RefCounted
## Decision-only prototype. The caller owns dispatch prevention and should
## use monotonic elapsed time; this does not alter cargo or saved progress.
var _held: Dictionary = {}
var _deadline := -1.
var _last := -1.
var _active := false

func begin(lanes: Array[String], now: float, duration: float) -> bool:
	if _active or lanes.is_empty() or not is_finite(now) or not is_finite(duration) or duration <= 0. or now < 0. or not is_finite(now+duration):
		return false
	for lane in lanes:
		if lane.is_empty() or lane in _held:
			_held.clear()
			return false
		_held[lane] = true
	_deadline = now+duration
	_last = now
	_active = true
	return true

func permits_dispatch(lane: String) -> bool:
	return not _active or lane not in _held

func evaluate(now: float, loads: Dictionary, still_same_preview: bool) -> String:
	if not _active: return "inactive"
	if not still_same_preview or not is_finite(now) or now < _last:
		cancel()
		return "canceled"
	_last = now
	var empty := true
	for lane in _held:
		var value: Variant = loads.get(lane)
		if not (value is int or value is float) or value not in [0,1]:
			cancel()
			return "canceled"
		if value == 1: empty = false
	if now >= _deadline:
		cancel()
		return "timed_out"
	# Keep dispatch held even after ready until the move is durably resolved.
	return "ready" if empty else "draining"

func cancel() -> void:
	_active = false
	_held.clear()
