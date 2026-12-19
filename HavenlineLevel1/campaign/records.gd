extends RefCounted
## A read model of events already settled by the raid clock and the storehouse.
## Never pay, repair, spawn, attribute an unobserved kill, or replay away time.
const KEY := "camp_journal_v1"
const LIMIT := 5

static func view(inventory) -> Dictionary:
	var value = inventory.world_state.get(KEY)
	return value if value is Dictionary else {}

static func edit(inventory) -> Dictionary:
	var result := view(inventory)
	inventory.world_state[KEY] = result
	return result

static func begin(inventory, clock) -> void:
	if not inventory.campaign: return
	edit(inventory).active = {"level":int(inventory.settlement.level),"serial":clock.raids_started,
		"gate":clock.entrance,"defeated":{},"damage":{},"assists":{}}

static func add(inventory, bucket: String, key: String, amount := 1) -> void:
	var active = view(inventory).get("active")
	if not active is Dictionary or not active.get(bucket) is Dictionary: return
	var values: Dictionary = active[bucket]
	values[key] = int(values.get(key,0)) + amount

static func finish(inventory, clock, outcome: String) -> void:
	var journal := view(inventory)
	var raid = journal.get("active")
	if not raid is Dictionary or not raid.get("damage") is Dictionary: return
	journal.erase("active")
	raid.outcome = outcome
	raid.cost = {}
	for site in raid.damage:
		for kind in clock.repair_bill(site):
			raid.cost[kind] = int(raid.cost.get(kind,0))+int(clock.repair_bill(site)[kind])
	if not journal.get("raids") is Array: journal.raids = []
	journal.raids.push_front(raid)
	if journal.raids.size() > LIMIT: journal.raids.resize(LIMIT)

static func away(inventory, elapsed: int, credited: int, cap: int, delivery: Dictionary) -> void:
	edit(inventory).away = {"elapsed":elapsed,"credited":credited,"cap":cap,
		"level":int(inventory.settlement.level),"delivery":delivery.duplicate()}

static func duration(seconds: int) -> String:
	if seconds < 60: return "%d s" % seconds
	if seconds < 3600: return "%d min" % (seconds / 60)
	return "%d h %02d min" % [seconds / 3600,(seconds / 60)%60]
