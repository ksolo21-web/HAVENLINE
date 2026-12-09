extends SceneTree
## Bound to a unique marked /tmp profile by qa_level1_completion.py.
const Ledger = preload("res://field_inventory.gd")
const Rules = preload("res://field_progression.gd")
const Settlement = preload("res://field_settlement.gd")
const Store = preload("res://field_save.gd")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const ORDER := ["center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat", "expansion_2", "watchtower", "orbit_upgrade"]
const EQUIPMENT := ["camp_cooker","saw_bench","quarry_drill"]
const CAMPAIGN_ORDER := [
	"center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat",
	"expansion_2", "orbit_upgrade", "camp_cooker", "saw_bench",
]
var checks := {}
var failures: Array[String] = []
var observed := {}
var folder := ""
const PLAYER_IDLE := Vector3(3.1, 0, 0.55)
var game
var stage := ""

func _initialize() -> void:
	call_deferred("run")

func check(label: String, condition: bool) -> void:
	checks[label] = condition
	if not condition:
		failures.append(label)
		push_error(label)

func fresh_book():
	var ledger = Ledger.new()
	ledger.configure(Rules.offers({"wood":3}))
	return ledger

func seed_camp(purchases: Array) -> void:
	var book = fresh_book()
	if stage == "campaign-start":
		check("campaign starts with an empty profile", not FileAccess.file_exists(folder.path_join(Store.PRIMARY)))
	for id: String in purchases:
		for kind: String in book.remaining(id):
			for i in int(book.remaining(id)[kind]):
				var token := "earned-%s-%s-%d" % [id, kind, i]
				check("purchase " + token, book.collect(token, kind) and book.payment(id, kind, false))
	book.collect("stored-legacy-meat","meat")
	book.deposit("meat")
	book.collect("carried-legacy-meat","meat")
	book.collect("second-carried-legacy-meat","meat")
	for kind in ["wood","stone"]:
		for i in (11 if kind=="wood" else 5):
			book.collect("legacy-spare-%s-%d"%[kind,i],kind)
	var state: Dictionary = book.snapshot()
	var store := Store.new()
	if "--settlement-v3-writer" in OS.get_cmdline_user_args():
		check("prior build wrote a genuine version-3 ledger",state.version==3 and not state.has("settlement") and state.paid.size()==8)
	else:
		check("current writer produced the supported save version",state.version==book.SAVE_VERSION and state.has("settlement"))
	check("writer committed its own schema and inventory",store.configure(OS.get_cmdline_user_args()) and store.commit(book)==OK and read_disk().version==state.version and read_disk().paid==JSON.parse_string(JSON.stringify(state.paid)))
	check("fixture purchases represented exactly once", state.build_order == purchases and purchases.all(func(id):return book.complete(id)))
	check("prior independent stocks preserved", state.stored.meat==1 and state.carried.meat==2)
	observed["schema"] = state.version

func campaign_exit() -> void:
	# W1-L01 F23: all three storehouse tiers stay in L1. The tower and drill belong to L2.
	var paid := ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","orbit_upgrade","camp_cooker","saw_bench"]
	var state: Dictionary = fresh_book().settlement.duplicate(true)
	state.rescued = true
	state.worker_deliveries = 1
	state.served = 1
	var settlement = preload("res://field_settlement.gd")
	check("campaign exit waits for the first processed timber",not settlement.ready_to_continue(state,paid))
	state.processed_wood = 1
	check("W1-L01 exit accepts its nine paid offers and earned receipts without the owl, tower or drill",settlement.ready_to_continue(state,paid))

func ledger_edges() -> void:
	var book=fresh_book()
	var opened=fresh_book()
	var blank: Dictionary=opened.snapshot()
	var premature: Dictionary=blank.duplicate(true)
	premature.erase("legacy_prices")
	premature["version"]=5
	premature["settlement"]=book.settlement.duplicate(true)
	premature.settlement.rescued=true
	check("survivor receipt cannot precede first hearth",not opened.restore(premature) and opened.snapshot()==blank)
	for n in int(book.remaining("center_hearth").wood):
		book.collect("first-hearth-%d" % n,"wood")
		book.payment("center_hearth","wood",false)
	book.settlement.rescued=true
	check("paid hearth alone cannot release the survivor", not opened.restore(book.snapshot()) and opened.snapshot()==blank)
	for i in book.survivor_cost:
		book.collect("trial-sponsor-%d"%i,"wood")
	book.carried.wood -= book.survivor_cost
	book.settlement.survivor_wood=book.survivor_cost
	book.settlement.survivor_paid=true
	var early: Dictionary=book.snapshot()
	check("paid survivor at first hearth survives without a storage purchase",opened.restore(early) and opened.settlement.rescued and opened.stored.wood==0)
	for key in ["worker_carry_token","worker_deliveries","served","level","processed_stone","processed_wood"]:
		var bad: Dictionary=early.duplicate(true)
		if key=="worker_carry_token": bad.settlement[key]="wood-1"
		else: bad.settlement[key]=2
		check("ineligible " + key + " rejected on old hearth save",not opened.restore(bad) and opened.snapshot()==early)
	var evidence: Dictionary=opened.snapshot()
	evidence.settlement.worker_receipts.append("wood-123")
	check("uncommitted working receipt cannot alter previous checkpoint",opened.settlement.worker_receipts.is_empty() and book.settlement.worker_receipts.is_empty())
	var malformed: Dictionary=early.duplicate(true)
	malformed.settlement["level"]=1.5
	check("fractional level cannot be accepted",not opened.restore(malformed) and opened.snapshot()==early)

