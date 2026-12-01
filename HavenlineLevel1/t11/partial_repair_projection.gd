extends RefCounted
## Detached journal projection for an owned perimeter site or damaged Tier 1 cooker.
## No scene/UI/save dependency; caller must validate locality and publish the
## result through the authoritative journal before changing any live visuals.
const Quote := preload("res://t11/recovery_quote.gd")
const NativeRaid := preload("res://field_raid_director.gd")
const SITE := "cooker"
const OFFER := "camp_cooker"

static func intent(state: Dictionary, revision:String, site:=SITE) -> Dictionary:
	if revision.length()!=64 or not revision.is_valid_hex_number(false): return {}
	var order: Variant=state.get("build_order")
	var prices: Variant=state.get("paid")
	var world: Variant=state.get("world")
	if not order is Array or not prices is Dictionary or not world is Dictionary: return {}
	var perimeter:bool=site in Quote.PERIMETER
	if not perimeter and site!=SITE: return {}
	if perimeter:
		if order.count("center_hearth")!=1: return {}
	elif order.count(OFFER)!=1: return {}
	var pack: Variant=world.get("pack")
	if not pack is Dictionary: return {}
	var clock:=NativeRaid.new()
	if not pack.get("raid") is Dictionary or not clock.restore(pack.raid): return {}
	var hp:=clock.hp(site)
	var maximum:int=NativeRaid.MAX_HP[site]
	if hp>=maximum: return {}
	if perimeter:
		var perimeter_quote:=Quote.quote(site,hp,maximum,{},{})
		return {"site":site,"hp":hp,"bill":perimeter_quote.bill,"revision":revision} if perimeter_quote.action=="repair" else {}
	if hp<=0: return {}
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
	var site:Variant=confirmed.get("site")
	if not site is String: return {"status":"unavailable"}
	var current:=intent(state,revision,site)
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
	raid.condition.erase(site)
	return {"status":"ready","snapshot":next}
