extends SceneTree
## Headless proof for the standalone T13 Challenge Director. No field scene.

const Guard = preload("res://tests/lifecycle_test_profile.gd")
const Director = preload("res://challenge_director.gd")

var passed := 0
var names: Array[String] = []
var failures: Array[String] = []

func _initialize() -> void:
	if not Guard.isolated(self, get_script().resource_path):
		run.call_deferred()

func check(name: String, ok: bool) -> void:
	names.append(name)
	if ok:
		passed += 1
	else:
		failures.append(name)

func fresh():
	return Director.load_default()

func policy_copy() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/challenge_director_v1.json")).duplicate(true)

func same(a, b) -> bool:
	return Director.canonical_json(a) == Director.canonical_json(b)

func near(a, b) -> bool:
	return absf(float(a) - float(b)) <= 0.001

func prog(level = 1, defense = 0, companions = 0) -> Dictionary:
	return {
		"current_level_id": level,
		"current_region_band_id": "band_opening_frozen",
		"completed_milestone_ids": ["t12.milestone.001", "t12.milestone.002"],
		"progression_intents": ["defend", "rescue"],
		"defense_strength": defense,
		"active_companion_count": companions,
	}

func success_perf() -> Dictionary:
	return {"objective_successes": 3, "objective_failures": 0, "objective_attempts": 3, "completion_time_bucket": 1}

func failure_perf() -> Dictionary:
	return {"objective_successes": 0, "objective_failures": 2, "defeats": 1, "downs": 1, "objective_attempts": 4}

func commerce() -> Dictionary:
	return {
		"owned_coats": ["coat_a190", "coat_b"],
		"purchases": 40,
		"purchase_history": ["sku_1"],
		"premium_balance": 99999,
		"vip": true,
		"vip_flag": true,
		"lifetime_spend": 12345,
		"store_visits": 80,
		"entitlements": ["ent_a", "ent_b"],
		"sku": "premium_pack",
		"billing": "ready",
		"checkout": true,
		"payer_cohort": "whale",
		"advertising_engagement": 15,
		"wallet": 4,
		"iap": true,
	}

func inject(base: Dictionary) -> Dictionary:
	var copy := base.duplicate(true)
	var extra := commerce()
	for key in extra.keys():
		copy[key] = extra[key]
	copy["nested_commerce"] = extra
	if copy.has("progression_intents") and copy["progression_intents"] is Array:
		var intents: Array = copy["progression_intents"].duplicate()
		intents.append("vip")
		intents.append("premium_balance")
		copy["progression_intents"] = intents
	return copy

func owner_auth() -> Dictionary:
	return {
		"role_id": "GAME_MASTER",
		"server_authorized": true,
		"mode": "GM_PLAY",
		"gate": "GM_CHALLENGE",
	}

func decision_ok(d: Dictionary) -> bool:
	if int(d["raid_warning_seconds"]) != 300:
		return false
	var band := int(d["challenge_band"])
	if band < 0 or band > 7:
		return false
	var threat := float(d["coefficients"]["threat_coefficient"])
	var hp := float(d["coefficients"]["hp_modifier"])
	var damage := float(d["coefficients"]["damage_modifier"])
	if not is_finite(threat) or not is_finite(hp) or not is_finite(damage):
		return false
	var recovery := int(d["coefficients"]["recovery_window_seconds"])
	if recovery < 90 or recovery >= 300:
		return false
	if str(d["reason"]).is_empty() or str(d["reason_code"]).is_empty():
		return false
	if d.has("population_cap") or d.has("deployment_cap") or d.has("actor_cap"):
		return false
	if str(d["profile_id"]) == "NORMAL":
		if threat < 0.849 or threat > 1.201:
			return false
		if hp > 1.051 or damage > 1.081:
			return false
	return true