func finish() -> void:
	if is_instance_valid(game) and game.get("sound"):
		game.set_physics_process(false)
		game.carry.set_physics_process(false)
		# BootWarmup owns threaded resource requests until it retrieves each result.
		# Short restart phases can finish before the requests have been drained.
		var warmup = game.get_node("BootWarmup")
		while not warmup.finished:
			await process_frame
		await Session.drain_field_audio(self, game)
		game.queue_free()
		for i in 8:
			await process_frame
	print("SETTLEMENT_QA ",JSON.stringify({"phase":stage,"checks":checks,"failures":failures,"observed":observed}))
	quit(0 if failures.is_empty() else 1)

# A fresh field randomizes its encounter RNG and launches the opening pack
# from it during _ready. The live camp-pressure scheduler copies that seed when
# it arms. Before the first physics frame, retire that unseeded pack and
# relaunch it from a pinned seed, as capture_world_scale.gd does. A restored
# field already carries the saved pack and RNG state from the previous mode.
const ENCOUNTER_SEED := 113001
func pin_encounters(field) -> void:
	seed(ENCOUNTER_SEED)
	if field == null or not field.inventory.world_state.is_empty(): return
	for wolf in field.enemies.duplicate():
		if wolf.raid_member: continue
		field.encounters._remove(wolf)
		# _remove() frees the wolf at frame end. Detach it now so the relaunched
		# pack takes the same RidgeWolfN names on every run.
		wolf.get_parent().remove_child(wolf)
	# Rewind the producer's counters to their declared start values, which
	# setup() leaves untouched, so serials and boss rolls match on every run.
	field.encounters.wave = 0
	field.encounters.serial = 0
	field.encounters.boss_rolls = 0
	field.encounters.last_roll = false
	field.encounters.rng.seed = ENCOUNTER_SEED
	field.encounters.launch(false)

func place(at: Vector3) -> void:
	game.actor.position = at
	game.actor.velocity = Vector3.ZERO
	game.camera.position = at + Vector3(7,11,11)

func eligible_for_claim() -> bool:
	return game.inventory.settlement.worker_carry_token != ""

func wait_for(witness: Callable, limit: int) -> bool:
	for tick in limit:
		if witness.call(): return true
		if game.persist_blocked: return false
		await physics_frame
	return witness.call()

func read_disk() -> Dictionary:
	if is_instance_valid(game): game.flush_saves()
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(Store.PRIMARY)))
	var payload: String = envelope.payload
	assert(payload.sha256_text() == envelope.sha256)
	return JSON.parse_string(payload)

func reject_corrupt_progress() -> void:
	var book := Ledger.new()
	check("same build configures the live campaign offer set",book.configure(game.inventory.configured_costs))
	var initial: Dictionary = game.inventory.snapshot()
	check("same build accepts the valid snapshot",book.restore(initial))
	for key in ["cooked","served","worker_deliveries","level"]:
		var corrupt: Dictionary = initial.duplicate(true)
		corrupt.settlement[key] = -1
		check("invalid " + key + " rejected atomically",not book.restore(corrupt) and book.snapshot()==initial)
	var unearned := initial.duplicate(true)
	unearned.settlement.level = 2
	check("unearned level 2 rejected atomically",not book.restore(unearned) and book.snapshot()==initial)
	var extra := initial.duplicate(true)
	extra.settlement.cooked += 1
	check("a cooked meal needs a matching consumed raw meat",not book.restore(extra) and book.snapshot()==initial)

func plot_partial(purchases: Array) -> void:
	var ledger=game.inventory
	check("opening fixture started in Level 1",ledger.settlement.level==1 and not ledger.settlement.rescued and ledger.settlement.worker_deliveries==0 and ledger.settlement.served==0)
	check("all purchase receipts and both raw stocks survived reopening",ledger.build_order==purchases and ledger.stored.meat==1 and ledger.carried.meat==2)
	check("purchases alone cannot enter the next level",not game.enter_next_level())
	place(PLAYER_IDLE)
	check("rescue cannot be claimed remotely",not game.rescue_survivor())
	check("no remote or duplicate worker grants before a physical pickup",not game.receive_worker_wood() and not game.claim_worker_wood("missing-drop"))
	check("remote cook and remote sale rejected",not game.cook_meal() and not game.serve_meal(1))
	place(Vector3(-5.1,0,9.9))
	check("unpaid plot cannot recruit even alongside the survivor",not game.rescue_survivor())
	place(Vector3(-5.5,0,10.9))
	check("first wood arrives as a separate survivor-plot receipt",await wait_for(func():return ledger.settlement.survivor_wood==1,180))
	check("partial payment consumes one wood and keeps the survivor waiting",ledger.carried.wood==10 and not ledger.settlement.survivor_paid and not ledger.settlement.rescued)

