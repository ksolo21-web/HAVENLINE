extends RefCounted
## Builds a candidate for the native transaction; never debits or persists.
## The native caller must supply the current durable epoch and current quote,
## then atomically write the debit, Tier 1 state and receipt on this epoch.
const RecoveryQuote := preload("res://t11/recovery_quote.gd")
# Native inventory validation accepts repair consumption of these kinds.
const NATIVE_KINDS := ["wood", "stone", "metal"]

static func offer(site: String, destruction_epoch: int, hp: int, level_one_bill: Dictionary) -> Dictionary:
	if site not in RecoveryQuote.EQUIPMENT or destruction_epoch <= 0 or hp != 0 or level_one_bill.is_empty():
		return {}
	for kind in level_one_bill:
		var amount: Variant = level_one_bill[kind]
		if kind not in NATIVE_KINDS or not amount is int or amount < 1 or amount > RecoveryQuote.MAX_INPUT:
			return {}
	return {"site": site, "destruction_epoch": destruction_epoch, "bill": level_one_bill.duplicate()}

static func prepare(intent: Dictionary, site: String, destruction_epoch: int, hp: int,
		level_one_bill: Dictionary, available_stock: Dictionary, last_replaced_epoch: int) -> Dictionary:
	var current := offer(site, destruction_epoch, hp, level_one_bill)
	if current.is_empty() or last_replaced_epoch < 0 or last_replaced_epoch >= destruction_epoch:
		return {"status": "unavailable"}
	if intent != current or not intent.get("destruction_epoch") is int or not intent.get("bill") is Dictionary:
		return {"status": "stale"}
	var bill: Dictionary = current["bill"]
	for kind: String in bill:
		var requested: Variant = intent["bill"][kind]
		if not requested is int:
			return {"status": "stale"}
		var available: Variant = available_stock.get(kind, 0)
		if not available is int or available < 0:
			return {"status": "unavailable"}
		if available < bill[kind]:
			return {"status": "short"}
	return {"status": "ready", "site": site, "destruction_epoch": destruction_epoch,
		"bill": bill.duplicate(), "target_tier": 1}
