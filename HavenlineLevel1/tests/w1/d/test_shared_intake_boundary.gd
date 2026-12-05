extends SceneTree
## Fixture-only mixed-lot exact-fill, blocked exit and replay tests.
## No assumptions about real camp capacities or machinery lifetimes.

const Custody = preload("res://w1/camp/custody_fixture.gd")
const STOCK := {"wood": 55, "stone": 22}

var _passes := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(label: String, ok: bool) -> void:
	if ok:
		_passes += 1
	else:
		_failures += 1
	print("%s %s" % ["PASS" if ok else "FAIL", label])


func _ledger() -> RefCounted:
	var model := Custody.new()
	model.configure(STOCK, 64)
	return model


func _run() -> void:
	var initial := _ledger()
	_check("mixed lots with 55 wood and 9 stone fit exactly 64 units",
		initial.reserve("wood-lot", "wood", 55) and initial.dispatch("wood-lot")
		and initial.arrive("wood-lot") and initial.reserve("stone-lot", "stone", 9)
		and initial.dispatch("stone-lot") and initial.arrive("stone-lot")
		and initial.balances("wood").intake + initial.balances("stone").intake == 64)
	_check("one excess unit stays in transit without mutating intake",
		initial.reserve("waiting-lot", "stone", 1) and initial.dispatch("waiting-lot")
		and not initial.arrive("waiting-lot") and initial.balances("wood").intake == 55
		and initial.balances("stone").intake == 9 and initial.balances("stone").transit == 1)
	var checkpoint: Dictionary = bytes_to_var(var_to_bytes(initial.snapshot()))
	var restored := _ledger()
	_check("exactly full checkpoint restores without admitting waiting lot",
		restored.restore(checkpoint) and restored.snapshot() == initial.snapshot()
		and not restored.arrive("waiting-lot"))
	_check("modelled cancellation of in-flight lot restores just its source unit",
		restored.cancel("waiting-lot") and restored.cancel("waiting-lot")
		and restored.balances("stone") == {"source": 13, "reserved": 0, "transit": 0, "intake": 9, "credited": 0}
		and restored.balances("wood").intake == 55)
	_check("restored cancellation tombstone prevents reusing old operation",
		restored.stage("waiting-lot") == Custody.Stage.CANCELLED
		and not restored.reserve("waiting-lot", "stone", 1)
		and not restored.dispatch("waiting-lot") and not restored.credit("waiting-lot"))
	_check("a new lot can wait, then full intake clears on actual credit",
		restored.reserve("fresh-lot", "stone", 13) and restored.dispatch("fresh-lot")
		and not restored.arrive("fresh-lot")
		and restored.credit("wood-lot") and restored.credit("wood-lot")
		and restored.arrive("fresh-lot") and restored.balances("wood").credited == 55)
	_check("each resource balance exactly reconciles after mixed transfers",
		restored.credit("stone-lot") and restored.credit("fresh-lot")
		and restored.credit("fresh-lot")
		and restored.balances("stone") == {"source": 0, "reserved": 0, "transit": 0, "intake": 0, "credited": 22}
		and restored.balances("wood") == {"source": 0, "reserved": 0, "transit": 0, "intake": 0, "credited": 55})
	print("W1_LANE_D_SHARED_INTAKE %d pass, %d fail (fixture only)" % [_passes, _failures])
	quit(1 if _failures else 0)
