extends RefCounted
## Bound only for configured Google accounts. Session owns this adapter.
var session: WeakRef

func _init(owner) -> void:
	session = weakref(owner)

func read(owner: String, done: Callable) -> void:
	_post(owner, {"action":"read_replica"}, done)

func compare_exchange(owner: String, revision: int, packet: Dictionary, done: Callable) -> void:
	_post(owner, {"action":"write_replica", "revision":revision,
		"payload":packet.payload, "checksum":packet.checksum}, done)

func erase(owner: String, done: Callable) -> void:
	_post(owner, {"action":"delete_account", "confirmation":"DELETE"}, done)

func _post(owner: String, body: Dictionary, done: Callable, retry := true) -> void:
	var account = session.get_ref()
	if not account or account.state() != "linked_google" or account.user_id() != owner or not account.config.can_link():
		done.call({})
		return
	var epoch: int = account.generation
	body.account_id = owner
	account.http.send(HTTPClient.METHOD_POST, account.config.gateway_url(), account.headers(account.access_token()),
		JSON.stringify(body), func(reply: Dictionary):
			if epoch != account.generation or account.user_id() != owner or not reply.get("transport_ok", false):
				done.call({})
				return
			if retry and reply.code == 401:
				account.force_refresh(func(auth: Dictionary):
					if auth.result == "ready" and epoch == account.generation:
						_post(owner, body, done, false)
					else:
						done.call({}))
				return
			var data = preload("res://account/account_http.gd").parse_json(reply.body)
			if not data is Dictionary or data.get("owner") != owner:
				done.call({})
			elif reply.code == 409 and body.action == "write_replica" and data.get("status") == "conflict":
				done.call(data)
			elif reply.code == 200 and data.get("status") == ("deleted" if body.action == "delete_account" else "ok"):
				done.call(data)
			else:
				done.call({}))
