extends SceneTree
## Account config, PKCE, encrypted session store, anonymous bootstrap and
## refresh, Google link (guest UUID kept), "Continue with Google" restore,
## and conflict handling. Deterministic: mock transport, no network.

const Config := preload("res://account/account_config.gd")
const Pkce := preload("res://account/account_pkce.gd")
const Store := preload("res://account/account_session_store.gd")
const Session := preload("res://account/account_session.gd")
const Mock := preload("res://tests/support/account_mock_transport.gd")
const Grants := preload("res://field_level_complete_grants.gd")

const GUEST := "11111111-2222-4333-8444-555555555555"
const OTHER := "99999999-8888-4777-8666-555555555555"
const THIRD := "33333333-4444-4555-8666-777777777777"
const URL := "https://example-project.supabase.test"
const KEY := "sb_publishable_TEST_ONLY_not_a_key"
const REDIRECT := "com.havenline.levelone://auth/callback"

var failures: Array[String] = []
var checks := 0
var dirs: Array[String] = []
var clock := {"now": 1_800_000_000}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)

func config(extra := {}) -> RefCounted:
	var values := {"supabase_url": URL, "anon_key": KEY, "redirect_uri": REDIRECT, "google_link_enabled": true}
	values.merge(extra, true)
	return Config.load_config(values)

func store() -> RefCounted:
	var dir := "user://account-suite-%d-%d" % [Time.get_ticks_usec(), randi()]
	dirs.append(dir)
	var value = Store.new(dir)
	value.key_override = "suite-only-key-" + str(randi())
	return value

func guest_user() -> Dictionary:
	return {"id": GUEST, "is_anonymous": true, "identities": [], "created_at": "2026-12-01T10:00:00Z"}

func linked_user(id := GUEST) -> Dictionary:
	return {"id": id, "is_anonymous": false, "created_at": "2026-12-01T10:00:00Z", "app_metadata": {"providers": ["google"]},
		"identities": [{"provider": "google", "created_at": "2026-12-02T09:30:00Z"}]}

func fresh_google_user() -> Dictionary:
	return {"id": THIRD, "is_anonymous": false, "created_at": "2026-12-11T10:00:00Z",
		"identities": [{"provider": "google", "created_at": "2026-12-11T10:00:00Z"}]}

func token(user: Dictionary, access: String, refresh: String) -> Dictionary:
	return Mock.ok(200, {"access_token": access, "refresh_token": refresh, "expires_in": 3600, "token_type": "bearer", "user": user})

func make(mock, cfg = null, st = null) -> RefCounted:
	var session = Session.new(cfg if cfg != null else config(), mock, st if st != null else store())
	session.clock = func() -> int: return clock.now
	session.opener = func(_url: String) -> void: pass
	return session

func result_of(callable: Callable) -> Dictionary:
	var box := {}
	callable.call(func(outcome: Dictionary): box.merge(outcome, true))
	return box

func header(call: Dictionary, name: String) -> String:
	for line: String in call.get("headers", PackedStringArray()):
		if line.to_lower().begins_with(name.to_lower() + ": "): return line.substr(name.length() + 2)
	return ""

## The callback a real return delivers under the default config: the code (or
## error) plus this transaction's `state` nonce.
func ret(session, query: String) -> String:
	var nonce := String(session.flow.get("state", ""))
	# A revived process has not loaded the stored flow into memory yet.
	if nonce.is_empty(): nonce = String(session.store.load_flow().get("state", ""))
	return REDIRECT + "?" + query + "&state=" + nonce.uri_encode()

func guest_session(mock) -> RefCounted:
	mock.route("POST /auth/v1/signup", token(guest_user(), "guest-access-1", "guest-refresh-1"))
	var session = make(mock)
	check(result_of(session.bootstrap).get("result") == "ready", "guest bootstrap ready")
	return session

func run() -> void:
	test_account_lifecycle()
	test_replica_http()
	test_deletion_lost_reply()
	test_config()
	test_pkce()
	test_store()
	test_bootstrap_and_refresh()
	test_link_preserves_guest()
	test_link_conflicts_and_cancel()
	test_link_lost_ack_recovery()
	test_continue_with_google()
	test_factory_offline_default()
	for dir in dirs: _remove(dir)
	print("ACCOUNT_SESSION checks=%d failures=%s" % [checks, JSON.stringify(failures)])
	quit(int(not failures.is_empty()))

func _remove(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir): return
	for name in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(name))
	DirAccess.remove_absolute(dir)

const GATEWAY := "POST /functions/v1/w1-account-gateway"
const REFRESH := "POST /auth/v1/token"

func linked_replica_account(mock) -> RefCounted:
	var account = make(mock)
	account.configure_replica()
	mock.route("POST /auth/v1/signup", token(linked_user(), "test-access", "test-refresh"))
	check(result_of(account.bootstrap).result == "ready" and account.state() == "linked_google", "linked account for deletion case")
	return account

