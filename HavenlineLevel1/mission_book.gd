extends RefCounted
## Local account projection. Rebind to the restored world on every transaction.
signal mission_completed(goal: String)

static var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/w1_missions.json"))
var state: Dictionary
var current_level: int
var pending: Dictionary
var clock := func(): return Time.get_unix_time_from_system()

func _init(world: Dictionary, owner := "local", level := 1) -> void:
	current_level = level
	pending = world.get("pending_level_rewards", {})
	var accounts: Dictionary = world.get_or_add("missions", {})
	state = accounts.get_or_add(owner, {"counts":{}, "claims":{}, "bank":{}, "earned":0,
		"owned":{}, "pads":{}, "verified":{}, "weeks":0, "spent":{}, "discoveries":{}, "backfilled":true})

## Only imported campaigns lack this marker. New offline completions still
## require the ceremony's pending receipt, even after a cold restart.
static func restore_campaign(world: Dictionary, level: int) -> bool:
	var accounts: Dictionary = world.get("missions", {})
	normalize(accounts)
	if level <= 1 and not accounts.has("local"): return false
	if accounts.get("local", {}).get("backfilled", false): return false
	var ledger = new(world, "local", level)
	for past in range(1, mini(level, catalog.levels.size() + 1)):
		var id := str(past)
		if catalog.levels[id].status != "approved": continue
		# A pending exit receipt is an unconfirmed offline completion, not
		# imported history. Keep it for the ceremony's confirm() to settle.
		if id in ledger.pending: continue
		var goal := "level/" + id
		if goal in ledger.state.claims or ledger._award(goal, ledger.level_rewards(past)):
			ledger.state.verified[id] = true
	ledger.state.backfilled = true
	return true

