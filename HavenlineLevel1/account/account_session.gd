extends RefCounted
## Supabase Auth session for the guest-first account (design:
## the W1 Google identity-link backend handoff, run 12).
##
## - bootstrap(): reload the encrypted session, refresh it when it is close to
##   expiry, or create an anonymous guest when none exists yet.
## - begin_link_google(): PKCE link-identity from the live guest session, so
##   the guest's user UUID and every row it owns stay the same.
## - begin_continue_with_google(): separate PKCE sign-in path for a second
##   phone. The result is held until an explicit commit_restore().
## - handle_callback(): accept the return-to-app URI once, on the configured
##   route, for the single outstanding transaction.
## Every result is a Dictionary with a "result" key. Tokens, codes, verifiers
## and callback queries are never printed.

signal changed(state: String)
## Emitted for every OAuth return delivered by the deep-link watcher.
signal flow_finished(outcome: Dictionary)

const Config := preload("res://account/account_config.gd")
const Http := preload("res://account/account_http.gd")
const Store := preload("res://account/account_session_store.gd")
const Pkce := preload("res://account/account_pkce.gd")

const REFRESH_MARGIN := 60
const FLOW_LIFETIME := 600
const UUID := "^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$"

var config
var http
var store
var opener := func(url: String) -> void: OS.shell_open(url)
var clock := func() -> int: return int(Time.get_unix_time_from_system())
var session := {}
var flow := {}
var pending_restore := {}
var last_error := ""
var _loaded := false
var _busy := false
var replica_adapter
var generation := 0
var signed_out := false
var _waiters: Array[Callable] = []
## Owner whose server account was found gone after a delete attempt. Lets the
## retried request_deletion report completion once the local cleanup ran.
var _gone_owner := ""

static var _shared: RefCounted

## One shared session per process, so the level gateway and the account
## screen observe the same identity.
static func shared() -> RefCounted:
	if _shared == null:
		_shared = new(Config.load_config(), preload("res://account/account_http_godot.gd").new(), Store.new())
		_shared.configure_replica()
	return _shared

func configure_replica() -> void:
	if not config.can_link(): return
	replica_adapter = preload("res://account/account_replica_gateway.gd").new(self)
	deletion_adapter = replica_adapter.erase

static func reset_shared(value: RefCounted = null) -> void:
	_shared = value

func _init(account_config, transport, session_store) -> void:
	config = account_config
	http = transport
	store = session_store

# --- state ------------------------------------------------------------------

func _load() -> void:
	if _loaded: return
	_loaded = true
	if not config.is_configured(): return
	session = store.load_session()
	if session.get("signed_out") == true:
		session = {}
		signed_out = true
	flow = store.load_flow()

func state() -> String:
	if not config.is_configured(): return "offline_unconfigured"
	_load()
	if session.is_empty(): return "signed_out"
	return "linked_google" if "google" in session.get("providers", []) else "anonymous"

func user_id() -> String:
	_load()
	return String(session.get("user_id", ""))

func access_token() -> String:
	return String(session.get("access_token", ""))

func fresh() -> bool:
	return not session.is_empty() and int(session.get("expires_at", 0)) - clock.call() > REFRESH_MARGIN

func busy() -> bool:
	return _busy

## Public link status for Settings → Account. Linked is reported only after
## Auth confirmed the provider identity on this UUID.
func describe() -> Dictionary:
	return {"state": state(), "has_flow": not flow.is_empty(), "restore_waiting": not pending_restore.is_empty(),
		"key_backing": store.backing, "config": config.describe()}

func headers(token := "") -> PackedStringArray:
	var bearer: String = token if not token.is_empty() else config.anon_key
	return PackedStringArray(["apikey: " + config.anon_key, "Authorization: Bearer " + bearer,
		"Content-Type: application/json", "Accept: application/json"])

# --- parsing ----------------------------------------------------------------

