extends SceneTree

const Market = preload("res://field_market.gd")
var checks: Dictionary = {}

func check(label: String, value: bool) -> void:
	checks[label] = value

func empty_market() -> Dictionary:
	return {"market": Market.EMPTY.duplicate(true), "served": 0, "rescued": false,
		"counter_stock": 6, "worker_meal": 0}

func priced(goods: Dictionary) -> Dictionary:
	return {"id": 1, "price": Market.price(goods), "goods": goods}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var base := args[0]
	var sizes := {}
	var files := {}
	var all_rows:Array = []
	for name_ in ["world1_l01_l10.json", "world1_l11_l50.json"]:
		var path := base.path_join(name_)
		var root_data:Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not root_data is Dictionary or not root_data.has("levels"):
			quit(2)
			return
		files[name_] = FileAccess.get_sha256(path)
		all_rows.append_array(root_data.levels)
	var count_above_total := 0
	var count_above_meals := 0
	var first_above_total := 0
	var first_above_meals := 0
	var all_split_valid := true
	for idx in all_rows.size():
		var row:Dictionary = all_rows[idx]
		all_split_valid = all_split_valid and int(row.local_level) == idx+1 and int(row.customer_demands) == row.order_sizes_frozen.size()
		for size_ in row.order_sizes_frozen:
			var n := int(size_)
			sizes[n] = sizes.get(n, 0)+1
			if n > 2:
				count_above_meals += 1
				if first_above_meals == 0: first_above_meals = idx+1
			if n > 3:
				count_above_total += 1
				if first_above_total == 0: first_above_total = idx+1
	check("50 ordered rows and all row order counts match",all_rows.size()==50 and all_split_valid)
	check("all 507 pinned orders classified by size",sizes == {1:16,2:64,3:101,4:143,5:158,6:25})
	for n in [1,2]:
		var j := empty_market()
		j.market.order = Market.new_order(1,n)
		check("funded %d-meal control debits, pays once and passes journal check" % n,
			Market.sell(j,1) and not Market.sell(j,1) and j.served==1 and j.counter_stock==6-n and j.market.counter_cash==n and Market.valid(j,0))
	var j := empty_market()
	j.market.order = Market.new_order(1,3)
	var before := j.duplicate(true)
	check("three meals rejected by per-product validation, not insufficient stock",
		Market.can_fill(j,j.market.order) and not Market.valid_order(j.market.order,1) and not Market.sell(j,1) and j==before)
	j.market.order = priced({"meal":2,"planks":1})
	j.market.counter_products.planks = 1
	before = j.duplicate(true)
	check("funded mixed three-piece order validates but runtime sale rejects it without mutating state",
		Market.valid_order(j.market.order,1) and Market.valid(j,0) and Market.can_fill(j,j.market.order) and not Market.sell(j,1) and j==before)
	j.market.counter_products.planks = 2
	j.market.order = priced({"meal":2,"planks":2})
	before = j.duplicate(true)
	check("funded four-piece order obeys per-product caps but fails total size limit",
		Market.can_fill(j,j.market.order) and not Market.valid_order(j.market.order,1) and not Market.valid(j,0) and not Market.sell(j,1) and j==before)
	j = empty_market()
	j.served = 1
	j.market.sold = {"meal":2,"planks":2,"blocks":0}
	j.market.earned = Market.price(j.market.sold)
	j.market.counter_cash = j.market.earned
	check("balanced completed four-piece receipt also fails the journal aggregate guard",not Market.valid(j,0))
	j.market.sold.planks = 1
	j.market.earned = Market.price(j.market.sold)
	j.market.counter_cash = j.market.earned
	check("aggregate completed three-piece control passes the journal guard",Market.valid(j,0))
	check("first pinned sizes over native sale and shape caps are L13 and L24",first_above_meals==13 and first_above_total==24 and count_above_meals==427 and count_above_total==326)
	print("MARKET_CAPACITY " + JSON.stringify({"checks":checks,"order_histogram":sizes,"orders_over_sale_limit":count_above_meals,"orders_over_shape_limit":count_above_total,"first_over_sale_limit":first_above_meals,"first_over_shape_limit":first_above_total,"data_sha256":files}))
	quit(1 if checks.values().has(false) else 0)
