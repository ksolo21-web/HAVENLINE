extends RefCounted
## Release seam for level rewards and Gem plots. This base answers
## "transport_unavailable", the offline Continue path. When public account
## config is injected (res://account/account_config.gd), create() returns the
## w1-account-gateway HTTP client instead. Keep the custom feature as the sole
## path to the stand-in script.
const TEST_FEATURE := "havenline_test_grant"
const CLIENT := "res://account/account_gateway_client.gd"
const SESSION := "res://account/account_session.gd"

static func create() -> RefCounted:
	if OS.is_debug_build() and OS.has_feature(TEST_FEATURE):
		var adapter := load("res://tests/field_test_grant_adapter.gd") as GDScript
		if adapter: return adapter.new()
	var session = (load(SESSION) as GDScript).shared()
	if session.config.is_configured():
		var client = (load(CLIENT) as GDScript).new(session)
		session.bootstrap()
		load("res://account/account_deep_link.gd").install(session)
		return client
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