# B2 (Warden PR #193): the server may delete the account and lose the reply.
func test_deletion_lost_reply() -> void:
	var delete := func(account) -> Dictionary: return result_of(func(done): account.request_deletion(true, done))
	var unauthorized := Mock.ok(401, {"error":"unauthorized"})
	# Lost reply, then the server says the user is gone: finish the local half.
	var mock := Mock.new()
	var account = linked_replica_account(mock)
	mock.route(GATEWAY, Mock.down())
	check(delete.call(account).result == "unconfirmed" and account.state() == "linked_google" and account.store.deletion_pending() == GUEST, "lost delete reply keeps session and arms cleanup")
	mock.routes.erase(GATEWAY)
	mock.route(GATEWAY, unauthorized)
	mock.route(REFRESH, Mock.ok(400, {"error":"invalid_grant", "error_description":"Invalid Refresh Token: Refresh Token Not Found"}))
	var done: Dictionary = delete.call(account)
	check(done.result == "deleted" and done.get("already_gone") == true, "retry after server-side delete reports deleted")
	check(account.state() == "signed_out" and account.user_id().is_empty() and account.access_token().is_empty() and account.session.is_empty(), "dead session cleared in memory")
	check(account.store.load_session() == {"signed_out":true} and account.store.deletion_pending().is_empty() and not account.store.plaintext_contains("test-refresh"), "stored tokens and marker cleared")
	check(make(mock, config(), account.store).state() == "signed_out", "restart stays signed out")
	# Not-found variants and the plain next-refresh path (token expired, no retry request).
	for failure in [Mock.ok(404, {"error":"not_found"}), Mock.ok(410, "gone"), Mock.ok(403, {"error_code":"user_not_found", "msg":"User from sub claim in JWT does not exist"}), Mock.ok(400, {"error_code":"refresh_token_not_found"})]:
		var m2 := Mock.new()
		var a2 = linked_replica_account(m2)
		m2.route(GATEWAY, Mock.down())
		check(delete.call(a2).result == "unconfirmed", "variant: lost reply")
		clock.now += 7200
		m2.route(REFRESH, failure)
		var boot := result_of(a2.bootstrap)
		check(boot.result == "signed_out" and boot.get("account_deleted") == true and a2.state() == "signed_out" and a2.store.load_session() == {"signed_out":true}, "variant: next refresh clears dead session")
		clock.now -= 7200
	# Transient failures never clear a session, even with a delete attempt armed.
	var m3 := Mock.new()
	var a3 = linked_replica_account(m3)
	m3.route(GATEWAY, Mock.down())
	check(delete.call(a3).result == "unconfirmed", "transient: lost reply")
	m3.routes.erase(GATEWAY)
	m3.route(GATEWAY, unauthorized)
	for transient in [Mock.down("timeout"), Mock.ok(500, {"error":"server_error"}), Mock.ok(503, "unavailable"), Mock.ok(429, {"error":"over_request_rate_limit"}), Mock.ok(200, "not json")]:
		m3.routes.erase(REFRESH)
		m3.route(REFRESH, transient)
		check(delete.call(a3).result in ["unconfirmed", "unavailable"] and a3.state() == "linked_google" and a3.user_id() == GUEST and a3.store.load_session().get("refresh_token") == "test-refresh" and a3.store.deletion_pending() == GUEST, "transient failure keeps session and retries")
	m3.routes.erase(REFRESH)
	m3.route(REFRESH, Mock.ok(400, {"error":"invalid_grant"}))
	check(delete.call(a3).result == "deleted" and a3.state() == "signed_out", "retry after transient errors still completes")
	# No delete attempt: a rejected refresh alone is not proof the account is gone.
	var m4 := Mock.new()
	var a4 = linked_replica_account(m4)
	clock.now += 7200
	m4.route(REFRESH, Mock.ok(400, {"error":"invalid_grant"}))
	var plain := result_of(a4.bootstrap)
	clock.now -= 7200
	check(plain.result == "session_invalid" and a4.state() == "linked_google" and a4.store.load_session().get("refresh_token") == "test-refresh", "refresh rejection without a delete attempt keeps session")
	# Confirmed deletion also leaves no marker.
	var m5 := Mock.new()
	var a5 = linked_replica_account(m5)
	m5.route(GATEWAY, Mock.ok(200, {"owner":GUEST, "receipt":"r1", "status":"deleted"}))
	check(delete.call(a5).result == "deleted" and a5.store.deletion_pending().is_empty() and a5.state() == "signed_out", "confirmed deletion clears marker")

