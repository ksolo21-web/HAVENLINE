extends SceneTree
const Old = preload("res://old.gd")
const Naive = preload("res://naive.gd")
const Candidate = preload("res://candidate.gd")
var passed := 0
var bad := 0
func check(ok: bool, what: String) -> void:
	if ok: passed += 1
	else:
		bad += 1
		push_error(what)
func _initialize() -> void:
	var rows := []
	if OS.get_cmdline_user_args().has("--write"):
		for input: Array in [[false, 3000.0], [false, 3001.0], [false, 3299.0], [true, 2550.0]]:
			var fresh := Old.new()
			fresh.begin_attack()
			fresh.end_attack(input[0], input[1])
			rows.append(fresh.snapshot())
		var f := FileAccess.open("user://quiet.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(rows))
		f.close()
		quit(0)
		return
	rows = JSON.parse_string(FileAccess.get_file_as_string("user://quiet.json"))
	check(rows.map(func(s): return int(s.seconds_left)) == [3000,3001,3299,3300], "prior writer's actual quiet times")
	for saved: Dictionary in rows:
		var old := Old.new()
		var naive := Naive.new()
		var revised := Candidate.new()
		check(old.restore(saved), "baseline restores generated save")
		check(naive.restore(saved) == (saved.seconds_left <= 3000.0), "naive timer-only change rejects valid times >3000")
		check(revised.restore(saved) and revised.seconds_left == saved.seconds_left and revised.raids_started == 1,
			"candidate preserves clock and count as written")
		var elapsed := revised.advance(10.0, true, false, func(): return "gate-south")
		check(elapsed == "" and revised.seconds_left == saved.seconds_left - 10.0, "countdown resumes on next tick")
	var revised := Candidate.new()
	revised.end_attack(false, 9999.0)
	check(revised.seconds_left == 3000.0, "new ordinary quiet maximum")
	revised.end_attack(false, 1.0)
	check(revised.seconds_left == 2100.0, "new ordinary quiet minimum")
	revised.end_attack(true, 0.0)
	check(revised.seconds_left == 3300.0 and Candidate.new().restore(revised.snapshot()), "existing failure wait still reloads")
	var invalid := revised.snapshot()
	invalid.seconds_left = 3301.0
	var before := revised.snapshot()
	check(not revised.restore(invalid) and revised.snapshot() == before, "reject invalid quiet time without replacing snapshot")
	print(JSON.stringify({"passed":passed,"failed":bad}))
	quit(0 if bad == 0 else 1)
