extends SceneTree
## Synthetic counter intake, not the live counter's visible-slot capacity.
const Custody = preload("res://w1/camp/custody_fixture.gd")
const INITIAL := {"jerky": 32, "meals": 23}
const BATCHES := [["worker-a-order-1", "jerky", 32], ["worker-b-order-1", "meals", 23]]
const INTAKE := 52
var failures := 0
var assertions := 0

func _initialize() -> void:
	for first in range(2):
		try_order(first)
	print("SHARED FOOD INTAKE: %d assertions, %d failed (offline fixture)" % [assertions, failures])
	quit(1 if failures else 0)

func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error(label)

func new_fixture() -> RefCounted:
	var model := Custody.new()
	check(model.configure(INITIAL, INTAKE), "fixture setup")
	return model

func try_order(first: int) -> void:
	var model := new_fixture()
	var a: Array = BATCHES[first]
	var b: Array = BATCHES[1 - first]
	for batch: Array in BATCHES:
		check(model.reserve(batch[0], batch[1], batch[2]) and model.dispatch(batch[0]), "reserve and dispatch")
	check(not model.reserve(a[0], b[1], b[2]), "same operation cannot change worker batch")
	check(model.arrive(a[0]) and not model.arrive(b[0]), "shared space must backpressure the second batch")
	check(model.balances(a[1]).intake == a[2] and model.balances(b[1]).transit == b[2], "no loss at backpressure")
	var raw: Dictionary = bytes_to_var(var_to_bytes(model.snapshot()))
	var cold := new_fixture()
	var bad := raw.duplicate(true)
	bad.operations[b[0]].stage = bad.operations[a[0]].stage
	check(not cold.restore(bad) and cold.balances(b[1]).source == b[2], "overcapacity restore denied atomically")
	check(cold.restore(raw) and not cold.arrive(b[0]), "cold resume preserves blocked batch")
	check(cold.credit(a[0]) and cold.credit(a[0]) and cold.arrive(b[0]) and cold.credit(b[0]), "credit frees capacity once")
	check(cold.balances(a[1]).credited + cold.balances(b[1]).credited == 55, "complete mixed load equals 55")
	check(not cold.cancel(a[0]) and not cold.cancel(b[0]), "credited intake cannot be refunded")
	var again := new_fixture()
	check(again.restore(bytes_to_var(var_to_bytes(cold.snapshot()))), "credited payload survives restart")
	for batch: Array in BATCHES:
		var totals: Dictionary = again.balances(batch[1])
		check(again.credit(batch[0]) and totals.credited == batch[2] and totals.source == 0 			and again.balances(batch[1]) == totals, "replay does not manufacture or lose units")
