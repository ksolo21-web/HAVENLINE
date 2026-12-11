extends SceneTree
## The level-complete sequence on the live field with the w1-account-gateway
## client installed: a connected success confirms and admits, an in-flight
## reply is polled to completion, and a configured-but-offline phone gets
## Retry with Continue offline (never a dead end) and keeps the pending
## reward request in its save.

const Scene = preload("res://field_opening.tscn")
const Profile = preload("res://tests/lifecycle_test_profile.gd")
const Config := preload("res://account/account_config.gd")
const Store := preload("res://account/account_session_store.gd")
const Session := preload("res://account/account_session.gd")
const Client := preload("res://account/account_gateway_client.gd")
const Mock := preload("res://tests/support/account_mock_transport.gd")
const GUEST := "11111111-2222-4333-8444-555555555555"
const GATEWAY := "POST /functions/v1/w1-account-gateway"

var world
var sequence
var passed := 0
var failed := 0
var dirs: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else:
		printerr("FAIL ", label)
		failed += 1

func tick(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		sequence.advance(1.0 / 60.0)
		if i % 6 == 0: await process_frame

func completed() -> void:
	sequence.clear()
	world.settlement_loop.announced_finish = false
	var rules = world.settlement_loop.Rules
	var book = world.inventory
	book.settlement.level = 1
	book.settlement.rescued = true
	book.settlement.served = 5
	book.settlement.processed_wood = 1
	book.settlement.worker_deliveries = 1
	book.build_order.assign(rules.L1_EXIT)
	for id: String in book.build_order: book.paid[id] = book.costs[id].duplicate()
	world.camp_active = true
	world._apply_hearth(true, false)
	world.field_env.set_perimeter(3, false)

func client(mock) -> RefCounted:
	var dir := "user://account-qa-%d" % Time.get_ticks_usec()
	dirs.append(dir)
	var store = Store.new(dir)
	store.key_override = "qa-only-key"
	mock.route("POST /auth/v1/signup", Mock.ok(200, {"access_token": "qa-access", "refresh_token": "qa-refresh", "expires_in": 3600,
		"user": {"id": GUEST, "is_anonymous": true, "identities": []}}))
	var session = Session.new(Config.load_config({"supabase_url": "https://example-project.supabase.test", "anon_key": "sb_publishable_TEST_ONLY"}), mock, store)
	var value = Client.new(session)
	session.bootstrap()
	return value

func reset_level() -> void:
	sequence.clear()
	world.inventory.settlement.level = 1

func run() -> void:
	Profile.prepare_headless_fields(self)
	world = Scene.instantiate()
	root.add_child(world)
	Profile._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	sequence = world.settlement_loop.completion
	var hud = world.opening_hud
	check(sequence.backend.get_script() != Client, "unconfigured test build keeps the offline seam")

	# Connected: confirm, then admit through the gateway.
	var online = Mock.new()
	online.route(GATEWAY, func(call: Dictionary) -> Dictionary:
		var body: Dictionary = JSON.parse_string(call.body)
		if body.action == "confirm_level_complete": return Mock.ok(200, {"status": "ok", "grants": [], "sequence_seen": {}, "previously_seen": false})
		return Mock.ok(200, {"status": "ok", "next_level_admitted": true}))
	completed()
	sequence.backend = client(online)
	world.settlement_loop.check_completion()
	check(sequence.request.get("account_id") == GUEST, "request carries the verified guest UUID")
	await tick(3.7)
	check(sequence.confirmed and not sequence.local_continue and sequence.retry.is_empty(), "gateway confirmation accepted")
	check(world.enter_next_level() and world.inventory.settlement.level == 2, "gateway admission opens Level 2")
	var actions: Array = online.calls.filter(func(call): return call.key == GATEWAY).map(func(call): return JSON.parse_string(call.body).action)
	check(actions == ["confirm_level_complete", "admit_next_level"], "exactly one confirm and one admit posted")
	reset_level()

	# In flight: the sequence keeps polling until the reply lands.
	var slow = Mock.new()
	completed()
	sequence.backend = client(slow)
	slow.deferred = true
	slow.route(GATEWAY, Mock.ok(200, {"status": "ok", "grants": [], "sequence_seen": {}}))
	world.settlement_loop.check_completion()
	await tick(1.0)
	check(not sequence.confirmed and sequence.retry.is_empty() and sequence.pending_action == "level_complete", "in-flight reply keeps the sequence pending")
	check(slow.count(GATEWAY) == 1, "polling does not repost")
	slow.flush()
	await tick(0.5)
	check(sequence.confirmed, "late reply confirms on the next poll")
	reset_level()

	# Configured but offline: Retry and Continue offline, then a local exit.
	var down = Mock.new()
	completed()
	sequence.backend = client(down)
	down.offline = true
	world.settlement_loop.check_completion()
	await tick(3.7)
	check(hud.level_continue.text == "Retry" and hud.level_continue_offline.visible, "offline phone gets Retry beside Continue offline")
	check(sequence.press() and down.count(GATEWAY) == 2, "Retry re-polls the gateway once")
	await tick(0.5)
	check(sequence.retry == "level_complete" and sequence.press_offline(), "Continue offline stays available after a retry")
	check(world.inventory.settlement.level == 2 and sequence.grants.is_empty(), "offline continue grants no unconfirmed cache")
	var pending: Dictionary = world._capture_save().state.world.get(sequence.PENDING_REWARDS, {})
	check(String(pending.get("1", {}).get("exit_receipt_hash", "")).length() == 64, "save keeps the pending reward request")
	check(not JSON.stringify(world._capture_save()).contains("qa-access"), "no token in the game save")

	sequence.clear()
	await Profile.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	for dir in dirs:
		if DirAccess.dir_exists_absolute(dir):
			for name in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(name))
			DirAccess.remove_absolute(dir)
	print("ACCOUNT_GATEWAY_CONTINUE ", JSON.stringify({"passed": passed, "failed": failed}))
	quit(1 if failed else 0)