func test_config() -> void:
	var empty = Config.load_config({})
	check(not empty.is_configured() and not empty.can_link(), "empty config is offline")
	check(empty.gateway_path == "/functions/v1/w1-account-gateway", "default gateway path")
	var cfg = config()
	check(cfg.is_configured() and cfg.can_link(), "public config configures client")
	check(cfg.gateway_url() == URL + "/functions/v1/w1-account-gateway", "gateway URL")
	check(cfg.redirect_parts() == {"scheme": "com.havenline.levelone", "host": "auth", "path": "/callback"}, "redirect parts")
	var service_jwt := "e30." + Marshalls.utf8_to_base64(JSON.stringify({"role": "service_role"})).replace("=", "") + ".sig"
	for secret in ["sb_secret_TEST_ONLY", service_jwt]:
		var refused = config({"anon_key": secret})
		check(not refused.is_configured() and refused.anon_key.is_empty() and refused.refused == "secret_key_refused", "server key refused")
	var anon_jwt := "e30." + Marshalls.utf8_to_base64(JSON.stringify({"role": "anon"})).replace("=", "") + ".sig"
	check(config({"anon_key": anon_jwt}).is_configured(), "legacy anon JWT accepted")
	check(not config({"supabase_url": "http://example.test"}).is_configured(), "plain http refused")
	check(config({"supabase_url": "http://127.0.0.1:54321"}).is_configured() == OS.is_debug_build(), "loopback http only in debug")
	for bad in ["havenline://*", "http://example.test/cb", "havenline://auth", "havenline://auth/callback?x=1", "javascript://x/y"]:
		check(config({"redirect_uri": bad}).redirect_uri.is_empty(), "redirect refused: " + bad)
	check(not config({"google_link_enabled": false}).can_link(), "link needs explicit enable")
	check(cfg.bind_state_in_redirect and empty.bind_state_in_redirect and Config.load_config().bind_state_in_redirect, "default config binds OAuth state")
	check(not config({"bind_state_in_redirect": false}).bind_state_in_redirect and not config({"bind_state_in_redirect": "false"}).bind_state_in_redirect, "explicit opt-out disables state binding")
	check(config({"bind_state_in_redirect": true}).bind_state_in_redirect, "explicit enable keeps state binding")
	var described: Dictionary = cfg.describe()
	check(not JSON.stringify(described).contains(KEY) and not JSON.stringify(described).contains(URL), "describe() leaks no values")

func test_pkce() -> void:
	# RFC 7636 Appendix B.
	check(Pkce.challenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk") == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM", "RFC 7636 S256 vector")
	var a := Pkce.new_verifier()
	var b := Pkce.new_verifier()
	check(Pkce.valid_verifier(a) and a.length() == 86 and a != b, "random verifier in range")
	check(not Pkce.valid_verifier("short") and not Pkce.valid_verifier("x".repeat(129)) and not Pkce.valid_verifier("a+b".repeat(20)), "invalid verifiers rejected")
	check(Pkce.new_state().length() == 32 and Pkce.new_state() != Pkce.new_state(), "state nonce")
	var cb := Pkce.parse_callback(REDIRECT + "?code=abc%20d&state=s1", REDIRECT)
	check(cb.ok and cb.params == {"code": "abc d", "state": "s1"}, "query callback parsed")
	var frag := Pkce.parse_callback(REDIRECT + "#error=server_error&error_code=identity_already_exists&error_description=Identity+is+already+linked", REDIRECT)
	check(frag.ok and frag.params.error_code == "identity_already_exists" and frag.params.error_description == "Identity is already linked", "fragment error parsed")
	for wrong in ["com.havenline.levelone://auth/callbackx?code=1", "evil://auth/callback?code=1", "com.havenline.levelone://auth/other?code=1"]:
		check(not Pkce.parse_callback(wrong, REDIRECT).ok, "wrong route rejected: " + wrong.left(30))

func test_store() -> void:
	var st = store()
	var session := {"user_id": GUEST, "access_token": "plain-token-marker", "refresh_token": "plain-refresh-marker", "expires_at": 5}
	var saved: bool = st.save_session(session)
	var loaded: Dictionary = st.load_session()
	check(saved and loaded.get("user_id") == GUEST and loaded.get("access_token") == "plain-token-marker" and int(loaded.get("expires_at", 0)) == 5, "encrypted session round trip")
	check(not st.plaintext_contains("plain-token-marker") and not st.plaintext_contains("plain-refresh-marker"), "no plaintext tokens on disk")
	var raw := FileAccess.get_file_as_bytes(st.directory.path_join(Store.SESSION_FILE))
	check(raw.size() > 4 and raw.slice(0, 4).get_string_from_ascii() == "GDEC", "session file is Godot AES-encrypted")
	st.clear_session()
	check(st.load_session().is_empty(), "session cleared")
	var fallback = Store.new(st.directory)
	check(fallback.save_flow({"kind": "link"}) and fallback.load_flow() == {"kind": "link"} and fallback.backing == "install_fallback", "install fallback key works off-device")
	check(Store.new(st.directory).load_flow() == {"kind": "link"}, "fallback key stable across instances")
	check(fallback.linking_allowed() == (OS.get_name() != "Android"), "Android linking requires Keystore backing")

