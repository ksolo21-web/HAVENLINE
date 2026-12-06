extends SceneTree
## Disposable projection: candidate copies commit together or neither changes.
## The shared ledger's source is admission budget, not an extra stock balance.
const Worker = preload("res://w1/camp/worker_custody_fixture.gd")
const Intake = preload("res://w1/camp/custody_fixture.gd")
const ROSTER := {"w1-l14": {"jerky": 32}, "w1-l22": {"meals": 23}}
const LIMITS := {"jerky": 32, "meals": 23}
var roster := ROSTER.duplicate(true)
var limits := LIMITS.duplicate(true)
var checks := 0
var failures := 0

func _initialize() -> void:
	var pair := restore_pair({})
	var first := ["w1-l14", "jerky", 32, "order-1"]
	var second := ["w1-l22", "meals", 23, "order-1"]
	check(not handoff(pair, ["w1-l14", "meals", 23, "order-1"]), "other worker's stock is not accessible")
	check(handoff(pair, first), "first private batch enters shared intake")
	check(handoff(pair, first) and pair.intake.balances("jerky").intake == 32, "retry stays at 32")
	var baseline := snapshot(pair)
	check(not handoff(pair, second) and snapshot(pair) == baseline, "backpressure commits neither ledger")
	pair = restore_pair(bytes_to_var(var_to_bytes(baseline)))
	check(not pair.is_empty() and not handoff(pair, second), "backpressure survives cold restore")
	check(pair.worker.balances("w1-l22", "meals").source == 23, "blocked worker retains stock")
	check(pair.intake.credit("w1-l14--order-1"), "first batch consumed out of intake")
	check(handoff(pair, first) and pair.intake.balances("jerky").credited == 32, "retry after credit does not restage")
	check(handoff(pair, second), "second worker resumes after capacity frees")
	check(pair.intake.credit("w1-l22--order-1"), "second batch consumed out of intake")
	var cold := restore_pair(bytes_to_var(var_to_bytes(snapshot(pair))))
	check(not cold.is_empty() and handoff(cold, first) and handoff(cold, second), "both retries survive cold restore")
	check(cold.intake.balances("jerky").credited + cold.intake.balances("meals").credited == 55, "exactly 55 shared credits")
	check(cold.worker.balances("w1-l14", "jerky").source == 0 and cold.worker.balances("w1-l22", "meals").source == 0, "no private stock remains after both credits")
	check_repeated_batches()
	check_paused_worker()
	check_restore_envelope()
	print("WORKER INTAKE BRIDGE: %d/%d checks (mock only)" % [checks - failures, checks])
	quit(1 if failures else 0)

func check_repeated_batches() -> void:
	roster = {"w1-l14": {"jerky": 64}}
	limits = {"jerky": 64}
	var pair := restore_pair({})
	var first := ["w1-l14", "jerky", 32, "order-1"]
	var second := ["w1-l14", "jerky", 32, "order-2"]
	var initial := snapshot(pair)
	check(not handoff(pair, first, true) and snapshot(pair) == initial, "interrupted candidate must not change accepted pair")
	pair = restore_pair(bytes_to_var(var_to_bytes(initial)))
	check(handoff(pair, first) and handoff(pair, first), "first batch and retry")
	var mixed := snapshot(pair)
	mixed.worker = initial.worker
	check(restore_pair(mixed).is_empty(), "reject intake without corresponding worker debit")
	mixed = snapshot(pair)
	mixed.intake = initial.intake
	check(restore_pair(mixed).is_empty(), "reject worker debit without corresponding intake")
	check(pair.intake.credit("w1-l14--order-1"), "free intake after first batch")
	pair = restore_pair(bytes_to_var(var_to_bytes(snapshot(pair))))
	check(handoff(pair, second) and handoff(pair, second), "new ID accepts second equal batch after restart")
	check(pair.intake.credit("w1-l14--order-2") and handoff(pair, first), "no credit or restaging after replaying first batch")
	check(pair.intake.balances("jerky").credited == 64 and pair.worker.balances("w1-l14", "jerky").source == 0, "both legitimate batches credit once")

