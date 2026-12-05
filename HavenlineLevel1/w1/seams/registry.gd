extends RefCounted
## A1: metadata validation only. No runtime install, callbacks, saves, or focus changes.

const API := 1
const MANIFEST := "res://w1/seams/manifest.json"
const BASELINE := "world1.baseline"
const ROOT_KEYS := ["api_version", "systems", "tests", "save_sections", "hud_slots"]
const ROW_KEYS := {
	"systems": ["system_id", "api_version", "dependencies", "enabled", "phase"],
	"tests": ["case_id", "runner", "fixture_hash", "expected_result"],
	"save_sections": ["section_id", "version", "validation", "migration_owner"],
	"hud_slots": ["slot_id", "safe_area", "order", "pointer_owner"],
}
const ROW_IDS := {"systems":"system_id","tests":"case_id","save_sections":"section_id","hud_slots":"slot_id"}
# A1 has no registered test runner or lane adapters. A reviewed change must
# extend these closed allowlists before another lane may register executable work.
const RUNNERS: Array[String] = []
const FIXTURE_SYSTEMS := ["world1.combat", "world1.online", "world1.camp"]
const OWNERS := ["lane_a", "lane_b", "lane_c", "lane_d"]
const HUD_AREAS := ["cover", "inner", "all"]
const TEST_RESULTS := ["pass", "reject"]

static func load_default() -> Dictionary:
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	return inspect(manifest)

static func inspect(manifest: Variant) -> Dictionary:
	if not manifest is Dictionary or not _exact_keys(manifest, ROOT_KEYS) or not _version(manifest.api_version):
		return _reject("bad manifest shape or API version")
	var by_kind: Dictionary = {}
	for kind: String in ROW_KEYS:
		if not manifest[kind] is Array:
			return _reject("invalid list: " + kind)
		var table: Dictionary = {}
		var previous := ""
		for row: Variant in manifest[kind]:
			if not row is Dictionary or not _exact_keys(row, ROW_KEYS[kind]):
				return _reject("invalid row: " + kind)
			var id: Variant = row[ROW_IDS[kind]]
			if not _id(id) or (not previous.is_empty() and previous >= id):
				return _reject("invalid, duplicate, or out-of-order ID: " + kind)
			previous = id
			if not _row_ok(kind, row, id):
				return _reject("invalid metadata: " + id)
			table[id] = row
		by_kind[kind] = table
	var systems: Dictionary = by_kind.systems
	if not systems.has(BASELINE) or not systems[BASELINE].enabled:
		return _reject("missing baseline")
	# Resolve dependency order without recursion. Cycles leave unresolved nodes.
	var resolved: Dictionary = {}
	while resolved.size() < systems.size():
		var progressed := false
		for id: String in systems:
			if resolved.has(id):
				continue
			var ready := true
			for dep: String in systems[id].dependencies:
				if not systems.has(dep) or (systems[id].enabled and not systems[dep].enabled):
					return _reject("dependency unavailable: " + dep)
				ready = ready and resolved.has(dep)
			if ready:
				resolved[id] = true
				progressed = true
		if not progressed:
			return _reject("dependency cycle")
	return {"ok":true, "active_system_ids":[BASELINE], "runtime_hooks":[]}

static func _row_ok(kind: String, row: Dictionary, id: String) -> bool:
	match kind:
		"systems":
			if not _version(row.api_version) or not row.enabled is bool or not row.dependencies is Array or not row.phase is String:
				return false
			if id == BASELINE:
				return row.enabled and row.phase == "baseline" and row.dependencies.is_empty()
			if id not in FIXTURE_SYSTEMS or row.enabled or row.phase != "fixture":
				return false
			var seen: Dictionary = {}
			for dep: Variant in row.dependencies:
				if not _id(dep) or seen.has(dep):
					return false
				seen[dep] = true
			return true
		"tests":
			return row.runner is String and row.expected_result is String and row.runner in RUNNERS and row.expected_result in TEST_RESULTS and _hex(row.fixture_hash, 64)
		"save_sections":
			return _version(row.version) and row.validation is String and row.validation == "strict" and row.migration_owner is String and row.migration_owner in OWNERS
		"hud_slots":
			return row.safe_area is String and row.safe_area in HUD_AREAS and _whole(row.order) and row.order >= 0 and row.pointer_owner is String and row.pointer_owner in OWNERS
	return false

static func _exact_keys(value: Dictionary, keys: Array) -> bool:
	return value.size() == keys.size() and keys.all(func(key): return value.has(key))

static func _whole(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and value == floor(value))

static func _version(value: Variant) -> bool:
	return _whole(value) and value == API

static func _id(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length() > 64 or not value.contains("."):
		return false
	for part: String in value.split("."):
		if part.is_empty() or not part[0] in "abcdefghijklmnopqrstuvwxyz":
			return false
		for character: String in part:
			if not character in "abcdefghijklmnopqrstuvwxyz0123456789_":
				return false
	return true

static func _hex(value: Variant, length: int) -> bool:
	if not value is String or value.length() != length:
		return false
	for character: String in value:
		if not character in "0123456789abcdef":
			return false
	return true

static func _reject(reason: String) -> Dictionary:
	return {"ok":false, "reason":reason, "active_system_ids":[], "runtime_hooks":[]}