func test_bootstrap_and_refresh() -> void:
	var offline = make(Mock.new(), Config.load_config({}))
	check(offline.state() == "offline_unconfigured" and result_of(offline.bootstrap).result == "offline_unconfigured", "unconfigured bootstrap is offline")
	check(offline.http.calls.is_empty(), "unconfigured makes no calls")
	var mock = Mock.new()
	var session = guest_session(mock)
	var signup: Dictionary = mock.last("POST /auth/v1/signup")
	check(session.state() == "anonymous" and session.user_id() == GUEST, "anonymous guest session")
	check(header(signup, "apikey") == KEY and JSON.parse_string(signup.body) == {"data": {}}, "anonymous sign-in contract")
	check(result_of(session.bootstrap).result == "ready" and mock.count("POST /auth/v1/signup") == 1, "fresh session reused")
	# Reload from disk in a new process.
	var reloaded = make(mock, null, session.store)
	check(reloaded.state() == "anonymous" and reloaded.user_id() == GUEST and reloaded.access_token() == "guest-access-1", "session reloads from encrypted store")
	# Near expiry -> refresh, same UUID.
	clock.now += 3600
	mock.route("POST /auth/v1/token", token(guest_user(), "guest-access-2", "guest-refresh-2"))
	check(result_of(reloaded.bootstrap).get("refreshed", false) and reloaded.access_token() == "guest-access-2", "token refreshed near expiry")
	var refresh_call: Dictionary = mock.last("POST /auth/v1/token")
	check(refresh_call.query == "grant_type=refresh_token" and JSON.parse_string(refresh_call.body) == {"refresh_token": "guest-refresh-1"}, "refresh contract")
	# Revoked refresh never mints a second guest.
	clock.now += 3600
	var revoked = Mock.new()
	revoked.route("POST /auth/v1/token", Mock.ok(400, {"error_code": "refresh_token_not_found"}))
	var held = make(revoked, null, reloaded.store)
	check(result_of(held.bootstrap).result == "session_invalid" and revoked.count("POST /auth/v1/signup") == 0 and held.user_id() == GUEST, "revoked refresh keeps guest, no new guest")
	# Offline refresh keeps the session.
	var down = Mock.new()
	down.offline = true
	var offline_session = make(down, null, reloaded.store)
	check(result_of(offline_session.bootstrap).result == "unavailable" and offline_session.user_id() == GUEST, "offline refresh keeps guest")
	clock.now = 1_800_000_000

## The verifier stored with the flow is consumed by the callback, so recover
## the challenge sent at authorize time and compare against it instead.
func start_link(session, mock) -> Dictionary:
	mock.route("GET /auth/v1/user/identities/authorize", Mock.ok(200, {"url": "https://accounts.google.test/o/oauth2/auth?client=public"}))
	var opened := []
	session.opener = func(url: String) -> void: opened.append(url)
	var started := result_of(session.begin_link_google)
	started.opened = opened
	return started

