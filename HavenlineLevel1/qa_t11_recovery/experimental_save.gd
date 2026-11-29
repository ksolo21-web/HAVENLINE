extends "res://field_save.gd"
## Never install in the running game. This is a deliberately incompatible QA
## envelope. Native commit, staging, validation/rename, and lock remain intact.
const KEY := "__t11_qa_historical_authority"
const EXPERIMENT := "t11-historical-authority-recovery-v1"
var provisional: Dictionary = {}
var recovered: Dictionary = {}
var encoded_count := 0

func _encode_snapshot(state: Dictionary) -> String:
	if provisional.is_empty():
		return super(state)
	encoded_count += 1
	var composite := state.duplicate(true)
	composite[KEY] = provisional.duplicate(true)
	return super(composite)

func _read(inventory: Inventory, path: String, verified_revision := "") -> Dictionary:
	var f := FileAccess.open(path,FileAccess.READ)
	if not f:
		return {}
	if f.get_buffer(4).get_string_from_ascii() == "GCPF":
		f = FileAccess.open_compressed(path,FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
		if not f:
			return {}
	else:
		f.seek(0)
	var envelope: Variant = JSON.parse_string(f.get_as_text())
	if not envelope is Dictionary or envelope.get("format") != 1 or not envelope.get("payload") is String:
		return {}
	var payload: String = envelope.payload
	var digest := payload.sha256_text()
	if envelope.get("sha256") != digest:
		return {}
	var native: Variant = JSON.parse_string(payload)
	if not native is Dictionary:
		return {}
	if not native.has(KEY):
		return super(inventory,path,verified_revision)
	var extra: Variant = native[KEY]
	native.erase(KEY)
	if not extra is Dictionary or extra.get("experiment") != EXPERIMENT:
		return {}
	if extra.get("native_stored") != native.get("stored") or extra.get("native_carried") != native.get("carried"):
		return {}
	var candidate := Inventory.new()
	if not candidate.configure(inventory.configured_costs) or not candidate.restore(native):
		return {}
	recovered = extra.duplicate(true)
	return {"state":candidate.snapshot(),"revision":digest}
