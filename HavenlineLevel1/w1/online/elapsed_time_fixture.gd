extends RefCounted
## One synthetic canonical player. Not a server clock, network client, grant,
## or persistent receipt store. Nothing registers this model with gameplay.

const BASE_CAP := 8 * 3600
const FINAL_VAULT_CAP := 12 * 3600
const FINAL_VAULT_ID := "storehouse_upgrade"
const MAX_SAFE_SECONDS := 9007199254740991

var _epoch := 0
var _high_water := 0
var _decision_time := 0
var _checkpoint_time := 0
var _receipts := {}

func bind_verified_session(epoch: int) -> bool:
	if not OS.is_debug_build() or epoch <= _epoch:
		return false
	_epoch = epoch
	_decision_time = 0
	return true

func observe_server_sample(epoch: int, verified: bool, no_cache: bool, timestamp: int) -> bool:
	if not _matches(epoch):
		return false
	# Known historical high water is retained; it is not a fresh claim sample.
	_decision_time = 0
	if not verified or not no_cache or timestamp <= 0 or timestamp < _high_water or timestamp > MAX_SAFE_SECONDS:
		return false
	_high_water = timestamp
	_decision_time = timestamp
	return true

func shared_decision_time(epoch: int) -> int:
	# Calendar/reward and elapsed-time fixtures should read one admitted value.
	return _decision_time if _matches(epoch) else 0

func pin_accepted_checkpoint(epoch: int, checkpoint_time: int) -> bool:
	var now := shared_decision_time(epoch)
	if now == 0 or checkpoint_time <= 0 or checkpoint_time > now or checkpoint_time < _checkpoint_time:
		return false
	_checkpoint_time = checkpoint_time
	return true

func offline_receipt(
	epoch: int, authenticated_reentry: bool, interval_id: String,
	expected_start: int, level: int, verified_vault: Dictionary,
) -> Dictionary:
	if not _matches(epoch) or not authenticated_reentry or interval_id.is_empty():
		return {}
	if _receipts.has(interval_id):
		var prior: Dictionary = _receipts[interval_id]
		if expected_start != prior.start or level != prior.level:
			return {}
		var replay := prior.duplicate(true)
		replay["replayed"] = true
		return replay
	var now := shared_decision_time(epoch)
	if now == 0 or _checkpoint_time == 0 or expected_start != _checkpoint_time:
		return {}
	if level < 11 or level > 50 or now <= _checkpoint_time:
		return {}
	var cap := FINAL_VAULT_CAP if _vault_owned_before_departure(verified_vault, level) else BASE_CAP
	var result := {
		"interval_id": interval_id,
		"start": _checkpoint_time,
		"end": now,
		"level": level,
		"eligible_seconds": mini(now - _checkpoint_time, cap),
		"replayed": false,
	}
	_receipts[interval_id] = result.duplicate(true)
	# The full interval is closed. The non-creditable tail cannot be reclaimed.
	_checkpoint_time = now
	_decision_time = 0
	return result

func _matches(epoch: int) -> bool:
	return OS.is_debug_build() and epoch > 0 and epoch == _epoch

func _vault_owned_before_departure(vault: Dictionary, level: int) -> bool:
	return (
		level >= 21 and vault.size() == 4
		and typeof(vault.get("verified")) == TYPE_BOOL and vault.verified
		and typeof(vault.get("level")) == TYPE_INT and vault.level == 21
		and typeof(vault.get("item")) == TYPE_STRING and vault.item == FINAL_VAULT_ID
		and typeof(vault.get("accepted_time")) == TYPE_INT
		and vault.accepted_time > 0 and vault.accepted_time <= _checkpoint_time
	)