func claim() -> void:
	var ledger=game.inventory
	check("partial survivor payment resumed before the second wood",ledger.settlement.survivor_wood==1 and ledger.carried.wood==10)
	place(Vector3(-5.5,0,10.9))
	check("remaining wood completes the single survivor purchase",await wait_for(func():return ledger.settlement.survivor_paid,300))
	check("purchase consumed exactly the displayed raw amount",ledger.carried.wood==3 and ledger.settlement.survivor_wood==ledger.survivor_cost)
	place(Vector3(-5.1,0,9.9))
	check("rescue performed by reaching the survivor",await wait_for(func():return ledger.settlement.rescued,300))
	check("rescue is idempotent",not game.rescue_survivor())
	place(PLAYER_IDLE)
	check("waiting for the worker does not select the storehouse", game.depot.target_at(game.actor.global_position).is_empty())
	check("worker claimed a real pine drop",await wait_for(eligible_for_claim,4000))
	game.set_physics_process(false)
	var token: String=ledger.settlement.worker_carry_token
	check("pending worker pickup left the ground and has no bank credit",not token.is_empty() and not game.drops.has(token) and not ledger.collected.has(token) and ledger.stored.wood==0)
	check("duplicate worker pickup rejected",not game.claim_worker_wood(token))
	observed["claimed_token"]=token
	if not token.is_empty():
		reject_corrupt_progress()

# The survivor can reserve a shelf unit on the same tick as its first wood delivery.
func unprocessed_meat_outside_pack(ledger) -> int:
	return int(ledger.stored.meat) + int(ledger.settlement.worker_supply == "meat")

func load_cooker() -> void:
	var ledger=game.inventory
	var token: String=ledger.settlement.worker_carry_token
	var before_wood: int = int(ledger.stored.wood) + int(ledger.settlement.worker_supply=="wood")
	check("fresh process restored the in-progress wood delivery",not token.is_empty() and not game.drops.has(token) and not ledger.collected.has(token))
	check("worker delivers at the real storage shelf",await wait_for(func():return ledger.settlement.worker_deliveries==1,4000))
	check("one wood delivery credited exactly once, including any immediately reserved for a machine",int(ledger.stored.wood)+int(ledger.settlement.worker_supply=="wood")==before_wood+1 and ledger.collected.get(token)=="wood" and ledger.settlement.worker_receipts.count(token)==1 and ledger.settlement.worker_carry_token=="")
	check("finished token cannot pay a second time",not game.claim_worker_wood(token) and not game.receive_worker_wood())
	park_worker_for_player_supply_test()
	place(game.lakeshore.apron_position())
	check("first raw portion can reserve a transfer", game.carry.deposit_storage("meat"))
	game.carry.advance(.17)
	check("all remaining raw meat can be reserved without cooking it", game.carry.deposit_storage("meat") and game.carry.available_to_station("meat")==0)
	for tick in 30: game.settlement_loop.works.advance(1./60.)
	check("reserved outgoing raw portions cannot enter the hopper", ledger.settlement.hoppers.meat==0 and ledger.carried.meat==2)
	game.carry.cancel_transfers()
	check("cancelled flights restored the two carried portions", ledger.carried.meat==2 and unprocessed_meat_outside_pack(ledger)==1)
	check("cooker accepts one raw portion through its loading apron",await wait_for(func():return ledger.settlement.hoppers.meat==1,100))
	place(PLAYER_IDLE)
	check("loading a real hopper debits exactly one carried raw meat",ledger.carried.meat==1 and unprocessed_meat_outside_pack(ledger)==1 and read_disk().settlement.hoppers.meat==1)
	check("cook advances after the player leaves", await wait_for(func():return game.settlement_loop.cooking>=.5,75))
	check("visible HUD displays the unattended production cycle",game.opening_hud.operation.is_visible_in_tree() and game.opening_hud.operation.value>0)
	game._checkpoint_lifecycle()
	check("partially finished cook is saved before shutdown",read_disk().settlement.work_seconds.meat>0 and read_disk().settlement.cooked==0)

func finish_cooker(interrupted: bool) -> void:
	var ledger=game.inventory
	place(PLAYER_IDLE)
	check("queued meat and its running clock survived a fresh launch",ledger.settlement.hoppers.meat==1 and ledger.settlement.work_seconds.meat>0 and ledger.carried.meat==1)
	var previous := FileAccess.get_file_as_bytes(folder.path_join(Store.PRIMARY))
	if interrupted: lock_save()
	check("unattended cooker reaches a durable transaction", await wait_for(func():return ledger.settlement.cooked==1 or game.persist_blocked,240))
	if interrupted:
		game.flush_saves()
		check("interrupted output commit returns its input to the hopper",game.persist_blocked and ledger.settlement.hoppers.meat==1 and ledger.settlement.cooked==0 and ledger.carried.meat==1)
		check("failed output left the previous envelope intact",FileAccess.get_file_as_bytes(folder.path_join(Store.PRIMARY))==previous)
		release_save()
		return
	check("unattended meat finishes once and becomes physical outfeed stock",ledger.settlement.cooked==1 and ledger.settlement.held_meal==0 and ledger.settlement.hoppers.meat==0 and not is_instance_valid(game.counter.meal))
	check("empty input and proximity to the counter produce no reward",ledger.settlement.served==0 and not game.serve_meal(1))
	place(game.counter.service_point.global_position)
	for tick in 225: await physics_frame
	check("counter cannot sell remotely buffered food",ledger.settlement.served==0 and ledger.settlement.held_meal==0 and ledger.settlement.cooked==1 and not is_instance_valid(game.counter.meal))
	check("stocked or carried raw meat never auto-debits at a distance",ledger.carried.meat==1 and unprocessed_meat_outside_pack(ledger)==1 and ledger.settlement.hoppers.meat==0)
	observed["raw_in_pack"]=ledger.carried.meat
	observed["raw_in_storage"]=ledger.stored.meat
	observed["raw_on_courier"]=ledger.settlement.worker_supply