func test_link_preserves_guest() -> void:
	var mock = Mock.new()
	var session = guest_session(mock)
	var started := start_link(session, mock)
	check(started.result == "opened" and started.opened == ["https://accounts.google.test/o/oauth2/auth?client=public"], "link opens consent in external browser")
	var authorize: Dictionary = mock.last("GET /auth/v1/user/identities/authorize")
	var q := Pkce.parse_params(authorize.query)
	var flow: Dictionary = session.store.load_flow()
	check(header(authorize, "Authorization") == "Bearer guest-access-1", "link uses the live guest session")
	check(q.provider == "google" and q.redirect_to == REDIRECT + "?state=" + String(flow.state) and q.skip_http_redirect == "true" and q.code_challenge_method == "s256", "link-identity query carries state by default")
	check(q.code_challenge == Pkce.challenge(flow.verifier) and Pkce.valid_verifier(flow.verifier) and flow.guest_id == GUEST, "challenge bound to stored verifier")
	check(not q.has("code_verifier") and not authorize.url.contains(flow.verifier), "verifier never leaves the device before exchange")
	check(result_of(session.begin_link_google).get("error") == "flow_pending", "one outstanding transaction")
	check(result_of(func(done): session.handle_callback("evil://auth/callback?code=x", done)).reason == "wrong_route", "foreign route ignored")
	mock.route("POST /auth/v1/token", token(linked_user(), "linked-access-1", "linked-refresh-1"))
	mock.route("GET /auth/v1/user", Mock.ok(200, linked_user()))
	var linked := result_of(func(done): session.handle_callback(ret(session, "code=auth-code-1"), done))
	var exchange: Dictionary = mock.last("POST /auth/v1/token")
	check(exchange.query == "grant_type=pkce" and JSON.parse_string(exchange.body) == {"auth_code": "auth-code-1", "code_verifier": flow.verifier}, "PKCE exchange contract")
	check(linked.result == "linked" and linked.user_id_preserved and session.user_id() == GUEST and session.state() == "linked_google", "guest UUID preserved after link")
	check(header(mock.last("GET /auth/v1/user"), "Authorization") == "Bearer linked-access-1", "returned user verified with new session")
	check(session.store.load_flow().is_empty() and session.store.load_session().user_id == GUEST, "flow retired, linked session stored")
	var dup := result_of(func(done): session.handle_callback(REDIRECT + "?code=auth-code-1", done))
	check(dup.result == "ignored" and dup.reason == "no_pending_flow" and mock.count("POST /auth/v1/token") == 1, "duplicate return ignored, code not re-exchanged")
	check(result_of(session.begin_link_google).result == "already_linked", "same Google already linked to this guest")
	# Process death: the stored flow survives and a new process completes it.
	var mock2 = Mock.new()
	var guest2 = guest_session(mock2)
	start_link(guest2, mock2)
	var revived = make(mock2, null, guest2.store)
	mock2.route("POST /auth/v1/token", token(linked_user(), "linked-access-2", "linked-refresh-2"))
	mock2.route("GET /auth/v1/user", Mock.ok(200, linked_user()))
	check(result_of(func(done): revived.handle_callback(ret(revived, "code=c2"), done)).result == "linked" and revived.user_id() == GUEST, "process death before callback recovers")
	# Expired flow.
	var mock3 = Mock.new()
	var guest3 = guest_session(mock3)
	start_link(guest3, mock3)
	clock.now += 601
	check(result_of(func(done): guest3.handle_callback(REDIRECT + "?code=c3", done)).reason == "no_pending_flow" and mock3.count("POST /auth/v1/token") == 0, "expired flow rejected")
	clock.now = 1_800_000_000
	# Default config: state is required on the OAuth callback.
	var mock4 = Mock.new()
	mock4.route("POST /auth/v1/signup", token(guest_user(), "g4", "r4"))
	var bound = make(mock4)
	result_of(bound.bootstrap)
	start_link(bound, mock4)
	var nonce: String = bound.flow.state
	var verifier4: String = bound.flow.verifier
	check(bound.config.bind_state_in_redirect and nonce.length() == 32, "default link flow has a state nonce")
	check(Pkce.parse_params(mock4.last("GET /auth/v1/user/identities/authorize").query).redirect_to == REDIRECT + "?state=" + nonce, "state rides in redirect by default")
	mock4.route("POST /auth/v1/token", token(linked_user(), "linked-access-4", "linked-refresh-4"))
	mock4.route("GET /auth/v1/user", Mock.ok(200, linked_user()))
	var forged := result_of(func(done): bound.handle_callback(REDIRECT + "?state=forged&code=c4", done))
	check(forged.result == "ignored" and forged.reason == "state_mismatch" and not bound.flow.is_empty(), "forged state ignored, flow kept")
	var missing := result_of(func(done): bound.handle_callback(REDIRECT + "?code=c4", done))
	check(missing.result == "ignored" and missing.reason == "state_mismatch" and not bound.flow.is_empty(), "missing state ignored, flow kept")
	var empty_state := result_of(func(done): bound.handle_callback(REDIRECT + "?code=c4&state=", done))
	check(empty_state.reason == "state_mismatch" and not bound.flow.is_empty(), "empty state ignored, flow kept")
	var frag_forged := result_of(func(done): bound.handle_callback(REDIRECT + "#state=forged&code=c4", done))
	check(frag_forged.reason == "state_mismatch" and not bound.flow.is_empty(), "forged fragment state ignored, flow kept")
	check(mock4.count("POST /auth/v1/token") == 0 and bound.user_id() == GUEST and bound.state() == "anonymous" and bound.store.load_session().access_token == "g4", "bad state: no exchange, guest intact")
	# The genuine return still completes after the rejected attempts.
	var good := result_of(func(done): bound.handle_callback(REDIRECT + "?code=c4&state=" + nonce, done))
	check(good.result == "linked" and good.user_id_preserved and bound.user_id() == GUEST and bound.state() == "linked_google" and mock4.count("POST /auth/v1/token") == 1, "matching state completes PKCE link")
	check(JSON.parse_string(mock4.last("POST /auth/v1/token").body).get("code_verifier") == verifier4, "matching-state link exchanges the stored verifier")
	check(bound.store.load_flow().is_empty(), "matching-state link retires flow")

	# Restore ("Continue with Google") under the default config.
	var mock5 = Mock.new()
	var phone = make(mock5)
	var opened5 := []
	phone.opener = func(url: String) -> void: opened5.append(url)
	result_of(phone.begin_continue_with_google)
	var nonce5: String = phone.flow.state
	var q5 := Pkce.parse_params(opened5[0].substr(opened5[0].find("?") + 1))
	check(q5.redirect_to == REDIRECT + "?state=" + nonce5, "restore redirect carries state by default")
	mock5.route("POST /auth/v1/token", token(linked_user(), "restored-access-5", "restored-refresh-5"))
	mock5.route("GET /auth/v1/user", Mock.ok(200, linked_user()))
	check(result_of(func(done): phone.handle_callback(REDIRECT + "?code=r5", done)).reason == "state_mismatch" and not phone.flow.is_empty(), "restore missing state ignored, flow kept")
	check(result_of(func(done): phone.handle_callback(REDIRECT + "?code=r5&state=forged", done)).reason == "state_mismatch" and not phone.flow.is_empty(), "restore forged state ignored, flow kept")
	check(mock5.count("POST /auth/v1/token") == 0 and phone.pending_restore.is_empty(), "restore bad state: no exchange")
	check(result_of(func(done): phone.handle_callback(REDIRECT + "?code=r5&state=" + nonce5, done)).result == "restore_ready" and mock5.count("POST /auth/v1/token") == 1, "restore matching state completes PKCE sign-in")

	# Explicit opt-out keeps the legacy behaviour for a callback without state.
	var mock6 = Mock.new()
	mock6.route("POST /auth/v1/signup", token(guest_user(), "g6", "r6"))
	var legacy = make(mock6, config({"bind_state_in_redirect": false}))
	result_of(legacy.bootstrap)
	start_link(legacy, mock6)
	check(Pkce.parse_params(mock6.last("GET /auth/v1/user/identities/authorize").query).redirect_to == REDIRECT, "opt-out sends bare redirect")
	mock6.route("POST /auth/v1/token", token(linked_user(), "linked-access-6", "linked-refresh-6"))
	mock6.route("GET /auth/v1/user", Mock.ok(200, linked_user()))
	check(result_of(func(done): legacy.handle_callback(REDIRECT + "?code=c6", done)).result == "linked", "opt-out accepts callback without state")

