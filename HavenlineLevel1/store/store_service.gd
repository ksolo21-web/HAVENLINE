extends RefCounted
## The preview has no billing provider. A server adapter, if supplied at the
## composition root, must authenticate AND audit every individual owner claim.
## Neither role nor trusted quotes are restored from the save.
const Catalog = preload("res://store/catalog.gd")
const KEY := "store_v1"
const MONTH := 30 * 86400
const PROMO_INTERVAL := 72 * 3600
const LEGACY_PACKS := ["gems_16","gems_40","gems_80"]
const MAX_VIP := 5
var items := Catalog.items()
var state := empty()
var authority: RefCounted
var now := func(): return int(Time.get_unix_time_from_system())
var level := 1
static var opening_checked := false

static func empty() -> Dictionary:
	return {"gems":0, "owned":{}, "equipped":{}, "receipts":{}, "tokens":{},
		"plan":"", "until":0, "cancelled":false, "rank":0, "day":0, "last_day":-1,
		"promo_shown":-1, "promo_dismissed":false, "member_day":-1, "opt_out":false, "loadouts":{}, "away_since":0}

static func whole(n: Variant, minimum := 0) -> bool:
	return (n is int or n is float) and is_finite(n) and n >= minimum and n <= 9007199254740991 and n == int(n)

func valid_slots(slots: Variant, owned: Dictionary) -> bool:
	if not slots is Dictionary: return false
	for key in slots:
		var id = slots[key]
		if not id is String or not owned.has(id) or key in ["bundle","vehicle"] or items[id].type != key: return false
	return true

func restore(saved: Variant) -> bool:
	if not saved is Dictionary: return false
	if saved.is_empty():
		state = empty()
		return true
	var template := empty()
	var normalized := template.duplicate(true)
	for key in saved:
		if template.has(key): normalized[key] = saved[key]
		else: push_warning("Ignoring unknown store_v1 key %s" % [key])
	saved = normalized
	for key in template:
		if template[key] is int:
			if not whole(saved[key], mini(0,template[key])): return false
		elif typeof(saved[key]) != typeof(template[key]): return false
	if saved.day > 30 or saved.rank > MAX_VIP or saved.plan not in ["",Catalog.CLUB,Catalog.VIP]: return false
	for id in saved.owned:
		if not items.has(id) or items[id].repeatable or not is_same(saved.owned[id],true): return false
	for id in saved.tokens:
		if id not in Catalog.TOKEN_SECONDS or not whole(saved.tokens[id]): return false
	for request in saved.receipts:
		var receipt = saved.receipts[request]
		if not request is String or not receipt is Dictionary or (not items.has(receipt.get("sku")) and receipt.get("sku") not in LEGACY_PACKS): return false
		if receipt.get("grant") not in ["PREVIEW","GM_ZERO_COST_CLAIM"] or not whole(receipt.get("spent")): return false
		if receipt.get("currency") not in ["preview","gems"]: return false
	if not valid_slots(saved.equipped,saved.owned): return false
	for slot in saved.loadouts:
		if not slot is String or not slot.is_valid_int() or int(slot) < 0 or str(int(slot)) != slot: return false
		if not valid_slots(saved.loadouts[slot],saved.owned): return false
	state = saved.duplicate(true)
	for key in template:
		if template[key] is int: state[key] = int(saved[key])
	return true

func owner() -> bool:
	return authority != null and authority.verified_role() == "GAME_MASTER"

func member() -> bool:
	return owner() or (state.plan != "" and now.call() < state.until)

func vip() -> int:
	if owner(): return MAX_VIP
	return int(state.rank) if member() and state.plan == Catalog.VIP else 0

func slots() -> int:
	return 2147483647 if owner() else (3 + vip() if member() else 1)

func quote(id: String, currency := "preview") -> Dictionary:
	if not items.has(id) or currency not in ["preview","gems"]: return {}
	var item: Dictionary = items[id]
	if not item.repeatable and state.owned.has(id): return {}
	if id == Catalog.FIRST and level <= 5 and not owner(): return {}
	var gm := owner()
	if not gm and (id in Catalog.STARTER or id == Catalog.VEHICLE): return {}
	if not gm and item.type == "membership" and member(): return {}
	var price := 0
	if not gm:
		if currency == "gems":
			price = item.gems
			if price == 0: return {}
			if member() and not item.repeatable: price = maxi(1, floori(price * .8))
		elif item.usd == 0 and item.gems > 0: return {}
	return {"sku":id, "currency":currency, "spent":price, "charge":0, "owner":gm}