# These phases measure the player's own feed and the machine's independent clock.
# Stop the optional surplus courier to keep a second legitimate input from
# racing the single-input conservation and injected write-failure cases.
func park_worker_for_player_supply_test() -> void:
	game.survivor.phase = "qa_stationary"

func pickup_roast() -> void:
	var ledger=game.inventory
	check("output survived restart without teleporting to the player",ledger.settlement.held_meal==0 and ledger.settlement.cooked==1 and not is_instance_valid(game.counter.meal))
	game.settlement_loop.works.toggle_handoff("meat")
	place(game.lakeshore.output_apron_position())
	check("output action collects only the finished meal",game.settlement_loop.exchange.collect_station("meat"))
	check("collecting at the output apron seats the cooked meal in its own pack bay",await wait_for(func():return ledger.settlement.held_meal==1 and game.carry.finished_goods.pools.get("meal",[]).size()>0 and game.carry.finished_goods.visible,240))
	place(PLAYER_IDLE)
	check("pickup produces no payment or second input debit",read_disk().settlement.held_meal==1 and ledger.settlement.served==0 and ledger.carried.meat==1)
	place(game.counter.service_point.global_position)
	check("the paid counter receives one roast before checkout",game.settlement_loop.exchange.visit_counter(false,game.actor.global_position) and ledger.settlement.counter_stock==1 and ledger.settlement.held_meal==0)
	game.flush_saves()

func lock_save() -> void:
	var dir := DirAccess.open(folder)
	check("fixture acquires a live save lock", dir.make_dir(Store.LOCK)==OK)
	var marker := FileAccess.open(folder.path_join(Store.LOCK).path_join("owner-" + str(OS.get_process_id())),FileAccess.WRITE)
	marker.close()

func release_save() -> void:
	var dir := DirAccess.open(folder)
	dir.remove(Store.LOCK + "/owner-" + str(OS.get_process_id()))
	dir.remove(Store.LOCK)

func interrupt_delivery() -> void:
	game.set_physics_process(false)
	var ledger=game.inventory
	var token: String=ledger.settlement.worker_carry_token
	check("worker returned with the same single pending token",not token.is_empty() and ledger.settlement.worker_deliveries==0)
	var previous := FileAccess.get_file_as_bytes(folder.path_join(Store.PRIMARY))
	lock_save()
	for tick in 3000:
		game.step_technical_gates(1./60.)
		game.survivor.advance(1./60.)
		if ledger.settlement.worker_deliveries>0: game.flush_saves()
		if game.persist_blocked: break
	check("interrupted shelf credit paused new grants",game.persist_blocked)
	check("bank credit and receipt rolled back together",ledger.settlement.worker_carry_token==token and ledger.settlement.worker_deliveries==0 and ledger.stored.wood==0 and not ledger.collected.has(token))
	check("failed shelf receipt left the durable bytes intact",FileAccess.get_file_as_bytes(folder.path_join(Store.PRIMARY))==previous)
	release_save()
	observed["retained_token"]=token

func process_counter(interrupted: bool) -> void:
	var ledger=game.inventory
	check("ready-to-serve meal persisted independently of the raw stock",ledger.settlement.cooked==1 and ledger.settlement.served==0 and ledger.settlement.counter_stock==1 and ledger.settlement.held_meal==0 and ledger.carried.meat==1 and unprocessed_meat_outside_pack(ledger)==1)
	check("service cannot claim a future customer",not game.serve_meal(2))
	game.set_physics_process(false)
	place(PLAYER_IDLE)
	for tick in 500:
		game.step_technical_gates(1./60.)
		game.counter.advance(1./60.)
		if game.counter.front_ready(1): break
	check("actual first customer walks through the civilian gate to the counter",game.counter.front_ready(1))
	place(game.counter.customer_point.global_position)
	check("waiting customer cannot be served from the wrong side",not game.serve_meal(1) and ledger.settlement.served==0)
	place(game.counter.service_point.global_position)
	var previous := FileAccess.get_file_as_bytes(folder.path_join(Store.PRIMARY))
	if interrupted:
		lock_save()
	for tick in 2700:
		game.counter.advance(1./60.)
		if int(ledger.settlement.served)>0: game.flush_saves()
		if game.persist_blocked or int(ledger.settlement.served)>0: break
	if interrupted:
		check("failed customer payment paused new grants",game.persist_blocked)
		check("failed checkout left hot meal and currency unchanged",ledger.settlement.served==0 and ledger.settlement.cooked==1)
		check("failed checkout left the durable envelope byte-identical",FileAccess.get_file_as_bytes(folder.path_join(Store.PRIMARY))==previous)
		release_save()
	else:
		check("exactly one customer paid for one actual meal",not game.persist_blocked and ledger.settlement.served==1 and ledger.settlement.cooked==1)
		check("same customer cannot pay twice",not game.serve_meal(1))
		check("receipt and currency survive repeated counter ticks",read_disk().settlement.served==1)
		for tick in 160: game.counter.advance(1./60.)
		check("no second reward without another meal",ledger.settlement.served==1)
		check("finishing the sale waits for the player's Continue action",ledger.settlement.level==1)
	observed["served"]=ledger.settlement.served