func test_link_conflicts_and_cancel() -> void:
	var mock = Mock.new()
	var session = guest_session(mock)
	start_link(session, mock)
	var conflict := result_of(func(done): session.handle_callback(ret(session, "error=server_error&error_code=identity_already_exists&error_description=Identity+is+already+linked+to+another+user"), done))
	check(conflict.result == "conflict" and conflict.reason == "identity_already_exists" and conflict.guest_preserved, "already-linked-elsewhere is a conflict")
	check(conflict.choices == ["keep_guest", "continue_with_google"] and session.state() == "anonymous" and session.user_id() == GUEST, "conflict keeps guest and offers explicit choices")
	check(mock.count("POST /auth/v1/token") == 0 and session.store.load_session().user_id == GUEST, "conflict: no exchange, stored guest intact")
	start_link(session, mock)
	var cancelled := result_of(func(done): session.handle_callback(ret(session, "error=access_denied&error_description=user+cancelled"), done))
	check(cancelled.result == "cancelled" and session.state() == "anonymous", "consent cancellation keeps guest")
	start_link(session, mock)
	check(session.cancel_flow().result == "cancelled" and session.store.load_flow().is_empty(), "explicit cancel retires flow")
	# Exchange returns a different UUID: never committed.
	start_link(session, mock)
	mock.route("POST /auth/v1/token", token(linked_user(OTHER), "other-access", "other-refresh"))
	mock.route("GET /auth/v1/user", Mock.ok(200, linked_user(OTHER)))
	var mismatch := result_of(func(done): session.handle_callback(ret(session, "code=c-other"), done))
	check(mismatch.result == "conflict" and mismatch.reason == "different_account" and session.user_id() == GUEST and session.access_token() == "guest-access-1", "UUID mismatch not committed")
	# Exchange-time conflict code.
	var mock2 = Mock.new()
	var s2 = guest_session(mock2)
	start_link(s2, mock2)
	mock2.route("POST /auth/v1/token", Mock.ok(422, {"error_code": "identity_already_exists", "msg": "Identity is already linked to another user"}))
	check(result_of(func(done): s2.handle_callback(ret(s2, "code=c5"), done)).result == "conflict" and s2.user_id() == GUEST, "exchange-time conflict keeps guest")
	# Start-time conflict and invalid exchange are not retried.
	var mock3 = Mock.new()
	var s3 = guest_session(mock3)
	mock3.route("GET /auth/v1/user/identities/authorize", Mock.ok(422, {"error_code": "identity_already_exists"}))
	check(result_of(s3.begin_link_google).result == "conflict" and s3.store.load_flow().is_empty(), "start-time conflict holds no flow")
	var mock4 = Mock.new()
	var s4 = guest_session(mock4)
	start_link(s4, mock4)
	mock4.route("POST /auth/v1/token", Mock.ok(400, {"error_code": "flow_state_not_found"}))
	check(result_of(func(done): s4.handle_callback(ret(s4, "code=bad"), done)).result == "failed" and mock4.count("POST /auth/v1/token") == 1 and s4.state() == "anonymous", "invalid exchange not retried")
	# Not linkable without config, a guest, or (on Android) Keystore backing.
	check(result_of(make(Mock.new(), config({"google_link_enabled": false})).begin_link_google).error == "link_not_configured", "link disabled by config")

func test_link_lost_ack_recovery() -> void:
	var mock = Mock.new()
	var session = guest_session(mock)
	start_link(session, mock)
	mock.route("POST /auth/v1/token", Mock.down("timeout"))
	mock.route("GET /auth/v1/user", Mock.ok(200, linked_user()))
	# The PKCE exchange is lost, then the refresh shows the same guest linked.
	mock.routes["POST /auth/v1/token"] = [Mock.down("timeout"), token(guest_user(), "guest-access-9", "guest-refresh-9")]
	var recovered := result_of(func(done): session.handle_callback(ret(session, "code=lost"), done))
	check(recovered.result == "linked" and recovered.get("recovered", false) and session.user_id() == GUEST and session.state() == "linked_google", "lost acknowledgement recovered by re-reading same account")
	var mock2 = Mock.new()
	var s2 = guest_session(mock2)
	start_link(s2, mock2)
	mock2.routes["POST /auth/v1/token"] = [Mock.down("timeout"), token(guest_user(), "g", "r")]
	mock2.route("GET /auth/v1/user", Mock.ok(200, guest_user()))
	var lost := result_of(func(done): s2.handle_callback(ret(s2, "code=lost"), done))
	check(lost.result == "interrupted" and lost.guest_preserved and s2.state() == "anonymous", "network loss during exchange preserves guest")
	var exchanges: int = mock2.calls.filter(func(call): return call.key == "POST /auth/v1/token" and call.query == "grant_type=pkce").size()
	check(exchanges == 1, "lost exchange never re-sent")