func check_paused_worker() -> void:
	roster = ROSTER.duplicate(true)
	limits = LIMITS.duplicate(true)
	var pair := restore_pair({})
	var first := ["w1-l14", "jerky", 32, "order-1"]
	var second := ["w1-l22", "meals", 23, "order-1"]
	check(pair.worker.set_paused("w1-l14", true), "pause one worker only")
	var paused := snapshot(pair)
	check(not handoff(pair, first) and snapshot(pair) == paused, "paused worker cannot begin delivery")
	check(handoff(pair, second) and pair.intake.balances("meals").intake == 23, "other worker can deliver")
	pair = restore_pair(bytes_to_var(var_to_bytes(snapshot(pair))))
	check(not handoff(pair, first) and pair.worker.balances("w1-l14", "jerky").source == 32, "pause and stock persist on restart")
	check(pair.worker.set_paused("w1-l14", false) and not handoff(pair, first), "resume still respects capacity")
	check(pair.intake.credit("w1-l22--order-1") and handoff(pair, first), "unpaused worker resumes after space frees")
	check(pair.intake.credit("w1-l14--order-1") and handoff(pair, first) and handoff(pair, second), "each worker receipt is replay safe")
	check(pair.intake.balances("jerky").credited + pair.intake.balances("meals").credited == 55, "exact batch credit after pause")

func check_restore_envelope() -> void:
	var pair := restore_pair({})
	var first := ["w1-l14", "jerky", 32, "order-1"]
	check(handoff(pair, first), "seed one accepted delivery")
	var genuine := snapshot(pair)
	var broken := [
		{"worker": genuine.worker},
		{"intake": genuine.intake},
		{"worker": null, "intake": genuine.intake},
		{"worker": genuine.worker, "intake": []},
		{"worker": genuine.worker, "intake": genuine.intake, "extra": true},
	]
	for i in broken.size():
		var malformed: Dictionary = bytes_to_var(var_to_bytes(broken[i]))
		check(restore_pair(malformed).is_empty(), "refuse malformed persisted envelope %d" % i)
	check(snapshot(pair) == genuine, "malformed restores leave accepted pair untouched")
	var cold := restore_pair(bytes_to_var(var_to_bytes(genuine)))
	check(not cold.is_empty() and handoff(cold, first), "genuine envelope still restores and replays")
	check(cold.intake.balances("jerky").intake == 32, "valid restore preserves exact accepted quantity")

func handoff(pair: Dictionary, batch: Array, interrupt := false) -> bool:
	var next := restore_pair(snapshot(pair))
	var scope: String = batch[0]
	var kind: String = batch[1]
	var units: int = batch[2]
	var operation: String = batch[3]
	var shared_id := scope + "--" + operation
	var prior: Variant = next.intake.snapshot().operations.get(shared_id)
	if prior != null:
		return prior.resource_id == kind and prior.units == units and prior.stage in [Intake.Stage.INTAKE, Intake.Stage.CREDITED]
	if not next.worker.reserve(scope, operation, kind, units) or not next.worker.move(scope, operation, "dispatch"):
		return false
	if not next.intake.reserve(shared_id, kind, units) or not next.intake.dispatch(shared_id) or not next.intake.arrive(shared_id):
		return false
	if not next.worker.move(scope, operation, "arrive") or not next.worker.move(scope, operation, "credit"):
		return false
	if interrupt:
		return false
	pair.assign(next)
	return true

func snapshot(pair: Dictionary) -> Dictionary:
	return {"worker": pair.worker.snapshot(), "intake": pair.intake.snapshot()}

func restore_pair(raw: Dictionary) -> Dictionary:
	var worker := Worker.new()
	var intake := Intake.new()
	if not worker.configure(roster) or not intake.configure(limits, 52):
		return {}
	if not raw.is_empty():
		if raw.size() != 2 or not raw.get("worker") is Dictionary or not raw.get("intake") is Dictionary:
			return {}
		if not worker.restore(raw.worker) or not intake.restore(raw.intake):
			return {}
		var intake_ops: Dictionary = intake.snapshot().operations
		var joined := {}
		var worker_slots: Dictionary = worker.snapshot().slots
		for scope: String in worker_slots:
			var worker_ops: Dictionary = worker_slots[scope].custody.operations
			for operation: String in worker_ops:
				var debit: Dictionary = worker_ops[operation]
				var key := scope + "--" + operation
				var receipt: Variant = intake_ops.get(key)
				if joined.has(key) or receipt == null or debit.stage != Intake.Stage.CREDITED or not receipt.stage in [Intake.Stage.INTAKE, Intake.Stage.CREDITED] or receipt.resource_id != debit.resource_id or receipt.units != debit.units:
					return {}
				joined[key] = true
		if joined.size() != intake_ops.size():
			return {}
	return {"worker": worker, "intake": intake}

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
