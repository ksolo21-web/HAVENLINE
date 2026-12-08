extends RefCounted
## The network client is deliberately pending until a signed-in API is wired.
## Keep the custom feature as the sole path to the stand-in script.
const TEST_FEATURE := "havenline_test_grant"

static func create() -> RefCounted:
	if OS.is_debug_build() and OS.has_feature(TEST_FEATURE):
		var adapter := load("res://tests/field_test_grant_adapter.gd") as GDScript
		if adapter: return adapter.new()
	return new()

func is_test() -> bool:
	return false

func account_id() -> String:
	return ""

func confirm_level_complete(_request: Dictionary) -> Dictionary:
	return {"status":"pending", "ok":false, "error":"transport_unavailable"}

func admit_next_level(_request: Dictionary) -> Dictionary:
	return {"status":"pending", "ok":false, "error":"transport_unavailable"}

func quote_plot_gems(_request: Dictionary) -> Dictionary:
	return {"status": "pending", "ok": false, "error": "transport_unavailable"}

func confirm_plot_gems(_request: Dictionary) -> Dictionary:
	return {"status": "pending", "ok": false, "error": "transport_unavailable"}