static func providers_of(user: Dictionary) -> Array:
	var names := []
	for identity in (user.get("identities", []) if user.get("identities") is Array else []):
		if identity is Dictionary and identity.get("provider") is String and not names.has(identity.provider):
			names.append(identity.provider)
	var meta: Variant = user.get("app_metadata", {})
	if meta is Dictionary and meta.get("providers") is Array:
		for name in meta.providers:
			if name is String and not names.has(name): names.append(name)
	names.erase("anonymous")
	return names

func _session_from(body: Variant) -> Dictionary:
	if not body is Dictionary: return {}
	var user: Variant = body.get("user")
	if not body.get("access_token") is String or not body.get("refresh_token") is String or not user is Dictionary: return {}
	if body.access_token.strip_edges().is_empty() or body.refresh_token.strip_edges().is_empty(): return {}
	var id := String(user.get("id", ""))
	if RegEx.create_from_string(UUID).search(id) == null: return {}
	var expires := int(body.get("expires_at", 0))
	if expires <= 0: expires = clock.call() + int(body.get("expires_in", 3600))
	return {"user_id": id, "access_token": body.access_token, "refresh_token": body.refresh_token,
		"expires_at": expires, "is_anonymous": bool(user.get("is_anonymous", false)), "providers": providers_of(user)}

static func _error_code(reply: Dictionary) -> String:
	var body: Variant = Http.json_body(reply)
	if body is Dictionary:
		for key in ["error_code", "code", "error"]:
			if body.get(key) is String and not String(body[key]).is_empty(): return body[key]
	return ""

func _store_session(next: Dictionary) -> bool:
	if not store.save_session(next): return false
	session = next
	signed_out = false
	changed.emit(state())
	return true

# --- bootstrap and refresh ----------------------------------------------------

func bootstrap(done: Callable = Callable()) -> void:
	if not config.is_configured():
		_finish(done, {"result": "offline_unconfigured"})
		return
	_load()
	if signed_out:
		_finish(done, {"result": "signed_out"})
		return
	if fresh():
		_finish(done, {"result": "ready", "state": state()})
		return
	if done.is_valid(): _waiters.append(done)
	if _busy: return
	_busy = true
	if not session.is_empty() and not String(session.get("refresh_token", "")).is_empty():
		_refresh(func(outcome: Dictionary): _settle(outcome))
	else:
		_sign_in_anonymously(func(outcome: Dictionary): _settle(outcome))

func _settle(outcome: Dictionary) -> void:
	_busy = false
	if outcome.get("account_gone", false): outcome = _drop_deleted_account(outcome)
	last_error = String(outcome.get("error", ""))
	var waiting := _waiters.duplicate()
	_waiters.clear()
	for waiter: Callable in waiting: _finish(waiter, outcome)

func _finish(done: Callable, outcome: Dictionary) -> void:
	if done.is_valid(): done.call(outcome)

func _sign_in_anonymously(done: Callable) -> void:
	_send(HTTPClient.METHOD_POST, config.auth_url("/signup"), headers(), JSON.stringify({"data": {}}), func(reply: Dictionary):
		if not reply.get("transport_ok", false):
			done.call({"result": "unavailable", "error": String(reply.get("error", "network_unavailable"))})
			return
		var next := _session_from(Http.json_body(reply)) if int(reply.code) == 200 else {}
		if next.is_empty():
			done.call({"result": "unavailable", "error": "anonymous_sign_in_failed", "code": int(reply.code)})
			return
		if not _store_session(next):
			done.call({"result":"unavailable", "error":"storage_failed"})
			return
		done.call({"result": "ready", "state": state(), "created_guest": true}))

func _refresh(done: Callable) -> void:
	var body := JSON.stringify({"refresh_token": session.refresh_token})
	_send(HTTPClient.METHOD_POST, config.auth_url("/token?grant_type=refresh_token"), headers(), body, func(reply: Dictionary):
		if not reply.get("transport_ok", false):
			done.call({"result": "unavailable", "error": String(reply.get("error", "network_unavailable"))})
			return
		var next := _session_from(Http.json_body(reply)) if int(reply.code) == 200 else {}
		if next.is_empty():
			# Never mint a replacement guest here: that would fork the save.
			var rejected := {"result": "session_invalid", "error": "refresh_rejected", "code": int(reply.code)}
			# Only a definitive "no such user or session" after a delete attempt
			# counts. Timeouts, 5xx and rate limits stay retryable.
			if _account_gone(reply) and _deletion_armed(): rejected.account_gone = true
			done.call(rejected)
			return
		if next.user_id != session.user_id:
			done.call({"result": "session_invalid", "error": "identity_changed"})
			return
		if not _store_session(next):
			done.call({"result":"unavailable", "error":"storage_failed"})
			return
		done.call({"result": "ready", "state": state(), "refreshed": true}))

