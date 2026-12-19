extends SceneTree
## w1-account-gateway transport: exact envelopes for the four actions,
## poll-shaped async replies, 401 refresh-and-resend, network/5xx retry,
## gateway rejections, identity fencing and the offline/unconfigured seam.
## The last case drives the real Godot HTTPRequest against a loopback stub.

const Config := preload("res://account/account_config.gd")
const Store := preload("res://account/account_session_store.gd")
const Session := preload("res://account/account_session.gd")
const Client := preload("res://account/account_gateway_client.gd")
const GodotHttp := preload("res://account/account_http_godot.gd")
const Mock := preload("res://tests/support/account_mock_transport.gd")
const Grants := preload("res://field_level_complete_grants.gd")

const GUEST := "11111111-2222-4333-8444-555555555555"
const OTHER := "99999999-8888-4777-8666-555555555555"
const URL := "https://example-project.supabase.test"
const KEY := "sb_publishable_TEST_ONLY_not_a_key"
const GATEWAY := "POST /functions/v1/w1-account-gateway"
const HASH := "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
const QUOTE := "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee"

var failures: Array[String] = []
var checks := 0
var dirs: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)

func store() -> RefCounted:
	var dir := "user://account-gateway-suite-%d-%d" % [Time.get_ticks_usec(), randi()]
	dirs.append(dir)
	var value = Store.new(dir)
	value.key_override = "suite-only-key-" + str(randi())
	return value

func token(id: String, access: String) -> Dictionary:
	return Mock.ok(200, {"access_token": access, "refresh_token": access + "-refresh", "expires_in": 3600,
		"user": {"id": id, "is_anonymous": true, "identities": []}})

func client_with(mock, url := URL) -> RefCounted:
	var session = Session.new(Config.load_config({"supabase_url": url, "anon_key": KEY}), mock, store())
	return Client.new(session)

func ready_client(mock) -> RefCounted:
	mock.route("POST /auth/v1/signup", token(GUEST, "guest-access-1"))
	var client = client_with(mock)
	client.session.bootstrap()
	return client

func header(call: Dictionary, name: String) -> String:
	for line: String in call.get("headers", PackedStringArray()):
		if line.to_lower().begins_with(name.to_lower() + ": "): return line.substr(name.length() + 2)
	return ""

func level_request(action_prefix: String, account := GUEST) -> Dictionary:
	return {"account_id": account, "level": 3, "exit_receipt_hash": HASH, "client_revision": 7,
		"idempotency_key": "%s:%s:%d:%s" % [action_prefix, account, 3, HASH]}

func run() -> void:
	test_offline_seam()
	test_envelopes()
	test_async_polling()
	test_failures()
	test_refresh_on_401()
	test_identity_fence()
	await test_loopback_http()
	for dir in dirs: _remove(dir)
	print("ACCOUNT_GATEWAY checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(int(not failures.is_empty()))

func _remove(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir): return
	for name in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(name))
	DirAccess.remove_absolute(dir)

func test_offline_seam() -> void:
	var seam = Grants.new()
	for reply in [seam.confirm_level_complete({}), seam.admit_next_level({}), seam.quote_plot_gems({}), seam.confirm_plot_gems({})]:
		check(reply == {"status": "pending", "ok": false, "error": "transport_unavailable"}, "base seam unchanged")
	var unconfigured = Client.new(Session.new(Config.load_config({}), Mock.new(), store()))
	check(unconfigured.account_id() == "", "unconfigured has no account")
	for action in Client.FIELDS:
		check(unconfigured.call(action, {}).error == "transport_unavailable", "unconfigured %s keeps offline Continue" % action)
	check(unconfigured.session.http.calls.is_empty(), "unconfigured sends nothing")
	var no_transport = client_with(preload("res://account/account_http.gd").new())
	check(no_transport.confirm_level_complete(level_request("level_complete")).error == "transport_unavailable", "missing transport keeps offline Continue")

