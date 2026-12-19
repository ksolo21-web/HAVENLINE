extends RefCounted
## Injectable HTTP transport. `send` always finishes by calling `done` with
## {"transport_ok": bool, "code": int, "body": String, "error": String}.
## The base class has no network: it reports transport_unavailable, which
## keeps headless runs and unconfigured builds deterministic.

const TIMEOUT_SECONDS := 6.0

func available() -> bool:
	return false

func send(_method: int, _url: String, _headers: PackedStringArray, _body: String, done: Callable) -> void:
	done.call({"transport_ok": false, "code": 0, "body": "", "error": "transport_unavailable"})

static func json_body(reply: Dictionary) -> Variant:
	if not reply.get("transport_ok", false): return null
	return parse_json(String(reply.get("body", "")))

## Quiet parse: a non-JSON error page is a normal server failure, not an
## engine error, so it must not print diagnostics.
static func parse_json(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null
