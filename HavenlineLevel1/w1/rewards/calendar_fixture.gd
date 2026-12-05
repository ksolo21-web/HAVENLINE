extends RefCounted
## Isolated calendar receipt model. Catalog injected, never copied into runtime.
## A caller cannot claim a real reward with this fixture.

const TRACK := "w1_first_30_claims"
const LENGTH := 30
const CAP := 125
const VEHICLE := "calendar_utility_pickup_candidate"
const GEM := "free_gems"
const HOLD_TYPES := ["guardian_dog_cosmetic_candidate", "owl_cosmetic_candidate", "camp_cosmetic_candidate", VEHICLE]
const MATERIAL_TYPES := ["wood_bundle", "stone_bundle"]
const TOKEN_TYPES := {
	"build_production_skip_token_5m": 5,
	"build_production_skip_token_30m": 30,
	"build_production_skip_token_60m": 60,
}

var _catalog: Array[Dictionary] = []
var _version := ""
var _receipts := {}
var _latest_day := -1
var _earned_lifetime := 0
var _pending_vehicle := false

func load_catalog(version: String, rows: Array[Dictionary], prior_lifetime_fixture: int) -> bool:
	if not OS.is_debug_build() or not _catalog.is_empty() or version.is_empty() or rows.size() != LENGTH:
		return false
	if prior_lifetime_fixture < 0 or prior_lifetime_fixture > CAP:
		return false
	var gems := 0
	var milestones := 0
	var ordinary := 0
	var token_mix := {5: 0, 30: 0, 60: 0}
	for pos in range(LENGTH):
		var row := rows[pos]
		var day := pos + 1
		if row.size() != 6 or row.get("step") != day or row.get("id") != "%s:%02d" % [TRACK, day]:
			return false
		if typeof(row.get("step")) != TYPE_INT or typeof(row.get("type")) != TYPE_STRING:
			return false
		if typeof(row.get("amount")) != TYPE_INT or row.amount <= 0 or typeof(row.get("minutes")) != TYPE_INT:
			return false
		if typeof(row.get("held")) != TYPE_BOOL or row.held != (row.type in HOLD_TYPES):
			return false
		if day == LENGTH:
			if row.type != VEHICLE or row.amount != 1 or row.minutes != 0:
				return false
		elif row.type == GEM:
			var milestone := day in [7, 14, 21]
			if row.amount != (4 if milestone else 2) or row.minutes != 0:
				return false
			gems += row.amount
			if milestone:
				milestones += 1
			else:
				ordinary += 1
		elif TOKEN_TYPES.has(row.type):
			if row.minutes != TOKEN_TYPES[row.type] or row.amount != 1:
				return false
			token_mix[row.minutes] += row.amount
		elif row.type in MATERIAL_TYPES or row.type in HOLD_TYPES:
			if row.minutes != 0:
				return false
		else:
			return false
	if gems != 30 or ordinary != 9 or milestones != 3 or token_mix != {5: 6, 30: 4, 60: 2}:
		return false
	_catalog.assign(rows.duplicate(true))
	_version = version
	_earned_lifetime = prior_lifetime_fixture
	return true

func claim(mock_verified_canonical_scope: bool, version: String, claim_id: String, utc_day: int, rehearsal_dependencies := false) -> Dictionary:
	if not OS.is_debug_build() or not mock_verified_canonical_scope or _catalog.is_empty() or utc_day <= 0:
		return {}
	# Stable exact receipts can be replayed on the same canonical fixture scope;
	# replay is informational and never creates value or advances time.
	if _receipts.has(claim_id):
		return {"replayed": true, "reward": _receipts[claim_id].duplicate(true)}
	var step := _receipts.size()
	if utc_day <= _latest_day or step >= LENGTH or version != _version:
		return {}
	var row := _catalog[step]
	if claim_id != row.id or ((row.held or row.type in MATERIAL_TYPES) and not rehearsal_dependencies):
		return {}
	if row.type == GEM:
		if _earned_lifetime + row.amount > CAP:
			return {}
		_earned_lifetime += row.amount
	if row.type == VEHICLE:
		_pending_vehicle = true
	_latest_day = utc_day
	_receipts[claim_id] = row.duplicate(true)
	return {"replayed": false, "reward": row.duplicate(true)}

func next_preview() -> Dictionary:
	if _catalog.is_empty() or _receipts.size() >= LENGTH:
		return {}
	return _catalog[_receipts.size()].duplicate(true)

func earned_lifetime() -> int:
	return _earned_lifetime

func held_vehicle_entitlement() -> bool:
	return _pending_vehicle
