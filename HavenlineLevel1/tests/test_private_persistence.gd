extends SceneTree
const Ledger = preload("res://opening_ledger.gd")
const Save = preload("res://opening_save.gd")
var failures := 0

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)

# Run one intentional native parser failure per child. The parent can then
# distinguish the expected decoder diagnostic from every other engine error.
const PROBE := "--corruption-probe"
const REJECTED := "Corruption probe preserved the ledger and original file."

func run_corruption_probe(store: Save, path: String, operation: String, snapshot: String) -> void:
	var state := Ledger.new()
	if (operation not in ["commit", "load_into"] or not FileAccess.file_exists(path)
			or not state.restore(JSON.parse_string(Marshalls.base64_to_utf8(snapshot)))):
		push_error("Corruption probe could not reconstruct its starting state")
		quit(2)
		return
	var original := FileAccess.get_file_as_bytes(path)
	var prior := state.snapshot()
	var result := store.commit(state) if operation == "commit" else store.load_into(state)
	if result != ERR_FILE_CORRUPT or state.snapshot() != prior or FileAccess.get_file_as_bytes(path) != original:
		push_error("Corruption probe failed to reject the input without changes")
		quit(1)
		return
	print(REJECTED)
	quit(0)

func check_corruption(args: PackedStringArray, state: Ledger, operation: String, diagnostic: String, label: String) -> void:
	var command := PackedStringArray([
		"--headless", "--fixed-fps", "60", "--audio-driver", "Dummy",
		"--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/test_private_persistence.gd", "--",
	])
	command.append_array(args)
	command.append_array(PackedStringArray([PROBE, operation, Marshalls.utf8_to_base64(JSON.stringify(state.snapshot()))]))
	var captured: Array = []
	var code := OS.execute(OS.get_executable_path(), command, captured, true)
	var lines := "".join(captured).split("\n")
	var seen := false
	var unexpected := false
	for i in lines.size():
		var line := lines[i]
		if (not seen and i + 4 < lines.size()
				and line == "ERROR: Parse JSON failed. Error at line 0: " + diagnostic
				and lines[i + 1].strip_edges().begins_with("at: parse_string (core/io/json.cpp:")
				and lines[i + 2].strip_edges() == "GDScript backtrace (most recent call first):"
				and lines[i + 3].strip_edges().begins_with("[0] _decode (res://opening_save.gd:")
				and lines[i + 4].strip_edges().begins_with("[1] " + operation + " (res://opening_save.gd:")):
			seen = true
			print("Expected parser diagnostic during ", operation, " | ", line)
			continue
		print(line)
		if line.begins_with("ERROR:") or line.begins_with("SCRIPT ERROR") or line.begins_with("Parse Error"):
			unexpected = true
	check(code == 0 and REJECTED in lines and not unexpected, label)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var store := Save.new()
	check(not store.configure(PackedStringArray()), "default must not persist")
	check(not store.configure(PackedStringArray(["--l1-disposable-profile=/tmp/../outside"])), "outside must reject")
	if not store.configure(args):
		push_error("Supply exact disposable path; no file writes attempted")
		quit(2)
		return
	var path := ""
	for arg in args:
		if arg.begins_with(Save.FLAG):
			path = arg.trim_prefix(Save.FLAG).path_join(Save.PRIMARY)
	if args.size() >= 3 and args[-3] == PROBE:
		run_corruption_probe(store, path, args[-2], args[-1])
		return
	var clean := Ledger.new()
	if store.load_into(clean) != ERR_FILE_NOT_FOUND:
		push_error("The disposable directory must begin without a primary.")
		quit(2)
		return
	check(not clean.pay_center_hearth(), "fresh can't pay")
	check(store.commit(clean) == OK, "baseline commit")
	var unpaid := Ledger.new()
	check(store.load_into(unpaid) == OK and unpaid.snapshot() == clean.snapshot(), "baseline reload")
	check(unpaid.collect_wood("wood-a") and not unpaid.collect_wood("wood-a"), "single-source pickup")
	check(store.commit(unpaid) == OK, "partial commit replacement")
	var paid := Ledger.new()
	check(store.load_into(paid) == OK and paid.stock.wood == 1 and paid.receipt.is_empty(), "partial reload")
	check(not paid.pay_center_hearth(), "partial can't pay")
	check(paid.collect_wood("wood-b") and paid.collect_wood("wood-c") and paid.pay_center_hearth(), "complete paid transaction")
	check(store.commit(paid) == OK, "paid commit")
	var later := Ledger.new()
	check(store.load_into(later) == OK and later.snapshot() == paid.snapshot(), "exact paid tuple reload")
	check(not later.pay_center_hearth() and not later.collect_wood("wood-b"), "no repeated payment or gathering")
	var mixed := later.snapshot()
	mixed.stock.wood = 3
	check(not later.restore(mixed) and later.snapshot() == paid.snapshot(), "mixed tuple rejected transactionally")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Disposable corruption fixture not writable")
		quit(2)
		return
	var inconsistent := JSON.stringify(mixed)
	file.store_string(JSON.stringify({"version": 1, "payload": inconsistent, "sha256": inconsistent.sha256_text()}))
	file.close()
	check(store.load_into(later) == ERR_FILE_CORRUPT and later.snapshot() == paid.snapshot(), "checksum-valid mixed tuple rejected")
	file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Disposable corruption fixture not writable")
		quit(2)
		return
	var malformed := "["
	file.store_string(JSON.stringify({"version": 1, "payload": malformed, "sha256": malformed.sha256_text()}))
	file.close()
	check_corruption(args, later, "load_into", "Expected ']'", "checksum-valid malformed payload rejected")
	file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("Disposable corruption fixture not writable")
		quit(2)
		return
	file.store_string("not a save")
	file.close()
	var bad_envelope := "Expected 'true', 'false', or 'null', got 'not'"
	check_corruption(args, later, "load_into", bad_envelope, "corruption never mutates loaded authority")
	check_corruption(args, clean, "commit", bad_envelope, "do not overwrite corrupt primary")
	print("Private persistence fixture failures: ", failures)
	quit(0 if failures == 0 else 1)
