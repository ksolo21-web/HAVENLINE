extends SceneTree

const Fence = preload("../../../w1/online/rpc_fixture_fence.gd")
const EPOCH := 9
const REQUEST := "484564bf-4760-4191-8fb9-55fbb6bec001"
const DEVICE := "484564bf-4760-4191-8fb9-55fbb6bec002"
var checked := 0
var failures := 0

func _initialize() -> void:
	var fixture := {
		"p_request_id": REQUEST, "p_expected_revision": 0, "p_schema_version": 18,
		"p_sim_tick": 400, "p_device_id": DEVICE, "p_payload": {"fixture_progress": 3, "fixture_stock": 4},
	}
	var forms := [{}, {}, fixture, {}, {"p_confirm": true}, {}]
	var expected := [
		"public.ensure_player_profile", "public.read_cloud_save", "public.write_cloud_save",
		"public.server_now", "public.delete_my_havenline_account", "public.health_check",
	]
	for i: int in range(forms.size()):
		var result: Dictionary = Fence.inspect(i, forms[i], EPOCH, EPOCH)
		check(result.get("shape_valid") and result.get("name") == expected[i] and result.get("fixture_only") and not result.get("dispatch_allowed"), "fixture opt-in only: " + expected[i])
		check(not result.get("background_poll") and result.get("no_cache") == (i == 3), "no poll and only server time uncached: " + expected[i])
		check(not Fence.inspect(i, forms[i], EPOCH, EPOCH + 1).shape_valid, "wrong epoch: " + expected[i])
	check(not Fence.inspect(0, {}, 0, 0).shape_valid, "unverified even if zero epochs match")
	for intent: int in [-1, 6, 999]:
		check(not Fence.inspect(intent, {}, EPOCH, EPOCH).shape_valid, "extra intent rejected %d" % intent)
	check(not Fence.inspect(0, {"p_user_id": DEVICE}, EPOCH, EPOCH).shape_valid, "caller cannot supply identity")
	for args: Dictionary in [{}, {"p_confirm": false}, {"p_confirm": 1}, {"p_confirm": true, "p_user_id": DEVICE}]:
		check(not Fence.inspect(4, args, EPOCH, EPOCH).shape_valid, "deletion needs self-only bool true")
	var negatives := [
		["p_request_id", "not-a-uuid"], ["p_request_id", Fence.NIL_UUID], ["p_device_id", 1],
		["p_expected_revision", -1], ["p_expected_revision", 1.0], ["p_expected_revision", Fence.SAFE_JSON_INTEGER + 1],
		["p_schema_version", 17], ["p_sim_tick", -1], ["p_sim_tick", "3"],
		["p_payload", []], ["p_payload", {"fixture_progress": 1, "gems": 4}],
		["p_payload", {"fixture_progress": 1, "fixture_stock": 3, "vip": true}],
		["p_payload", {"fixture_progress": 1, "fixture_stock": -1}],
	]
	for row: Array in negatives:
		var invalid := fixture.duplicate(true)
		invalid[row[0]] = row[1]
		check(not Fence.inspect(2, invalid, EPOCH, EPOCH).shape_valid, "invalid fixture write: %s" % row[0])
	for field: String in fixture:
		var missing := fixture.duplicate()
		missing.erase(field)
		check(not Fence.inspect(2, missing, EPOCH, EPOCH).shape_valid, "absent fixture write field: " + field)
	print("W1 C RPC FENCE: %s (%d/%d checks; fixture only, no transport)" % ["PASS" if failures == 0 else "FAIL", checked - failures, checked])
	quit(int(failures > 0))

func check(condition: bool, label: String) -> void:
	checked += 1
	if not condition:
		failures += 1
		push_error(label)