func test_envelopes() -> void:
	var mock = Mock.new()
	var client = ready_client(mock)
	check(client.account_id() == GUEST, "account id is the verified guest UUID")
	mock.route(GATEWAY, func(call: Dictionary) -> Dictionary:
		var body: Dictionary = JSON.parse_string(call.body)
		match body.action:
			"quote_plot_gems": return Mock.ok(200, {"status": "ok", "offer_id": body.offer_id, "quote_id": QUOTE, "gems": 4})
			"confirm_plot_gems": return Mock.ok(200, {"status": "ok", "offer_id": body.offer_id, "gems": 4, "idempotency_key": body.idempotency_key, "receipt": "r-1"})
			"confirm_level_complete": return Mock.ok(200, {"status": "ok", "grants": [{"id": "x", "qty": 1}], "sequence_seen": {}, "previously_seen": false})
		return Mock.ok(200, {"status": "ok", "next_level_admitted": true}))
	var quote: Dictionary = client.quote_plot_gems({"account_id": GUEST, "offer_id": "l03_east_plot"})
	var call: Dictionary = mock.last(GATEWAY)
	check(quote.status == "ok" and quote.ok and quote.quote_id == QUOTE and int(quote.gems) == 4, "quote reply")
	check(JSON.parse_string(call.body) == {"action": "quote_plot_gems", "account_id": GUEST, "offer_id": "l03_east_plot"}, "quote envelope exact")
	check(header(call, "Authorization") == "Bearer guest-access-1" and header(call, "apikey") == KEY and header(call, "Content-Type") == "application/json", "gateway headers")
	check(call.url == URL + "/functions/v1/w1-account-gateway", "gateway URL")
	var confirm_request := {"account_id": GUEST, "offer_id": "l03_east_plot", "quote_id": QUOTE, "gems": 4, "idempotency_key": "plot_gems:%s:l03_east_plot" % GUEST}
	var confirmed: Dictionary = client.confirm_plot_gems(confirm_request)
	var body: Dictionary = JSON.parse_string(mock.last(GATEWAY).body)
	check(confirmed.status == "ok" and confirmed.receipt == "r-1", "confirm plot reply")
	check(body.keys().size() == 6 and body.action == "confirm_plot_gems" and body.idempotency_key == confirm_request.idempotency_key and mock.last(GATEWAY).body.contains("\"gems\":4"), "confirm plot envelope exact, integer gems")
	var level: Dictionary = client.confirm_level_complete(level_request("level_complete"))
	body = JSON.parse_string(mock.last(GATEWAY).body)
	check(level.status == "ok" and level.grants.size() == 1, "level complete reply")
	check(body.keys().size() == 6 and body.action == "confirm_level_complete" and body.idempotency_key == "level_complete:%s:3:%s" % [GUEST, HASH] and mock.last(GATEWAY).body.contains("\"level\":3") and mock.last(GATEWAY).body.contains("\"client_revision\":7"), "level complete envelope exact")
	var admit: Dictionary = client.admit_next_level(level_request("admit_next_level"))
	body = JSON.parse_string(mock.last(GATEWAY).body)
	check(admit.status == "ok" and admit.next_level_admitted and body.action == "admit_next_level" and body.idempotency_key == "admit_next_level:%s:3:%s" % [GUEST, HASH], "admit envelope and reply")
	# Extra fields never reach the gateway.
	var noisy := level_request("level_complete")
	noisy.debug_note = "local only"
	client.confirm_level_complete(noisy)
	check(not mock.last(GATEWAY).body.contains("debug_note"), "fields are allowlisted")
	# A request built before the guest existed gets the verified account and key.
	var early := level_request("level_complete", "")
	client.confirm_level_complete(early)
	body = JSON.parse_string(mock.last(GATEWAY).body)
	check(body.account_id == GUEST and body.idempotency_key == "level_complete:%s:3:%s" % [GUEST, HASH], "empty account filled with verified UUID and matching key")

func test_async_polling() -> void:
	var mock = Mock.new()
	var client = ready_client(mock)
	mock.deferred = true
	mock.route(GATEWAY, Mock.ok(200, {"status": "ok", "grants": [], "sequence_seen": {}}))
	var emitted := []
	client.reply_ready.connect(func(action: String): emitted.append(action))
	var request := level_request("level_complete")
	var first: Dictionary = client.confirm_level_complete(request)
	var second: Dictionary = client.confirm_level_complete(request)
	check(first.status == "pending" and first.error == "in_flight" and second.error == "in_flight" and mock.count(GATEWAY) == 1, "one POST while polling")
	check(first.error != "transport_unavailable", "in-flight is not the offline fallback")
	check(mock.flush() == 1 and emitted == ["confirm_level_complete"], "reply_ready emitted once")
	check(client.confirm_level_complete(request).status == "ok", "final reply delivered to the next poll")
	client.confirm_level_complete(request)
	check(mock.count(GATEWAY) == 2, "delivered reply is not replayed; next call posts again")
	mock.flush()