## Auth answered that the user or its refresh session no longer exists.
static func _account_gone(reply: Dictionary) -> bool:
	var code := int(reply.get("code", 0))
	if code == 404 or code == 410: return true
	if code in [400, 401, 403, 422]:
		return _error_code(reply) in ["user_not_found", "invalid_grant", "refresh_token_not_found", "session_not_found"]
	return false

func _deletion_armed() -> bool:
	var owner := user_id()
	return not owner.is_empty() and store.deletion_pending() == owner

## The server deleted the account but its reply never arrived. Finish the local
## half exactly like a confirmed deletion: tokens and session gone, guest mode.
func _drop_deleted_account(outcome: Dictionary) -> Dictionary:
	var owner := user_id()
	var kept := outcome.duplicate()
	kept.erase("account_gone")
	if not store.save_session({"signed_out":true}): return kept
	generation += 1
	signed_out = true
	session = {}
	pending_restore = {}
	_clear_flow()
	store.clear_previous()
	store.clear_deletion()
	_gone_owner = owner
	changed.emit(state())
	return {"result":"signed_out", "account_deleted":true}

## Forces a refresh after a 401 from the gateway, even if the clock says the
## token is fresh.
func force_refresh(done: Callable) -> void:
	if session.is_empty() or _busy:
		done.call({"result": "unavailable", "error": "busy" if _busy else "no_session"})
		return
	session.expires_at = 0
	bootstrap(done)

func _get_user(token: String, done: Callable) -> void:
	_send(HTTPClient.METHOD_GET, config.auth_url("/user"), headers(token), "", func(reply: Dictionary):
		var body: Variant = Http.json_body(reply)
		if int(reply.get("code", 0)) == 200 and body is Dictionary and body.get("id") is String:
			done.call({"result": "ok", "user": body})
		else:
			done.call({"result": "unavailable", "error": String(reply.get("error", "")) if not reply.get("transport_ok", false) else "user_unverified"}))

# --- OAuth transactions ----------------------------------------------------------

func _flow_open() -> bool:
	_load()
	if flow.is_empty(): return false
	if int(flow.get("expires_at", 0)) <= clock.call():
		_clear_flow()
		return false
	return true

func _clear_flow() -> void:
	flow = {}
	store.clear_flow()

func _redirect_to(state_nonce: String) -> String:
	return config.redirect_uri + ("?state=" + state_nonce if config.bind_state_in_redirect else "")

func _new_flow(kind: String, diagnostics: Dictionary) -> Dictionary:
	var now: int = clock.call()
	var verifier := Pkce.new_verifier()
	return {"kind": kind, "verifier": verifier, "state": Pkce.new_state(), "guest_id": user_id(),
		"created_at": now, "expires_at": now + FLOW_LIFETIME, "diagnostics": diagnostics.duplicate(true)}

func cancel_flow() -> Dictionary:
	var had := _flow_open()
	_clear_flow()
	return {"result": "cancelled" if had else "no_pending_flow", "state": state()}

