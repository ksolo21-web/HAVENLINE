extends RefCounted
## T13 Challenge Director. Standalone pure logic. The field does not call this yet.
##
## load_default() -> director
## configure(policy) -> {accepted, errors, policy_hash}
## evaluate(progression, performance, context = {}) -> decision
## evaluate_gm(progression, performance, authorization) -> decision
## to_dict() / from_dict(data)
## set_replay_seed(seed_value) records a seed and does not draw a random number.
##
## context is discarded. Unknown keys are ignored. The owner path is evaluate_gm
## only, and that path does not write saved state. raid_warning_seconds is 300
## on every decision. Recovery and wave delay are other coefficients.

const POLICY_PATH := "res://data/challenge_director_v1.json"
const POLICY_VERSION := "challenge_director_v1"
const FALLBACK_VERSION := "challenge_director_v1_fallback"
const RAID_WARNING_SECONDS := 300.0
const SEQUENCE_MAX := 2147483647
const PROGRESSION_KEYS: Array[String] = [
	"active_companion_count",
	"completed_milestone_ids",
	"current_level_id",
	"current_region_band_id",
	"defense_strength",
	"progression_intents",
]
const PERFORMANCE_KEYS: Array[String] = [
	"abandonments",
	"completion_time_bucket",
	"defeats",
	"downs",
	"objective_attempts",
	"objective_failures",
	"objective_successes",
	"recoveries",
	"rescue_objective_completions",
	"resource_objective_completions",
]
const KNOWN_INTENTS: Array[String] = ["companion", "defend", "produce", "raid_ready", "rescue"]
const ATTACK_LABELS: Array[String] = ["gate_push", "flank", "breach_focus", "objective_pressure"]
const TOP_FIELDS: Array[String] = [
	"gm_challenge", "normal", "policy_version", "raid_warning_seconds",
	"schema_version", "stochastic_selection", "world_level_max", "world_level_min",
]
const NORMAL_FIELDS: Array[String] = [
	"attack_variety_max", "attack_variety_min", "band_max", "band_min",
	"companion_input_bound", "companion_threat_load", "damage_max", "damage_min",
	"defense_ease_max", "defense_input_bound", "defense_recovery_bonus", "defense_threat_relief",
	"escalation_cooldown", "failure_streak", "hp_max", "hp_min", "max_step",
	"neutral_return_streak", "profile_id", "recovery_window_max", "recovery_window_min",
	"success_streak", "threat_max", "threat_min",
]
const OWNER_FIELDS: Array[String] = [
	"concurrent_emergency_bonus", "damage_lift", "damage_modifier_cap", "hp_lift",
	"hp_modifier_cap", "profile_id", "raid_warning_seconds", "recovery_window_floor",
	"recovery_window_multiplier", "threat_max", "threat_min", "threat_target_multiplier",
	"wave_delay_multiplier",
]
const REASON_TEXT := {
	"HOLD_NEUTRAL": "Recent play is neutral, so the challenge holds.",
	"HOLD_HYSTERESIS": "The challenge holds until the step cooldown clears.",
	"ESCALATE_SUSTAINED_SUCCESS": "Sustained success raised the challenge by one step.",
	"DEESCALATE_REPEATED_FAILURE": "Repeated failures lowered the challenge by one step.",
	"HOLD_AT_MAX": "The challenge is already at its maximum.",
	"HOLD_AT_MIN": "The challenge is already at its minimum.",
	"RETURN_TOWARD_LEVEL": "Quiet play walked one step toward the level challenge.",
	"FALLBACK_MALFORMED_POLICY": "The challenge policy was rejected, so difficulty stays at the safe minimum.",
	"GM_AUTH_REJECTED": "The owner gate was closed, so the normal challenge stands.",
	"PROGRESSION_CLAMPED": "The level was kept inside the fifty-level range.",
	"INPUT_DEFAULTED": "An unreadable play fact used its neutral default.",
}

var policy_accepted := false
var policy_version := ""
var policy_hash := ""
var evaluation_sequence := 0
var challenge_band := 0
var consecutive_failures := 0
var consecutive_successes := 0
var neutral_streak := 0
var steps_since_escalation := 2
var last_delta := 0
var replay_seed := 0
var _tune: Dictionary = {}
var _pending_canonical: Dictionary = {}
var _pending_tune: Dictionary = {}

func _init() -> void:
	_apply_fallback(true)

static func load_default():
	var created = load("res://challenge_director.gd").new()
	created.load_policy_file(POLICY_PATH)
	return created

static func from_dict(data: Dictionary):
	var created = load_default()
	created.apply_saved_state(data)
	return created

static func whitelist() -> Dictionary:
	return {"progression": PROGRESSION_KEYS.duplicate(), "performance": PERFORMANCE_KEYS.duplicate()}

static func proof_flags() -> PackedStringArray:
	var flags := PackedStringArray()
	flags.append("gm_challenge_profile_implemented")
	flags.append("gm_challenge_spend_blind")
	flags.append("gm_challenge_elevated_envelope_proven")
	return flags

static func canonical_json(value) -> String:
	return _canon(value)

func configure(policy: Dictionary) -> Dictionary:
	var errors: Array = _validate(policy)
	if not errors.is_empty():
		_apply_fallback(true)
		return {"accepted": false, "errors": errors, "policy_hash": policy_hash}
	_install(_pending_canonical, _pending_tune)
	return {"accepted": true, "errors": [], "policy_hash": policy_hash}

