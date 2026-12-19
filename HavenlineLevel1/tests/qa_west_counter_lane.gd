extends "res://tests/qa_yard_upgrades.gd"
## Use the paid campaign and normal Build touches. Waiting visitors are not
## market receipts. Only a handoff at the existing west hatch can sell food.
const DT := 1.0 / 60
var max_visible := 0
var outside := true
var closest := INF

func _initialize() -> void:
	if not Session.isolated(self,"res://tests/qa_west_counter_lane.gd"):
		play.call_deferred()

func play() -> void:
	# Load the paid physical network in _ready, before entering L14.
	# Restoring the ledger alone after a fresh L1 boot leaves L1 route geometry.
	if not preload("res://tests/qa_workshop_profile.gd").install_earned_start(OS.get_cmdline_user_args(),10):
		push_error("Could not seed the earned L10 campaign in the disposable profile")
		quit(1)
		return
	var world = chapter_end()
	var base := book.snapshot()
	await _lane(world,base)
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	print("WEST_LANE checks=",checks," max_visible=",max_visible," min_gap=",closest," outside=",outside," failed=",failed)
	quit(int(failed))

func _sample(counter,world) -> void:
	var spots: Array[Vector3] = []
	for group in [counter.queue,counter.leaving]:
		for guest in group:
			var at: Vector3 = guest.body.global_position
			for other in spots: closest = minf(closest,at.distance_to(other))
			spots.append(at)
			if at.x > -12.0 or at.x < -13.4 or at.z > 7.181 or at.z < 1.224 or world.field_env.is_inside_camp(at):
				outside = false
	max_visible = maxi(max_visible,spots.size())

func _lane(world, base: Dictionary) -> void:
	await _stage(world,base,14)
	var panel = world.opening_hud.camp_dock.planning_panel
	var counter = world.counter
	var loop = world.settlement_loop
	var journal := book.settlement
	counter.set_active(false,journal.served)
	counter.set_active(true,journal.served)
	var unpaid := book.snapshot()
	var hatch: Vector3 = counter.hatch_shelf.global_position
	check(not counter.twin_lane and not counter.lane_floor,"original exterior queue")
	supply("wood",1)
	await _tap_payment(panel)
	check(not counter.lane_floor,"deposit cannot open the lane")
	var stage := 0
	for id in ["customer_lane_2_step1","customer_lane_2_step2","customer_lane_2"]:
		await _pay(panel,id)
		stage += 1
		check(counter.lane_floor and counter.lane_floor.stage == stage and counter.twin_lane == (stage==3),"paid board stage %d" % stage)
		if failed: return
		check(counter.lane_floor.get_child_count() == 2*stage,"two sets of floor boards")
	var saved := book.snapshot()
	panel.hide()
	await process_frame
	check(book.restore(unpaid),"earlier save restores")
	world._refresh_field()
	check(not counter.twin_lane and not counter.lane_floor,"rollback removes both lanes")
	check(book.restore(saved),"restore paid lane")
	world._refresh_field()
	journal = book.settlement
	check(counter.twin_lane and counter.lane_floor.get_child_count()==6 and hatch==counter.hatch_shelf.global_position,"single hatch after reload")
	loop.conveyors._layout_changed()
	loop.conveyors.refresh_paths()
	var feed = counter._serving_feed()
	check(feed != null and feed.receiver != null and feed.tracks.is_empty(),"only the wide output feeds the hatch")
	if failed: return
	var def := Orders.definition(14)
	check(def.after_delivery(1,true)==0 and def.after_delivery(2,true)==42 and def.after_delivery(2,false)==70,"one 40 percent reduction")
	var sold := int(journal.served)
	journal.campaign.next_order_in = 1.0
	loop.advance_campaign_demand(.5)
	counter._walk_queue(DT)
	check(counter.queue.is_empty(),"respect first customer cooldown")
	loop.advance_campaign_demand(.5)
	counter._walk_queue(DT)
	check(counter.queue.size()==1,"first arrival at the deadline")
	if failed: return
	for i in 8:
		for frame in 230:
			counter._walk_queue(DT)
			_sample(counter,world)
		if i==0:
			loop.advance_campaign_demand(41.9)
			counter._walk_queue(DT)
			check(counter.queue.size()==1,"no early second arrival")
			loop.advance_campaign_demand(0.11)
		else:
			loop.advance_campaign_demand(42.0)
		counter._walk_queue(DT)
	check(counter.queue.size()==6 and counter.lane_floor.waiting==2,"two additional FIFO places without more bodies")
	if failed: return
	for i in 6:
		check(counter.queue[i].body.position.distance_to(counter._slot(i))<.035 and counter.queue[i].order==sold+1+i,"ordered arrival %d" % i)
	check(absf(counter.queue[1].body.position.x - counter.queue[2].body.position.x) > .65,"two distinct approaches")
	check(journal.served == sold and journal.market.order.is_empty(),"no reserved receipts or early payments")
	var portions := def.portions(0)
	supply("meat",portions)
	book.carried.meat -= portions
	journal.cooked += portions
	journal.counter_stock += portions
	var opening_stock := int(journal.counter_stock)
	var cash := int(journal.market.counter_cash)
	journal.market.order = Orders.prepare_trade(book,null,null,0,true)
	var price := int(journal.market.order.price)
	counter.show_goods(journal)
	for tick in 420:
		if tick == 1:
			check(counter.sale_goods.size()==2 and feed.runs.is_empty(),"two portions collected without a transfer belt")
			for piece in counter.sale_goods.size():
				check(counter.sale_goods[piece].source.is_equal_approx(counter.stock_position("meal",piece)), "pickup begins on the occupied tray slot")
		if journal.served == sold or counter.sale_committed:
			counter.advance(DT)
		else:
			# Inspect the second customer at the hatch before starting
			# the next handoff. L14 splits three meals into 2 + 1.
			counter._walk_queue(DT)
		counter.show_goods(journal)
		_sample(counter,world)
	check(journal.served==sold+1 and journal.market.counter_cash==cash+price and journal.counter_stock==opening_stock-2,"one payment and one stock debit")
	check(journal.campaign.next_order_in==0.0 and counter.front_ready(sold+2),"second line takes the hatch for the next batch without an extra cooldown")
	check(counter.queue.size()==6 and counter.lane_floor.waiting==1 and counter.queue[-1].order==sold+7,"reserve fills vacancy after departure")
	check(max_visible==6 and outside and closest>=.42,"all guests stay clear of each other and the fence")
	check(read(book.snapshot())!=null,"valid paid visit")
	for tick in 420:
		counter.advance(DT)
		counter.show_goods(journal)
		_sample(counter,world)
	check(journal.served==sold+2 and journal.market.counter_cash==cash+price+1 and journal.counter_stock==opening_stock-3,"split order charged once per portion")
	check(journal.campaign.next_order_in==42.0 and counter.front_ready(sold+3),"paid interval after the whole order")
	check(counter.queue.size()==6 and counter.lane_floor.waiting==0 and counter.queue[-1].order==sold+8,"second reserve fills vacancy")
	check(max_visible==6 and outside and closest>=.42,"second departure also clears the live line")
	var previous = world.encounters.raids.clock.phase
	world.encounters.raids.clock.phase = "warning"
	counter._walk_queue(DT)
	world.encounters.raids.clock.phase = previous
	check(counter.queue.is_empty() and counter.lane_floor.waiting==0 and counter.next_order==sold+3,"shelter clears reservations without losing the next ticket")
