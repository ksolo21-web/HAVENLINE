extends SceneTree
## Use only a fresh isolated XDG profile, one --write process then one --read process.
const Custody = preload("res://w1/camp/custody_fixture.gd")
const PATH := "user://w1-lane-d-unit-custody.dat"
var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("%s %s" % ["PASS" if ok else "FAIL", label])


func _run() -> void:
	var ledger := Custody.new()
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or args[0] not in ["--write", "--read"] or not ledger.configure({"wood": 60, "stone": 32}, 70):
		printerr("Use a fresh isolated profile: run --write, then --read.")
		quit(2)
		return
	if args[0] == "--write":
		if FileAccess.file_exists(PATH):
			printerr("Test checkpoint already exists; use a fresh isolated profile.")
			quit(2)
			return
		_check("60 wood at intake before checkpoint", ledger.reserve("wood-lot", "wood", 60)
			and ledger.dispatch("wood-lot") and ledger.arrive("wood-lot"))
		_check("32 stone held in transit before checkpoint", ledger.reserve("stone-lot", "stone", 32)
			and ledger.dispatch("stone-lot") and not ledger.arrive("stone-lot"))
		var file := FileAccess.open(PATH, FileAccess.WRITE)
		_check("disposable typed checkpoint written", file != null and file.store_var(
			{"writer_pid": OS.get_process_id(), "snapshot": ledger.snapshot()}, false))
		if file != null:
			file.close()
	else:
		var file := FileAccess.open(PATH, FileAccess.READ)
		var envelope: Variant = file.get_var(false) if file != null else null
		if file != null:
			file.close()
		_check("separate Godot process opens disposable checkpoint", envelope is Dictionary
			and envelope.get("writer_pid") is int and envelope.writer_pid != OS.get_process_id())
		if _failed == 0:
			_check("restore exact stock states, not a local fresh source", envelope.get("snapshot") is Dictionary
				and ledger.restore(envelope.snapshot) and ledger.balances("wood").intake == 60
				and ledger.balances("stone").transit == 32)
		if _failed == 0:
			_check("persisted intake still blocks stone", not ledger.arrive("stone-lot"))
			_check("wood credits idempotently after restart", ledger.credit("wood-lot") and ledger.credit("wood-lot")
				and ledger.balances("wood").credited == 60 and ledger.balances("wood").source == 0)
			_check("stone proceeds after receiver drains, then refunds intact", ledger.arrive("stone-lot")
				and ledger.cancel("stone-lot") and ledger.cancel("stone-lot") and ledger.balances("stone").source == 32
				and ledger.balances("stone").credited == 0)
			_check("previous checkpoint cannot replace running ledger", not ledger.restore(envelope.snapshot))
	print("W1_LANE_D_COLD %s: %d pass, %d fail" % [args[0], _passed, _failed])
	quit(1 if _failed else 0)