func load_policy_file(path: String = POLICY_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		_apply_fallback(true)
		return {"accepted": false, "errors": ["missing_policy_file"], "policy_hash": policy_hash}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		_apply_fallback(true)
		return {"accepted": false, "errors": ["policy_not_object"], "policy_hash": policy_hash}
	return configure(parsed)

func evaluate(progression: Dictionary, performance: Dictionary, context: Dictionary = {}) -> Dictionary:
	if context.is_empty() and false:
		return {}
	var projected: Dictionary = _project(progression, performance, _snapshot())
	_write_snapshot(projected["next_state"])
	return projected["decision"]

func evaluate_gm(progression: Dictionary, performance: Dictionary, authorization: Dictionary) -> Dictionary:
	var projected: Dictionary = _project(progression, performance, _snapshot())
	if not policy_accepted:
		return projected["decision"]
	if not _gate_open(authorization):
		return _reject_gate(projected["decision"])
	return _elevate(projected["decision"])

func set_replay_seed(seed_value: int) -> void:
	replay_seed = 0 if seed_value < 0 else seed_value

func to_dict() -> Dictionary:
	return {
		"schema": "challenge_director_state_v1",
		"policy_version": policy_version,
		"policy_hash": policy_hash,
		"evaluation_sequence": evaluation_sequence,
		"challenge_band": challenge_band,
		"consecutive_failures": consecutive_failures,
		"consecutive_successes": consecutive_successes,
		"neutral_streak": neutral_streak,
		"steps_since_escalation": steps_since_escalation,
		"last_delta": last_delta,
		"replay_seed": replay_seed,
	}

func apply_saved_state(data: Dictionary) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	var incoming := ""
	if data.has("policy_hash"):
		incoming = str(data.get("policy_hash", ""))
	if incoming != "" and incoming != policy_hash:
		var seq := evaluation_sequence
		var saved_seed := replay_seed
		_apply_fallback(true)
		if data.has("evaluation_sequence"):
			seq = _wide_count(data["evaluation_sequence"], seq, SEQUENCE_MAX)
		if data.has("replay_seed"):
			saved_seed = _nonnegative(data["replay_seed"], saved_seed)
		evaluation_sequence = mini(seq, SEQUENCE_MAX)
		replay_seed = saved_seed
		challenge_band = 0
		return
	_copy_counters(data)

func _copy_counters(data: Dictionary) -> void:
	if data.has("evaluation_sequence"):
		evaluation_sequence = _wide_count(data["evaluation_sequence"], evaluation_sequence, SEQUENCE_MAX)
	if data.has("replay_seed"):
		replay_seed = _nonnegative(data["replay_seed"], replay_seed)
	if data.has("challenge_band"):
		var band := _nonnegative(data["challenge_band"], 0)
		challenge_band = clampi(band, _i("band_min"), _i("band_max")) if policy_accepted else 0
	if data.has("consecutive_failures"):
		consecutive_failures = mini(_nonnegative(data["consecutive_failures"], 0), 1000)
	if data.has("consecutive_successes"):
		consecutive_successes = mini(_nonnegative(data["consecutive_successes"], 0), 1000)
	if data.has("neutral_streak"):
		neutral_streak = mini(_nonnegative(data["neutral_streak"], 0), 1000)
	if data.has("steps_since_escalation"):
		steps_since_escalation = mini(_nonnegative(data["steps_since_escalation"], 2), SEQUENCE_MAX)
	if data.has("last_delta"):
		last_delta = _delta_value(data["last_delta"])

func _nonnegative(value, fallback: int) -> int:
	var parsed := _parse_whole(value)
	return parsed if parsed >= 0 else fallback

func _wide_count(value, fallback: int, limit: int) -> int:
	if value is bool:
		return fallback
	var number := -1
	if value is int:
		number = value
	elif value is float and is_finite(float(value)) and is_equal_approx(float(value), round(float(value))):
		number = int(round(float(value)))
	else:
		return fallback
	if number < 0 or number > limit:
		return fallback
	return number

func _delta_value(value) -> int:
	if value is int and (value == -1 or value == 0 or value == 1):
		return value
	if value is float and is_finite(value):
		for choice in [-1, 0, 1]:
			if is_equal_approx(float(value), float(choice)):
				return choice
	return 0

func _snapshot() -> Dictionary:
	return {
		"evaluation_sequence": evaluation_sequence,
		"challenge_band": challenge_band,
		"consecutive_failures": consecutive_failures,
		"consecutive_successes": consecutive_successes,
		"neutral_streak": neutral_streak,
		"steps_since_escalation": steps_since_escalation,
		"last_delta": last_delta,
		"replay_seed": replay_seed,
	}

func _write_snapshot(state: Dictionary) -> void:
	evaluation_sequence = int(state["evaluation_sequence"])
	challenge_band = int(state["challenge_band"])
	consecutive_failures = int(state["consecutive_failures"])
	consecutive_successes = int(state["consecutive_successes"])
	neutral_streak = int(state["neutral_streak"])
	steps_since_escalation = int(state["steps_since_escalation"])
	last_delta = int(state["last_delta"])
	replay_seed = int(state["replay_seed"])

func _gate_open(authorization: Dictionary) -> bool:
	if str(authorization.get("role_id", "")) != "GAME_MASTER":
		return false
	var authorized = authorization.get("server_authorized", false)
	if typeof(authorized) != TYPE_BOOL or bool(authorized) != true:
		return false
	if str(authorization.get("mode", "")) != "GM_PLAY":
		return false
	if str(authorization.get("gate", "")) != "GM_CHALLENGE":
		return false
	return true

func _project(progression: Dictionary, performance: Dictionary, state: Dictionary) -> Dictionary:
	var parsed := _parse_inputs(progression, performance)
	var next: Dictionary = state.duplicate(true)
	var band := int(next["challenge_band"])
	var reason := "HOLD_NEUTRAL"
	if not policy_accepted:
		reason = "FALLBACK_MALFORMED_POLICY"
		band = 0
		next["challenge_band"] = 0
		next["consecutive_failures"] = 0
		next["consecutive_successes"] = 0
		next["neutral_streak"] = 0
		next["last_delta"] = 0
		next["steps_since_escalation"] = 2
	else:
		band = clampi(band, _i("band_min"), _i("band_max"))
		var planned: Dictionary = _plan_step(parsed, band, next)
		reason = str(planned["reason"])
		band = int(planned["band"])
		next = planned["next"]
	if int(next["evaluation_sequence"]) < SEQUENCE_MAX:
		next["evaluation_sequence"] = int(next["evaluation_sequence"]) + 1
	var coefficients := _minimum_coefficients()
	if policy_accepted:
		coefficients = _normal_coefficients(band, int(parsed["defense"]), int(parsed["companions"]))
	return {
		"decision": _assemble(next, parsed, reason, coefficients, band),
		"next_state": next,
	}

func _plan_step(parsed: Dictionary, band: int, next: Dictionary) -> Dictionary:
	var baseline := _baseline(int(parsed["level"]))
	var ease := mini(int(parsed["defense"]), _i("defense_ease_max"))
	var resting := clampi(baseline - ease, _i("band_min"), _i("band_max"))
	var ceiling := mini(_i("band_max"), resting + 1)
	var success_score := int(parsed["success_score"])
	var failure_score := int(parsed["failure_score"])
	var success_dominant := success_score >= _i("success_streak") and success_score > failure_score
	var failure_dominant := failure_score >= 1 and failure_score > success_score
	var cs := mini(int(next["consecutive_successes"]), 1000)
	var cf := mini(int(next["consecutive_failures"]), 1000)
	var neutral := mini(int(next["neutral_streak"]), 1000)
	if failure_dominant:
		cf = mini(cf + 1, 1000)
		cs = 0
		neutral = 0
	elif success_dominant:
		cs = mini(cs + 1, 1000)
		cf = 0
		neutral = 0
	else:
		cs = 0
		cf = 0
		neutral = mini(neutral + 1, 1000)
	var steps := int(next["steps_since_escalation"])
	var cooldown := _i("escalation_cooldown")
	var desired := 0
	var reason := "HOLD_NEUTRAL"
	if failure_dominant and cf >= _i("failure_streak"):
		if band <= _i("band_min"):
			reason = "HOLD_AT_MIN"
		else:
			desired = -1
			reason = "DEESCALATE_REPEATED_FAILURE"
	elif success_dominant and cs >= _i("success_streak") and steps >= cooldown:
		if band >= _i("band_max") or band >= ceiling:
			reason = "HOLD_AT_MAX"
		else:
			desired = 1
			reason = "ESCALATE_SUSTAINED_SUCCESS"
	elif success_dominant or failure_dominant:
		reason = "HOLD_HYSTERESIS"
	elif neutral >= _i("neutral_return_streak") and band != resting:
		var toward := 1 if band < resting else -1
		if toward > 0 and steps < cooldown:
			reason = "HOLD_HYSTERESIS"
		else:
			desired = toward
			reason = "RETURN_TOWARD_LEVEL"
	desired = clampi(desired, -_i("max_step"), _i("max_step"))
	var moved := clampi(band + desired, _i("band_min"), _i("band_max"))
	if moved == band and desired != 0:
		reason = "HOLD_AT_MAX" if desired > 0 else "HOLD_AT_MIN"
		desired = 0
		moved = band
	if desired > 0:
		steps = 0
		neutral = 0
		next["last_delta"] = 1
	elif desired < 0:
		steps = mini(steps + 1, SEQUENCE_MAX)
		neutral = 0
		next["last_delta"] = -1
	else:
		steps = mini(steps + 1, SEQUENCE_MAX)
		next["last_delta"] = 0
	next["challenge_band"] = moved
	next["consecutive_failures"] = cf
	next["consecutive_successes"] = cs
	next["neutral_streak"] = neutral
	next["steps_since_escalation"] = steps
	return {"reason": reason, "band": moved, "next": next}

func _assemble(next: Dictionary, parsed: Dictionary, reason: String, coefficients: Dictionary, band: int) -> Dictionary:
	var companions := int(parsed["companions"]) if policy_accepted else 0
	return {
		"policy_version": policy_version,
		"policy_hash": policy_hash,
		"policy_path": "normal",
		"profile_id": "NORMAL",
		"evaluation_sequence": int(next["evaluation_sequence"]),
		"challenge_band": band,
		"coefficients": coefficients,
		"raid_warning_seconds": RAID_WARNING_SECONDS,
		"distinct_attacks": _attack_labels(int(coefficients["attack_variety"]), companions),
		"reason_code": reason,
		"reason_codes": _reason_codes(reason, parsed),
		"reason": str(REASON_TEXT.get(reason, "The challenge decision is ready.")),
		"source_region_band_id": str(parsed["region_id"]),
		"accepted_intents": parsed["intents"],
		"milestone_count": int(parsed["milestone_count"]),
		"level": int(parsed["level"]),
		"defense_influence": int(parsed["defense"]),
		"companion_influence": int(parsed["companions"]),
	}

func _reason_codes(primary: String, parsed: Dictionary) -> Array:
	var codes: Array = [primary]
	if bool(parsed["level_clamped"]) and primary != "PROGRESSION_CLAMPED":
		codes.append("PROGRESSION_CLAMPED")
	if bool(parsed["input_defaulted"]) and primary != "INPUT_DEFAULTED":
		codes.append("INPUT_DEFAULTED")
	if bool(parsed["defense_clamped"]):
		codes.append("DEFENSE_INFLUENCE_CLAMPED")
	if bool(parsed["companion_clamped"]):
		codes.append("COMPANION_INFLUENCE_CLAMPED")
	codes.append("RAID_WARNING_FULL")
	return codes

func _reject_gate(decision: Dictionary) -> Dictionary:
	var copy: Dictionary = decision.duplicate(true)
	copy["policy_path"] = "normal"
	copy["profile_id"] = "NORMAL"
	copy["reason_code"] = "GM_AUTH_REJECTED"
	copy["reason"] = REASON_TEXT["GM_AUTH_REJECTED"]
	var codes: Array = ["GM_AUTH_REJECTED"]
	for code in decision["reason_codes"]:
		if code == "RAID_WARNING_FULL" or code == "GM_ELEVATED" or code == decision["reason_code"]:
			continue
		codes.append(code)
	codes.append("RAID_WARNING_FULL")
	copy["reason_codes"] = codes
	copy["raid_warning_seconds"] = RAID_WARNING_SECONDS
	return copy

func _elevate(decision: Dictionary) -> Dictionary:
	var copy: Dictionary = decision.duplicate(true)
	copy["policy_path"] = "gm_challenge"
	copy["profile_id"] = "GM_CHALLENGE"
	copy["coefficients"] = _gm_coefficients(decision["coefficients"])
	var attacks: Array = []
	for label in decision["distinct_attacks"]:
		attacks.append(label)
	attacks.append("concurrent_emergency")
	copy["distinct_attacks"] = attacks
	var codes: Array = []
	for code in decision["reason_codes"]:
		if code != "RAID_WARNING_FULL" and code != "GM_ELEVATED":
			codes.append(code)
	codes.append("GM_ELEVATED")
	codes.append("RAID_WARNING_FULL")
	copy["reason_codes"] = codes
	copy["raid_warning_seconds"] = RAID_WARNING_SECONDS
	return copy

func _minimum_coefficients() -> Dictionary:
	return {
		"threat_coefficient": 0.85,
		"hp_modifier": 1.0,
		"damage_modifier": 1.0,
		"recovery_window_seconds": 210,
		"wave_delay_multiplier": 1.0,
		"concurrent_emergencies": 0,
		"attack_variety": 1,
	}

func _normal_coefficients(band: int, defense: int, companions: int) -> Dictionary:
	var span := maxi(1, _i("band_max") - _i("band_min"))
	var t := float(band - _i("band_min")) / float(span)
	var threat := _f("threat_min") + t * (_f("threat_max") - _f("threat_min"))
	threat -= float(defense) * _f("defense_threat_relief")
	threat += float(companions) * _f("companion_threat_load")
	threat = clampf(threat, _f("threat_min"), _f("threat_max"))
	var hp := clampf(_f("hp_min") + t * (_f("hp_max") - _f("hp_min")), _f("hp_min"), _f("hp_max"))
	var damage := clampf(_f("damage_min") + t * (_f("damage_max") - _f("damage_min")), _f("damage_min"), _f("damage_max"))
	var recovery := int(round(_f("recovery_window_max") - t * (_f("recovery_window_max") - _f("recovery_window_min"))))
	recovery += defense * _i("defense_recovery_bonus")
	recovery = clampi(recovery, _i("recovery_window_min"), _i("recovery_window_max"))
	recovery = mini(recovery, int(RAID_WARNING_SECONDS) - 1)
	var variety := clampi(_i("attack_variety_min") + int(band / 2), _i("attack_variety_min"), _i("attack_variety_max"))
	return {
		"threat_coefficient": _snap(threat),
		"hp_modifier": _snap(hp),
		"damage_modifier": _snap(damage),
		"recovery_window_seconds": recovery,
		"wave_delay_multiplier": 1.0,
		"concurrent_emergencies": 0,
		"attack_variety": variety,
	}

func _gm_coefficients(normal_c: Dictionary) -> Dictionary:
	var threat := clampf(float(normal_c["threat_coefficient"]) * _f("gm_threat_target_multiplier"), _f("gm_threat_min"), _f("gm_threat_max"))
	var hp := minf(_f("gm_hp_modifier_cap"), float(normal_c["hp_modifier"]) + _f("gm_hp_lift"))
	var damage := minf(_f("gm_damage_modifier_cap"), float(normal_c["damage_modifier"]) + _f("gm_damage_lift"))
	var recovery := int(round(float(normal_c["recovery_window_seconds"]) * _f("gm_recovery_window_multiplier")))
	recovery = maxi(_i("gm_recovery_window_floor"), recovery)
	recovery = mini(recovery, int(RAID_WARNING_SECONDS) - 1)
	return {
		"threat_coefficient": _snap(threat),
		"hp_modifier": _snap(hp),
		"damage_modifier": _snap(damage),
		"recovery_window_seconds": recovery,
		"wave_delay_multiplier": _snap(_f("gm_wave_delay_multiplier")),
		"concurrent_emergencies": _i("gm_concurrent_emergency_bonus"),
		"attack_variety": int(normal_c["attack_variety"]),
	}

func _attack_labels(variety: int, companions: int) -> Array:
	var labels: Array = []
	var count := clampi(variety, 1, ATTACK_LABELS.size())
	for i in count:
		labels.append(ATTACK_LABELS[i])
	if companions > 0:
		labels.append("companion_cover")
	return labels

func _baseline(level: int) -> int:
	var den := _i("world_level_max") - _i("world_level_min")
	if den <= 0:
		return _i("band_min")
	var span := _i("band_max") - _i("band_min")
	return _i("band_min") + int((level - _i("world_level_min")) * span / den)

func _parse_inputs(progression: Dictionary, performance: Dictionary) -> Dictionary:
	var flags := {
		"level_clamped": false,
		"input_defaulted": false,
		"defense_clamped": false,
		"companion_clamped": false,
	}
	var level := _read_level(progression, flags)
	var region := _read_region(progression, flags)
	var milestones := 0
	if progression.has("completed_milestone_ids"):
		var raw = progression["completed_milestone_ids"]
		if raw is Array:
			milestones = _milestone_count(raw)
		else:
			flags["input_defaulted"] = true
	var intents: Array = []
	if progression.has("progression_intents"):
		intents = _read_intents(progression["progression_intents"], flags)
	var defense := _read_bound(progression, "defense_strength", _defense_bound(), flags, "defense_clamped")
	var companions := _read_bound(progression, "active_companion_count", _companion_bound(), flags, "companion_clamped")
	var perf := _read_performance(performance, flags)
	return {
		"level": level,
		"region_id": region,
		"milestone_count": milestones,
		"intents": intents,
		"defense": defense,
		"companions": companions,
		"success_score": perf["success_score"],
		"failure_score": perf["failure_score"],
		"level_clamped": flags["level_clamped"],
		"input_defaulted": flags["input_defaulted"],
		"defense_clamped": flags["defense_clamped"],
		"companion_clamped": flags["companion_clamped"],
	}

func _read_level(progression: Dictionary, flags: Dictionary) -> int:
	if not progression.has("current_level_id"):
		return 1
	var parsed := _parse_level_value(progression["current_level_id"])
	if parsed < 0:
		flags["input_defaulted"] = true
		return 1
	if parsed < 1 or parsed > 50:
		flags["level_clamped"] = true
		return clampi(parsed, 1, 50)
	return parsed

func _read_region(progression: Dictionary, flags: Dictionary) -> String:
	if not progression.has("current_region_band_id"):
		return ""
	var value = progression["current_region_band_id"]
	if not (value is String):
		flags["input_defaulted"] = true
		return ""
	var cleaned := _clean_id(value.strip_edges())
	if cleaned.is_empty() and not value.strip_edges().is_empty():
		flags["input_defaulted"] = true
	return cleaned

func _read_intents(value, flags: Dictionary) -> Array:
	var raw: Array = []
	if value is Array:
		raw = value
	elif value is Dictionary:
		raw = value.keys()
	else:
		flags["input_defaulted"] = true
		return []
	var found := {}
	var limit := mini(raw.size(), 32)
	for i in limit:
		var item = raw[i]
		if item is String and item in KNOWN_INTENTS:
			found[item] = true
	var names: Array = found.keys()
	names.sort()
	return names

func _milestone_count(value: Array) -> int:
	var count := 0
	var limit := mini(value.size(), 64)
	for i in limit:
		var item = value[i]
		if item is String and not item.is_empty() and item.length() <= 64:
			count += 1
	return count

func _read_bound(progression: Dictionary, key: String, bound: int, flags: Dictionary, flag_name: String) -> int:
	if not progression.has(key):
		return 0
	var parsed := _parse_whole(progression[key])
	if parsed < 0:
		flags["input_defaulted"] = true
		return 0
	if parsed > bound:
		flags[flag_name] = true
		return bound
	return parsed

func _read_performance(performance: Dictionary, flags: Dictionary) -> Dictionary:
	var values := {}
	for key in PERFORMANCE_KEYS:
		values[key] = 0
		if not performance.has(key):
			continue
		var parsed := _parse_whole(performance[key])
		if parsed < 0:
			flags["input_defaulted"] = true
			continue
		if key == "completion_time_bucket" and parsed > 5:
			flags["input_defaulted"] = true
			parsed = 5
		values[key] = parsed
	var failure := int(values["objective_failures"]) + int(values["defeats"]) + int(values["downs"]) + int(values["abandonments"])
	if int(values["completion_time_bucket"]) >= 4:
		failure += 1
	failure = maxi(0, failure - int(values["recoveries"]))
	var success := int(values["objective_successes"]) + int(values["resource_objective_completions"]) + int(values["rescue_objective_completions"])
	return {"success_score": success, "failure_score": failure}

func _defense_bound() -> int:
	return _i("defense_input_bound") if policy_accepted else 4

func _companion_bound() -> int:
	return _i("companion_input_bound") if policy_accepted else 4

func _parse_level_value(value) -> int:
	if value is bool:
		return -1
	if value is int:
		return value if abs(value) <= 1000000 else -1
	if value is float:
		if not is_finite(value) or absf(value) > 1000000.0 or not is_equal_approx(value, round(value)):
			return -1
		return int(round(value))
	if value is String:
		var text: String = (value as String).strip_edges()
		if text.begins_with("t12.level."):
			text = text.trim_prefix("t12.level.")
		if text.length() > 7 or not text.is_valid_int():
			return -1
		return int(text)
	return -1

func _parse_whole(value) -> int:
	if value is bool:
		return -1
	var number := 0
	if value is int:
		number = value
	elif value is float:
		if not is_finite(value) or absf(value) > 1000000.0 or not is_equal_approx(value, round(value)):
			return -1
		number = int(round(value))
	else:
		return -1
	if number < 0 or number > 1000000:
		return -1
	return number

func _clean_id(text: String) -> String:
	if text.is_empty() or text.length() > 64:
		return ""
	var out := ""
	for i in text.length():
		var c := text.unicode_at(i)
		var ok := (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 45 or c == 46 or c == 95
		if not ok:
			return ""
		out += text.substr(i, 1)
	return out

func _validate(policy: Dictionary) -> Array:
	var errors: Array = []
	_pending_canonical = {}
	_pending_tune = {}
	if not _only_keys(policy, TOP_FIELDS):
		errors.append("unknown_policy_key")
	for key in TOP_FIELDS:
		if not policy.has(key):
			errors.append("missing_policy_field")
			return errors
	if str(policy["policy_version"]) != POLICY_VERSION:
		errors.append("bad_policy_version")
	var schema = _as_int(policy["schema_version"])
	if schema == null or int(schema) != 1:
		errors.append("bad_schema")
	if typeof(policy["stochastic_selection"]) != TYPE_BOOL or policy["stochastic_selection"] != false:
		errors.append("stochastic_enabled")
	var world_min = _as_int(policy["world_level_min"])
	var world_max = _as_int(policy["world_level_max"])
	if world_min == null or world_max == null or int(world_min) != 1 or int(world_max) != 50:
		errors.append("level_span")
	if not _warning_is_full(policy["raid_warning_seconds"]):
		errors.append("warning_not_full")
	if not (policy["normal"] is Dictionary):
		errors.append("missing_normal_profile")
		return errors
	if not (policy["gm_challenge"] is Dictionary):
		errors.append("malformed_owner_profile")
		return errors
	var normal: Dictionary = policy["normal"]
	var owner: Dictionary = policy["gm_challenge"]
	if not _only_keys(normal, NORMAL_FIELDS) or not _only_keys(owner, OWNER_FIELDS):
		errors.append("unknown_policy_key")
	for key in NORMAL_FIELDS:
		if not normal.has(key):
			errors.append("missing_policy_field")
			return errors
	for key in OWNER_FIELDS:
		if not owner.has(key):
			errors.append("missing_policy_field")
			return errors
	if str(normal["profile_id"]) != "NORMAL":
		errors.append("missing_normal_profile")
	if str(owner["profile_id"]) != "GM_CHALLENGE":
		errors.append("malformed_owner_profile")
	if str(normal["profile_id"]) == str(owner["profile_id"]):
		errors.append("aliased_profile")
	if not _warning_is_full(owner["raid_warning_seconds"]):
		errors.append("warning_not_full")
	var numbers := {}
	for key in ["band_min", "band_max", "max_step", "escalation_cooldown", "success_streak", "failure_streak", "neutral_return_streak", "recovery_window_min", "recovery_window_max", "attack_variety_min", "attack_variety_max", "defense_ease_max", "defense_input_bound", "defense_recovery_bonus", "companion_input_bound"]:
		var parsed_int = _as_int(normal[key])
		if parsed_int == null:
			errors.append("non_finite")
			return errors
		numbers[key] = int(parsed_int)
	for key in ["threat_min", "threat_max", "hp_min", "hp_max", "damage_min", "damage_max", "defense_threat_relief", "companion_threat_load"]:
		var parsed_float = _as_float(normal[key])
		if parsed_float == null:
			errors.append("non_finite")
			return errors
		numbers[key] = float(parsed_float)
	var owner_numbers := {}
	for key in ["concurrent_emergency_bonus", "recovery_window_floor"]:
		var parsed_int = _as_int(owner[key])
		if parsed_int == null:
			errors.append("non_finite")
			return errors
		owner_numbers[key] = int(parsed_int)
	for key in ["threat_min", "threat_max", "threat_target_multiplier", "hp_modifier_cap", "hp_lift", "damage_modifier_cap", "damage_lift", "recovery_window_multiplier", "wave_delay_multiplier"]:
		var parsed_float = _as_float(owner[key])
		if parsed_float == null:
			errors.append("non_finite")
			return errors
		owner_numbers[key] = float(parsed_float)
	if int(numbers["band_min"]) > int(numbers["band_max"]) or float(numbers["threat_min"]) > float(numbers["threat_max"]) or float(numbers["hp_min"]) > float(numbers["hp_max"]) or float(numbers["damage_min"]) > float(numbers["damage_max"]) or int(numbers["recovery_window_min"]) > int(numbers["recovery_window_max"]) or float(owner_numbers["threat_min"]) > float(owner_numbers["threat_max"]):
		errors.append("inverted_bounds")
	if int(numbers["max_step"]) != 1:
		errors.append("invalid_step")
	if int(numbers["escalation_cooldown"]) < 2 or int(numbers["success_streak"]) < 2 or int(numbers["failure_streak"]) < 2 or int(numbers["neutral_return_streak"]) < 2:
		errors.append("bad_cooldown")
	if int(numbers["band_min"]) != 0 or int(numbers["band_max"]) < 1 or int(numbers["band_max"]) > 7:
		errors.append("envelope_unsafe")
	if float(numbers["threat_min"]) < 0.8 - 0.0001 or float(numbers["threat_max"]) > 1.2 + 0.0001 or float(numbers["threat_max"]) >= 1.25:
		errors.append("envelope_unsafe")
	if not _near(float(numbers["hp_min"]), 1.0) or float(numbers["hp_max"]) > 1.05 + 0.0001:
		errors.append("envelope_unsafe")
	if not _near(float(numbers["damage_min"]), 1.0) or float(numbers["damage_max"]) > 1.08 + 0.0001:
		errors.append("envelope_unsafe")
	if int(numbers["recovery_window_min"]) < 120 or int(numbers["recovery_window_max"]) >= 300:
		errors.append("envelope_unsafe")
	if int(numbers["attack_variety_min"]) != 1 or int(numbers["attack_variety_max"]) < 1 or int(numbers["attack_variety_max"]) > 4:
		errors.append("envelope_unsafe")
	if int(numbers["defense_ease_max"]) < 0 or int(numbers["defense_ease_max"]) > 2 or int(numbers["defense_input_bound"]) < 0 or int(numbers["defense_input_bound"]) > 4:
		errors.append("envelope_unsafe")
	if int(numbers["defense_recovery_bonus"]) < 0 or int(numbers["defense_recovery_bonus"]) > 30:
		errors.append("envelope_unsafe")
	if int(numbers["recovery_window_max"]) + int(numbers["defense_input_bound"]) * int(numbers["defense_recovery_bonus"]) >= 300:
		errors.append("envelope_unsafe")
	if float(numbers["defense_threat_relief"]) < 0.0 or float(numbers["defense_threat_relief"]) > 0.05:
		errors.append("envelope_unsafe")
	if int(numbers["companion_input_bound"]) < 0 or int(numbers["companion_input_bound"]) > 4:
		errors.append("envelope_unsafe")
	if float(numbers["companion_threat_load"]) < 0.0 or float(numbers["companion_threat_load"]) > 0.02:
		errors.append("envelope_unsafe")
	if not _near(float(owner_numbers["threat_min"]), 1.25) or not _near(float(owner_numbers["threat_max"]), 1.6) or not _near(float(owner_numbers["threat_target_multiplier"]), 1.35):
		errors.append("malformed_owner_profile")
	if not _near(float(owner_numbers["hp_modifier_cap"]), 1.1) or float(owner_numbers["hp_lift"]) < 0.0:
		errors.append("malformed_owner_profile")
	if float(numbers["hp_max"]) + float(owner_numbers["hp_lift"]) > float(owner_numbers["hp_modifier_cap"]) + 0.0001:
		errors.append("malformed_owner_profile")
	if not _near(float(owner_numbers["damage_modifier_cap"]), 1.15) or float(owner_numbers["damage_lift"]) < 0.0:
		errors.append("malformed_owner_profile")
	if float(numbers["damage_max"]) + float(owner_numbers["damage_lift"]) > float(owner_numbers["damage_modifier_cap"]) + 0.0001:
		errors.append("malformed_owner_profile")
	if not _near(float(owner_numbers["recovery_window_multiplier"]), 0.85) or not _near(float(owner_numbers["wave_delay_multiplier"]), 0.85):
		errors.append("malformed_owner_profile")
	if int(owner_numbers["recovery_window_floor"]) < 90 or int(owner_numbers["recovery_window_floor"]) >= 300:
		errors.append("malformed_owner_profile")
	if int(owner_numbers["concurrent_emergency_bonus"]) != 1:
		errors.append("malformed_owner_profile")
	if float(numbers["recovery_window_max"]) * float(owner_numbers["recovery_window_multiplier"]) >= 300.0:
		errors.append("warning_not_full")
	if not errors.is_empty():
		return errors
	var tune := {
		"world_level_min": int(world_min),
		"world_level_max": int(world_max),
		"band_min": int(numbers["band_min"]),
		"band_max": int(numbers["band_max"]),
		"max_step": 1,
		"escalation_cooldown": int(numbers["escalation_cooldown"]),
		"success_streak": int(numbers["success_streak"]),
		"failure_streak": int(numbers["failure_streak"]),
		"neutral_return_streak": int(numbers["neutral_return_streak"]),
		"threat_min": _snap(float(numbers["threat_min"])),
		"threat_max": _snap(float(numbers["threat_max"])),
		"hp_min": _snap(float(numbers["hp_min"])),
		"hp_max": _snap(float(numbers["hp_max"])),
		"damage_min": _snap(float(numbers["damage_min"])),
		"damage_max": _snap(float(numbers["damage_max"])),
		"recovery_window_min": int(numbers["recovery_window_min"]),
		"recovery_window_max": int(numbers["recovery_window_max"]),
		"attack_variety_min": int(numbers["attack_variety_min"]),
		"attack_variety_max": int(numbers["attack_variety_max"]),
		"defense_ease_max": int(numbers["defense_ease_max"]),
		"defense_input_bound": int(numbers["defense_input_bound"]),
		"defense_recovery_bonus": int(numbers["defense_recovery_bonus"]),
		"defense_threat_relief": _snap(float(numbers["defense_threat_relief"])),
		"companion_input_bound": int(numbers["companion_input_bound"]),
		"companion_threat_load": _snap(float(numbers["companion_threat_load"])),
		"gm_threat_min": _snap(float(owner_numbers["threat_min"])),
		"gm_threat_max": _snap(float(owner_numbers["threat_max"])),
		"gm_threat_target_multiplier": _snap(float(owner_numbers["threat_target_multiplier"])),
		"gm_hp_modifier_cap": _snap(float(owner_numbers["hp_modifier_cap"])),
		"gm_hp_lift": _snap(float(owner_numbers["hp_lift"])),
		"gm_damage_modifier_cap": _snap(float(owner_numbers["damage_modifier_cap"])),
		"gm_damage_lift": _snap(float(owner_numbers["damage_lift"])),
		"gm_recovery_window_multiplier": _snap(float(owner_numbers["recovery_window_multiplier"])),
		"gm_recovery_window_floor": int(owner_numbers["recovery_window_floor"]),
		"gm_wave_delay_multiplier": _snap(float(owner_numbers["wave_delay_multiplier"])),
		"gm_concurrent_emergency_bonus": int(owner_numbers["concurrent_emergency_bonus"]),
	}
	_pending_tune = tune
	_pending_canonical = {"policy_version": POLICY_VERSION, "schema_version": 1, "tune": tune.duplicate(true)}
	return errors

func _install(canonical: Dictionary, tune: Dictionary) -> void:
	policy_accepted = true
	policy_version = POLICY_VERSION
	_tune = tune.duplicate(true)
	policy_hash = _sha256(canonical_json(canonical))
	challenge_band = clampi(challenge_band, _i("band_min"), _i("band_max"))

func _apply_fallback(reset_progress: bool) -> void:
	policy_accepted = false
	policy_version = FALLBACK_VERSION
	_tune = {}
	policy_hash = _sha256(canonical_json({
		"kind": "fallback",
		"policy_version": FALLBACK_VERSION,
		"raid_warning_seconds": 300,
	}))
	if not reset_progress:
		return
	challenge_band = 0
	consecutive_failures = 0
	consecutive_successes = 0
	neutral_streak = 0
	steps_since_escalation = 2
	last_delta = 0

func _warning_is_full(value) -> bool:
	var parsed = _as_int(value)
	return parsed != null and int(parsed) == 300

func _only_keys(data: Dictionary, allowed: Array) -> bool:
	for key in data.keys():
		if not (str(key) in allowed):
			return false
	return true

func _as_int(value):
	if value is bool:
		return null
	if value is int:
		return value
	if value is float and is_finite(value) and absf(value) < 1000000000.0 and is_equal_approx(value, round(value)):
		return int(round(value))
	return null

func _as_float(value):
	if value is bool:
		return null
	if value is int:
		return float(value)
	if value is float and is_finite(value):
		return float(value)
	return null

func _near(a: float, b: float) -> bool:
	return absf(a - b) <= 0.0001

func _i(key: String) -> int:
	return int(_tune.get(key, 0))

func _f(key: String) -> float:
	return float(_tune.get(key, 0.0))

static func _snap(value: float) -> float:
	if not is_finite(value):
		return 0.0
	return snappedf(value, 0.001)

static func _sha256(text: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(text.to_utf8_buffer())
	var out := ""
	for b in ctx.finish():
		out += "%02x" % int(b)
	return out

static func _canon(value) -> String:
	var kind := typeof(value)
	if kind == TYPE_NIL:
		return "null"
	if kind == TYPE_BOOL:
		return "true" if value else "false"
	if kind == TYPE_INT:
		return str(int(value))
	if kind == TYPE_FLOAT:
		if not is_finite(float(value)):
			return "null"
		var number := float(value)
		if is_equal_approx(number, round(number)):
			return str(int(round(number)))
		return "%.3f" % number
	if kind == TYPE_STRING:
		return JSON.stringify(str(value))
	if kind == TYPE_ARRAY or kind == TYPE_PACKED_STRING_ARRAY:
		var parts := PackedStringArray()
		for item in value:
			parts.append(_canon(item))
		return "[" + ",".join(parts) + "]"
	if kind == TYPE_DICTIONARY:
		var keys: Array = value.keys()
		keys.sort()
		var parts := PackedStringArray()
		for key in keys:
			parts.append(JSON.stringify(str(key)) + ":" + _canon(value[key]))
		return "{" + ",".join(parts) + "}"
	return "null"
