extends "res://tests/qa_lifecycle_restore_matrix.gd"

const SEED := 30002026
const ITERATIONS := 3000
const REPLACEMENTS := [null, true, NAN, INF, -INF, 1e300, -1, "", {}, []]

func mutate(data: Dictionary, rng: RandomNumberGenerator) -> void:
	var top: Array = data.keys()
	if top.is_empty():
		data["version"] = "bad"
		return
	var key: String = top[rng.randi_range(0, top.size() - 1)]
	var target: Variant = data[key]
	if target is Dictionary and not target.is_empty() and rng.randi_range(0, 2) != 0:
		var nested: Array = target.keys()
		var field: Variant = nested[rng.randi_range(0, nested.size() - 1)]
		if rng.randi_range(0, 2) == 0:
			target.erase(field)
		elif target[field] is Array and not target[field].is_empty():
			mutate_row(target[field], rng)
		else:
			target[field] = REPLACEMENTS[rng.randi_range(0, REPLACEMENTS.size() - 1)]
	elif target is Array and not target.is_empty():
		mutate_row(target, rng)
	elif rng.randi_range(0, 3) == 0:
		data.erase(key)
	else:
		data[key] = REPLACEMENTS[rng.randi_range(0, REPLACEMENTS.size() - 1)]

func mutate_row(row: Array, rng: RandomNumberGenerator) -> void:
	match rng.randi_range(0, 2):
		0: row.append(row[0].duplicate(true) if row[0] is Array else row[0])
		1: row.resize(rng.randi_range(0, row.size() - 1))
		2:
			var index := rng.randi_range(0, row.size() - 1)
			if row[index] is Array and not row[index].is_empty():
				mutate_row(row[index], rng)
			else:
				row[index] = REPLACEMENTS[rng.randi_range(0, REPLACEMENTS.size() - 1)]

func run() -> void:
	await boot()
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var accepted := 0
	var started := Time.get_ticks_msec()
	# Reset the same real scene from the pristine fixture before every call.
	# Rebuilding meshes and animations 3,000 times would measure boot, not restore.
	for index in ITERATIONS:
		var data := base.duplicate(true)
		mutate(data, rng)
		if index % 2 == 1:
			mutate(data, rng)
		accepted += int(exercise("seed %d iteration %d" % [SEED, index], data))
		if index % 30 == 29:
			await process_frame
	check(accepted > 0 and accepted < ITERATIONS, "fuzz exercised both acceptance and rejection")
	await finish("LIFECYCLE_RESTORE_FUZZ", {"seed": SEED, "iterations": ITERATIONS,
		"accepted": accepted, "rejected": ITERATIONS - accepted, "elapsed_msec": Time.get_ticks_msec() - started})