func test_continue_with_google() -> void:
	# Second phone with its own local guest.
	var mock = Mock.new()
	mock.route("POST /auth/v1/signup", token({"id": OTHER, "is_anonymous": true, "identities": []}, "phone2-guest", "phone2-refresh"))
	var phone2 = make(mock)
	result_of(phone2.bootstrap)
	var opened := []
	phone2.opener = func(url: String) -> void: opened.append(url)
	check(result_of(phone2.begin_continue_with_google).result == "opened", "continue-with-google opens")
	var q := Pkce.parse_params(opened[0].substr(opened[0].find("?") + 1))
	check(opened[0].begins_with(URL + "/auth/v1/authorize?") and q.provider == "google" and q.code_challenge_method == "s256" and q.redirect_to == REDIRECT + "?state=" + String(phone2.flow.state), "sign-in authorize URL carries state by default")
	check(q.code_challenge == Pkce.challenge(phone2.flow.verifier) and phone2.flow.kind == "restore", "restore flow bound to verifier")
	check(mock.count("GET /auth/v1/user/identities/authorize") == 0, "restore does not use link-identity")
	mock.route("POST /auth/v1/token", token(linked_user(), "restored-access", "restored-refresh"))
	mock.route("GET /auth/v1/user", Mock.ok(200, linked_user()))
	var ready := result_of(func(done): phone2.handle_callback(ret(phone2, "code=r1"), done))
	check(ready.result == "restore_ready" and ready.requires_confirmation and phone2.user_id() == OTHER, "restore held until explicit switch")
	check(phone2.store.load_session().user_id == OTHER, "local guest untouched before switch")
	check(phone2.commit_restore().result == "switched" and phone2.user_id() == GUEST and phone2.state() == "linked_google", "explicit switch opens the linked UUID")
	check(phone2.store.load_previous().user_id == OTHER, "previous local guest kept in its own slot")
	# A Google account with no linked save.
	var mock2 = Mock.new()
	mock2.route("POST /auth/v1/signup", token({"id": OTHER, "is_anonymous": true, "identities": []}, "p3", "p3r"))
	var phone3 = make(mock2)
	result_of(phone3.bootstrap)
	result_of(phone3.begin_continue_with_google)
	mock2.route("POST /auth/v1/token", token(fresh_google_user(), "new-access", "new-refresh"))
	mock2.route("GET /auth/v1/user", Mock.ok(200, fresh_google_user()))
	var none := result_of(func(done): phone3.handle_callback(ret(phone3, "code=r2"), done))
	check(none.result == "no_linked_save" and phone3.access_token() == "p3" and phone3.pending_restore.is_empty(), "no linked save: nothing created or replaced")
	check(phone3.commit_restore().result == "no_pending_restore", "no switch without a restore")
	# Fresh install with no guest: restore works without creating a guest.
	var mock3 = Mock.new()
	var phone4 = make(mock3)
	result_of(phone4.begin_continue_with_google)
	mock3.route("POST /auth/v1/token", token(linked_user(), "a", "b"))
	mock3.route("GET /auth/v1/user", Mock.ok(200, linked_user()))
	check(result_of(func(done): phone4.handle_callback(ret(phone4, "code=r3"), done)).result == "restore_ready" and mock3.count("POST /auth/v1/signup") == 0, "restore on fresh install makes no guest")
	check(phone4.discard_restore().result == "discarded" and phone4.state() == "signed_out", "restore can be declined")

func test_factory_offline_default() -> void:
	Session.reset_shared()
	var backend = Grants.create()
	check(backend.get_script() == Grants and backend.confirm_level_complete({}).error == "transport_unavailable", "unconfigured factory keeps offline seam")
	var injected = Session.new(config(), Mock.new(), store())
	Session.reset_shared(injected)
	var client = Grants.create()
	check(client.get_script() == preload("res://account/account_gateway_client.gd"), "configured factory returns gateway client")
	Session.reset_shared()

class ReplicaGateway:
	var remote := {"owner":GUEST, "revision":0, "status":"ok"}
	var writes := 0
	func read(_owner, done):
		done.call(remote.duplicate(true))
	func compare_exchange(owner, version, data, done):
		if remote.revision != version or owner != remote.owner:
			done.call({"status":"conflict"})
			return
		writes += 1
		remote.merge(data, true)
		remote.revision += 1
		done.call(remote)

