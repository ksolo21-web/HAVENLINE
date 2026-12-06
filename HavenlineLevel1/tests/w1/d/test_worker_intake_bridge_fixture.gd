extends SceneTree
## Disposable projection: candidate copies commit together or neither changes.
## The shared ledger's source is admission budget, not an extra stock balance.
const Worker = preload("res://w1/camp/worker_custody_fixture.gd")
const Intake = preload("res://w1/camp/custody_fixture.gd")
const ROSTER := {"w1-l14": {"jerky": 32}, "w1-l22": {"meals": 23}}
const LIMITS := {"jerky": 32, "meals": 23}
var checks := 0
var failures := 0

func _initialize() -> void:
	var pair := restore_pair({})
	var first := ["w1-l14", "jerky", 32]
	var second := ["w1-l22", "meals", 23]
	check(not handoff(pair, ["w1-l14", "meals", 23]), "other worker's stock is not accessible")
	check(handoff(pair, first), "first private batch enters shared intake")
	check(handoff(pair, first) and pair.intake.balances("jerky").intake == 32, "retry stays at 32")
	var baseline := snapshot(pair)
	check(not handoff(pair, second) and snapshot(pair) == baseline, "backpressure commits neither ledger")
	pair = restore_pair(bytes_to_var(var_to_bytes(baseline)))
	check(not pair.is_empty() and not handoff(pair, second), "backpressure survives cold restore")
	check(pair.worker.balances("w1-l22", "meals").source == 23, "blocked worker retains stock")
	check(pair.intake.credit("w1-l14-order"), "first batch consumed out of intake")
	check(handoff(pair, first) and pair.intake.balances("jerky").credited == 32, "retry after credit does not restage")
	check(handoff(pair, second), "second worker resumes after capacity frees")
	check(pair.intake.credit("w1-l22-order"), "second batch consumed out of intake")
	var cold := restore_pair(bytes_to_var(var_to_bytes(snapshot(pair))))
	check(not cold.is_empty() and handoff(cold, first) and handoff(cold, second), "both retries survive cold restore")
	check(cold.intake.balances("jerky").credited + cold.intake.balances("meals").credited == 55, "exactly 55 shared credits")
	check(cold.worker.balances("w1-l14", "jerky").source == 0 and cold.worker.balances("w1-l22", "meals").source == 0, "no private stock remains after both credits")
	print("WORKER INTAKE BRIDGE: %d/%d checks (mock only)" % [checks - failures, checks])
	quit(1 if failures else 0)

func handoff(pair: Dictionary, batch: Array) -> bool:
	var next := restore_pair(snapshot(pair))
	var scope: String = batch[0]
	var kind: String = batch[1]
	var units: int = batch[2]
	var shared_id := scope + "-order"
	var prior: Variant = next.intake.snapshot().operations.get(shared_id)
	if prior != null:
		return prior.resource_id == kind and prior.units == units and prior.stage in [Intake.Stage.INTAKE, Intake.Stage.CREDITED]
	if not next.worker.reserve(scope, "order", kind, units) or not next.worker.move(scope, "order", "dispatch"):
		return false
	if not next.intake.reserve(shared_id, kind, units) or not next.intake.dispatch(shared_id) or not next.intake.arrive(shared_id):
		return false
	if not next.worker.move(scope, "order", "arrive") or not next.worker.move(scope, "order", "credit"):
		return false
	pair.assign(next)
	return true

func snapshot(pair: Dictionary) -> Dictionary:
	return {"worker": pair.worker.snapshot(), "intake": pair.intake.snapshot()}

func restore_pair(raw: Dictionary) -> Dictionary:
	var worker := Worker.new()
	var intake := Intake.new()
	if not worker.configure(ROSTER) or not intake.configure(LIMITS, 52):
		return {}
	if not raw.is_empty() and (not worker.restore(raw.worker) or not intake.restore(raw.intake)):
		return {}
	return {"worker": worker, "intake": intake}

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
