extends SceneTree

const Custody = preload("res://w1/camp/custody_fixture.gd")
const STOCK := {"wood": 70, "stone": 24}

var _passes := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(label: String, passes: bool) -> void:
	if passes:
		_passes += 1
	else:
		_failures += 1
	print("%s %s" % ["PASS" if passes else "FAIL", label])


func _ledger() -> RefCounted:
	var ledger := Custody.new()
	ledger.configure(STOCK, 70)
	return ledger


func _conserved(ledger: RefCounted) -> bool:
	for resource_id: String in STOCK:
		var total := 0
		for value: int in ledger.balances(resource_id).values():
			if value < 0:
				return false
			total += value
		if total != STOCK[resource_id]:
			return false
	return true


func _run() -> void:
	var first := Custody.new()
	_check("unconfigured model cannot reserve", not first.reserve("x", "wood", 1))
	_check("zero intake and negative opening stock rejected", not first.configure({}, 0) and not first.configure({"wood": -1}, 1))
	_check("valid configuration once", first.configure(STOCK, 70) and not first.configure(STOCK, 70))
	_check("unauthorized or unknown item, malformed operation, and zero units rejected",
		not first.reserve("x", "gems", 1) and not first.reserve("../x", "wood", 1)
		and not first.reserve("x", "wood", 0))
	_check("cannot overdraw source", not first.reserve("x", "wood", 71))
	_check("60-unit batch takes one reservation", first.reserve("belt-1", "wood", 60)
		and first.balances("wood") == {"source": 10, "reserved": 60, "transit": 0, "intake": 0, "credited": 0})
	_check("identical retry is no-op", first.reserve("belt-1", "wood", 60) and first.balances("wood").reserved == 60)
	_check("operation cannot change units or kind", not first.reserve("belt-1", "stone", 60) and not first.reserve("belt-1", "wood", 59))
	_check("cannot skip dispatch", not first.arrive("belt-1") and not first.credit("belt-1"))
	_check("dispatch and replay preserve stock", first.dispatch("belt-1") and first.dispatch("belt-1")
		and first.balances("wood").transit == 60 and _conserved(first))
	_check("arrival occupies finite local intake, not stored stock", first.arrive("belt-1")
		and first.arrive("belt-1") and first.balances("wood").intake == 60 and first.balances("wood").credited == 0)
	_check("second typed resource reaches transit", first.reserve("belt-2", "stone", 24) and first.dispatch("belt-2"))
	_check("shared receiver backpressure leaves second lot in transit", not first.arrive("belt-2")
		and first.balances("stone").transit == 24 and first.balances("wood").intake == 60 and _conserved(first))
	# Round trip through ordinary Variant bytes, but not a game save or signature.
	var saved: Variant = bytes_to_var(var_to_bytes(first.snapshot()))
	var resumed := _ledger()
	_check("fresh model restores typed occupied intake plus pending transit", resumed.restore(saved)
		and resumed.snapshot() == first.snapshot() and _conserved(resumed))
	_check("resumed replay cannot reserve a second copy", resumed.reserve("belt-2", "stone", 24)
		and not resumed.reserve("belt-3", "stone", 1))
	_check("receiver still backpressures after restart", not resumed.arrive("belt-2"))
	_check("credit once releases intake and pays exactly original batch", resumed.credit("belt-1")
		and resumed.credit("belt-1") and resumed.balances("wood").credited == 60
		and resumed.balances("wood").intake == 0)
	_check("cannot cancel or replay credited lot backwards", not resumed.cancel("belt-1")
		and not resumed.arrive("belt-1") and not resumed.dispatch("belt-1"))
	_check("unblocked second arrival, then cancellation refunds entire lot", resumed.arrive("belt-2")
		and resumed.cancel("belt-2") and resumed.cancel("belt-2") and resumed.balances("stone").source == 24
		and resumed.balances("stone").credited == 0 and _conserved(resumed))
	_check("cancelled identifier cannot reserve or dispatch anew", not resumed.reserve("belt-2", "stone", 24)
		and not resumed.dispatch("belt-2") and not resumed.credit("belt-2"))
	_check("cancel reserved lot restores source exactly once", resumed.reserve("hold-3", "wood", 10)
		and resumed.cancel("hold-3") and resumed.cancel("hold-3") and resumed.balances("wood").source == 10)
	_check("cancel interrupted transit before port releases entire lot", resumed.reserve("power-loss", "stone", 6)
		and resumed.dispatch("power-loss") and resumed.cancel("power-loss")
		and resumed.balances("stone").source == 24 and _conserved(resumed))
	_check("restore cannot replace live operations with prior checkpoint", not resumed.restore(saved)
		and resumed.balances("wood").credited == 60)
	var failed := _ledger()
	var malformed: Array[Dictionary] = []
	for _i in 7:
		malformed.append(first.snapshot())
	malformed[0].version = 2
	malformed[1].initial.wood = 70.0
	malformed[2].capacity = 71
	malformed[3].operations["belt-1"].stage = 999
	malformed[4].operations["belt-1"].units = 71
	malformed[5].operations["belt-2"].stage = Custody.Stage.INTAKE
	malformed[6].operations["belt-3"] = {"resource_id": "wood", "units": 20, "stage": Custody.Stage.TRANSIT}
	var failed_labels := ["unknown data version", "lossy float stock", "misbound capacity", "invalid stage",
		"oversized operation", "overfilled receiver", "aggregate stock overdraft"]
	for i in malformed.size():
		_check("reject malformed checkpoint: " + failed_labels[i], not failed.restore(malformed[i])
			and failed.balances("wood").source == 70 and failed.balances("stone").source == 24)
	_check("valid restore survives malformed attempts", failed.restore(saved) and _conserved(failed))
	saved.operations["belt-1"].units = 5
	_check("checkpoint cannot mutate restored operations", failed.balances("wood").intake == 60)
	# Both batches fit separately. They cannot reserve 71 of 70 units together.
	for winning_units in [35, 36]:
		var losing_units: int = 71 - winning_units
		var contested := _ledger()
		var label := "%d first" % winning_units
		_check(label + ": first batch reserves", contested.reserve("winner", "wood", winning_units))
		var once: Dictionary = contested.snapshot()
		_check(label + ": oversubscribed request changes nothing",
			not contested.reserve("waiting", "wood", losing_units)
			and contested.snapshot() == once and _conserved(contested))
		var reopened := _ledger()
		var encoded: Variant = bytes_to_var(var_to_bytes(once))
		_check(label + ": restored reservation still protects the source",
			reopened.restore(encoded) and not reopened.reserve("waiting", "wood", losing_units)
			and reopened.snapshot() == once and _conserved(reopened))
		_check(label + ": cancel releases units only once",
			reopened.cancel("winner") and reopened.cancel("winner")
			and reopened.balances("wood").source == 70 and _conserved(reopened))
		_check(label + ": waiting batch can then move and settle once",
			reopened.reserve("waiting", "wood", losing_units) and reopened.dispatch("waiting")
			and reopened.arrive("waiting") and reopened.credit("waiting") and reopened.credit("waiting")
			and reopened.balances("wood").credited == losing_units
			and reopened.balances("wood").source == 70 - losing_units and _conserved(reopened))
	print("W1_LANE_D_CUSTODY %d pass, %d fail (isolated Godot fixture, no production wiring)" % [_passes, _failures])
	quit(1 if _failures else 0)
