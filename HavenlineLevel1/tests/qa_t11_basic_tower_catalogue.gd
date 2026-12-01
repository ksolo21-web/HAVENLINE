extends SceneTree
const Catalogue := preload("res://t11/tower_catalogue.gd")
const Recovery := preload("res://t11/recovery_quote.gd")
const BILL := [{"wood":12,"stone":10},{"wood":8,"stone":8},{"wood":10,"stone":12},{"wood":12,"stone":16},{"wood":16,"stone":18}]
const UNLOCK := [2,15,25,35,45]
var count := 0
var failures := 0

func check(ok: bool, reason: String) -> void:
	count += 1
	if not ok:
		failures += 1
		push_error(reason)

func _initialize() -> void:
	check(Catalogue.next_offer(1,0,0,false).is_empty(),"no opening-level tower offer")
	var previous_dps := 0.0
	for tier in range(1,6):
		var row := Catalogue.tier_data(tier)
		check(row.bill == BILL[tier-1] and row.world_level == UNLOCK[tier-1],"matches draft bill and world threshold")
		var dps: float = row.damage / row.interval_s
		check(dps > previous_dps and dps < 6.67,"each tier improves firing DPS without exceeding truck boss DPS")
		previous_dps=dps
		var offer := Catalogue.next_offer(UNLOCK[tier-1],tier-1,tier-1,false)
		check(offer.get("tower_tier")==tier and offer.get("action")==("build" if tier==1 else "upgrade"),"opens the next sequential tier")
		check(Catalogue.next_offer(UNLOCK[tier-1]-1,tier-1,tier-1,false).is_empty(),"does not open one level early")
		var quote := Recovery.quote("tower",0,34,row.bill,BILL[0])
		check(quote.action=="rebuy" and quote.bill==BILL[0],"destroyed tier always uses the same base quote")
	var first := Catalogue.next_offer(46,0,5,true)
	check(first.action=="rebuy" and first.tower_tier==1 and first.bill==BILL[0],"late-game destruction rebuy starts from tier 1")
	for active in range(1,5):
		var offer := Catalogue.next_offer(46,active,5,false)
		check(offer.action=="restore_tier" and offer.tower_tier==active+1 and offer.bill==BILL[active],"past tier can be earned back in order")
	check(Catalogue.next_offer(46,5,5,false).is_empty(),"fully restored tower cannot buy another tier")
	check(Catalogue.next_offer(46,2,1,false).is_empty(),"impossible journal state rejected")
	check(Catalogue.next_offer(46,0,0,true).is_empty(),"never-built tower cannot be rebought")
	check(Catalogue.next_offer(46,1,5,true).is_empty(),"destroyed site cannot still have an operating tier")
	check(Catalogue.next_offer(46,0,5,false).is_empty(),"ambiguous missing tower cannot silently repurchase")
	var preview := Catalogue.tier_data(2)
	preview.bill.wood=999
	check(Catalogue.tier_data(2).bill.wood==8,"caller cannot mutate the canonical catalogue")
	print("T11_TOWER_CATALOGUE %d/%d" % [count-failures,count])
	quit(0 if failures==0 else 1)