static func _amount(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= 0 and int(value) == value

## Repair each replica independently. Do not replay levels into a reset account.
static func repair(accounts: Variant) -> Dictionary:
	var world := {"missions":{}}
	if accounts is Dictionary:
		for owner in accounts:
			var old: Variant = accounts[owner]
			if valid({owner:old}):
				world.missions[owner] = old
				continue
			var fresh: Dictionary = new(world, owner).state
			if not old is Dictionary: continue
			var bank: Dictionary = old.bank if old.get("bank") is Dictionary else {}
			# Fail closed on an unreadable lifetime counter. Never reopen the cap.
			fresh.earned = mini(int(old.earned), int(catalog.cap)) if _amount(old.get("earned")) else int(catalog.cap)
			if _amount(bank.get("gems")):
				fresh.bank.gems = mini(fresh.earned, int(bank.gems))
			if _amount(bank.get("purchased_gems")):
				fresh.bank.purchased_gems = int(bank.purchased_gems)
			if old.get("claims") is Dictionary:
				for key in old.claims:
					if key is String and key.begins_with("external/") and is_same(old.claims[key], true):
						fresh.claims[key] = true
	new(world)
	return world.missions

static func gem_sum(rows: Array) -> int:
	var total := 0
	for row in rows:
		if row.kind == "gems": total += int(row.qty)
	return total

static func budget(data: Dictionary) -> int:
	var sum := int(data.calendar) # Includes reserved ladders once via their tier rows.
	for group in [data.levels.values(), data.sets.values(), data.nodes, data.firsts.values()]:
		for row in group: sum += gem_sum(row.get("rewards", row.get("grants", [])))
	for tier in data.tiers: sum += gem_sum(tier) * data.ladders.size()
	return sum + int(data.weekly.weeks) * (gem_sum(data.weekly.cache) + data.weekly.cards.size() * gem_sum(data.weekly.rewards))

static func valid(accounts: Variant) -> bool:
	if not accounts is Dictionary: return false
	for account in accounts.values():
		if not account is Dictionary: return false
		for key in ["counts","claims","bank","owned","pads","verified","spent","discoveries"]:
			if not account.get(key) is Dictionary: return false
		for value in account.bank.values()+account.counts.values()+[account.get("earned"),account.get("weeks")]:
			if not _amount(value): return false
		if account.earned > catalog.cap or account.bank.get("gems",0) > account.earned: return false
		if account.weeks > catalog.weekly.weeks: return false
		if not account.get("backfilled", false) is bool: return false
		for key in ["claims", "pads", "verified", "discoveries"]:
			for flag in account[key].values():
				if not flag is bool or not flag: return false
		for reservation in account.spent.values():
			if not reservation is Array or reservation.size() != 2 or not reservation[0] is String: return false
			var amount: Variant = reservation[1]
			if not (amount is int or amount is float) or amount <= 0 or int(amount) != amount: return false
		for items in account.owned.values():
			if not items is Array: return false
			for item in items:
				if not item is String: return false
	return true

## JSON numbers reopen as floats. Rebuild the same integer wire types so
## AccountReplica.packet does not create a phantom revision on every reload.
static func normalize(accounts: Dictionary) -> void:
	for account in accounts.values():
		for key in ["earned","weeks"]: account[key] = int(account[key])
		for group in [account.bank,account.counts]:
			for key in group: group[key] = int(group[key])
		for reservation in account.spent.values():
			reservation[1] = int(reservation[1])

func balance(key: String) -> int:
	return int(state.bank.get(key, 0))

func gem_balance() -> int:
	return balance("gems") + balance("purchased_gems")

func skip_token_balance(minutes: int) -> int:
	return balance(str(minutes))

func owned_titles() -> Array:
	return state.owned.get("title", []).duplicate()

func owned_cosmetics() -> Array:
	return state.owned.get("cosmetic", []).duplicate()

func reserve(key: String, qty: int, receipt: String) -> bool:
	if receipt.is_empty() or receipt in state.spent or qty <= 0 or balance(key) < qty: return false
	if key != "gems" and not catalog.token_minutes.any(func(minutes): return str(int(minutes)) == key): return false
	state.spent[receipt] = [key, qty]
	state.bank[key] = balance(key) - qty
	return true

func grant_reward(source: String, reward: Dictionary, receipt_id: String) -> bool:
	if reward.get("kind") == "pet" or receipt_id.is_empty(): return false
	return _award("external/"+source+"/"+receipt_id, [reward])

## Separate store receipt seam. A mission source string can never waive the cap.
func grant_purchased_gems(qty: int, receipt_id: String) -> bool:
	if receipt_id.is_empty(): return false
	return _award("external/purchase/"+receipt_id, [{"kind":"gems","qty":qty}], true)

func _award(goal: String, rows: Array, purchased := false) -> bool:
	if goal in state.claims: return false
	for r in rows:
		if r.get("kind") not in ["gems","skip_token","renown","title","journal","field_guide","profile_badge","decor","cosmetic","pet","pet_token","chapter_chest"]: return false
		if r.get("qty",0) <= 0 or int(r.qty) != r.qty: return false
		if r.kind == "skip_token" and not catalog.token_minutes.any(func(minutes): return minutes == r.get("minutes")): return false
		if r.kind == "pet" and not ((goal == "level/3" and r.id == "pet_dog") or (goal == "level/7" and r.id == "pet_owl")): return false
	var amount := 0 if purchased else gem_sum(rows)
	if state.earned + amount > mini(125, int(catalog.cap)):
		push_warning("World 1 Gem limit refused " + goal)
		return false
	state.earned += amount
	state.claims[goal] = true
	var advance := false
	for r in rows:
		if r.kind in ["gems","skip_token","renown"]:
			var key := str(int(r.minutes)) if r.kind == "skip_token" else str(r.kind)
			if purchased: key = "purchased_gems"
			state.bank[key] = balance(key) + int(r.qty)
			if key == "renown": advance = true
		else:
			var owned: Array = state.owned.get_or_add(r.kind, [])
			var label: String = r.get("label",r.get("id",""))
			# Different nodes can grant distinct items with identical display copy.
			if goal.begins_with("node/") or label not in owned: owned.append(label)
	if advance:
		for i in catalog.nodes.size():
			var node: Dictionary = catalog.nodes[i]
			if node.at > balance("renown"): break
			_award("node/"+str(i+1), node.rewards)
	mission_completed.emit(goal)
	return true

func renown(qty: int) -> Dictionary:
	return {"kind":"renown","label":"Renown","qty":qty}

func historical(level: int) -> bool:
	return level < current_level and str(level) not in pending

func chapter_end(level: int) -> bool:
	return catalog.chapters.any(func(chapter): return chapter.end == level)

func level_rewards(level: int) -> Array:
	var rewards: Array = catalog.levels[str(level)].grants.duplicate()
	var bonus := int(catalog.renown.chapter) if chapter_end(level) else 0
	rewards.append(renown(int(catalog.renown.level) + bonus))
	return rewards

## previously_seen is per presentation class. Only a durable level receipt
## (or an older, non-pending level in the loaded save) suppresses a grant.
func confirm(level: int, grants: Array) -> void:
	var id := str(level)
	if id not in catalog.levels: return
	var row: Dictionary = catalog.levels[id]
	var key := "level/"+id
	if key in state.claims: return
	if historical(level): return
	if row.status != "approved" or grants.size() != row.grants.size(): return
	for expected in row.grants:
		if not grants.any(func(g): return g.get("id")==expected.id and g.get("kind")==expected.kind and g.get("qty")==expected.qty and g.get("minutes")==expected.get("minutes")): return
	if _award(key,level_rewards(level)):
		state.verified[id] = true
		pending.erase(id)

func week_number() -> int:
	# Monday UTC, with a replaceable server clock.
	return floori((float(clock.call())+259200.0)/604800.0)

func week() -> String:
	return "week/"+str(week_number())+"/"

func weekly_cache() -> Array:
	# Keep the preview accurate on the week the last Gem cache was claimed.
	if state.weeks < catalog.weekly.weeks or week()+"gems" in state.claims:
		return catalog.weekly.cache
	return catalog.weekly.cache.filter(func(row): return row.kind != "gems")

func weekly_cards(owned: Array) -> Array:
	var cards: Array = []
	for main in catalog.weekly.cards:
		var eligible: Array = [main]
		for option in catalog.weekly.alternates:
			if option.event == main.event: eligible.append(option)
		eligible = eligible.filter(func(card): return card.requires in owned)
		if eligible.is_empty(): return []
		cards.append(eligible[week_number() % eligible.size()])
	return cards

func discover(kind: String) -> void:
	if current_level < catalog.ladders.field_guide.min_level or kind in state.discoveries: return
	state.discoveries[kind] = true
	record("field_guide",current_level)

func unlocked() -> bool:
	return str(int(catalog.weekly.unlock)) in state.verified

func count(event: String) -> int:
	return int(state.counts.get(event,0))

static func tier_rows(ladder: Dictionary, index: int) -> Array:
	var rows: Array = catalog.tiers[index].duplicate(true)
	for r in rows: r.label = r.label.format(ladder)
	return rows

func record(event: String, level: int, context := {}) -> void:
	if context.get("skipped",false) or context.get("paid",false): return
	var ladder: Dictionary = catalog.ladders.get(event, {})
	if not ladder.is_empty() and (level < ladder.min_level or ladder.name in catalog.reserved_ladders):
		return
	if event == "pad":
		var pad := str(context.id)
		if pad in state.pads: return
		state.pads[pad] = true
		_award("pad/"+pad,[renown(catalog.renown.pad)])
		# Normalize final receipts for the ladder only. Keep paid pad IDs intact.
		var receipt := pad.get_file()
		var station: String = catalog.upgrade_aliases.get(receipt,receipt)
		if station in catalog.upgrade_pads: record("upgrade",level)
		if station in catalog.guide_stations: discover(station)
		var id := str(level)
		if id in catalog.sets:
			var group: Dictionary = catalog.sets[id]
			if group.pads.all(func(p): return p in state.pads) and _award("set/"+id,group.rewards):
				if id in catalog.storehouse_sets: record("upgrade",level)
		if level >= 11: load("res://campaign/milestones.gd").pad(self,pad)
		if pad in catalog.firsts: record(pad,level)
	if event in catalog.firsts and level >= catalog.firsts[event].get("min_level",1): _award("first/"+event,catalog.firsts[event].rewards)
	if not ladder.is_empty() and _ladder_credit(event):
		state.counts[event] = count(event)+1
		for i in ladder.steps.size():
			if count(event) >= ladder.steps[i]: _award(event+"/"+str(i+1),tier_rows(ladder,i))
	if event == "raid" and context.get("intact",false): record("intact",level,context)
	if not unlocked(): return
	var prefix := week()
	var complete := true
	var cards := weekly_cards(context.get("standing",[]))
	if cards.is_empty(): return
	for card in cards:
		var key: String = prefix+card.event
		if event == card.event and card.site not in context.get("broken",[]):
			_award(key,catalog.weekly.rewards)
		complete = complete and key in state.claims
	if complete and _award(prefix+"cache", weekly_cache()) and state.weeks < catalog.weekly.weeks:
		state.weeks += 1
		state.claims[prefix+"gems"] = true

## Weekly conditions remain independent of the daily raid ladder allowance.
func _ladder_credit(event: String) -> bool:
	if event not in ["raid","intact"]: return true
	var day := floori(float(clock.call()) / 86400.0)
	var key := event + "_day"
	var credits := event + "_credits"
	if day < count(key): return false
	if day > count(key):
		state.counts[key] = day
		state.counts[credits] = 0
	if count(credits) >= catalog.raid_credits_per_day: return false
	state.counts[credits] = count(credits) + 1
	return true