func test_failures() -> void:
	var cases := [
		[Mock.down("network_unavailable"), "retry", "network_unavailable"],
		[Mock.down("timeout"), "retry", "timeout"],
		[Mock.ok(503, {"status": "pending", "ok": false, "error": "service_unavailable"}), "retry", "service_unavailable"],
		[Mock.ok(502, "<html>bad gateway</html>"), "retry", "service_unavailable"],
		[Mock.ok(422, {"status": "rejected", "ok": false, "error": "quote_expired"}), "rejected", "quote_expired"],
		[Mock.ok(400, {"status": "rejected", "ok": false, "error": "invalid_request"}), "rejected", "invalid_request"],
		[Mock.ok(403, {"status": "rejected", "ok": false, "error": "account_mismatch"}), "retry", "account_mismatch"],
		[Mock.ok(200, "not json"), "retry", "invalid_response"],
	]
	for row in cases:
		var mock = Mock.new()
		var client = ready_client(mock)
		mock.route(GATEWAY, row[0])
		var reply: Dictionary = client.confirm_level_complete(level_request("level_complete"))
		check(reply.status == row[1] and reply.error == row[2] and not reply.get("ok", false), "failure maps %s -> %s" % [row[2], row[1]])
	# Offline at first launch: guest sign-in fails, the action asks for Retry.
	var down = Mock.new()
	down.offline = true
	var offline = client_with(down)
	var reply: Dictionary = offline.confirm_level_complete(level_request("level_complete", ""))
	check(reply.status == "retry" and reply.error == "network_unavailable" and down.count(GATEWAY) == 0, "offline guest bootstrap -> Retry with Continue offline")

func test_refresh_on_401() -> void:
	var mock = Mock.new()
	var client = ready_client(mock)
	mock.routes[GATEWAY] = [Mock.ok(401, {"status": "rejected", "ok": false, "error": "unauthorized"}), Mock.ok(200, {"status": "ok", "next_level_admitted": true})]
	mock.route("POST /auth/v1/token", token(GUEST, "guest-access-2"))
	var reply: Dictionary = client.admit_next_level(level_request("admit_next_level"))
	check(reply.status == "ok" and mock.count(GATEWAY) == 2 and mock.count("POST /auth/v1/token") == 1, "401 refreshes once and resends")
	check(header(mock.last(GATEWAY), "Authorization") == "Bearer guest-access-2", "resend uses refreshed token")
	var mock2 = Mock.new()
	var client2 = ready_client(mock2)
	mock2.route(GATEWAY, Mock.ok(401, {"status": "rejected", "ok": false, "error": "unauthorized"}))
	mock2.route("POST /auth/v1/token", token(GUEST, "guest-access-3"))
	var twice: Dictionary = client2.admit_next_level(level_request("admit_next_level"))
	check(twice.status == "retry" and twice.error == "unauthorized" and mock2.count(GATEWAY) == 2, "second 401 stops with Retry")
	var mock3 = Mock.new()
	var client3 = ready_client(mock3)
	mock3.route(GATEWAY, Mock.ok(401, {"status": "rejected", "ok": false, "error": "unauthorized"}))
	mock3.route("POST /auth/v1/token", Mock.ok(400, {"error_code": "refresh_token_not_found"}))
	var revoked: Dictionary = client3.admit_next_level(level_request("admit_next_level"))
	check(revoked.status == "retry" and mock3.count("POST /auth/v1/signup") == 1, "revoked refresh never mints a second guest")

func test_identity_fence() -> void:
	var mock = Mock.new()
	var client = ready_client(mock)
	mock.route(GATEWAY, Mock.ok(200, {"status": "ok"}))
	var reply: Dictionary = client.confirm_level_complete(level_request("level_complete", OTHER))
	check(reply.status == "retry" and reply.error == "account_changed" and mock.count(GATEWAY) == 0, "request for another account is not posted")