func test_account_lifecycle() -> void:
	var mock := Mock.new()
	var account = make(mock)
	mock.route("POST /auth/v1/signup", token(linked_user(), "test-access", "test-refresh"))
	check(result_of(account.bootstrap).result == "ready", "mock linked account")
	check(not Pkce.parse_callback(REDIRECT + "?state=x&%73tate=y", REDIRECT).ok, "duplicate URL fields refused")
	check(not Pkce.parse_callback(REDIRECT + "?code=a#code=b", REDIRECT).ok, "ambiguous fragment refused")
	var source = preload("res://field_save.gd")
	var book = source.Inventory.new()
	check(book.configure(source.Progress.Levels.campaign_offers()), "configure offline save")
	var gateway := ReplicaGateway.new()
	var replica = preload("res://account/account_replica.gd").new(account, gateway)
	var submit := func(done): replica.sync(book, done)
	check(result_of(submit).result == "synced" and gateway.writes == 1, "guest progress seeded once")
	check(result_of(submit).result == "synced" and gateway.writes == 1, "same revision no upload")
	var old := gateway.remote.duplicate(true)
	book.collect("offline-wood", "wood")
	check(result_of(submit).result == "synced" and gateway.writes == 2, "newer local uploaded")
	gateway.remote = old
	check(result_of(submit).result == "stale_remote", "server rollback refused")
	gateway.remote.revision = 3
	check(result_of(submit).result == "restore_ready", "newer remote staged without overwriting")
	book.collect("second-wood", "wood")
	var before := JSON.stringify(book.snapshot())
	check(result_of(submit).result == "conflict" and gateway.writes == 2, "concurrent changes preserve both")
	for invalid in [null, "0", -1, 3.5, 9007199254740992]:
		gateway.remote.revision = invalid
		check(result_of(submit).result == "invalid_remote" and gateway.writes == 2, "malformed revision cannot authorize a write")
	gateway.remote.revision = 3.0
	var payload: String = gateway.remote.payload
	gateway.remote.payload = {}
	check(result_of(submit).result == "invalid_remote" and gateway.writes == 2, "unexpected payload type fails closed")
	gateway.remote.payload = payload
	gateway.remote.payload += " "
	check(result_of(submit).result == "invalid_remote" and before == JSON.stringify(book.snapshot()), "corrupt remote refused")
	check(result_of(func(done): account.request_deletion(true, done)).result == "unsupported", "no invented gateway action")
	account.deletion_adapter = func(owner, done): done.call({"owner":owner, "status":"accepted", "receipt":"test-only"})
	check(result_of(func(done): account.request_deletion(false, done)).result == "confirmation_required", "confirmation mandatory")
	check(result_of(func(done): account.request_deletion(true, done)).result == "requested", "accepted deletion receipt")
	mock.deferred = true
	mock.route("POST /auth/v1/token", token(linked_user(), "stale", "stale"))
	account.force_refresh(func(_reply): pass)
	check(account.sign_out().result == "signed_out", "local logout")
	mock.flush()
	check(account.user_id().is_empty() and make(mock, config(), account.store).state() == "signed_out", "late refresh cannot revive session")
	check(result_of(account.bootstrap).result == "signed_out" and result_of(submit).result == "offline", "no replacement identity after sign out")

func test_replica_http() -> void:
	var mock := Mock.new()
	var account = make(mock)
	account.configure_replica()
	mock.route("POST /auth/v1/signup", token(linked_user(), "test-access", "test-refresh"))
	check(result_of(account.bootstrap).result == "ready", "linked replica transport")
	var key := "POST /functions/v1/w1-account-gateway"
	var book = preload("res://field_inventory.gd").new()
	book.configure(preload("res://field_progression.gd").Levels.campaign_offers())
	var replica = preload("res://account/account_replica.gd").new(account, account.replica_adapter)
	var submit := func(done): replica.sync(book, done)
	var packet: Dictionary = replica.packet(book.snapshot())
	mock.route(key, Mock.ok(200, {"status":"ok","owner":GUEST,"revision":0}))
	mock.route(key, Mock.ok(200, {"status":"ok","owner":GUEST,"revision":1,"checksum":packet.checksum}))
	check(result_of(submit).result == "synced", "first HTTP sync")
	var write: Dictionary = JSON.parse_string(mock.calls.back().body)
	check(write.action == "write_replica" and write.revision == 0 and write.account_id == GUEST and write.payload == packet.payload, "exact CAS envelope")
	book.collect("http-wood","wood")
	mock.routes.erase(key)
	packet.merge({"status":"ok","owner":GUEST,"revision":1})
	mock.route(key,Mock.ok(200,packet))
	mock.route(key,Mock.ok(409,{"status":"conflict","owner":GUEST,"revision":2}))
	check(result_of(submit).result == "conflict", "HTTP conflict preserves local")
	mock.routes.erase(key)
	packet.revision = 2
	mock.route(key,Mock.ok(200,packet))
	check(result_of(submit).result == "conflict" and book.collected.has("http-wood"), "download staged alongside current inventory")
	mock.routes.erase(key)
	mock.route(key,Mock.down())
	var remove := func(done): account.request_deletion(true,done)
	check(result_of(remove).result == "unconfirmed" and account.state() == "linked_google", "no false success offline")
	mock.routes.erase(key)
	mock.route(key,Mock.ok(200,{"owner":GUEST,"receipt":"mock-receipt","status":"deleted"}))
	check(result_of(remove).result == "deleted" and account.state() == "signed_out", "confirmed deletion signs out")
	check(result_of(submit).result == "offline", "deleted account cannot sync")