func purchase(request: String, offer: Dictionary) -> bool:
	if request.is_empty() or request.length() > 96: return false
	if not offer.get("sku") is String or not offer.get("currency") is String or not whole(offer.get("spent")) or offer.get("charge") != 0: return false
	var id: String = offer.get("sku","")
	if state.receipts.has(request):
		var previous: Dictionary = state.receipts[request]
		return previous.sku == id and previous.spent == offer.get("spent") and previous.currency == offer.get("currency")
	if offer.is_empty() or quote(id,offer.get("currency","")) != offer or state.gems < offer.spent: return false
	var grant := "PREVIEW"
	if offer.owner:
		grant = "GM_ZERO_COST_CLAIM"
		if not authority.authorize_and_audit(request,id,grant): return false
	var item: Dictionary = items[id]
	state.gems -= offer.spent
	if not item.repeatable: state.owned[id] = true
	match item.type:
		"bundle":
			for part in Catalog.STARTER: state.owned[part] = true
			state.gems += 16
			add_token("skip_30",3)
		"membership":
			# A server role must never become a portable subscription.
			if not offer.owner:
				state.plan = id
				state.cancelled = false
				state.until = now.call() + MONTH
				if id == Catalog.VIP: state.rank = mini(MAX_VIP,state.rank+1)
		"gems": state.gems += item.quantity
		"token": add_token(id,item.quantity)
	state.receipts[request] = {"sku":id, "spent":offer.spent, "currency":offer.currency, "grant":grant}
	return true

func add_token(id: String, amount: int) -> void:
	state.tokens[id] = int(state.tokens.get(id,0)) + amount

func equip(id: String) -> bool:
	if not state.owned.has(id) or items[id].type in ["bundle","vehicle"]: return false
	var slot: String = items[id].type
	if state.equipped.get(slot) == id: state.equipped.erase(slot)
	else: state.equipped[slot] = id
	return true

func loadout(index: int, save: bool) -> bool:
	if index < 0 or index >= slots(): return false
	var key := str(index)
	if save: state.loadouts[key] = state.equipped.duplicate()
	elif state.loadouts.has(key): state.equipped = state.loadouts[key].duplicate()
	else: return false
	return true

func cancel() -> bool:
	if not member() or owner() or state.cancelled: return false
	state.cancelled = true
	return true

func utc_day() -> int:
	return floori(float(now.call())/86400.0)

func claim() -> bool:
	# UTC day high-water marks survive timezone changes and clock rollback.
	var today := utc_day()
	var granted := false
	if today > state.last_day:
		state.last_day = today
		state.day = int(state.day) % 30 + 1
		state.gems += Catalog.MILESTONES.get(state.day,1)
		add_token("skip_5",1)
		if state.day == 30: state.owned[Catalog.VEHICLE] = true
		granted = true
	if member() and today >= state.last_day and today > state.member_day:
		state.member_day = today
		state.gems += 2 + vip()
		add_token("skip_30",1)
		if int(state.day) in Catalog.MILESTONES: add_token("skip_60",1)
		granted = true
	return granted

func free_wait(seconds: float) -> bool:
	return seconds < 60.0 or (vip() > 0 and seconds <= 60.0 * (1 + vip()))

func reduction(seconds: float, token: String) -> float:
	if not is_finite(seconds) or seconds <= 0.0: return 0.0
	if free_wait(seconds): return seconds
	if token not in Catalog.TOKEN_SECONDS or int(state.tokens.get(token,0)) < 1: return 0.0
	return minf(seconds,Catalog.TOKEN_SECONDS[token])

func offer_at_open(opening: bool, tutorial: bool, raid: bool, building: bool) -> bool:
	if not opening or opening_checked: return false
	opening_checked = true
	if state.promo_dismissed: return false
	if state.promo_shown >= 0 and now.call() - state.promo_shown < PROMO_INTERVAL: return false
	return level > 5 and not (tutorial or raid or building or state.opt_out or state.owned.has(Catalog.FIRST))

func tokens_used(id: String) -> void:
	state.tokens[id] -= 1
