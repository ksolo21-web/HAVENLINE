extends "res://account/account_http.gd"
## Real Godot HTTPRequest transport. Each call owns one HTTPRequest node under
## the SceneTree root and frees it after completion. Bodies are never logged.
var timeout := TIMEOUT_SECONDS

func available() -> bool:
	return Engine.get_main_loop() is SceneTree

func send(method: int, url: String, headers: PackedStringArray, body: String, done: Callable) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		done.call({"transport_ok": false, "code": 0, "body": "", "error": "transport_unavailable"})
		return
	var node := HTTPRequest.new()
	node.timeout = timeout
	node.max_redirects = 0
	node.use_threads = false
	node.accept_gzip = true
	tree.root.add_child.call_deferred(node)
	await node.ready
	node.request_completed.connect(func(result: int, code: int, _response_headers: PackedStringArray, response: PackedByteArray):
		node.queue_free()
		var ok := result == HTTPRequest.RESULT_SUCCESS
		done.call({"transport_ok": ok, "code": code, "body": response.get_string_from_utf8() if ok else "",
			"error": "" if ok else _error_name(result)}), CONNECT_ONE_SHOT)
	var error := node.request(url, headers, method, body)
	if error != OK:
		node.queue_free()
		done.call({"transport_ok": false, "code": 0, "body": "", "error": "request_failed"})

static func _error_name(result: int) -> String:
	match result:
		HTTPRequest.RESULT_TIMEOUT: return "timeout"
		HTTPRequest.RESULT_CANT_CONNECT, HTTPRequest.RESULT_CANT_RESOLVE, HTTPRequest.RESULT_CONNECTION_ERROR: return "network_unavailable"
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR: return "tls_failed"
		HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED: return "unexpected_redirect"
	return "network_unavailable"
