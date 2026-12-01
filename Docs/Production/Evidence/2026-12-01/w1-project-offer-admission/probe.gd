extends SceneTree

const Inventory = preload("res://field_inventory.gd")
const Progress = preload("res://field_progression.gd")
var checks := {}

func check(label: String, result: bool) -> void:
	checks[label] = result

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var path := args[0]
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if FileAccess.get_sha256(path) != "e8f80712403dc8f755a9b68c0a639a1129239f6fe3035e974941f079138483aa":
		quit(2)
		return
	var project_count := 0
	var rejected_additions := 0
	var plain_exact := 0
	var plain_without_new_products := 0
	var steel_count := 0
	var frame_count := 0
	for row: Dictionary in data.levels:
		for entry: Dictionary in row.items:
			if not str(entry.id).begins_with("L%d_project_" % int(row.local_level)):
				continue
			project_count += 1
			var full := Progress.offers()
			full[entry.id] = entry.bill
			if not Inventory.new().configure(full):
				rejected_additions += 1
			if Inventory.new().configure({entry.id: entry.bill}):
				plain_exact += 1
			var known: Dictionary = entry.bill.duplicate()
			if known.erase("steel"):
				steel_count += 1
			if known.erase("frame"):
				frame_count += 1
			if Inventory.new().configure({entry.id: known}):
				plain_without_new_products += 1
	var normal := Inventory.new()
	check("unmodified native offers configure and round-trip v17",normal.configure(Progress.offers()) and normal.staged and normal.snapshot().version == 17 and normal.restore(normal.snapshot()))
	var exact_l11: Dictionary = data.levels[0].items[0]
	var built_in := Progress.offers()
	var substituted := built_in.duplicate(true)
	substituted.erase(Progress.AXES)
	substituted[exact_l11.id] = exact_l11.bill
	check("equal-sized set with a canonical ID replaced still rejects",not Inventory.new().configure(substituted))
	check("every pinned project rejected as an extension to canonical offers",project_count==140 and rejected_additions==140)
	check("only L11–30 projects accepted by non-staged configuration",plain_exact==60 and steel_count==80 and frame_count==40)
	check("removing only new product keys makes all 140 synthetic offers admit",plain_without_new_products==140)
	var fixture := Inventory.new()
	check("standalone L11 offer is non-staged and emits v1, not v17",fixture.configure({exact_l11.id:exact_l11.bill}) and not fixture.staged and fixture.snapshot().version==1)
	var state := normal.snapshot()
	state.paid[exact_l11.id] = fixture.snapshot().paid[exact_l11.id]
	check("native staged restore rejects appended unpaid receipt even with zero balances",not normal.restore(state))
	var original := normal.snapshot()
	check("unknown project cannot debit live registry",not normal.payment(exact_l11.id,"wood",false) and normal.snapshot()==original)
	print("PROJECT_ADMISSION " + JSON.stringify({"checks":checks,"project_count":project_count,"canonical_rejects":rejected_additions,"standalone_accepts":plain_exact,"standalone_without_new_products_accepts":plain_without_new_products,"steel_bills":steel_count,"frame_bills":frame_count,"data_sha256":FileAccess.get_sha256(path)}))
	quit(1 if checks.values().has(false) else 0)
