extends RefCounted
## Offline proof model. Not a store client, receipt authority, or release grant path.

const FREE_CAP := 125
const PACK_GEMS := 16
const PACK_TOKENS := 3
const TOKEN_LIMIT_SECONDS := 1800
enum Origin { FREE_EARNED, STORE_PAID, GM }
enum Tender { MATERIALS, GEMS }
enum TimerKind { BUILD, PRODUCTION, RAID, DELIVERY, LOOT }

var _bank := [0, 0, 0]
var _lifetime := 0
var _tokens := 0
var _pack_claimed := false
var _grants := {}
var _paid := {}
var _skips := {}

func snapshot() -> Array:
	return [_bank[0], _bank[1], _bank[2], _lifetime, _tokens]

func grant(mock_authorized: bool, id: String, source: int, amount: int) -> bool:
	if not OS.is_debug_build() or not mock_authorized or id.is_empty() or _grants.has(id):
		return false
	if source not in [Origin.FREE_EARNED, Origin.STORE_PAID, Origin.GM] or amount <= 0 or amount > 3200:
		return false
	if source == Origin.FREE_EARNED:
		if _lifetime + amount > FREE_CAP:
			return false
		_lifetime += amount
	_bank[source] += amount
	_grants[id] = true
	return true

func first_hearth(rehearsal_only: bool, verified_level_completed: int, receipt: String) -> bool:
	if not rehearsal_only or _pack_claimed or verified_level_completed < 5:
		return false
	if not grant(true, receipt, Origin.STORE_PAID, PACK_GEMS):
		return false
	_tokens += PACK_TOKENS
	_pack_claimed = true
	return true

func settle_offer(mock_verified: bool, level: int, offer: String, tender: int, quote: int, partial: bool, held: bool) -> String:
	if not OS.is_debug_build() or not mock_verified or held or level < 1 or level > 50 or offer.is_empty():
		return ""
	var scoped := "W1:L%d:%s" % [level, offer]
	if _paid.has(scoped):
		return ""
	if tender == Tender.GEMS:
		if partial or not _debit(quote):
			return ""
	elif tender != Tender.MATERIALS or quote != 0:
		return ""
	_paid[scoped] = tender
	return scoped

func gem_offer_count(level: int) -> int:
	var count := 0
	var prefix := "W1:L%d:" % level
	for receipt: String in _paid:
		if receipt.begins_with(prefix) and _paid[receipt] == Tender.GEMS:
			count += 1
	return count

func skip_timer(mock_verified: bool, id: String, kind: int, remaining_s: int, token: bool, quote: int, free_finish: bool) -> int:
	# Returns a synthetic remaining duration only. No receipt/production granted.
	if not OS.is_debug_build() or not mock_verified or id.is_empty() or _skips.has(id) or free_finish or remaining_s <= 0:
		return -1
	if kind not in [TimerKind.BUILD, TimerKind.PRODUCTION]:
		return -1
	if token:
		if quote != 0 or _tokens <= 0:
			return -1
		_tokens -= 1
	elif not _debit(quote):
		return -1
	_skips[id] = true
	return maxi(0, remaining_s - TOKEN_LIMIT_SECONDS) if token else 0

func _debit(amount: int) -> bool:
	if amount <= 0 or amount > _bank[0] + _bank[1]:
		return false
	var free_use := mini(_bank[0], amount)
	_bank[0] -= free_use
	_bank[1] -= amount - free_use
	return true
