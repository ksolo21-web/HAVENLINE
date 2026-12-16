extends SceneTree

const Service = preload("res://store/store_service.gd")
const Catalog = Service.Catalog
const Jobs = preload("res://store/field_jobs.gd")
const Save = preload("res://field_save.gd")
const Replica = preload("res://account/account_replica.gd")
const Profile = preload("res://tests/lifecycle_test_profile.gd")
var failures := []
var count := 0
var clock := 86400*100-1

class Transactions:
	extends RefCounted
	func can_transact(): return true

class Authority:
	extends RefCounted
	var audits := {}
	var linked := true
	func verified_role():
		return "GAME_MASTER" if linked else ""
	func authorize_and_audit(request,id,grant):
		if not linked or grant != "GM_ZERO_COST_CLAIM": return false
		audits[request] = id
		return true

func check(ok: bool, message: String) -> void:
	count += 1
	if not ok:
		push_error(message)
		failures.append(message)

func _initialize() -> void:
	var shop := Service.new()
	var legacy := Service.empty()
	legacy.erase("promo_shown")
	legacy.erase("promo_dismissed")
	for old in ["gems_16","gems_40","gems_80"]:
		legacy.receipts[old] = {"sku":old,"currency":"preview","spent":0,"grant":"PREVIEW"}
	check(shop.restore(legacy) and shop.state.receipts.size()==3 and shop.state.promo_shown==-1 and not shop.state.promo_dismissed,"legacy packs and missing launch fields")
	check(shop.restore({"gems":7}) and shop.state.gems==7 and shop.state.owned.is_empty(),"missing keys default")
	check(not shop.restore({"receipts":{"bad":{}}}),"malformed known receipt rejected")
	shop.restore({})
	var packs := {"pocket":[20,99],"pile":[110,499],"bag":[250,999],"sack":[550,1999],"crate":[1500,4999],"chest":[3200,9999]}
	for name in packs:
		var id: String = "gem_pack_"+name
		var item: Dictionary = shop.items[id]
		var quote := shop.quote(id)
		check([item.quantity,item.usd]==packs[name] and quote.charge==0 and shop.purchase(id,quote) and shop.purchase(id,quote) and shop.state.gems==item.quantity,"one grant "+id)
		quote.charge=1
		check(not shop.purchase(id+"paid",quote),"never charge "+id)
		shop.restore({})
	for id in Catalog.TOKEN_SECONDS:
		check(shop.items[id].gems==maxi(1,floori(Catalog.TOKEN_SECONDS[id]/120.0)),"token rate "+id)
	for row in [["cos_c1_coat_ember",199,40],["cos_c1_coat_spruce",199,40],["cos_truck_paint_aurora",299,60],["cos_garage_paint_aurora",99,20]]:
		check(shop.items[row[0]].usd==row[1] and shop.quote(row[0],"gems").spent==row[2],"Pocket parity "+row[0])
	shop.now = func(): return clock
	shop.level=6
	shop.state.promo_shown = clock
	clock += 72*3600-1
	Service.opening_checked=false
	check(not shop.offer_at_open(true,false,false,false),"72h suppression")
	clock += 1
	Service.opening_checked=false
	check(shop.offer_at_open(true,false,false,false),"auto close eligible at 72h")
	shop.state.promo_dismissed=true
	Service.opening_checked=false
	check(shop.restore(shop.state.duplicate()) and not shop.offer_at_open(true,false,false,false),"dismissal persisted")
	shop.restore({})
	for level in range(1,6):
		shop.level = level
		check(shop.quote(Catalog.FIRST).is_empty(),"starter locked")
		Service.opening_checked = false
		check(not shop.offer_at_open(true,false,false,false),"early promo blocked")
	shop.level = 6
	for i in 4:
		Service.opening_checked = false
		check(not shop.offer_at_open(i!=0,i==1,i==2,i==3),"unsafe promo blocked")
	Service.opening_checked = false
	shop.state.opt_out = true
	check(not shop.offer_at_open(true,false,false,false),"opt out")
	shop.state.opt_out = false
	Service.opening_checked = false
	check(shop.offer_at_open(true,false,false,false) and not shop.offer_at_open(true,false,false,false),"session cap")
	var starter := shop.quote(Catalog.FIRST)
	check(shop.purchase("a",starter) and shop.purchase("a",starter) and not shop.purchase("b",starter),"once only")
	check(shop.state.gems==16 and shop.state.tokens.skip_30==3 and shop.state.owned.has_all(Catalog.STARTER),"starter contents")
	var pet := shop.quote("pet_dog","gems")
	var altered := pet.duplicate()
	altered.spent = 0
	check(not shop.purchase("b",altered) and not shop.purchase("a",pet),"reject forged quote or reused key")
	check(shop.purchase("b",pet) and shop.purchase("b",pet) and shop.state.gems==12,"single debit")
	check(shop.equip("pet_dog") and shop.loadout(0,true) and shop.equip("pet_dog") and shop.state.equipped.is_empty() and shop.loadout(0,false),"equip and recall")
	round_trip(shop,pet)
	check(shop.reduction(59.99,"")==59.99 and shop.reduction(60,"")==0 and shop.reduction(2000,"skip_30")==1800,"free boundary and token limit")
	var pressure := preload("res://field_camp_pressure.gd").new()
	pressure.armed = true
	pressure.group_s = 2000
	var raids := {"pressure":pressure,"clock":{"phase":"quiet"}}
	var game := {"encounters":{"raids":raids}}
	check(Jobs.shorten_raid_wait(game,shop,"skip_30") and pressure.group_s == 200 and shop.state.tokens.skip_30==2,"wait only")
	raids.clock.phase = "fight"
	check(not Jobs.shorten_raid_wait(game,shop,"skip_30") and pressure.group_s==200,"cannot skip fight")
	check(Jobs.away_cap({"settlement":{"level":10}})==0 and Jobs.away_cap({"settlement":{"level":11},"build_order":[]})==28800,"offline caps")
	var ledger := {"level":2,"market":{"order":{}},"served":0,"campaign":{"start_served":0,"next_order_in":61.0}}
	var queue := {"inventory":{"settlement":ledger},"counter":{"active":true,"queue":[]},"settlement_loop":Transactions.new()}
	check(Jobs.shorten_customer_wait(queue,shop,"skip_30") and ledger.campaign.next_order_in==0 and shop.state.tokens.skip_30==1,"shorten demand cooldown only")
	check(not Jobs.shorten_customer_wait(queue,shop,"skip_30") and ledger.served==0 and ledger.market.order.is_empty(),"no instant sale or double debit")
	ledger.campaign.next_order_in=59.0
	check(Jobs.shorten_customer_wait(queue,shop,"") and shop.state.tokens.skip_30==1,"ordinary short cooldown is free")
	ledger.market.order = {"id":1}
	ledger.campaign.next_order_in = 20.0
	check(not Jobs.shorten_customer_wait(queue,shop,""),"never replace a pending order")
	var malformed := shop.state.duplicate(true)
	malformed.loadouts["-1"] = {}
	check(not shop.restore(malformed) and shop.state.gems==12,"invalid loadout rejected atomically")
	check(shop.claim() and not shop.claim(),"one login per UTC day")
	clock += 1
	check(shop.claim() and shop.state.day==2,"UTC boundary")
	clock -= 86400
	check(not shop.claim(),"clock rollback")
	clock += 8*86400
	check(shop.claim() and shop.state.day==3,"missed days retained")
	for day in range(4,31):
		clock += 86400
		var before := int(shop.state.gems)
		check(shop.claim() and shop.state.gems-before==Catalog.MILESTONES.get(day,1),"calendar day %d"%day)
	check(shop.state.owned.has(Catalog.VEHICLE),"day 30 vehicle")
	check(shop.purchase("vip",shop.quote(Catalog.VIP)) and shop.vip()==1 and shop.free_wait(120) and shop.slots()==4,"VIP")
	clock -= 86400
	check(not shop.claim(),"no backdated premium claims")
	clock += 86400
	check(shop.claim() and not shop.claim() and shop.state.tokens.skip_60==1,"premium same day")
	check(shop.quote("pet_fox","gems").spent<4,"discount")
	check(shop.cancel() and shop.member(),"cancel keeps term")
	clock += Service.MONTH
	check(not shop.member() and shop.slots()==1 and shop.state.owned.has("pet_dog") and not shop.free_wait(120),"lapse retains ownership")
	var gm := Service.new()
	var server := Authority.new()
	gm.authority = server
	for id in gm.items:
		# Test each SKU on a fresh account. First Hearth grants three other SKUs.
		gm = Service.new()
		gm.authority = server
		var quote := gm.quote(id)
		check(quote.get("spent")==0 and gm.purchase(id,quote) and gm.purchase(id,quote) and server.audits.has(id),"GM audit "+id)
		if id == Catalog.VIP: check(gm.state.plan == "","owner claims never persist a role")
	server.linked = false
	check(not gm.owner() and not gm.purchase("forged",{"owner":true}),"role invalidated")
	print("STORE_SERVICE ",count-failures.size(),"/",count," ",failures)
	quit(int(not failures.is_empty()))