## Step A2. `diagnostics` may carry the confirmed save revision and checksum.
func begin_link_google(done: Callable, diagnostics := {}) -> void:
	if not config.can_link():
		done.call({"result": "unavailable", "error": "link_not_configured"})
		return
	if not store.linking_allowed():
		done.call({"result": "unavailable", "error": "secure_store_required"})
		return
	if _busy or _flow_open() or not pending_restore.is_empty():
		done.call({"result": "busy", "error": "flow_pending" if _flow_open() else "busy"})
		return
	if state() == "linked_google":
		done.call({"result": "already_linked", "state": state()})
		return
	bootstrap(func(outcome: Dictionary):
		if outcome.get("result") != "ready" or state() != "anonymous":
			done.call({"result": "unavailable", "error": String(outcome.get("error", "guest_session_required"))})
			return
		var next := _new_flow("link", diagnostics)
		var query := Pkce.encode_query({"provider": "google", "redirect_to": _redirect_to(next.state),
			"skip_http_redirect": "true", "code_challenge": Pkce.challenge(next.verifier), "code_challenge_method": "s256"})
		_send(HTTPClient.METHOD_GET, config.auth_url("/user/identities/authorize?" + query), headers(access_token()), "", func(reply: Dictionary):
			var body: Variant = Http.json_body(reply)
			var url := String(body.get("url", "")) if body is Dictionary else ""
			if int(reply.get("code", 0)) != 200 or not _consent_url_ok(url):
				var code := _error_code(reply)
				if code == "identity_already_exists":
					done.call(_conflict(code))
				else:
					done.call({"result": "unavailable", "error": code if not code.is_empty() else String(reply.get("error", "link_start_failed"))})
				return
			if not store.save_flow(next):
				done.call({"result":"unavailable", "error":"storage_failed"})
				return
			flow = next
			opener.call(url)
			done.call({"result": "opened", "kind": "link"})))

## Step B1. A separate path; it never upgrades or replaces the local guest.
func begin_continue_with_google(done: Callable) -> void:
	if not config.is_configured() or config.redirect_uri.is_empty() or not config.google_link_enabled:
		done.call({"result": "unavailable", "error": "link_not_configured"})
		return
	if _busy or _flow_open() or not pending_restore.is_empty():
		done.call({"result": "busy", "error": "flow_pending" if _flow_open() else "busy"})
		return
	if not store.linking_allowed():
		done.call({"result":"unavailable", "error":"secure_store_required"})
		return
	var next := _new_flow("restore", {})
	var query := Pkce.encode_query({"provider": "google", "redirect_to": _redirect_to(next.state),
		"code_challenge": Pkce.challenge(next.verifier), "code_challenge_method": "s256"})
	if not store.save_flow(next):
		done.call({"result":"unavailable", "error":"storage_failed"})
		return
	flow = next
	opener.call(config.auth_url("/authorize?" + query))
	done.call({"result": "opened", "kind": "restore"})

func _consent_url_ok(url: String) -> bool:
	return url.begins_with("https://") or (not config.supabase_url.is_empty() and url.begins_with(config.supabase_url + "/"))

func _conflict(reason: String) -> Dictionary:
	return {"result": "conflict", "reason": reason, "state": state(), "guest_preserved": not session.is_empty(),
		"choices": ["keep_guest", "continue_with_google"]}

## Entry point for the platform deep-link watcher.
func deliver_callback(uri: String) -> void:
	handle_callback(uri, func(outcome: Dictionary): flow_finished.emit(outcome))

