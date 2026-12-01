extends RefCounted
## Detached native journal projection for a not-destroyed paid Tier 1 cooker.
## No scene/UI/save dependency; caller must validate locality and publish the
## result through the authoritative journal before changing any live visuals.
const Quote := preload("res://t11/recovery_quote.gd")
const NativeRaid := preload("res://field_raid_director.gd")
const SITE := "cooker"
const OFFER := "camp_cooker"

static func intent(state: Dictionary, revision:String) -> Dictionary:
	if revision.length()!=64 or not revision.is_valid_hex_number(false): return {}
	var order: Variant=state.get("build_order")
	var prices: Variant=state.get("paid")
	var world: Variant=state.get("world")
	if not order is Array or order.count(OFFER)!=1 or not prices is Dictionary or not world is Dictionary: return {}
	var pack: Variant=world.get("pack")
	if not pack is Dictionary: return {}
	var clock:=NativeRaid.new()
	if not pack.get("raid") is Dictionary or not clock.restore(pack.raid): return {}
	var hp:=clock.hp(SITE)
	if hp<=0 or hp>=int(NativeRaid.MAX_HP[SITE]): return {}
	var raw: Variant=prices.get(OFFER)
	if not raw is Dictionary or raw.is_empty(): return {}
	var price:Dictionary={}
	for kind:String in raw:
		if kind not in NativeRaid.CONSUMED_KINDS or not NativeRaid._whole(raw[kind]) or raw[kind]<=0: return {}
		price[kind]=int(raw[kind])
	var q:=Quote.quote(SITE,hp,NativeRaid.MAX_HP[SITE],price,{})
	if q.action!="repair": return {}
	return {"site":SITE,"hp":hp,"bill":q.bill,"revision":revision}

static func prepare(state:Dictionary, revision:String, confirmed:Dictionary) -> Dictionary:
	var current:=intent(state,revision)
	if current.is_empty(): return {"status":"unavailable"}
	if confirmed!=current: return {"status":"stale"}
	var pack:Variant=state.get("carried")
	if not pack is Dictionary: return {"status":"unavailable"}
	for kind:String in current.bill:
		if not NativeRaid._whole(pack.get(kind)): return {"status":"unavailable"}
		if pack[kind]<current.bill[kind]: return {"status":"short"}
	var next:=state.duplicate(true)
	var raid:Dictionary=next.world.pack.raid
	for kind:String in current.bill:
		next.carried[kind]-=current.bill[kind]
		var spend: int = int(raid.repair_spend.get(kind,0))
		if current.bill[kind]>9007199254740991-spend: return {"status":"unavailable"}
		raid.repair_spend[kind]=spend+int(current.bill[kind])
	raid.condition.erase(SITE)
	return {"status":"ready","snapshot":next}