func load_machine(kind: String) -> void:
	var ledger=game.inventory
	var before: int=ledger.carried[kind]
	check("remote "+kind+" cannot grant an input receipt",not game.settlement_loop.works.receive(kind,kind,1))
	place(game.processors.apron_position(kind))
	check(kind+" loading apron is accessible inside the paid camp",game.field_env.is_inside_camp(game.actor.global_position) and game.processors.at_station(game.actor.global_position)==kind)
	check(kind+" raw input transferred to its own hopper",await wait_for(func():return ledger.settlement.hoppers[kind]==1,90))
	check(kind+" loading withdraws once from the player's pack",ledger.carried[kind]==before-1 and ledger.settlement["processed_"+kind]==0)
	place(PLAYER_IDLE)

func campaign_saw() -> void:
	var ledger = game.inventory
	check("campaign still needs the first plank after service", not game.enter_next_level() and not game.opening_hud.level_continue.is_visible_in_tree())
	await load_machine("wood")
	check("saw finishes while the player is away", await wait_for(func(): return ledger.settlement.processed_wood == 1, 180))
	check("one plank and its consumed input were saved", ledger.settlement.hoppers.wood == 0 and read_disk().settlement.processed_wood == 1)

func machines_and_owl() -> void:
	var ledger=game.inventory
	check("a sale alone leaves the new production objectives open",not game.enter_next_level() and not game.opening_hud.level_continue.is_visible_in_tree())
	for kind: String in ["wood", "stone"]:
		await load_machine(kind)
	check("stocked saw and stone mill operate concurrently",ledger.settlement.hoppers.wood==1 and ledger.settlement.hoppers.stone==1 and await wait_for(func():return ledger.settlement.work_seconds.wood>0 and ledger.settlement.work_seconds.stone>0,12))
	check("both machines finish while the player is away",await wait_for(func():return ledger.settlement.processed_wood==1 and ledger.settlement.processed_stone==1,180))
	check("each completion consumes its own hopper input and saves its own product",ledger.settlement.hoppers.wood==0 and ledger.settlement.hoppers.stone==0 and read_disk().settlement.processed_wood==1 and read_disk().settlement.processed_stone==1)
	for tick in 150: await physics_frame
	check("empty hoppers cannot make a second batch",ledger.settlement.processed_wood==1 and ledger.settlement.processed_stone==1 and ledger.settlement.hoppers.wood==0 and ledger.settlement.hoppers.stone==0)
	# A fresh survivor contract no longer includes the independent pet.
	check("worker purchase leaves the owl roost available",not game.owl.Crew.owns_owl(ledger.settlement) and game.settlement_loop.works.owl_plot.visible)
	for i in game.owl.Crew.OWL_MEAT:ledger.collect("owl-companion-fee-"+str(i),"meat")
	game.carry.sync(true)
	place(game.owl.Crew.ROOST_AT)
	check("roost receives its own tender and unlocks the companion",await wait_for(func():return game.owl.Crew.owns_owl(ledger.settlement),180))
	# Take the encounter away from the paid tower. Keep the enemies, serials, and
	# life-cycle settings from the ordinary wave producer.
	place(Vector3(55,0,12))
	check("companion joins the player at the remote site",await wait_for(func():return game.owl.global_position.distance_to(game.actor.global_position)<4.,900))
	# Ambient wolves from earlier ordinary waves roam the camp edge within the
	# tower's reach, and a live one used to become the owl's target. Retire
	# them the way the wave producer does, then launch the seeded pack at the
	# remote site. The owl's target is always a fresh wolf from that pack, and
	# raid members stay with the live scheduler.
	for wolf in game.enemies.duplicate():
		if not wolf.raid_member: game.encounters._remove(wolf)
	var ambient: Array = game.enemies.duplicate()
	game.encounters.rng.seed=8173
	game.encounters.launch()
	var fresh := func() -> Array: return game.enemies.filter(func(wolf): return wolf not in ambient and wolf.active and wolf.hp > 0)
	var spawned: bool = await wait_for(func(): return not fresh.call().is_empty(),1800)
	check("physical wolf spawned for owl contact",spawned)
	if not spawned: return
	var foe = fresh.call().front()
	var start_hits: int=ledger.settlement.owl_hits
	# Stay beside the hovering owl. Teleporting the player 5 m from a wolf
	# 26-31 m away left the owl behind, and the player's orbit often killed
	# the wolf before the owl arrived. The owl now meets the pack it was
	# launched against as the pack closes on the player.
	check("remote owl callback cannot manufacture a hit",not game.owl_contact(foe,game.actor.global_position+Vector3(35,0,0)))
	check("live hovering companion earns an actual contact receipt",await wait_for(func():return ledger.settlement.owl_hits>start_hits,1800))
	check("owl hit saved with both production outputs",read_disk().settlement.owl_hits>start_hits and read_disk().settlement.processed_wood==1 and read_disk().settlement.processed_stone==1)
	observed["owl_hits_before"]=start_hits
	observed["owl_hits_after"]=ledger.settlement.owl_hits
	observed["last_owl_contact"]=game.events.filter(func(e):return e.event=="owl_hit").back() if ledger.settlement.owl_hits>start_hits else {}

