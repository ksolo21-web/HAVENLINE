extends "res://field_level_complete_grants.gd"
## HTTP client for the w1-account-gateway Edge function. It keeps the
## synchronous, poll-shaped interface of field_level_complete_grants.gd:
## the first call for a request starts one POST and answers
## {"status":"pending","error":"in_flight"}; later calls with the same
## request return that pending answer until the reply lands, then return the
## final reply once. Failure modes map onto the existing UI seams:
## - unconfigured / no transport -> "transport_unavailable" (unchanged
##   offline Continue path, never stuck on Retry);
## - network, timeout, 5xx, auth trouble -> status "retry" (Retry with the
##   Continue offline button beside it);
## - gateway rejections (422 / 400) -> the gateway's own rejected body.

signal reply_ready(action: String)

const Http := preload("res://account/account_http.gd")
const Session := preload("res://account/account_session.gd")
const FIELDS := {
	"quote_plot_gems": ["offer_id"],
	"confirm_plot_gems": ["offer_id", "quote_id", "gems", "idempotency_key"],
	"confirm_level_complete": ["level", "exit_receipt_hash", "client_revision", "idempotency_key"],
	"admit_next_level": ["level", "exit_receipt_hash", "client_revision", "idempotency_key"],
}
const KEY_PREFIX := {"confirm_level_complete": "level_complete", "admit_next_level": "admit_next_level"}
const RESULT_TTL := 120
const IN_FLIGHT_TTL := 30

var session
var _jobs := {}

func _init(account_session = null) -> void:
	session = account_session if account_session != null else Session.shared()

func is_test() -> bool:
	return false

func account_id() -> String:
	var current: String = session.state()
	if current == "offline_unconfigured": return ""
	if not session.fresh() and not session.busy(): session.bootstrap()
	return session.user_id() if current in ["anonymous", "linked_google"] else ""

func confirm_level_complete(request: Dictionary) -> Dictionary:
	return _call("confirm_level_complete", request)

func admit_next_level(request: Dictionary) -> Dictionary:
	return _call("admit_next_level", request)

func quote_plot_gems(request: Dictionary) -> Dictionary:
	return _call("quote_plot_gems", request)

func confirm_plot_gems(request: Dictionary) -> Dictionary:
	return _call("confirm_plot_gems", request)

static func unavailable() -> Dictionary:
	return {"status": "pending", "ok": false, "error": "transport_unavailable"}

static func retry(error: String) -> Dictionary:
	return {"status": "retry", "ok": false, "error": error}

func _call(action: String, request: Dictionary) -> Dictionary:
	if not session.config.is_configured() or not session.http.available(): return unavailable()
	var now := int(Time.get_unix_time_from_system())
	for stale in _jobs.keys():
		var job: Dictionary = _jobs[stale]
		if now - int(job.at) > (RESULT_TTL if job.done else IN_FLIGHT_TTL): _jobs.erase(stale)
	var key := str(session.generation) + "|" + action + "|" + JSON.stringify(request, "", true)
	if _jobs.has(key):
		var job: Dictionary = _jobs[key]
		if not job.done: return {"status": "pending", "ok": false, "error": "in_flight"}
		_jobs.erase(key)
		return job.result
	_jobs[key] = {"done": false, "at": now, "result": {}}
	session.bootstrap(func(outcome: Dictionary):
		if outcome.get("result") != "ready":
			_complete(key, action, retry(String(outcome.get("error", "session_unavailable"))))
			return
		_post(key, action, request, false))
	# A synchronous transport (tests, cached failure) may already be done.
	return _call(action, request) if _jobs.has(key) and _jobs[key].done else {"status": "pending", "ok": false, "error": "in_flight"}

## Builds the exact gateway envelope: action, account_id and the action's
## allowlisted fields. A request built before the guest session existed
## carries an empty account; its key is rebuilt for the verified account.
func envelope(action: String, request: Dictionary) -> Dictionary:
	var account := String(request.get("account_id", ""))
	var verified: String = session.user_id()
	if account.is_empty(): account = verified
	var body := {"action": action, "account_id": account}
	for field: String in FIELDS[action]:
		if request.has(field): body[field] = request[field]
	if String(request.get("account_id", "")).is_empty():
		if KEY_PREFIX.has(action):
			body.idempotency_key = "%s:%s:%d:%s" % [KEY_PREFIX[action], account, int(request.get("level", 0)), String(request.get("exit_receipt_hash", ""))]
		elif action == "confirm_plot_gems":
			body.idempotency_key = "plot_gems:%s:%s" % [account, String(request.get("offer_id", ""))]
	return body

func _post(key: String, action: String, request: Dictionary, retried: bool) -> void:
	if not key.begins_with(str(session.generation) + "|"): return
	var account := String(request.get("account_id", ""))
	if not account.is_empty() and account != session.user_id():
		# Identity is uncertain; suspend writes rather than post another account.
		_complete(key, action, retry("account_changed"))
		return
	var body := JSON.stringify(envelope(action, request))
	session.http.send(HTTPClient.METHOD_POST, session.config.gateway_url(), session.headers(session.access_token()), body, func(reply: Dictionary):
		if not key.begins_with(str(session.generation) + "|"): return
		if not reply.get("transport_ok", false):
			_complete(key, action, retry(String(reply.get("error", "network_unavailable"))))
			return
		var code := int(reply.get("code", 0))
		var parsed: Variant = Http.parse_json(String(reply.get("body", "")))
		var answer: Dictionary = parsed if parsed is Dictionary else {}
		if code == 401 and not retried:
			session.force_refresh(func(outcome: Dictionary):
				if outcome.get("result") == "ready": _post(key, action, request, true)
				else: _complete(key, action, retry("unauthorized")))
			return
		if code == 200 and answer.get("status") == "ok":
			answer.ok = true
			_complete(key, action, answer)
		elif code in [400, 422] and answer.get("status") == "rejected":
			_complete(key, action, answer)
		elif code == 401:
			_complete(key, action, retry("unauthorized"))
		elif code == 403:
			_complete(key, action, retry(String(answer.get("error", "forbidden"))))
		elif code >= 500 or answer.get("status") == "pending":
			_complete(key, action, retry(String(answer.get("error", "service_unavailable"))))
		else:
			_complete(key, action, retry("invalid_response")))

func _complete(key: String, action: String, result: Dictionary) -> void:
	if not _jobs.has(key): return
	_jobs[key] = {"done": true, "at": int(Time.get_unix_time_from_system()), "result": result}
	reply_ready.emit(action)
