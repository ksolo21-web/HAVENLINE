extends SceneTree
## Captured from ba312608c before the loader existed. Never regenerate on the candidate.
## PRs #179 and #180 update only the two expansion anchors per Kaleb's ruling on pads sticking out of the gate.
const Progress = preload("res://field_progression.gd")
const Inventory = preload("res://field_inventory.gd")
const FIXTURE := "res://tests/fixtures/l1_progression_frozen.json"
var checks := 0
var failures := 0

func check(description: String, passed: bool) -> void:
	checks += 1
	if not passed:
		failures += 1
		push_error(description)

func compare(path: String, actual: Variant, frozen: Variant) -> void:
	if actual is Dictionary and frozen is Dictionary:
		check(path + " key order", actual.keys() == frozen.keys())
		for key in frozen:
			if actual.has(key): compare(path + "." + key, actual[key], frozen[key])
	elif actual is Vector2 and frozen is Array:
		check(path + " Vector2", actual == Vector2(frozen[0], frozen[1]))
	elif frozen is float:
		check(path + " integer", actual is int and actual == frozen)
	else:
		check(path, actual == frozen)

func _initialize() -> void:
	var frozen: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	for pair in [["offers",Progress.OFFERS],["offers",Progress.offers()],["prerequisites",Progress.PREREQUISITES],
		["titles",Progress.TITLES],["pad_anchors",Progress.POSITIONS],["old_offers",Progress.old_offers()],
		["storage",Progress.STORAGE],["machines",Progress.MACHINES],["lines",Progress.LINES],["axe_ladder_costs",Progress.AXE_LADDER_COSTS]]:
		compare(pair[0], pair[1], frozen[pair[0]])
	var book := Inventory.new()
	check("Configure shipping ledger", book.configure(Progress.offers()))
	for row in frozen.prefixes:
		var id: String = row.purchase
		if not id.is_empty():
			check(id + " opens", book.offer_open(id))
			for kind in book.remaining(id):
				for index in int(book.remaining(id)[kind]):
					var token := "%s-%s-%d" % [id,kind,index]
					check(token, book.collect(token,kind) and book.payment(id,kind,false))
		compare(id + " stage", Progress.stage(book), row.stage)
		compare(id + " house tier", Progress.house_tier(book), row.house_tier)
		compare(id + " next storage", Progress.next_storage(book), row.next_storage)
		compare(id + " next build", Progress.next_build(book), row.next_build)
		check(id + " exact save payload", JSON.stringify(book.snapshot()).sha256_text() == row.snapshot_sha256)
	print("Level 1 parity: %d/%d passed, %d purchase prefixes." % [checks-failures,checks,frozen.prefixes.size()])
	quit(1 if failures else 0)
