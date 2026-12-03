extends "res://tests/qa_save_migrations.gd"

const SEED := 10022026
const ITERATIONS := 2048
var rng := RandomNumberGenerator.new()

func total(state: Dictionary) -> int:
	var result := 0
	for stock in [state.stored,state.carried]:
		for n in stock.values(): result += int(n)
	return result

func mutation(index: int, seed_state: Dictionary, wire: PackedByteArray) -> PackedByteArray:
	var data := seed_state.duplicate(true)
	match index % 10:
		0:
			var changed := wire.duplicate()
			var at := rng.randi_range(0,changed.size()-1)
			changed[at] ^= 1 << rng.randi_range(0,7)
			return changed
		1: return wire.slice(0,mini(wire.size()-1,1 << ((index/10)%14)))
		2: data.erase(data.keys()[rng.randi_range(0,data.size()-1)])
		3: data.settlement[data.settlement.keys()[rng.randi_range(0,data.settlement.size()-1)]] = null
		4: return slot('{"version":18,' + JSON.stringify(data).substr(1))
		5: data.stored.wood = [-1,1e200,3.5,"wood"][rng.randi_range(0,3)]
		6: data.version = 19 + rng.randi_range(0,32)
		7: data.collected["unearned-fuzz-%d"%index] = "unknown"
		8: data.stored.wood += 1
		9: pass # Control: verify an actual successful cold load in the same matrix.
	return slot(JSON.stringify(data))

func _initialize() -> void:
	if not setup(): return
	var started := Time.get_ticks_msec()
	var original := v18()
	var maximum := total(original)
	var wire := slot(JSON.stringify(original))
	var outcomes := {}
	rng.seed=SEED
	var complete := 0
	var store := cold()
	for index in ITERATIONS:
		# Test-owned profile only. Alternate a verified previous publication
		# with no backup, and discard only the prior iteration's own evidence.
		if index%3==0:
			if FileAccess.file_exists(directory.path_join(Store.BACKUP)):
				DirAccess.remove_absolute(directory.path_join(Store.BACKUP))
		else: put(Store.BACKUP,wire)
		var case_bytes := mutation(index,original,wire)
		put(Store.PRIMARY,case_bytes)
		store.configure([Store.Profile.FLAG + directory])
		var book := ledger()
		var code := store.load_into(book)
		var outcome := store.recovery_outcome
		var valid := ledger()
		var snapshot := book.snapshot()
		var expected_code: Dictionary = {"loaded":OK,"loaded-from-backup":OK,"reset-with-backup":ERR_FILE_NOT_FOUND,"refused-newer":ERR_UNAVAILABLE}
		var correct: bool = expected_code.has(outcome) and code==expected_code.get(outcome) and valid.restore(snapshot) and total(snapshot)<=maximum
		if index%10==4: correct = correct and outcome!="loaded"
		if outcome=="refused-newer": correct = correct and bytes(Store.PRIMARY)==case_bytes
		if not correct:
			check(false,"fuzz seed %d mutation %d outcome %s code %d"%[SEED,index,outcome,code])
			break
		outcomes[outcome]=outcomes.get(outcome,0)+1
		complete+=1
		if FileAccess.file_exists(directory.path_join(Store.CORRUPT%1)):
			DirAccess.remove_absolute(directory.path_join(Store.CORRUPT%1))
	var seconds := (Time.get_ticks_msec()-started)/1000.0
	check(seconds<120,"fuzz runtime budget")
	finish({"seed":SEED,"mutations":complete,"seconds":seconds,"outcomes":outcomes})
