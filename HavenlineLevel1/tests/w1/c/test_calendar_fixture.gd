extends SceneTree

const Calendar = preload("../../../w1/rewards/calendar_fixture.gd")
const VERSION := "w1_calendar_30gem_v1_candidate"
var checked := 0
var failures := 0

func _initialize() -> void:
	var rows := table()
	if rows.size() != 30:
		push_error("No pinned calendar CSV fixture")
		quit(1)
		return
	var book := Calendar.new()
	var bad := rows.duplicate(true)
	bad[29].held = false
	check(not book.load_catalog(VERSION, bad, 0), "asset hold cannot be removed")
	bad = rows.duplicate(true)
	bad[6].amount = 2
	check(not book.load_catalog(VERSION, bad, 0), "milestone is fixed")
	bad = rows.duplicate(true)
	bad[27].minutes = 30
	check(not book.load_catalog(VERSION, bad, 0), "calendar 60min token class stays distinct")
	check(book.load_catalog(VERSION, rows, 0), "load only reviewed manifest projection")
	check(not book.load_catalog("new", rows, 0), "no reset by version change")
	var preview := book.next_preview()
	var first: String = preview.id
	preview.amount = 100
	check(book.next_preview().amount == 2, "catalog preview immutable")
	check(book.claim(false, VERSION, first, 100).is_empty(), "session canonical scope required")
	check(book.claim(true, VERSION, first, 0).is_empty(), "trusted clock receipt required")
	check(book.claim(true, "old", first, 100).is_empty(), "stale catalog revision cannot first-claim")
	check(book.claim(true, VERSION, rows[1].id, 100).is_empty(), "cannot bypass first step")
	var accepted := book.claim(true, VERSION, first, 100)
	check(not accepted.is_empty() and not accepted.replayed, "first claim")
	accepted.reward.amount = 10
	var replay := book.claim(true, "new", first, 120)
	check(not replay.is_empty() and replay.replayed and replay.reward.amount == 2 and book.earned_lifetime() == 2, "exact replay returns immutable old receipt")
	check(book.claim(true, VERSION, rows[1].id, 100).is_empty(), "same UTC day denied")
	check(book.claim(true, VERSION, rows[1].id, 99).is_empty(), "backward UTC day denied")
	check(book.claim(true, VERSION, rows[2].id, 103).is_empty(), "missed days don't jump ahead")
	check(not book.claim(true, VERSION, rows[1].id, 103).is_empty(), "after absence advance once")
	check(book.claim(true, VERSION, rows[2].id, 103).is_empty(), "no catch-up")
	var total_minutes: int = rows[1].minutes * rows[1].amount
	for i in range(2, 30):
		var row := rows[i]
		if row.held or row.type in Calendar.MATERIAL_TYPES:
			check(book.claim(true, VERSION, row.id, 102 + i).is_empty(), "held dependency default denial at step %d" % (i + 1))
			check(book.next_preview().get("id") == row.id, "dependency hold preserves step")
		var result := book.claim(true, VERSION, row.id, 102 + i, true)
		check(not result.is_empty() and result.reward == row, "fixed fixture preview/claim match at step %d" % (i + 1))
		total_minutes += row.minutes * row.amount
	check(total_minutes == 270, "calendar has exactly 270 token minutes")
	check(book.earned_lifetime() == 30, "30 earned Gems exact")
	check(book.held_vehicle_entitlement(), "Day 30 creates held candidate marker in rehearsal only")
	check(book.next_preview().is_empty(), "no rollover")
	check(book.claim(true, VERSION, "w1_first_30_claims:31", 140, true).is_empty(), "no extra claim")
	var cap := Calendar.new()
	check(cap.load_catalog(VERSION, rows, 124), "legacy cap-bound fixture")
	check(cap.claim(true, VERSION, first, 100).is_empty(), "126th denied atomically")
	check(cap.next_preview().id == first and cap.earned_lifetime() == 124, "cap hold does not advance or substitute grant")
	print("W1 C CALENDAR: %s (%d/%d checks; pinned fixture only, no claims)" % ["PASS" if failures == 0 else "FAIL", checked - failures, checked])
	quit(int(failures > 0))

func table() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var file := FileAccess.open("res://calendar-fixture.csv", FileAccess.READ)
	if file == null:
		return result
	file.get_csv_line()
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 9 or not row[0].is_valid_int():
			continue
		result.append({
			"step": int(row[0]), "type": row[1], "amount": int(row[2]), "id": row[4],
			"minutes": int(row[6]), "held": row[7] == "candidate_hold_pending_asset_and_runtime",
		})
	return result

func check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		failures += 1
		push_error(label)