func handle_callback(uri: String, done: Callable) -> void:
	var parsed := Pkce.parse_callback(uri, config.redirect_uri)
	if not parsed.ok:
		done.call({"result": "ignored", "reason": "wrong_route"})
		return
	if not _flow_open():
		done.call({"result": "ignored", "reason": "no_pending_flow"})
		return
	var params: Dictionary = parsed.params
	# Default config requires the callback to echo this transaction's nonce.
	# A missing or mismatched `state` is ignored and the real flow is kept, so
	# a forged return cannot consume or cancel the pending transaction.
	if config.bind_state_in_redirect and (String(flow.get("state", "")).is_empty() or String(params.get("state", "")) != String(flow.state)):
		done.call({"result": "ignored", "reason": "state_mismatch"})
		return
	var current := flow.duplicate(true)
	# Consume the transaction before any exchange: an OAuth code is never retried.
	_clear_flow()
	var error_code := String(params.get("error_code", ""))
	var error_text := String(params.get("error", ""))
	var description := String(params.get("error_description", "")).to_lower()
	if not error_code.is_empty() or not error_text.is_empty():
		if error_code == "identity_already_exists" or description.contains("already linked") or description.contains("already exists"):
			done.call(_conflict("identity_already_exists"))
		elif error_text == "access_denied" or error_code == "access_denied":
			done.call({"result": "cancelled", "state": state(), "guest_preserved": not session.is_empty()})
		else:
			done.call({"result": "failed", "error": error_code if not error_code.is_empty() else error_text, "state": state()})
		return
	var code := String(params.get("code", ""))
	if code.is_empty():
		done.call({"result": "failed", "error": "invalid_callback", "state": state()})
		return
	var body := JSON.stringify({"auth_code": code, "code_verifier": current.verifier})
	_send(HTTPClient.METHOD_POST, config.auth_url("/token?grant_type=pkce"), headers(), body, func(reply: Dictionary):
		if not reply.get("transport_ok", false):
			if current.kind == "link": _recover_link(current, done)
			else: done.call({"result": "interrupted", "state": state(), "guest_preserved": not session.is_empty()})
			return
		var candidate := _session_from(Http.json_body(reply)) if int(reply.code) == 200 else {}
		if candidate.is_empty():
			var reason := _error_code(reply)
			if reason == "identity_already_exists": done.call(_conflict(reason))
			else: done.call({"result": "failed", "error": "exchange_failed", "state": state()})
			return
		_get_user(candidate.access_token, func(verified: Dictionary):
			if verified.result != "ok":
				done.call({"result": "interrupted", "error": "user_unverified", "state": state()})
				return
			var user: Dictionary = verified.user
			if user.id != candidate.user_id or "google" not in providers_of(user):
				done.call({"result":"interrupted", "error":"user_unverified"})
				return
			candidate.providers = providers_of(user)
			if current.kind == "link": _finish_link(current, candidate, user, done)
			else: _finish_restore(candidate, user, done)))

func _finish_link(current: Dictionary, candidate: Dictionary, user: Dictionary, done: Callable) -> void:
	# A3: commit only when the UUID is unchanged and Google is confirmed.
	if String(user.get("id", "")) != String(current.guest_id):
		done.call(_conflict("different_account"))
		return
	if not ("google" in candidate.providers):
		done.call({"result": "interrupted", "error": "link_unconfirmed", "state": state()})
		return
	if not _store_session(candidate):
		done.call({"result":"unavailable", "error":"storage_failed"})
		return
	done.call({"result": "linked", "state": state(), "user_id_preserved": true, "diagnostics": current.get("diagnostics", {})})

## Lost response during exchange: refresh and re-read the same guest account
## before reporting anything. Never retries the code.
func _recover_link(current: Dictionary, done: Callable) -> void:
	force_refresh(func(outcome: Dictionary):
		if outcome.get("result") != "ready":
			done.call({"result": "interrupted", "state": state(), "guest_preserved": not session.is_empty()})
			return
		_get_user(access_token(), func(verified: Dictionary):
			var user: Dictionary = verified.get("user", {})
			if verified.result == "ok" and String(user.get("id", "")) == String(current.guest_id) and "google" in providers_of(user):
				var next := session.duplicate(true)
				next.providers = providers_of(user)
				next.is_anonymous = false
				if not _store_session(next):
					done.call({"result":"unavailable", "error":"storage_failed"})
					return
				done.call({"result": "linked", "state": state(), "user_id_preserved": true, "recovered": true})
			else:
				done.call({"result": "interrupted", "state": state(), "guest_preserved": not session.is_empty()})))

## B2: an Auth identity alone is not a game account. A user that existed
## before its Google identity was attached is a linked guest; a user created
## by this sign-in has no save to restore. The server-side player probe is a
## gateway follow-up and can replace this heuristic without client changes.
static func linked_guest(user: Dictionary) -> bool:
	var created := Time.get_unix_time_from_datetime_string(String(user.get("created_at", "")).left(19))
	for identity in (user.get("identities", []) if user.get("identities") is Array else []):
		if identity is Dictionary and identity.get("provider") == "google":
			var linked := Time.get_unix_time_from_datetime_string(String(identity.get("created_at", "")).left(19))
			return created > 0 and linked > created
	return false

