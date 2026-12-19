extends "res://account/account_http.gd"
## Deterministic transport for the account suites. No network. Each route is
## "METHOD /path" (query ignored) and answers from a queue of replies or a
## handler Callable(call: Dictionary) -> Dictionary. Unrouted calls fail as
## network_unavailable. Excluded from every export by tests/support/*.

var routes := {}
var calls: Array[Dictionary] = []
var offline := false
var deferred := false
var _held: Array = []

func available() -> bool:
	return true

static func ok(code: int, body: Variant) -> Dictionary:
	return {"transport_ok": true, "code": code, "body": JSON.stringify(body) if not body is String else body, "error": ""}

static func down(error := "network_unavailable") -> Dictionary:
	return {"transport_ok": false, "code": 0, "body": "", "error": error}

func route(key: String, reply: Variant) -> void:
	if not routes.has(key): routes[key] = []
	routes[key].append(reply)

func count(key: String) -> int:
	return calls.filter(func(call): return call.key == key).size()

func last(key: String) -> Dictionary:
	for index in range(calls.size() - 1, -1, -1):
		if calls[index].key == key: return calls[index]
	return {}

static func method_name(method: int) -> String:
	match method:
		HTTPClient.METHOD_GET: return "GET"
		HTTPClient.METHOD_POST: return "POST"
	return str(method)

func send(method: int, url: String, headers: PackedStringArray, body: String, done: Callable) -> void:
	var path := url.substr(url.find("/", url.find("://") + 3))
	var query := ""
	if path.contains("?"):
		query = path.substr(path.find("?") + 1)
		path = path.substr(0, path.find("?"))
	var call := {"key": method_name(method) + " " + path, "url": url, "query": query, "headers": headers, "body": body}
	calls.append(call)
	var reply: Dictionary = down()
	if not offline and routes.has(call.key) and not routes[call.key].is_empty():
		var queue: Array = routes[call.key]
		var next: Variant = queue[0] if queue.size() == 1 else queue.pop_front()
		reply = next.call(call) if next is Callable else next
	if deferred: _held.append([done, reply])
	else: done.call(reply)

## Releases replies held in deferred mode, in order.
func flush() -> int:
	var released := _held.size()
	var held := _held.duplicate()
	_held.clear()
	for pair in held: pair[0].call(pair[1])
	return released