func handoff(interrupted: bool) -> void:
	if interrupted:
		# Advance the ceremony independently so a combat or pickup receipt cannot
		# overwrite the previous checkpoint before the admission fault is injected.
		game.set_physics_process(false)
		game.carry.set_physics_process(false)
	var ledger=game.inventory
	check("first-reward receipt survived in a new process",ledger.settlement.served==1 and ledger.settlement.level==1)
	preload("res://tests/support/level_complete_session.gd").inject(game)
	await preload("res://tests/support/level_complete_session.gd").wait_for_continue(self, game)
	var button: Button=game.opening_hud.level_continue
	check("earned handoff button visible and enabled",button.is_visible_in_tree() and not button.disabled)
	if interrupted: lock_save()
	game.simulation_time += game.settlement_loop.CONTINUE_DELAY + 1.0/60.0
	var touch := InputEventScreenTouch.new()
	touch.index = 7
	touch.position = button.get_global_rect().get_center()
	touch.pressed = true
	game._input(touch)
	touch.pressed = false
	game._input(touch)
	game.flush_saves()
	if interrupted:
		game.flush_saves()
		check("failed level write preserves the Level 1 completion and cash",game.persist_blocked and ledger.settlement.level==1 and ledger.settlement.served==1 and read_disk().settlement.level==1)
		release_save()
	else:
		check("touching the displayed Continue button commits Level 2 once",ledger.settlement.level==2 and read_disk().settlement.level==2)
		check("handoff cannot be applied twice",not game.enter_next_level())

func check_campaign_purchases() -> void:
	var ledger = game.inventory
	check("campaign paid exactly the nine required offers", ledger.build_order == CAMPAIGN_ORDER)
	for id: String in ["watchtower", "quarry_drill"]:
		check("campaign never paid toward " + id, ledger.paid[id].values().all(func(amount): return amount == 0))
	check("campaign earned no owl hit or stone output", ledger.settlement.owl_hits == 0 and ledger.settlement.processed_stone == 0)

func campaign_handoff() -> void:
	var ledger = game.inventory
	check_campaign_purchases()
	for key: String in ["rescued", "worker_deliveries", "served", "processed_wood"]:
		var missing: Dictionary = ledger.settlement.duplicate(true)
		missing[key] = false if key == "rescued" else 0
		check("continuation requires " + key, not Settlement.ready_to_continue(missing, ledger.build_order))
	await handoff(false)

func campaign_reopen() -> void:
	var ledger = game.inventory
	var saved := read_disk()
	check("cold launch restored the v18 campaign at Level 2", saved.version == 18 and ledger.settlement.level == 2 and not saved.legacy_level2)
	check_campaign_purchases()
	check("all four campaign exit receipts survived", Settlement.ready_to_continue(ledger.settlement, ledger.build_order))
	check("already-claimed campaign cannot continue twice", not game.opening_hud.level_continue.is_visible_in_tree() and not game.enter_next_level())
	for id: String in CAMPAIGN_ORDER:
		var missing: Array = ledger.build_order.duplicate()
		missing.erase(id)
		check("continuation requires camp purchase " + id, not Settlement.ready_to_continue(ledger.settlement, missing))
		check("v18 load requires camp purchase " + id,
			not Settlement.valid(ledger.settlement, missing, ledger.collected, ledger.survivor_cost, 18, false))

func second_launch() -> void:
	var ledger=game.inventory
	check("cold launch restored Level 2",ledger.settlement.level==2 and not game.persist_blocked)
	check("supported preview retains the owned east-wing slots without fabricating a plot receipt",
		not ledger.complete("L2_project_1") and game.field_env.camp_layout_level == 2
		and game.camp_layout.snapshot().get("quarry_drill") == {"slot":"process.drill"}
		and game.camp_layout.snapshot().get("watchtower") == {"slot":"defense.tower_se"})
	check("eight prior purchases and the banked delivery survived",ledger.build_order==ORDER + EQUIPMENT and ledger.settlement.worker_receipts.size()>=1)
	check("served receipt unchanged on cold launch",ledger.settlement.served==1 and ledger.settlement.cooked==1)
	check("both processed balances and companion contact persisted",ledger.settlement.processed_wood==1 and ledger.settlement.processed_stone==1 and ledger.settlement.owl_hits>0 and ledger.settlement.survivor_paid)
	check("historical preview receipts remain valid in v18",
		Settlement.valid(ledger.settlement, ORDER, ledger.collected, ledger.survivor_cost, 18, true))
	check("a campaign save cannot use historical preview receipts without the preview marker",
		not Settlement.valid(ledger.settlement, ORDER, ledger.collected, ledger.survivor_cost, 18, false))
	check("already-claimed completion avoided a second transition",not game.opening_hud.level_continue.is_visible_in_tree() and not game.enter_next_level())
	var labels := []
	for label:Label in game.opening_hud.find_children("*","Label",true,false):
		if label.is_visible_in_tree(): labels.append(label.text)
	var hud = game.opening_hud
	check("Level 2 arrives in the normal visible gameplay chapter",hud.chapter_detail.is_visible_in_tree() and hud.chapter_detail.text=="Camp  ·  Level 2")
	# #137 preserves owned vehicles but gates new purchases at Level 27.
	check("the pre-v18 camp keeps an unpaid garage locked at Level 2",not ledger.offer_open(Rules.GARAGE) and not game.carry.receivers[Rules.GARAGE].is_visible_in_tree())
	var hand:Dictionary=ledger.hand_goods()
	check("the paid order belongs to exactly one cash location and the HUD shows carried cash",ledger.till_balance()+int(hand.money)+int(ledger.house_goods().money)==1 and hud.outputs.cash.text==str(hand.money) and hud.outputs.cash.is_visible_in_tree()==(hand.money>0))
	check("HUD distinguishes both carried finished goods from lifetime production",hud.outputs.planks.text==str(hand.planks) and hud.outputs.blocks.text==str(hand.blocks) and hud.outputs.planks.is_visible_in_tree()==(hand.planks>0) and hud.outputs.blocks.is_visible_in_tree()==(hand.blocks>0) and hud.display_goods.planks.art.texture.region!=hud.display_goods.blocks.art.texture.region)
	check("visible health reading matches the live player",hud.health_bar.is_visible_in_tree() and int(hud.health_bar.value)==game.player_hp and int(hud.health_bar.max_value)==game.MAX_HP)
	observed["visible_labels"]=labels