# --- real HTTPRequest against a loopback stub ---------------------------------

var server := TCPServer.new()
var peers: Array = []
var seen: Array[Dictionary] = []

func _stub_poll() -> void:
	while server.is_connection_available(): peers.append({"peer": server.take_connection(), "data": PackedByteArray()})
	for entry in peers.duplicate():
		var peer: StreamPeerTCP = entry.peer
		peer.poll()
		var available := peer.get_available_bytes()
		if available > 0: entry.data.append_array(peer.get_data(available)[1])
		var text: String = entry.data.get_string_from_utf8()
		var split := text.find("\r\n\r\n")
		if split < 0: continue
		var head := text.substr(0, split)
		var length := 0
		for line in head.split("\r\n"):
			if line.to_lower().begins_with("content-length:"): length = int(line.substr(15).strip_edges())
		if entry.data.size() < split + 4 + length: continue
		var body := text.substr(split + 4)
		var request_line := head.split("\r\n")[0]
		seen.append({"line": request_line, "head": head, "body": body})
		var reply := {"error": "not_found"}
		var code := 404
		if request_line.begins_with("POST /auth/v1/signup"):
			code = 200
			reply = {"access_token": "loop-access", "refresh_token": "loop-refresh", "expires_in": 3600, "user": {"id": GUEST, "is_anonymous": true, "identities": []}}
		elif request_line.begins_with("POST /functions/v1/w1-account-gateway"):
			var parsed: Variant = JSON.parse_string(body)
			var authorized := head.contains("Authorization: Bearer loop-access") and head.contains("apikey: " + KEY)
			code = 200 if authorized and parsed is Dictionary else 401
			reply = {"status": "ok", "offer_id": parsed.get("offer_id", ""), "quote_id": QUOTE, "gems": 5} if code == 200 else {"status": "rejected", "error": "unauthorized"}
		var payload := JSON.stringify(reply).to_utf8_buffer()
		var response := ("HTTP/1.1 %d X\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [code, payload.size()]).to_utf8_buffer()
		response.append_array(payload)
		peer.put_data(response)
		peer.disconnect_from_host()
		peers.erase(entry)

func _await_reply(client, request: Dictionary, frames: int) -> Dictionary:
	var reply: Dictionary = client.quote_plot_gems(request)
	for frame in frames:
		if reply.get("error") != "in_flight": return reply
		_stub_poll()
		await process_frame
		reply = client.quote_plot_gems(request)
	return reply

func test_loopback_http() -> void:
	if not OS.is_debug_build():
		check(true, "loopback skipped outside debug")
		return
	check(server.listen(0, "127.0.0.1") == OK, "loopback stub listens")
	var port := server.get_local_port()
	var http = GodotHttp.new()
	http.timeout = 3.0
	var client = client_with(http, "http://127.0.0.1:%d" % port)
	check(http.available(), "Godot HTTPRequest transport available in SceneTree")
	var reply: Dictionary = await _await_reply(client, {"account_id": "", "offer_id": "l03_east_plot"}, 600)
	check(reply.get("status") == "ok" and reply.get("quote_id") == QUOTE and int(reply.get("gems", 0)) == 5, "real HTTPRequest round trip through auth and gateway")
	var lines := seen.map(func(row): return row.line)
	check(lines.size() == 2 and lines[0].begins_with("POST /auth/v1/signup") and lines[1].begins_with("POST /functions/v1/w1-account-gateway"), "anonymous sign-in precedes the gateway call")
	check(seen.size() == 2 and JSON.parse_string(seen[1].body) == {"action": "quote_plot_gems", "account_id": GUEST, "offer_id": "l03_east_plot"}, "wire body exact")
	check(root.get_children().filter(func(node): return node is HTTPRequest).is_empty(), "HTTPRequest nodes freed")
	server.stop()
	# Nothing listens now: connection refused -> Retry, not a hang.
	var closed = client_with(http, "http://127.0.0.1:%d" % port)
	var refused: Dictionary = await _await_reply(closed, {"account_id": "", "offer_id": "l03_east_plot"}, 600)
	check(refused.get("status") == "retry" and refused.get("error") in ["network_unavailable", "timeout"], "refused connection -> Retry")
	for frame in 3: await process_frame
