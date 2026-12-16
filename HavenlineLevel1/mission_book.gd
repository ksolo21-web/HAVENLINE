extends RefCounted
## Local account projection. Rebind to the restored world on every transaction.
signal mission_completed(goal: String)

static var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/w1_missions.json"))
var state: Dictionary
var clock := func(): return Time.get_unix_time_from_system()

func _init(world: Dictionary, owner := "local") -> void:
	var accounts: Dictionary = world.get_or_add("missions", {})
	state = accounts.get_or_add(owner, {"counts":{}, "claims":{}, "bank":{}, "earned":0,
		"owned":{}, "pads":{}, "verified":{}, "weeks":0, "spent":{}})

static func gem_sum(rows: Array) -> int:
	var total := 0
	for row in rows:
		if row.kind == "gems": total += int(row.qty)
	return total

static func budget(data: Dictionary) -> int:
	var sum := int(data.calendar) + int(data.future_ladder_reserve)
	for group in [data.levels.values(), data.sets.values(), data.nodes, data.firsts.values()]:
		for row in group: sum += gem_sum(row.get("rewards", row.get("grants", [])))
	for tier in data.tiers: sum += gem_sum(tier) * data.ladders.size()
	return sum + int(data.weekly.weeks) * (gem_sum(data.weekly.cache) + data.weekly.cards.size() * gem_sum(data.weekly.rewards))

func balance(key: String) -> int:
	return int(state.bank.get(key, 0))

func gem_balance() -> int:
	return balance("gems")

func skip_token_balance(minutes: int) -> int:
	return balance(str(minutes))

func owned_titles() -> Array:
	return state.owned.get("title", []).duplicate()

func owned_cosmetics() -> Array:
	return state.owned.get("cosmetic", []).duplicate()

func reserve(key: String, qty: int, receipt: String) -> bool:
	if receipt.is_empty() or receipt in state.spent or qty <= 0 or balance(key) < qty: return false
	if key != "gems" and int(key) not in catalog.token_minutes: return false
	state.spent[receipt] = [key, qty]
	state.bank[key] = balance(key) - qty
	return true

func grant_reward(source: String, reward: Dictionary, receipt_id: String) -> bool:
	if reward.get("kind") == "pet" or receipt_id.is_empty(): return false
	return _award("external/"+source+"/"+receipt_id, [reward])

func _award(goal: String, rows: Array) -> bool:
	if goal in state.claims: return false
	for r in rows:
		if r.get("kind") not in ["gems","skip_token","renown","title","journal","field_guide","profile_badge","decor","cosmetic","pet","pet_token","chapter_chest"]: return false
		if r.get("qty",0) <= 0 or int(r.qty) != r.qty: return false
		if r.kind == "skip_token" and r.get("minutes") not in catalog.token_minutes: return false
		if r.kind == "pet" and not ((goal == "level/3" and r.id == "pet_dog") or (goal == "level/7" and r.id == "pet_owl")): return false
	var amount := gem_sum(rows)
	if state.earned + amount > mini(125, int(catalog.cap)):
		push_warning("World 1 Gem limit refused " + goal)
		return false
	state.earned += amount
	state.claims[goal] = true
	var advance := false
	for r in rows:
		if r.kind in ["gems","skip_token","renown"]:
			var key := str(int(r.minutes)) if r.kind == "skip_token" else str(r.kind)
			state.bank[key] = balance(key) + int(r.qty)
			if key == "renown": advance = true
		else:
			var owned: Array = state.owned.get_or_add(r.kind, [])
			var label: String = r.get("label",r.get("id",""))
			if label not in owned: owned.append(label)
	if advance:
		for i in catalog.nodes.size():
			var node: Dictionary = catalog.nodes[i]
			if node.at > balance("renown"): break
			_award("node/"+str(i+1), node.rewards)
	mission_completed.emit(goal)
	return true

func renown(qty: int) -> Dictionary:
	return {"kind":"renown","label":"Renown","qty":qty}

func confirm(level: int, grants: Array, previously_seen: bool) -> void:
	var id := str(level)
	if id not in catalog.levels: return
	var row: Dictionary = catalog.levels[id]
	var key := "level/"+id
	if key in state.claims: return
	if previously_seen:
		state.claims[key] = "legacy"
		state.verified[id] = true
		return
	if row.status != "approved" or grants.size() != row.grants.size(): return
	for expected in row.grants:
		if not grants.any(func(g): return g.get("id")==expected.id and g.get("kind")==expected.kind and g.get("qty")==expected.qty and g.get("minutes")==expected.get("minutes")): return
	var rewards: Array = row.grants.duplicate()
	rewards.append(renown(catalog.renown.level))
	if row["class"] == "chapter_chest": rewards.append(renown(catalog.renown.chapter))
	if _award(key,rewards): state.verified[id] = true

func week() -> String:
	# Monday UTC. Replace the injected clock with server time at account integration.
	return "week/"+str(floori((float(clock.call())+259200.0)/604800.0))+"/"

func unlocked() -> bool:
	return str(int(catalog.weekly.unlock)) in state.verified

func count(event: String) -> int:
	return int(state.counts.get(event,0))

static func tier_rows(name: String, index: int) -> Array:
	var rows: Array = catalog.tiers[index].duplicate(true)
	for r in rows: r.label = r.label.replace("{name}",name)
	return rows

func record(event: String, level: int, context := {}) -> void:
	if context.get("skipped",false) or context.get("paid",false): return
	if event == "pet_assist" and level < catalog.pet_start: return
	if event == "pad":
		var pad := str(context.id)
		if pad in state.pads: return
		state.pads[pad] = true
		_award("pad/"+pad,[renown(catalog.renown.pad)])
		var id := str(level)
		if id in catalog.sets:
			var group: Dictionary = catalog.sets[id]
			if group.pads.all(func(p): return p in state.pads): _award("set/"+id,group.rewards)
		if pad in catalog.firsts: record(pad,level)
	if event in catalog.firsts: _award("first/"+event,catalog.firsts[event].rewards)
	if event in catalog.ladders:
		var ladder: Dictionary = catalog.ladders[event]
		state.counts[event] = count(event)+1
		for i in ladder.steps.size():
			if count(event) >= ladder.steps[i]: _award(event+"/"+str(i+1),tier_rows(ladder.name,i))
	if event == "raid" and context.get("intact",false): record("intact",level,context)
	if not unlocked() or state.weeks >= catalog.weekly.weeks: return
	var prefix := week()
	var complete := true
	for card in catalog.weekly.cards:
		var key: String = prefix+card.event
		if event == card.event and (not card.has("requires") or card.requires in context.get("standing",[])):
			_award(key,catalog.weekly.rewards)
		complete = complete and key in state.claims
	if complete and _award(prefix+"cache",catalog.weekly.cache): state.weeks += 1