# Sample traversable ground against the shipped collision bodies at the normal
# avatar height. Cardinal neighbours prevent cutting diagonally through corners.
func check_saw_sightline() -> void:
	var house=game.depot.house
	for zoom in [1,2]:
		game.set_zoom_ratio(zoom)
		place(game.processors.apron_position("wood"))
		for frame in 3: await physics_frame
		var visible := true
		var toward_camera: Vector3 = game.camera.global_basis.z.normalized()
		var roof_meshes: Array[Node] = house.parts.Roof.find_children("*", "MeshInstance3D", true, false)
		if house.parts.Roof is MeshInstance3D: roof_meshes.append(house.parts.Roof)
		for part in roof_meshes:
			if not part.is_visible_in_tree() or not part.mesh: continue
			for height: float in [.45, .90, 1.40]:
				var body_point: Vector3 = game.actor.global_position + Vector3.UP * height
				if part.get_aabb().intersects_segment(part.to_local(body_point), part.to_local(body_point + toward_camera * 16.)) != null:
					visible = false
		check("west saw operator stays visible through the warehouse sightline at %dx zoom" % zoom, not roof_meshes.is_empty() and visible)
		# Check cutaway itself from the working side where the pitched roof
		# really crosses the actor, independently of the default saw location.
		place(house.to_global(Vector3(.07, 0, -2.43)))
		for frame in 3: await physics_frame
		check("roof and back wall yield when the actual camera crosses them at %dx zoom" % zoom,not house.parts.Roof.visible and is_equal_approx(house.parts.BackWall.scale.y,.39))
		check("rear cutaway keeps the physical storehouse closed at %dx zoom" % zoom,not house.doors_open and house.collision.collision_layer==1 and not house.is_interior_visible())
		place(Vector3(1.72,0,1.8))
		for frame in 3: await physics_frame
		check("leaving the saw restores its full roof and rear wall at %dx zoom" % zoom,house.parts.Roof.visible and is_equal_approx(house.parts.BackWall.scale.y,1.0))
	game.set_zoom_ratio(1)

func purchase_equipment_fixture() -> void:
	var book = game.inventory
	for id: String in EQUIPMENT:
		if book.complete(id): continue
		var due: Dictionary = book.remaining(id)
		for kind: String in due:
			for i in int(due[kind]): book.collect("setup-%s-%s-%d" % [id,kind,i],kind)
			check("separately paid " + id + kind,book.payment(id,kind,false,int(due[kind])))
		game._finish_purchase(id)
	game._persist_world()

