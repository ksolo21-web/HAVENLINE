extends SceneTree

const Wallet = preload("../../../w1/store/wallet_fixture.gd")
const Origin = Wallet.Origin
const Tender = Wallet.Tender
const Kind = Wallet.TimerKind
var count := 0
var fails := 0

func _initialize() -> void:
	var w := Wallet.new()
	check(not w.grant(false, "a", Origin.FREE_EARNED, 125), "unverified grant")
	check(w.grant(true, "a", Origin.FREE_EARNED, 125), "125 accepted")
	check(not w.grant(true, "a", Origin.FREE_EARNED, 1), "grant replay")
	check(w.grant(true, "b", Origin.STORE_PAID, 20), "paid source")
	check(w.grant(true, "c", Origin.GM, 20), "GM source isolated")
	check(w.snapshot() == [125, 20, 20, 125, 0], "no lifetime inflation")
	check(w.settle_offer(true, 4, "id", Tender.GEMS, 126, false, false) == "W1:L4:id", "accepted test Gem spend")
	check(w.snapshot() == [0, 19, 20, 125, 0], "free first")
	check(not w.grant(true, "d", Origin.FREE_EARNED, 1), "126th held even after spending")
	check(w.settle_offer(true, 4, "id", Tender.MATERIALS, 0, false, false).is_empty(), "one receipt across tenders")
	check(w.settle_offer(true, 4, "partial", Tender.GEMS, 1, true, false).is_empty(), "no switch after partial")
	check(w.settle_offer(true, 4, "partial", Tender.MATERIALS, 0, true, false) == "W1:L4:partial", "materials may finish verified partial")
	check(w.settle_offer(true, 5, "id", Tender.MATERIALS, 0, false, false) == "W1:L5:id", "scope by level")
	check(w.gem_offer_count(4) == 1 and w.gem_offer_count(5) == 0, "level and tender counter")
	check(w.settle_offer(true, 5, "held", Tender.GEMS, 1, false, true).is_empty(), "held policy")
	check(w.settle_offer(true, 5, "mixed", Tender.MATERIALS, 1, true, false).is_empty(), "mixed tender")
	check(w.settle_offer(false, 5, "unearned", Tender.MATERIALS, 0, false, false).is_empty(), "no unverified completion")
	check(w.settle_offer(true, 5, "gm", Tender.GEMS, 20, false, false).is_empty(), "normal debit cannot use GM")
	var other := Wallet.new()
	check(other.settle_offer(true, 4, "id", Tender.MATERIALS, 0, false, false) == "W1:L4:id", "tender-independent identity")
	check(not w.first_hearth(false, 5, "disabled"), "disabled outside mock")
	check(not w.first_hearth(true, 4, "early"), "L5 completion required")
	check(w.first_hearth(true, 5, "pack") and w.snapshot() == [0, 35, 20, 125, 3], "exact pack assets")
	check(not w.first_hearth(true, 6, "duplicate"), "single owner claim fixture")
	check(w.skip_timer(true, "free", Kind.BUILD, 50, true, 0, true) == -1, "free finish shown first")
	check(w.skip_timer(true, "47m", Kind.BUILD, 2820, true, 0, false) == 1020, "47 minutes becomes 17")
	check(w.skip_timer(true, "47m", Kind.BUILD, 1020, false, 1, false) == -1, "no stacking")
	check(w.skip_timer(true, "29m", Kind.PRODUCTION, 1740, true, 0, false) == 0, "production timer")
	check(w.skip_timer(true, "mixed", Kind.BUILD, 30, true, 1, false) == -1, "one timer tender")
	for kind: int in [Kind.RAID, Kind.DELIVERY, Kind.LOOT]:
		check(w.skip_timer(true, "held", kind, 30, true, 0, false) == -1, "timer excluded %d" % kind)
	check(w.skip_timer(false, "unverified", Kind.BUILD, 30, true, 0, false) == -1, "no unverified timer")
	check(w.skip_timer(true, "ended", Kind.BUILD, 0, true, 0, false) == -1, "no spent token on ended timer")
	check(w.skip_timer(true, "30m", Kind.BUILD, 1800, true, 0, false) == 0 and w.snapshot()[4] == 0, "exact token boundary")
	check(w.skip_timer(true, "out", Kind.BUILD, 20, true, 0, false) == -1, "no token overdraft")
	check(w.skip_timer(true, "gem", Kind.PRODUCTION, 20, false, 1, false) == 0 and w.snapshot()[1] == 34, "verified mock Gem timer")
	check(w.gem_offer_count(4) == 1 and w.gem_offer_count(5) == 0, "timer cannot mint offer receipt")
	print("W1 C WALLET: %s (%d/%d checks; fixture only, no billing)" % ["PASS" if fails == 0 else "FAIL", count - fails, count])
	quit(int(fails > 0))

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		fails += 1
		push_error(label)
