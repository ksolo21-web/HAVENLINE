extends SceneTree
## Run from a temporary directory against the debug or release pack.
const Fixture := "res://tests/field_test_grant_adapter.gd"
const Table := "res://tests/data/w1_level_complete_grants.json"
const Seam := "res://field_level_complete_grants.gd"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)

func _request(level: int, action: String, salt := "") -> Dictionary:
	var hash := ("fixture-%.3s-%d" % [salt, level]).sha256_text()
	return {
		"account_id": "test-local", "level": level, "exit_receipt_hash": hash,
		"idempotency_key": "%s:test-local:%d:%s" % [action, level, hash], "client_revision": "fixture"
	}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var factory := load(Seam) as GDScript
	var backend = factory.create()
	if "--probe-direct" in args:
		var direct = (load(Fixture) as GDScript).new()
		check(not direct.is_test() and direct.confirm_level_complete(_request(1, "level_complete")).status == "rejected", "The untagged adapter cannot confirm.")
	elif "--tagged" in args:
		check(OS.has_feature("havenline_test_grant") and backend.is_test(), "Tagged debug preset must activate only the fixture.")
		if backend.is_test():
			for level: int in range(1, 11):
				var request := _request(level, "level_complete")
				var receipt: Dictionary = backend.confirm_level_complete(request)
				check(receipt == backend.confirm_level_complete(request), "Replay must return one grant receipt.")
				var labels: Array = receipt.get("grants", []).map(func(grant): return grant.label)
				match level:
					1: check(labels == ["Hearthkeeper"], "L1 title only.")
					2: check("Dog" not in labels, "L2 has no dog.")
					3: check(labels == ["Dog", "Camp pennant"] and receipt.grants[0].id == "pet_dog", "L3 Guardian dog cache.")
					7: check(labels == ["Owl", "5-min token", "Belt Boss"] and receipt.grants[0].id == "pet_owl", "L7 owl cache.")
					10: check(labels == ["30-min token", "Gems", "Hearthkeeper II", "Camp banner", "First Hearth furnishings set"] and receipt.grants[1].qty == 3, "L10 chapter chest has no pet.")
				var admission := _request(level, "admit_next_level")
				var admitted: Dictionary = backend.admit_next_level(admission)
				check(admitted.get("next_level_admitted") == true and admitted == backend.admit_next_level(admission), "Replay must return one admission.")
			for level: int in range(11, 51):
				var row: Dictionary = backend.rows[str(level)]
				var labels: Array = row.grants.map(func(grant): return grant.label)
				match level:
					30: check(labels == ["4-hour token", "Gems", "Truck paint", "Crew outfit set", "Long Road trail kit"], "Chapter 3 replacement contents.")
					20, 40: check("Owl" not in labels and "Dog" not in labels, "Chapter chests have no pet.")
					50: check(not row.grants.back().world_one_redeemable, "L50 token is locked in World 1.")
				var forecast := _request(level, "level_complete")
				var forecast_admission := _request(level, "admit_next_level")
				var prior_viewing: Dictionary = backend.records.get_value("viewing", "classes", {}).duplicate(true)
				var held: Dictionary = backend.confirm_level_complete(forecast)
				var denied: Dictionary = backend.admit_next_level(forecast_admission)
				check(row.status == "pending" and held.status == "retry" and denied.status == "retry", "Pending L%d refuses confirmation and admission." % level)
				check(not held.has("grants") and not denied.has("next_level_admitted") and not backend.records.has_section_key("confirms", forecast.idempotency_key) and not backend.records.has_section_key("admits", forecast_admission.idempotency_key) and prior_viewing == backend.records.get_value("viewing", "classes", {}), "Pending L%d cannot publish receipts, rewards or seen state." % level)
			var approved := _request(1, "level_complete")
			var approved_admission := _request(1, "admit_next_level")
			backend.rows["1"].status = "pending"
			check(backend.confirm_level_complete(approved).status == "retry" and backend.admit_next_level(approved_admission).status == "retry", "A pending row cannot replay old approved receipts.")
			backend.rows["1"].erase("status")
			check(backend.confirm_level_complete(approved).status == "retry" and backend.admit_next_level(approved_admission).status == "retry", "A row missing approval cannot replay old receipts.")
			backend.rows["1"].status = "unknown"
			check(backend.confirm_level_complete(approved).status == "retry" and backend.admit_next_level(approved_admission).status == "retry", "Unrecognized approval cannot replay old receipts.")
			backend.rows.erase("10")
			check(backend.confirm_level_complete(_request(10, "level_complete", "new")).status == "retry", "Missing rows fail closed.")
			var hud_script := load("res://field_level_complete.gd") as GDScript
			check(hud_script.TEST_LABEL == "TEST GRANT — not a live server record.", "The active stand-in has a distinct HUD notice.")
	else:
		check(not OS.has_feature("havenline_test_grant") and not backend.is_test(), "Untagged release factory must fail closed.")
		check(not ResourceLoader.exists(Fixture) and not FileAccess.file_exists(Table), "Untagged release cannot reach the fixture.")
		check(backend.confirm_level_complete({}).status == "pending", "Release has no grants.")
		var release_l1 := _request(1, "level_complete")
		release_l1.account_id = backend.account_id()
		release_l1.idempotency_key = "level_complete:%s:1:%s" % [release_l1.account_id, release_l1.exit_receipt_hash]
		var confirmation: Dictionary = backend.confirm_level_complete(release_l1)
		release_l1.idempotency_key = "admit_next_level:%s:1:%s" % [release_l1.account_id, release_l1.exit_receipt_hash]
		var admission: Dictionary = backend.admit_next_level(release_l1)
		check(confirmation.status == "pending" and not confirmation.get("ok", false) and not confirmation.has("grants"), "L1 release cannot award test grants.")
		check(admission.status == "pending" and not admission.get("ok", false) and not admission.has("next_level_admitted"), "L1 release cannot use the fixture to reach Level 2.")
	print("GRANT_PACK_PROBE ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)