func inspect_camp_approaches() -> void:
	purchase_equipment_fixture()
	game.set_physics_process(false)
	await check_saw_sightline()
	var goals := {
		"saw feed": game.processors.apron_position("wood"), "stone feed": game.processors.apron_position("stone"),
		"kitchen feed": game.lakeshore.apron_position(), "roast pickup": game.lakeshore.output_apron_position(),
		"counter service": game.counter.service_point.global_position, "storehouse": game.depot.apron.global_position,
	}
	var gate_inward := {"gate-south": Vector3.FORWARD, "gate-west-civilian": Vector3.RIGHT, "gate-east": Vector3.LEFT}
	for gate in game.gates:
		if gate.active: goals[gate.gate_id] = gate.global_position + gate_inward[gate.gate_id] * 1.6
	for key: String in goals:
		check(key+" is inside the safe camp",game.field_env.is_inside_camp(goals[key]) and not game.orbit_permitted_at(goals[key]))
	var entrance: Vector3 = game.counter.civilian_gate_position() + Vector3.LEFT * game.counter.CIVILIAN_GATE_LANDING
	check("customers approach from outside the west gate", not game.field_env.is_inside_camp(entrance))
	for index in game.counter.CAPACITY:
		var slot: Vector3 = game.counter.to_global(game.counter._slot(index))
		check("civilian queue slot %d is inside the west lane" % index,
			game.field_env.is_inside_camp(slot) and is_equal_approx(slot.x, float(game.field_env.Catalog.data.lane.x)))
	check("the retired shore sites have no loading actions",not game.lakeshore.at_cooker(Vector3(-19.65,0,16.65)) and game.processors.at_station(Vector3(-15.19,0,21.2)).is_empty() and game.processors.at_station(Vector3(-18.57,0,25.55)).is_empty())
	# The former rectangular-court flood fill required a 0.96 m capsule at
	# legacy machine marker centers. World 1 uses authored slots and narrower
	# service approaches. test_w1_camp_catalog.gd covers the polygon, slot
	# clearance and civilian lane. Keep this fixture's live gate traversals.
	var hunters: Array[PhysicsBody3D] = []
	var hunter_paths := PackedStringArray()
	for wolf in game.enemies:
		var body: PhysicsBody3D = wolf.body
		if is_instance_valid(body):
			hunters.append(body)
			hunter_paths.append(str(body.get_path()))
			game.actor.add_collision_exception_with(body)
	observed["hunters_excluded_from_gate_traversal"] = hunter_paths
	for gate in game.gates:
		if not gate.active: continue
		var inward: Vector3 = gate_inward[gate.gate_id]
		var exit:Vector3=gate.global_position-inward*1.8
		var entry:Vector3=gate.global_position+inward*1.8
		place(exit)
		# The hinge collider belongs to the physics server. Allow each automatic
		# hinge update to reach that server before testing capsule movement.
		for tick in 90:
			game.step_technical_gates(1./60.)
			await physics_frame
			if is_equal_approx(gate.angle,PI/2): break
		check(gate.gate_id+" automatically opens from the exterior",is_equal_approx(gate.angle,PI/2) and not game.gate_button.visible)
		for endpoint:Vector3 in [entry,exit]:
			var label:String=gate.gate_id+(" traverses inward" if endpoint==entry else " traverses outward")
			var contacts:Dictionary={}
			var through_gate:=true
			var enters:bool=endpoint==entry
			var start_inside:bool=game.field_env.is_inside_camp(game.actor.global_position)
			var radius:float=game.layout.actor_radius
			for tick in 100:
				var previous:Vector3=game.actor.global_position
				if previous.distance_to(endpoint)<.035:break
				game.step_technical_gates(1./60.)
				var hit:KinematicCollision3D=game.actor.move_and_collide((endpoint-previous).limit_length(.085))
				if hit:contacts[str(hit.get_collider().get_path())]=true
				game.previous_dry_position=previous
				game.constrain_private_snow_travel()
				through_gate=through_gate and is_equal_approx(gate.angle,PI/2) and game.field_env.travel_clear(previous,game.actor.global_position,radius)
				await physics_frame
			var feet:Vector3=game.actor.global_position
			var outward_or_inward:Vector3=inward if enters else -inward
			var depth:float=(feet-gate.global_position).dot(outward_or_inward)
			# The full capsule must clear even a leaf swung toward this side.
			var required:float=gate.LEAF_LENGTH+gate.LEAF_DEPTH*.5+radius
			var inside:bool=game.field_env.is_inside_camp(feet)
			observed[label]={"ending_xz":[feet.x,feet.z],"target_xz":[endpoint.x,endpoint.z],"contacts":contacts.keys(),"minimum_depth_m":required,"crossed_depth_m":depth,"started_inside":start_inside,"finished_inside":inside,"open_and_wall_clear":through_gate}
			check(label,start_inside!=enters and inside==enters and depth>=required and through_gate)
	# Restore the shipping character collision rules after both traversals.
	for body in hunters:
		game.actor.remove_collision_exception_with(body)
	check("probe restores hunter collisions", game.actor.get_collision_exceptions().filter(func(body): return body in hunters).is_empty())

func run() -> void:
	var args=OS.get_cmdline_user_args()
	var guard=Session.Profile.new()
	if not guard.configure(args):
		printerr("Use qa_level1_completion.py to create a disposable test profile.")
		quit(2)
		return
	folder=guard._dir
	for arg in args:
		if arg.begins_with("--settlement-qa="): stage=arg.trim_prefix("--settlement-qa=")
	if stage in ["legacy", "campaign-start"]:
		# Preserve an already-equipped legacy camp without buying its Level 2
		# quarry early in the current campaign (#137).
		var purchases := CAMPAIGN_ORDER if stage == "campaign-start" else ORDER
		if stage == "legacy" and "--settlement-v3-writer" not in args:
			purchases = ORDER + EQUIPMENT
		seed_camp(purchases)
		await finish()
		return
	if stage=="campaign-exit":
		campaign_exit()
		await finish()
		return
	if stage=="ledger-edges":
		ledger_edges()
		await finish()
		return
	if stage=="layout" and not load("res://tests/qa_workshop_profile.gd").prepare(args):
		quit(2)
		return
	var main_scene: String=ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(main_scene)!=OK:
		quit(2)
		return
	await scene_changed
	game=current_scene
	pin_encounters(game)
	if stage in ["cook-interrupted","cook","pickup-roast","interrupted","serve","machines-and-owl","handoff-interrupted","handoff","second-launch","layout",
			"campaign-saw", "campaign-handoff", "campaign-reopen"]:
		park_worker_for_player_supply_test()
	await physics_frame
	check("shipping main scene loaded from disposable profile",game!=null and not game.persist_blocked and game.field_save.directory==folder)
	if failures.is_empty():
		match stage:
			"layout": await inspect_camp_approaches()
			"plot-partial": await plot_partial(ORDER + EQUIPMENT)
			"campaign-plot-partial": await plot_partial(CAMPAIGN_ORDER)
			"claim": await claim()
			"delivery-interrupted": interrupt_delivery()
			"load-cooker":
				purchase_equipment_fixture()
				await load_cooker()
			"campaign-load-cooker": await load_cooker()
			"cook-interrupted": await finish_cooker(true)
			"cook": await finish_cooker(false)
			"pickup-roast": await pickup_roast()
			"interrupted": process_counter(true)
			"serve": process_counter(false)
			"machines-and-owl": await machines_and_owl()
			"campaign-saw": await campaign_saw()
			"handoff-interrupted": await handoff(true)
			"handoff": await handoff(false)
			"campaign-handoff": await campaign_handoff()
			"second-launch": second_launch()
			"campaign-reopen": campaign_reopen()
			_: check("known fixture phase",false)
	await finish()