func _finish_restore(candidate: Dictionary, user: Dictionary, done: Callable) -> void:
	if not session.is_empty() and candidate.user_id == session.user_id:
		if not _store_session(candidate):
			done.call({"result":"unavailable", "error":"storage_failed"})
			return
		done.call({"result": "already_this_account", "state": state()})
		return
	if not linked_guest(user):
		# The provider may have created an unused Auth user. Hold nothing.
		done.call({"result": "no_linked_save", "state": state(), "guest_preserved": not session.is_empty()})
		return
	pending_restore = candidate
	done.call({"result": "restore_ready", "state": state(), "requires_confirmation": true})

## B3: explicit account context switch. The previous guest session is kept in
## its own encrypted slot; it is not signed out or deleted.
func commit_restore() -> Dictionary:
	if pending_restore.is_empty(): return {"result": "no_pending_restore"}
	if not session.is_empty() and not store.save_previous(session): return {"result":"storage_failed"}
	var next := pending_restore
	if not _store_session(next): return {"result":"storage_failed"}
	pending_restore = {}
	generation += 1
	return {"result": "switched", "state": state()}

func discard_restore() -> Dictionary:
	var had := not pending_restore.is_empty()
	pending_restore = {}
	return {"result": "discarded" if had else "no_pending_restore", "state": state()}

# A response from a prior account must never recreate a signed-out session.
func _send(method: int, url: String, fields: PackedStringArray, body: String, callback: Callable) -> void:
	var epoch := generation
	http.send(method, url, fields, body, func(reply: Dictionary):
		if epoch == generation: callback.call(reply))

func sign_out() -> Dictionary:
	_load()
	var token := access_token()
	if not store.save_session({"signed_out":true}):
		return {"result":"storage_failed"}
	generation += 1
	signed_out = true
	session = {}
	pending_restore = {}
	_clear_flow()
	store.clear_previous()
	store.clear_deletion()
	_settle({"result":"signed_out"})
	changed.emit(state())
	if not token.is_empty() and config.is_configured():
		http.send(HTTPClient.METHOD_POST, config.auth_url("/logout?scope=local"), headers(token), "", func(_reply: Dictionary): pass)
	return {"result":"signed_out"}

func resume_guest(done: Callable) -> void:
	_load()
	signed_out = false
	bootstrap(done)

# Require an explicit authenticated adapter and a durable receipt.
var deletion_adapter: Callable

func _already_deleted() -> Dictionary:
	return {"result":"deleted", "receipt":"", "already_gone":true}

func request_deletion(confirmed: bool, done: Callable) -> void:
	if not confirmed or state() != "linked_google":
		done.call({"result":"confirmation_required"})
		return
	if not deletion_adapter.is_valid():
		done.call({"result":"unsupported"})
		return
	var owner := user_id()
	var epoch := generation
	_gone_owner = ""
	bootstrap(func(auth: Dictionary):
		if auth.get("account_deleted", false):
			_gone_owner = ""
			done.call(_already_deleted())
			return
		if auth.result != "ready" or generation != epoch or owner != user_id():
			done.call({"result":"unavailable"})
			return
		# Remember that a request left this device: if its reply is lost the
		# server may have deleted the account already (next refresh will tell).
		if not store.mark_deletion(owner):
			done.call({"result":"unavailable"})
			return
		deletion_adapter.call(owner, func(reply: Dictionary):
			if _gone_owner == owner:
				_gone_owner = ""
				done.call(_already_deleted())
				return
			if epoch != generation or reply.get("owner") != owner or reply.get("status") not in ["accepted","deleted"] or not reply.get("receipt") is String or reply.receipt.is_empty():
				done.call({"result":"unconfirmed"})
				return
			if reply.status == "deleted":
				var result := sign_out()
				done.call({"result":"deleted" if result.result == "signed_out" else "deleted_cleanup_failed", "receipt":reply.receipt})
				return
			done.call({"result":"requested", "receipt":reply.receipt})))
