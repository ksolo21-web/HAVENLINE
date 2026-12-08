extends RefCounted
## This adapter keeps a separate local test journal. The game save cannot
## change its receipts or its seen classes.
const Gate = preload("res://field_level_complete_grants.gd")
const TABLE := "res://tests/data/w1_level_complete_grants.json"
const TEST_JOURNAL := "user://w1-test-grant-receipts.cfg"
const TEST_TEMP := "user://w1-test-grant-receipts.next.cfg"
var enabled := false
var rows := {}
var records := ConfigFile.new()

func _init() -> void:
	enabled = OS.is_debug_build() and OS.has_feature(Gate.TEST_FEATURE)
	assert(enabled, "Test reward adapter requires the havenline_test_grant feature.")
	if not enabled: return
	var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	if table is Dictionary and table.get("test_only") == true and table.get("levels") is Dictionary:
		rows = table.levels
	records.load(TEST_JOURNAL)

func is_test() -> bool:
	return enabled

func account_id() -> String:
	return "test-local"

func _matches(request: Dictionary, action: String) -> bool:
	return enabled and request.get("account_id") == account_id() and request.get("level", 0) is int and request.get("level", 0) > 0 \
		and String(request.get("exit_receipt_hash", "")).length() == 64 \
		and request.get("idempotency_key") == "%s:%s:%d:%s" % [
			action, account_id(), request.level, request.exit_receipt_hash]

# Approval is checked before a new receipt or a replay, for both actions.
# Missing, malformed, pending and unrecognized rows all deny advancement.
func _approved_row(level: int) -> Dictionary:
	var row: Variant = rows.get(str(level))
	if not row is Dictionary or row.get("status") != "approved" or not row.get("grants") is Array or not row.get("class") is String:
		return {}
	return row

func _unavailable() -> Dictionary:
	return {"status":"retry","ok":false,"error":"test_record_unavailable"}

func _publish() -> int:
	var result := records.save(TEST_TEMP)
	if result != OK: return result
	return DirAccess.rename_absolute(TEST_TEMP, TEST_JOURNAL)

func confirm_level_complete(request: Dictionary) -> Dictionary:
	if not _matches(request, "level_complete"): return {"status":"rejected","ok":false,"error":"invalid_request"}
	var row := _approved_row(request.level)
	if row.is_empty(): return _unavailable()
	var key: String = request.idempotency_key
	var old: Dictionary = records.get_value("confirms", key, {})
	if not old.is_empty(): return old.duplicate(true)
	var seen: Dictionary = records.get_value("viewing", "classes", {}).duplicate(true)
	var previous := bool(seen.get(row["class"], false))
	seen[row["class"]] = true
	var result := {"status":"ok","ok":true,"receipt":key,"grants":row.grants.duplicate(true),
		"sequence_seen":seen,"previously_seen":previous,"next_level_admitted":false,
		"server_time":Time.get_unix_time_from_system()}
	records.set_value("confirms", key, result)
	records.set_value("viewing", "classes", seen)
	if _publish() != OK:
		records.erase_section_key("confirms", key)
		if not previous: seen.erase(row["class"])
		records.set_value("viewing", "classes", seen)
		return {"status":"retry","ok":false,"error":"test_record_unavailable"}
	return result.duplicate(true)

func admit_next_level(request: Dictionary) -> Dictionary:
	if not _matches(request, "admit_next_level"): return {"status":"rejected","ok":false,"error":"invalid_request"}
	if _approved_row(request.level).is_empty(): return _unavailable()
	var key: String = request.idempotency_key
	var confirm := "level_complete:%s:%d:%s" % [account_id(), request.level, request.exit_receipt_hash]
	if not records.has_section_key("confirms", confirm): return {"status":"rejected","ok":false,"error":"invalid_request"}
	var old: Dictionary = records.get_value("admits", key, {})
	if not old.is_empty(): return old.duplicate(true)
	var result := {"status":"ok","ok":true,"receipt":key,"next_level_admitted":true,
		"server_time":Time.get_unix_time_from_system()}
	records.set_value("admits", key, result)
	if _publish() != OK:
		records.erase_section_key("admits", key)
		return {"status":"retry","ok":false,"error":"test_record_unavailable"}
	return result.duplicate(true)