func expect_reject(name: String, mutate: Callable) -> void:
	var policy := policy_copy()
	mutate.call(policy)
	var report: Dictionary = fresh().configure(policy)
	check(name, not bool(report["accepted"]))
	var director = fresh()
	director.configure(policy)
	for _i in 8:
		director.evaluate(prog(50), success_perf())
	var decision: Dictionary = director.evaluate(prog(50), success_perf())
	check(name + " stays safe", decision["reason_code"] == "FALLBACK_MALFORMED_POLICY" and int(decision["challenge_band"]) == 0 and near(decision["coefficients"]["threat_coefficient"], 0.85) and int(decision["raid_warning_seconds"]) == 300)

func run() -> void:
	var shipped: Dictionary = fresh().configure(policy_copy())
	check("shipped policy accepted", bool(shipped["accepted"]) and str(shipped["policy_hash"]).length() == 64)
	if not bool(shipped["accepted"]):
		print("POLICY_ERRORS ", JSON.stringify(shipped["errors"]))

	var cold_a: Dictionary = fresh().evaluate(prog(1), {})
	var cold_b: Dictionary = fresh().evaluate(prog(1), {})
	check("cold start repeats", same(cold_a, cold_b))
	check("cold start is the low band", int(cold_a["evaluation_sequence"]) == 1 and int(cold_a["challenge_band"]) == 0 and int(cold_a["raid_warning_seconds"]) == 300)
	check("cold start reason", str(cold_a["reason_code"]) == "HOLD_NEUTRAL" and str(cold_a["reason"]).length() > 12)
	check("milestone count is echoed", int(cold_a["milestone_count"]) == 2)
	check("intents are echoed in order", cold_a["accepted_intents"] == ["defend", "rescue"])

	var established_state: Dictionary = fresh().to_dict()
	established_state["challenge_band"] = 3
	established_state["evaluation_sequence"] = 4
	var established_a = Director.from_dict(established_state.duplicate(true))
	var established_b = Director.from_dict(established_state.duplicate(true))
	check("established player repeats", same(established_a.evaluate(prog(22, 1, 1), {}), established_b.evaluate(prog(22, 1, 1), {})))

	var replay_steps: Array = [
		[prog(1), {}],
		[prog(12), success_perf()],
		[prog(12), success_perf()],
		[prog(12), failure_perf()],
		[prog(40, 2, 2), {}],
	]
	var original = fresh()
	var seen: Array = []
	for step in replay_steps:
		seen.append(Director.canonical_json(original.evaluate(step[0], step[1])))
	var copy = fresh()
	var replay_ok := true
	for i in replay_steps.size():
		if Director.canonical_json(copy.evaluate(replay_steps[i][0], replay_steps[i][1])) != seen[i]:
			replay_ok = false
	check("replay sequence matches", replay_ok)

	var lived = fresh()
	lived.evaluate(prog(15), success_perf())
	lived.evaluate(prog(15), success_perf())
	var saved: Dictionary = lived.to_dict()
	var restored = Director.from_dict(saved)
	check("reload next decision", same(lived.evaluate(prog(15), {}), restored.evaluate(prog(15), {})))
	check("reload following state", same(lived.to_dict(), restored.to_dict()))

	var dirty: Dictionary = saved.duplicate(true)
	dirty["vip"] = true
	dirty["premium_balance"] = 40
	dirty["profile_id"] = "GM_CHALLENGE"
	dirty["owned_coats"] = ["coat_a190"]
	var cleaned = Director.from_dict(dirty)
	check("commerce keys stay out of saved state", not cleaned.to_dict().has("vip") and not cleaned.to_dict().has("profile_id") and not cleaned.to_dict().has("owned_coats"))
	check("dirty saved state matches the clean snapshot", same(cleaned.to_dict(), saved))

	var seeded_a = fresh()
	var seeded_b = fresh()
	seeded_a.set_replay_seed(1)
	seeded_b.set_replay_seed(99)
	check("recorded seed does not change the decision", same(seeded_a.evaluate(prog(8), success_perf()), seeded_b.evaluate(prog(8), success_perf())))
	check("recorded seeds stay on their own state", seeded_a.to_dict()["replay_seed"] == 1 and seeded_b.to_dict()["replay_seed"] == 99)

	var saturated_state: Dictionary = fresh().to_dict()
	saturated_state["evaluation_sequence"] = 2147483647
	var saturated = Director.from_dict(saturated_state)
	var saturated_decision: Dictionary = saturated.evaluate(prog(4), {})
	check("sequence saturates", int(saturated_decision["evaluation_sequence"]) == 2147483647 and int(saturated.to_dict()["evaluation_sequence"]) == 2147483647 and decision_ok(saturated_decision))

	var reordered_a := {}
	reordered_a["zzz_unknown"] = 1
	reordered_a["completed_milestone_ids"] = ["t12.milestone.002", "t12.milestone.001"]
	reordered_a["progression_intents"] = ["rescue", "defend", "not_a_real_intent"]
	reordered_a["current_region_band_id"] = "band_opening_frozen"
	reordered_a["current_level_id"] = 7
	reordered_a["defense_strength"] = 0
	reordered_a["active_companion_count"] = 0
	var reordered_b := prog(7)
	reordered_b["completed_level_ids"] = [9, 8]
	reordered_b["aaa"] = "different"
	check("reordered and unknown keys stay byte identical", same(fresh().evaluate(reordered_a, {}), fresh().evaluate(reordered_b, {})))

	var attempts_a := success_perf()
	var attempts_b := success_perf()
	attempts_b["objective_attempts"] = 99
	check("attempt count is not a score", same(fresh().evaluate(prog(6), attempts_a), fresh().evaluate(prog(6), attempts_b)))

	var clean_play := prog(18, 1, 2)
	var clean_facts := success_perf()
	var blind_a = fresh()
	var blind_b = fresh()
	check("commerce injection is byte identical", same(blind_a.evaluate(clean_play, clean_facts, {}), blind_b.evaluate(inject(clean_play), inject(clean_facts), commerce())))
	check("commerce injection stays identical on the next decision", same(blind_a.evaluate(clean_play, failure_perf()), blind_b.evaluate(inject(clean_play), inject(failure_perf()), commerce())))

	var quiet = fresh()
	var busy = fresh()
	quiet.evaluate(prog(10), {})
	quiet.evaluate(prog(10), {})
	busy.evaluate(prog(10), {"resource_objective_completions": 3})
	busy.evaluate(prog(10), {"resource_objective_completions": 3})
	check("resource completions can raise the band", int(busy.to_dict()["challenge_band"]) == int(quiet.to_dict()["challenge_band"]) + 1)

	var band_state: Dictionary = fresh().to_dict()
	band_state["challenge_band"] = 4
	band_state["steps_since_escalation"] = 2
	band_state["neutral_streak"] = 0
	var with_pets = Director.from_dict(band_state.duplicate(true))
	var without_pets = Director.from_dict(band_state.duplicate(true))
	var pet_decision: Dictionary = with_pets.evaluate(prog(20, 0, 3), {})
	var solo_decision: Dictionary = without_pets.evaluate(prog(20, 0, 0), {})
	check("companions change the decision", not same(pet_decision, solo_decision))
	check("companions stay inside the normal envelope", decision_ok(pet_decision) and decision_ok(solo_decision))
	check("companion influence is echoed without a deployment cap", int(pet_decision["companion_influence"]) == 3 and pet_decision["distinct_attacks"].has("companion_cover") and not pet_decision.has("population_cap"))
	var eased: Dictionary = Director.from_dict(band_state.duplicate(true)).evaluate(prog(20, 4, 0), {})
	var bare: Dictionary = Director.from_dict(band_state.duplicate(true)).evaluate(prog(20, 0, 0), {})
	check("earned defense eases threat", float(eased["coefficients"]["threat_coefficient"]) < float(bare["coefficients"]["threat_coefficient"]))
	check("earned defense keeps the full warning", int(eased["raid_warning_seconds"]) == 300 and int(bare["raid_warning_seconds"]) == 300)

	var low = fresh()
	var high = fresh()
	for _i in 21:
		low.evaluate(prog(1), {})
		high.evaluate(prog(50), {})
	check("quiet level 1 stays at the bottom", int(low.to_dict()["challenge_band"]) == 0)
	check("quiet level 50 walks to the top", int(high.to_dict()["challenge_band"]) == 7)
	check("quiet level 50 warning stays full", int(high.evaluate(prog(50), {})["raid_warning_seconds"]) == 300)

	var plain = fresh()
	var defended = fresh()
	var early = fresh()
	var plain_bands: Array = []
	var rise_bad := ""
	var previous_band := 0
	var previous_delta := 0
	for _i in 24:
		var stepped: Dictionary = plain.evaluate(prog(50), success_perf())
		defended.evaluate(prog(50, 4, 0), success_perf())
		early.evaluate(prog(1), success_perf())
		var band := int(stepped["challenge_band"])
		plain_bands.append(band)
		var delta := band - previous_band
		if abs(delta) > 1 and rise_bad.is_empty():
			rise_bad = "success step %d" % plain_bands.size()
		if delta == 1 and previous_delta == 1 and rise_bad.is_empty():
			rise_bad = "consecutive success rise %d" % plain_bands.size()
		if not decision_ok(stepped) and rise_bad.is_empty():
			rise_bad = "success envelope %d" % plain_bands.size()
		previous_band = band
		previous_delta = delta
	check("sustained success reaches the level 50 top", int(plain.to_dict()["challenge_band"]) == 7)
	check("sustained success never jumps or leaves the envelope" if rise_bad.is_empty() else rise_bad, rise_bad.is_empty())
	check("earned defense lowers the success ceiling", int(defended.to_dict()["challenge_band"]) == 6)
	check("level 1 success stops one step up", int(early.to_dict()["challenge_band"]) == 1)
	check("top band holds with the full warning", plain.evaluate(prog(50), success_perf())["reason_code"] == "HOLD_AT_MAX" and int(plain.evaluate(prog(50), {})["raid_warning_seconds"]) == 300)

	var outlier = fresh()
	outlier.evaluate(prog(50), {"objective_successes": 50, "objective_failures": 0})
	check("one strong window cannot spike", int(outlier.to_dict()["challenge_band"]) <= 1)

	var failing = fresh()
	for _i in 20:
		failing.evaluate(prog(50), success_perf())
	var top_band := int(failing.to_dict()["challenge_band"])
	failing.evaluate(prog(50), failure_perf())
	check("one failure window does not drop the band", int(failing.to_dict()["challenge_band"]) == top_band and top_band == 7)
	for _i in 12:
		failing.evaluate(prog(50), failure_perf())
	check("repeated failures reach the minimum", int(failing.to_dict()["challenge_band"]) == 0)
	var held_min: Dictionary = failing.evaluate(prog(50), failure_perf())
	check("minimum holds after repeated failures", held_min["reason_code"] == "HOLD_AT_MIN" and int(held_min["raid_warning_seconds"]) == 300)

	var alternating = fresh()
	for i in 20:
		alternating.evaluate(prog(50), success_perf() if i % 2 == 0 else failure_perf())
	check("alternating windows do not oscillate", int(alternating.to_dict()["challenge_band"]) == 0)

	var harsh := {"objective_failures": 2, "objective_successes": 0}
	var helped := {"objective_failures": 2, "objective_successes": 0, "recoveries": 2}
	var rescue_state: Dictionary = fresh().to_dict()
	rescue_state["challenge_band"] = 2
	rescue_state["steps_since_escalation"] = 2
	var dropped = Director.from_dict(rescue_state.duplicate(true))
	var helped_director = Director.from_dict(rescue_state.duplicate(true))
	dropped.evaluate(prog(10), harsh)
	dropped.evaluate(prog(10), harsh)
	helped_director.evaluate(prog(10), helped)
	helped_director.evaluate(prog(10), helped)
	check("recoveries keep a failure streak from dropping the band", int(dropped.to_dict()["challenge_band"]) == 1 and int(helped_director.to_dict()["challenge_band"]) == 2)

	var wild_prog := prog(5)
	wild_prog["current_level_id"] = INF
	wild_prog["defense_strength"] = NAN
	var wild_perf := {"objective_successes": INF, "objective_failures": NAN, "downs": -3}
	var wild: Dictionary = fresh().evaluate(wild_prog, wild_perf)
	check("non finite input stays inside the envelope", decision_ok(wild))
	check("non finite input is marked", wild["reason_codes"].has("INPUT_DEFAULTED"))

	var clamped: Dictionary = fresh().evaluate(prog(100), {})
	var named: Dictionary = fresh().evaluate(prog("t12.level.050"), {})
	var named_over: Dictionary = fresh().evaluate(prog("t12.level.100"), {})
	check("level 100 clamps into the fifty-level range", int(clamped["level"]) == 50 and clamped["reason_codes"].has("PROGRESSION_CLAMPED") and int(clamped["raid_warning_seconds"]) == 300)
	check("t12.level.050 is a real level 50", int(named["level"]) == 50 and not named["reason_codes"].has("PROGRESSION_CLAMPED"))
	check("t12.level.100 clamps", int(named_over["level"]) == 50 and named_over["reason_codes"].has("PROGRESSION_CLAMPED"))
	var junk := prog(3)
	junk["current_region_band_id"] = "not a band"
	var junked: Dictionary = fresh().evaluate(junk, {})
	check("unreadable region id is blank and the warning stays full", junked["source_region_band_id"] == "" and int(junked["raid_warning_seconds"]) == 300)

	var mix = fresh()
	var mix_prev := 0
	var mix_delta := 0
	var mix_bad := ""
	var patterns: Array = [success_perf(), failure_perf(), {}, success_perf(), success_perf(), failure_perf()]
	for i in 36:
		var level := 17
		if i % 5 == 0:
			level = 1
		elif i % 5 == 1:
			level = 50
		var mixed: Dictionary = mix.evaluate(prog(level, 8 if i % 7 == 0 else 0, 9 if i % 4 == 0 else 1), patterns[i % patterns.size()])
		var band := int(mixed["challenge_band"])
		var delta := band - mix_prev
		if abs(delta) > 1:
			mix_bad = "adversarial jump %d" % i
			break
		if delta == 1 and mix_delta == 1:
			mix_bad = "adversarial consecutive rise %d" % i
			break
		if not decision_ok(mixed):
			mix_bad = "adversarial envelope %d" % i
			break
		mix_prev = band
		mix_delta = delta
	check("adversarial sequence stays bounded" if mix_bad.is_empty() else mix_bad, mix_bad.is_empty())

	expect_reject("missing version", func(policy): policy.erase("policy_version"))
	expect_reject("non finite threat", func(policy): policy["normal"]["threat_max"] = INF)
	expect_reject("inverted bands", func(policy):
		policy["normal"]["band_min"] = 6
		policy["normal"]["band_max"] = 1
	)
	expect_reject("invalid step", func(policy): policy["normal"]["max_step"] = 5)
	expect_reject("negative cooldown", func(policy): policy["normal"]["escalation_cooldown"] = -3)
	expect_reject("aliased profiles", func(policy): policy["gm_challenge"]["profile_id"] = "NORMAL")
	expect_reject("missing normal profile", func(policy): policy.erase("normal"))
	expect_reject("short warning", func(policy): policy["raid_warning_seconds"] = 60)
	expect_reject("unknown policy key", func(policy): policy["premium_balance"] = 10)
	expect_reject("owner threat below contract", func(policy): policy["gm_challenge"]["threat_min"] = 1.0)
	expect_reject("stochastic policy", func(policy): policy["stochastic_selection"] = true)
	expect_reject("hundred level policy", func(policy): policy["world_level_max"] = 100)

	var risen = fresh()
	for _i in 8:
		risen.evaluate(prog(50), success_perf())
	check("play had raised the band before a bad policy", int(risen.to_dict()["challenge_band"]) > 0)
	var broken := policy_copy()
	broken.erase("policy_version")
	check("bad policy is rejected", not bool(risen.configure(broken)["accepted"]))
	check("bad policy clears the raised band", int(risen.to_dict()["challenge_band"]) == 0)
	check("a good policy loads again", bool(risen.configure(policy_copy())["accepted"]))
	risen.evaluate(prog(50), success_perf())
	risen.evaluate(prog(50), success_perf())
	check("play can rise again after the good policy returns", int(risen.to_dict()["challenge_band"]) == 1)

	var hash_mismatch: Dictionary = saved.duplicate(true)
	hash_mismatch["policy_hash"] = "deadbeef"
	hash_mismatch["challenge_band"] = 7
	var mismatched = Director.from_dict(hash_mismatch)
	var mismatch_decision: Dictionary = mismatched.evaluate(prog(50), success_perf())
	check("policy hash mismatch drops to the safe band", int(mismatched.to_dict()["challenge_band"]) == 0 and mismatched.to_dict()["policy_version"] == "challenge_director_v1_fallback")
	check("policy hash mismatch does not raise difficulty", int(mismatch_decision["challenge_band"]) == 0 and near(mismatch_decision["coefficients"]["threat_coefficient"], 0.85) and int(mismatch_decision["raid_warning_seconds"]) == 300)

	var ordered := policy_copy()
	var reversed_policy := {}
	var policy_keys: Array = ordered.keys()
	policy_keys.reverse()
	for key in policy_keys:
		reversed_policy[key] = ordered[key]
	var hash_a: Dictionary = fresh().configure(ordered)
	var hash_b: Dictionary = fresh().configure(reversed_policy)
	check("reordered policy keeps the same hash", bool(hash_a["accepted"]) and hash_a["policy_hash"] == hash_b["policy_hash"])
	var policy_a = fresh()
	var policy_b = fresh()
	policy_a.configure(ordered)
	policy_b.configure(reversed_policy)
	check("reordered policy keeps the same decision", same(policy_a.evaluate(prog(11), success_perf()), policy_b.evaluate(prog(11), success_perf())))

	var spoof := prog(10)
	spoof["profile_id"] = "GM_CHALLENGE"
	spoof["gate"] = "GM_CHALLENGE"
	spoof["role_id"] = "GAME_MASTER"
	spoof["server_authorized"] = true
	spoof["mode"] = "GM_PLAY"
	var spoofed: Dictionary = fresh().evaluate(spoof, {})
	check("normal path ignores an owner spoof", spoofed["profile_id"] == "NORMAL" and spoofed["policy_path"] == "normal" and float(spoofed["coefficients"]["threat_coefficient"]) < 1.25)

	var closed_director = fresh()
	var closed_before := Director.canonical_json(closed_director.to_dict())
	var closed_auth := owner_auth()
	closed_auth["server_authorized"] = false
	closed_auth["vip"] = true
	var rejected: Dictionary = closed_director.evaluate_gm(prog(4), success_perf(), closed_auth)
	var twin: Dictionary = fresh().evaluate(prog(4), success_perf())
	check("closed gate does not write state", Director.canonical_json(closed_director.to_dict()) == closed_before)
	check("closed gate stays on the normal profile", rejected["profile_id"] == "NORMAL" and rejected["reason_code"] == "GM_AUTH_REJECTED")
	check("closed gate uses the normal coefficients", same(rejected["coefficients"], twin["coefficients"]) and int(rejected["challenge_band"]) == int(twin["challenge_band"]))
	check("closed gate stays below the owner threat floor", float(rejected["coefficients"]["threat_coefficient"]) < 1.25)

	var admin := owner_auth()
	admin["mode"] = "GM_ADMIN"
	check("admin mode does not open the owner gate", fresh().evaluate_gm(prog(4), {}, admin)["profile_id"] == "NORMAL")
	var string_flag := owner_auth()
	string_flag["server_authorized"] = "true"
	check("a text flag does not open the owner gate", fresh().evaluate_gm(prog(4), {}, string_flag)["profile_id"] == "NORMAL")

	var owner_state: Dictionary = fresh().to_dict()
	owner_state["challenge_band"] = 7
	owner_state["steps_since_escalation"] = 2
	owner_state["neutral_streak"] = 0
	var owner = Director.from_dict(owner_state)
	var owner_before := Director.canonical_json(owner.to_dict())
	var elevated: Dictionary = owner.evaluate_gm(prog(50, 0, 0), {}, owner_auth())
	check("owner projection does not write state", Director.canonical_json(owner.to_dict()) == owner_before)
	check("owner profile is selected", elevated["profile_id"] == "GM_CHALLENGE" and elevated["policy_path"] == "gm_challenge")
	check("owner threat uses the top of 1.25 to 1.60", near(elevated["coefficients"]["threat_coefficient"], 1.6))
	check("owner health stays at or below 1.10", float(elevated["coefficients"]["hp_modifier"]) <= 1.101 and float(elevated["coefficients"]["hp_modifier"]) > 1.05)
	check("owner damage stays at or below 1.15", float(elevated["coefficients"]["damage_modifier"]) <= 1.151)
	check("owner warning stays the full five minutes", int(elevated["raid_warning_seconds"]) == 300)
	check("owner wave delay is not the warning", float(elevated["coefficients"]["wave_delay_multiplier"]) < 0.99 and int(elevated["coefficients"]["recovery_window_seconds"]) < 300)
	check("owner proof code is present", elevated["reason_codes"].has("GM_ELEVATED") and elevated["reason_codes"].has("RAID_WARNING_FULL"))
	check("owner adds one concurrent emergency", int(elevated["coefficients"]["concurrent_emergencies"]) == 1 and elevated["distinct_attacks"].has("concurrent_emergency"))
	check("owner projection repeats", same(elevated, owner.evaluate_gm(prog(50, 0, 0), {}, owner_auth())))

	var rich := owner_auth()
	rich["vip"] = true
	rich["premium_balance"] = 80
	rich["owned_coats"] = ["coat_a190"]
	var owner_blind = fresh()
	check("owner path ignores commerce fields", same(owner_blind.evaluate_gm(prog(9), success_perf(), owner_auth()), owner_blind.evaluate_gm(inject(prog(9)), inject(success_perf()), rich)))

	var touched = fresh()
	var untouched = fresh()
	touched.evaluate_gm(prog(6), success_perf(), owner_auth())
	check("normal decision after an owner call matches a clean director", same(touched.evaluate(prog(6), success_perf()), untouched.evaluate(prog(6), success_perf())))
	check("saved state after an owner call matches a clean director", same(touched.to_dict(), untouched.to_dict()))

	var switched = fresh()
	var opened: Dictionary = switched.evaluate_gm(prog(4), {}, owner_auth())
	var shut: Dictionary = switched.evaluate_gm(prog(4), {}, {})
	check("removing the gate removes the owner profile on the next call", opened["profile_id"] == "GM_CHALLENGE" and shut["profile_id"] == "NORMAL" and float(shut["coefficients"]["threat_coefficient"]) < 1.25)

	var owner_mix = fresh()
	for _i in 10:
		owner_mix.evaluate(prog(30), success_perf())
	var owner_mix_before := Director.canonical_json(owner_mix.to_dict())
	var owner_bad := ""
	for i in 8:
		var projected: Dictionary = owner_mix.evaluate_gm(prog(30, i, i), success_perf() if i % 2 == 0 else failure_perf(), owner_auth())
		var threat := float(projected["coefficients"]["threat_coefficient"])
		if projected["profile_id"] != "GM_CHALLENGE" or threat < 1.249 or threat > 1.601:
			owner_bad = "owner envelope %d" % i
			break
		if int(projected["raid_warning_seconds"]) != 300 or float(projected["coefficients"]["hp_modifier"]) > 1.101 or float(projected["coefficients"]["damage_modifier"]) > 1.151:
			owner_bad = "owner warning or modifier %d" % i
			break
	check("owner projections stay in the elevated envelope" if owner_bad.is_empty() else owner_bad, owner_bad.is_empty())
	check("owner projections leave saved state untouched", Director.canonical_json(owner_mix.to_dict()) == owner_mix_before)

	var sample: Dictionary = fresh().evaluate(prog(3, 1, 1), success_perf())
	for key in ["policy_version", "policy_hash", "policy_path", "profile_id", "evaluation_sequence", "challenge_band", "coefficients", "raid_warning_seconds", "distinct_attacks", "reason_code", "reason_codes", "reason", "source_region_band_id", "accepted_intents", "milestone_count", "level", "defense_influence", "companion_influence"]:
		check("decision field " + key, sample.has(key))
	for key in ["attack_variety", "concurrent_emergencies", "damage_modifier", "hp_modifier", "recovery_window_seconds", "threat_coefficient", "wave_delay_multiplier"]:
		check("coefficient " + key, sample["coefficients"].has(key))
	check("policy hash is 64 hex characters", str(sample["policy_hash"]).length() == 64)
	var listed: Dictionary = Director.whitelist()
	check("whitelist keeps the T12 progression fields", listed["progression"].has("current_level_id") and listed["progression"].has("current_region_band_id") and listed["progression"].has("completed_milestone_ids") and listed["progression"].has("progression_intents"))
	check("whitelist keeps defenses and companions", listed["progression"].has("defense_strength") and listed["progression"].has("active_companion_count"))
	check("whitelist keeps performance signals", listed["performance"].has("objective_successes") and listed["performance"].has("objective_failures"))
	var flags := Director.proof_flags()
	check("owner proof flags", flags.has("gm_challenge_profile_implemented") and flags.has("gm_challenge_spend_blind") and flags.has("gm_challenge_elevated_envelope_proven"))

	var source := FileAccess.get_file_as_string("res://challenge_director.gd").to_lower()
	var banned := ["purchase", "premium", "vip", "entitlement", "billing", "sku", "checkout", "wallet", "payer", "coat", "advertis", "monetiz", "iap", "store"]
	var commerce_hit := ""
	for word in banned:
		if source.find(word) >= 0:
			commerce_hit = word
			break
	check("module source has no commerce symbols" if commerce_hit.is_empty() else "module source contains " + commerce_hit, commerce_hit.is_empty())
	var clocks := ["time.get", "os.get_unix", "os.get_datetime", "randf", "randi", "randomize", "randomnumbergenerator"]
	var clock_hit := ""
	for word in clocks:
		if source.find(word) >= 0:
			clock_hit = word
			break
	if clock_hit.is_empty() and source.replace("set_replay_seed(", "").find("seed(") >= 0:
		clock_hit = "seed("
	check("module source has no clock or global random" if clock_hit.is_empty() else "module source contains " + clock_hit, clock_hit.is_empty())
	check("module does not reference the field", source.find("field_opening") < 0 and source.find("field_environment") < 0 and source.find("field_art") < 0 and source.find("field_forest") < 0 and source.find("preload(") < 0)

	print("CHALLENGE_DIRECTOR_TESTS ", JSON.stringify({
		"passed": passed,
		"failed": failures.size(),
		"failures": failures,
		"checks": names.size(),
	}))
	quit(0 if failures.is_empty() else 1)