func round_trip(shop, offer) -> void:
	var book := Save.Inventory.new()
	var costs := Save.Progress.Levels.campaign_offers()
	var old = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l02_start_v18.json"))
	check(book.configure(costs) and book.restore(old) and not book.world_state.has(Service.KEY),"old v18 empty store")
	var future := book.snapshot()
	future.world[Service.KEY]={"future_test_field":42,"gems":7}
	check(book.restore(future) and book.world_state[Service.KEY].gems==7 and not book.world_state[Service.KEY].has("future_test_field"),"unknown key ignored without losing campaign")
	check(book.restore(old),"restore without store")
	var before := book.snapshot()
	book.world_state[Service.KEY] = shop.state.duplicate(true)
	var packet := Replica.packet(book.snapshot())
	var directory := Profile.make_directory()
	var save := Save.new()
	var next := Save.Inventory.new()
	check(save.configure(PackedStringArray([Save.Profile.FLAG+directory])) and next.configure(costs),"isolated save")
	check(Replica.commit_to_save(save,costs,JSON.parse_string(packet.payload)) and save.load_into(next)==OK,"cloud packet to disk")
	var restored := Service.new()
	check(restored.restore(next.world_state.get(Service.KEY,{})) and restored.state.gems==12 and restored.state.equipped.get("pet")=="pet_dog" and restored.purchase("b",offer) and restored.state.gems==12,"restore and retry")
	var after := next.snapshot()
	after.world.erase(Service.KEY)
	check(Replica.packet(before)==Replica.packet(after),"no change to bills, exit, receipts or save version")
	var bad := book.snapshot()
	bad.world[Service.KEY].gems = -1
	check(not next.restore(bad),"reject invalid wallet")
	Profile.remove_owned(directory)
