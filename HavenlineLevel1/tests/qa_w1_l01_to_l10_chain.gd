extends SceneTree
## Child phases really restart the engine. Only a guarded disposable directory
## is passed between phases; earned v18 ledgers are read from the live store.
var scene: PackedScene
const Store = preload("res://field_save.gd")
const CompletionSession = preload("res://tests/support/level_complete_session.gd")
const Grants := preload("res://field_level_complete_grants.gd")
const Session = preload("res://tests/lifecycle_test_profile.gd")
const PLAN := "res://levels/data/world1_l01_l10.json"
const DT := 1.0 / 60.0
const FIXTURES := "res://tests/fixtures/w1_l%02d_start_v18.json"
const STEP := "--w1-play="
const VERIFY_PRIOR := "--w1-verify-prior"
const RAW := ["wood", "stone", "meat"]
var game
var level := 0
var simulated := 0.0
var directory := ""
var failures: Array[String] = []
var level_started := 0
var plan: Dictionary
var spec: Dictionary
var totals: Dictionary = {}
var phase := ""

func first_level() -> int:
	return 1

func last_level() -> int:
	return 10

func _initialize() -> void:
	call_deferred("run")

func require(ok: bool, label: String) -> bool:
	if not ok:
		failures.append(label)
		push_error("W1-L%02d %s: %s" % [level,phase,label])
	return ok

func json_at(path: String) -> Variant:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null: return null
	var parser := JSON.new()
	return parser.data if parser.parse(file.get_as_text()) == OK else null

func write_text(path: String, text: String) -> bool:
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not file: return false
	file.store_string(text)
	file.flush()
	return file.get_error() == OK

func wire(value: Variant) -> Variant:
	# FieldSave._encode_snapshot uses Godot's default JSON precision. Apply
	# the same codec to the live journal before comparing the exact saved fields.
	return JSON.parse_string(JSON.stringify(value))

func cleanup_owned_run() -> void:
	# The harness created this guarded tree, including the three engine caches.
	var guard := Store.Profile.new()
	if not guard.configure(PackedStringArray([Store.Profile.FLAG+directory])):return
	for cache in ["config","data","cache"]:
		remove_cache(directory.path_join(cache))
	Session.remove_owned(directory)

func remove_cache(path: String) -> void:
	var here:=DirAccess.open(path)
	if here==null:return
	for file in here.get_files():here.remove(file)
	for subdir in here.get_directories():
		if here.is_link(subdir):here.remove(subdir)
		else:remove_cache(path.path_join(subdir))
	DirAccess.remove_absolute(path)

# A fresh process still owns each phase. Only asset loading overlaps. The
# next child blocks on stdin before opening the profile, even on a fast host.
const WAIT_FOR_PREVIOUS := "--w1-checkpoint-barrier"

func start_child(ordinal: int, step: String, slot: int) -> Dictionary:
	var command := PackedStringArray(["--headless","--fixed-fps","60","--audio-driver","Dummy","--path",ProjectSettings.globalize_path("res://"),"--script",get_script().resource_path,"--",Store.Profile.FLAG+directory,STEP+"%d,%s"%[ordinal,step],WAIT_FOR_PREVIOUS])
	if step=="partial" and ordinal>first_level(): command.append(VERIFY_PRIOR)
	# Separate engine logs and caches. Only the guarded save is shared.
	var home := directory.path_join("cache/engine-%d" % slot)
	DirAccess.make_dir_recursive_absolute(home)
	var process_args := PackedStringArray(["-i", "PATH=/usr/local/bin:/usr/bin:/bin", "HOME=" + home, "XDG_CONFIG_HOME=" + home.path_join("config"), "XDG_DATA_HOME=" + home.path_join("data"), "XDG_CACHE_HOME=" + home.path_join("cache"), OS.get_executable_path()])
	process_args.append_array(command)
	return OS.execute_with_pipe("/usr/bin/env",process_args,false)

func run_child(child: Dictionary) -> bool:
	if child.is_empty(): return false
	child.stdio.store_line("start")
	child.stdio.flush()
	# Drain both channels while running so a full diagnostic pipe cannot
	# deadlock the engine. Decode after EOF to preserve split UTF-8 lines.
	var output := [PackedByteArray(),PackedByteArray()]
	var streams := [child.stdio,child.stderr]
	while true:
		var running := OS.is_process_running(child.pid)
		for i in streams.size():
			while true:
				var chunk: PackedByteArray = streams[i].get_buffer(16384)
				if chunk.is_empty(): break
				output[i].append_array(chunk)
		if not running: break
		OS.delay_msec(10)
	var diagnostic := false
	for channel in output:
		var text: String = channel.get_string_from_utf8()
		if text.is_empty(): continue
		print(text.strip_edges())
		for line in text.split("\n"):
			if line.begins_with("ERROR:") or line.begins_with("SCRIPT ERROR") or line.begins_with("Parse Error"): diagnostic=true
	return OS.get_process_exit_code(child.pid)==0 and not diagnostic

func isolated_run() -> void:
	# This legitimate timer rounds differently if the live side takes an
	# extra full-precision JSON round trip before the native write comparison.
	var codec_probe := {"timer": 97.9914093017578125 - 184.0 / 60.0}
	if not require(JSON.stringify(wire(codec_probe))==JSON.stringify(codec_probe),"checkpoint comparison preserves native JSON precision"):
		quit(1)
		return
	var owned := directory.is_empty()
	if owned: directory = Session.make_directory()
	var guard := Store.Profile.new()
	if not guard.configure(PackedStringArray([Store.Profile.FLAG+directory])) or FileAccess.file_exists(directory.path_join(Store.PRIMARY)):
		push_error("Expected a fresh, marked disposable playthrough directory")
		quit(2)
		return
	if first_level() > 1:
		var state: Variant = json_at(FIXTURES % first_level())
		if not state is Dictionary or int(state.settlement.level) != first_level():
			push_error("Missing or incorrect earned v18 fixture: " + FIXTURES % first_level())
			if owned: cleanup_owned_run()
			quit(2)
			return
		var payload := JSON.stringify(state,"",true,true)
		if not write_text(directory.path_join(Store.PRIMARY),JSON.stringify({"format":1,"payload":payload,"sha256":payload.sha256_text()})):
			push_error("Could not install earned playthrough fixture")
			if owned: cleanup_owned_run()
			quit(2)
			return
	var count := 0
	var started := Time.get_ticks_msec()
	var phases := []
	for ordinal in range(first_level(),last_level()+1):
		phases.append([ordinal,"partial"])
		phases.append([ordinal,"finish"])
	phases.append([last_level(),"verify"])
	level_started = started
	var child := start_child(first_level(),"partial",0)
	for i in phases.size():
		var ordinal: int = phases[i][0]
		var following := {}
		if i+1 < phases.size():
			following = start_child(phases[i+1][0],phases[i+1][1],(i+1)%2)
		if not run_child(child):
			if not following.is_empty() and OS.is_process_running(following.pid): OS.kill(following.pid)
			if owned: cleanup_owned_run()
			quit(1)
			return
		child = following
		if i+1 < phases.size() and phases[i+1][0]==ordinal: continue
		var row: Dictionary = json_at(directory.path_join("result-%02d.json"%ordinal))
		for quantity in row.bill.values():count+=int(quantity)
		print("W1_TIMING ",JSON.stringify({"level":ordinal,"real_seconds":(Time.get_ticks_msec()-level_started)/1000.0,"simulation_seconds":row.seconds,"debit":row.bill}))
		level_started = Time.get_ticks_msec()
	if first_level()==1 and last_level()==10: require(count==2516,"actual ten-level debit total is 2516")
	print("W1_PLAYTHROUGH ",JSON.stringify({"from":first_level(),"to":last_level(),"actual_bundles":count,"real_seconds":(Time.get_ticks_msec()-started)/1000.0,"failures":failures}))
	if owned:cleanup_owned_run()
	quit(0 if failures.is_empty() else 1)

func enter_field() -> void:
	Session.prepare_headless_fields(self)
	if scene == null: scene = load("res://field_opening.tscn")
	game = scene.instantiate()
	root.add_child(game)
	Session._prime_headless_models(game.get_instance_id())
	game.set_physics_process(false)
	game.carry.set_physics_process(false)
	require(game.inventory.world_state.get("store_v1",{}).get("receipts",{}).is_empty(), "campaign needs no store purchases")
	var sequence = game.settlement_loop.completion
	require(sequence.backend.get_script() == Grants and not sequence.backend.is_test()
		and not ProjectSettings.get_setting("havenline/build/allow_local_continue", false), "playthrough uses the default offline transport")
	# Drive deferred lane rebuilds with the same fixed simulation clock as the
	# calls to advance(). The scenario suppresses automatic physics callbacks.
	game.settlement_loop.conveyors.frame_clock = func() -> int: return roundi(simulated / DT)
	require(not game.persist_blocked,"live slot opened: %s" % game.persist_error)


func place(at: Vector3) -> void:
	game.actor.global_position = at
	game.actor.velocity = Vector3.ZERO
	game.previous_dry_position = at

func inventory_state() -> Dictionary:
	return game.inventory.snapshot()

func disk_state() -> Dictionary:
	game.flush_saves()
	var cold = Store.new()
	var book = game.Inventory.new()
	if not book.configure(game.inventory.configured_costs) or not cold.configure(OS.get_cmdline_user_args()) or cold.load_into(book) != OK:
		require(false,"durable inventory accepted by a fresh store")
		return {}
	return wire(book.snapshot())

func record_checkpoint(name: String) -> void:
	game._persist_world()
	var saved := disk_state()
	var envelope:Variant=json_at(directory.path_join(Store.PRIMARY))
	if not require(envelope is Dictionary and envelope.payload.sha256_text()==envelope.sha256,"durable payload checksum verified"):return
	var published: Variant = JSON.parse_string(envelope.payload)
	var live: Variant = wire(inventory_state())
	if published != live:
		require(false,"published and live state agree at %s" % first_different_key(published,live,"save"))
	require(saved==wire(published),"native cold reader decodes the complete published state")
	require(write_text(directory.path_join(name),envelope.payload),"checkpoint preserves exact production save payload")

func first_different_key(saved: Variant, live: Variant, path: String) -> String:
	if saved is Dictionary and live is Dictionary:
		for key in saved:
			if not live.has(key): return path+"."+str(key)
			if JSON.stringify(saved[key],"",true)!=JSON.stringify(live[key],"",true):
				return first_different_key(saved[key],live[key],path+"."+str(key))
		for key in live:
			if not saved.has(key): return path+"."+str(key)
	elif saved is Array and live is Array:
		for i in mini(saved.size(),live.size()):
			if JSON.stringify(saved[i],"",true)!=JSON.stringify(live[i],"",true):
				return first_different_key(saved[i],live[i],path+"[%d]"%i)
	return path

func verify_checkpoint(name: String) -> void:
	var expected: Variant = json_at(directory.path_join(name))
	var normalized: Variant = wire(expected)
	require(expected is Dictionary and normalized==wire(inventory_state()),"cold start restores complete published state")
	require(normalized==disk_state(),"cold reader leaves published state identical")

func collect(kind: String, amount: int) -> void:
	var target := stock(kind) + amount
	while stock(kind) < target:
		var before := stock(kind)
		if kind == "meat":
			hunt()
		else:
			harvest(kind)
		if not require(stock(kind) > before, "gathered a native " + kind + " drop"):
			return

func harvest(kind: String) -> void:
	var source: Node3D = game.resource_tree if kind == "wood" else game.resource_rock
	var id: String = source.get_meta("field_source_id")
	var waiting: float = game.lifecycle.cooling.get(id, 0.0)
	if waiting > 0.0:
		game.lifecycle.advance(waiting)
		simulated += waiting
	var feet := source.global_position + Vector3.RIGHT * 1.5
	feet.y = 0.0
	place(feet)
	for strike in (3 - int(source.strikes)):
		# Dispatch an already-confirmed player contact through the shipping
		# depletion path. The normal strike strength and yield still apply.
		if not require(game._verified_resource_contact(source, feet, source.global_position + Vector3.UP * 0.9), "native " + kind + " strike"):
			return
		for tick in (ceili(source.CONTACT_COOLDOWN / DT) + 1):
			if kind == "wood":
				source.advance(DT, feet, float(game.layout.actor_radius))
			else:
				source.advance(DT)
			simulated += DT
	if kind == "wood":
		for tick in 180:
			if source.phase == "ready_to_credit":
				game._credit_tree(source)
				break
			source.advance(DT, feet, float(game.layout.actor_radius))
			simulated += DT
	gather_drops(kind)

func hunt() -> void:
	var victim: Node3D
	for candidate in game.enemies:
		if candidate.hp > 0 and not candidate.raid_member:
			victim = candidate
			break
	if victim == null:
		for candidate in game.enemies.duplicate():
			if candidate.hp <= 0 and not candidate.raid_member:
				game.encounters._remove(candidate)
		var waiting: float = game.encounters.remaining
		place(Vector3(32, 0, 32))
		game.encounters.advance(waiting)
		simulated += waiting
		for candidate in game.enemies:
			if candidate.hp > 0 and not candidate.raid_member:
				victim = candidate
				break
	if not require(is_instance_valid(victim), "ambient wave supplied a huntable wolf"):
		return
	place(victim.global_position + Vector3.RIGHT * 1.4)
	var starting_hp: int = victim.hp
	var was_alpha: bool = victim.is_boss
	var drops_before: int = game.drops.size()
	var collected_before: int = game.inventory.collected.size()
	while victim.hp > 0:
		if not require(victim.take_swirl_hit(victim.last_turn + 1), "native single-point wolf hit"):
			return
		simulated += 0.18
	var dropped: int = game.drops.size() - drops_before
	gather_drops("meat")
	if has_method("record_tutorial_hunt"):
		call("record_tutorial_hunt", was_alpha, starting_hp, dropped, game.inventory.collected.size() - collected_before)

func gather_drops(kind: String) -> void:
	for token: String in game.drops.keys():
		if not game.drops.has(token) or game.drops[token].kind != kind: continue
		place(game.drops[token].at)
		for tick in 50:
			game.simulation_time += DT
			game._step_drops(DT)
			game.carry.advance(DT)
			simulated += DT
			if game.inventory.collected.has(token): break
	for tick in 20:
		game.carry.advance(DT)
		simulated += DT

func stock(kind: String) -> int:
	var book=game.inventory
	if kind in RAW:return int(book.carried[kind])+int(book.stored[kind])
	return int(book.hand_goods()[kind])+int(book.house_goods()[kind])

func pad_tick() -> void:
	game._step_receivers()
	game.carry.advance(DT)
	game.settlement_loop.exchange.advance(DT)
	if game.reveal_countdown >= 0:
		game.reveal_countdown -= DT
		if game.reveal_countdown <= 0:
			game.reveal_countdown = -1.0
			game._apply_hearth(true,true)
	simulated += DT

func leave_pad() -> void:
	place(game.resource_tree.global_position + Vector3.RIGHT * 1.5)
	for tick in 45:pad_tick()

func receiver(id: String) -> Vector3:
	if id=="survivor_plot":return game.settlement_loop.works.plot.global_position
	var target = game.carry.receivers.get(id)
	if not is_instance_valid(target):
		require(false,"physical receiver exists: "+id)
		return Vector3.ZERO
	var at:Vector3=target.global_position
	if id=="storage_wood": at+=Vector3(.55,0.,0.)
	return at

func paid(id: String) -> Dictionary:
	if id=="survivor_plot":return {"wood":game.inventory.settlement.survivor_wood}
	return game.inventory.paid.get(id,{}).duplicate(true)

func bill_paid(id: String,bill: Dictionary) -> bool:
	for kind: String in bill:
		if int(paid(id).get(kind,0))!=int(bill[kind]):return false
	return true

func shelf_route_blocked(id: String, kind: String, slot: int) -> bool:
	var carry = game.carry
	return carry.receivers.has(id) and not carry._clear_segment(
		carry._place(carry.STOCK, kind, slot), carry._place(id, kind, 0), kind)

func pay(item: Dictionary, partial := false) -> void:
	var id: String=game.Progress.Levels.by_ordinal(level).purchase_key(item.id)
	var pad: Node3D = game.offer_floors.get(id)
	var carry_to_plot: bool = is_instance_valid(pad) and pad.get_meta(&"outside_camp_payment", false)
	if id in game.Progress.LINES or id in game.Progress.ADDITIONAL_AXES:
		game.opening_hud.camp_dock.choose(id)
	var due: Dictionary=item.bill
	var previous:=paid(id)
	var pending_tender := {}
	for kind: String in due:
		pending_tender[kind] = game.carry._outstanding(kind, id, false)
	var consumed: Dictionary={}
	var paid_when_stock_measured: Dictionary={}
	var expected:Dictionary={}
	for kind: String in due:
		var count := int(due[kind])-int(previous.get(kind,0))
		if partial:count = mini(count,20 if level==5 else 1) if kind=="wood" else 0
		expected[kind]=int(previous.get(kind,0))+count
		if kind not in RAW:
			var hand_delivery := carry_to_plot or (count > 0 and shelf_route_blocked(id,kind,0))
			produce_goods(kind,count,hand_delivery)
	# Production can consume ore and timber before the shipment takes off.
	# Gather each raw payment after finishing the construction goods.
	for kind: String in due:
		if kind in RAW: collect(kind,maxi(0,int(expected[kind])-int(previous.get(kind,0))-stock(kind)))
		consumed[kind]=stock(kind)
		paid_when_stock_measured[kind]=int(paid(id).get(kind,0))
		if kind in RAW and int(expected[kind])-int(previous.get(kind,0)) > int(game.inventory.carried[kind]):
			if not carry_to_plot and not shelf_route_blocked(id,kind,int(game.inventory.stored[kind])-1): continue
			var exchange = game.settlement_loop.exchange
			place(exchange.pickup_position(kind))
			require(exchange.withdraw(kind), "withdraw raw " + kind + " for the exterior plot")
	if not failures.is_empty():return
	if id!="survivor_plot":
		var first_kind:String=due.keys()[0]
		var before_rejected:=inventory_state()
		require(not game.inventory.payment(id,"fuel",false),"pad rejects unrelated resource")
		require(not game.inventory.payment(id,first_kind,false,int(due[first_kind])+1),"pad rejects excess payment")
		require(before_rejected==inventory_state(),"rejected offers cannot debit stock")
	leave_pad()
	place(receiver(id))
	if partial and id in game.campaign_pending:
		deliver_partial_wood(id, int(expected.wood))
	else:
		var limit:=180
		for amount in due.values():limit+=int(amount)*60
		for t in limit:
			if bill_paid(id,expected):break
			if id=="survivor_plot":
				game.settlement_loop.works.advance(DT)
				game.carry.advance(DT)
				simulated+=DT
			else:pad_tick()
			if game.persist_blocked:break
	if not require(bill_paid(id,expected),"%s paid exactly %s (observed %s)"%[id,expected,paid(id)]):return
	for kind: String in due:
		var delta := int(expected[kind])-int(previous.get(kind,0))
		# Gathering advances the visible carry flights. A previously dispatched
		# parcel that lands during preparation is already absent from that stock sample.
		var prepared_debit := int(paid_when_stock_measured[kind]) - int(previous.get(kind,0))
		require(prepared_debit >= 0 and prepared_debit <= int(pending_tender[kind]),
			"%s preparation landed %s of %s dispatched %s" % [id, prepared_debit, pending_tender[kind], kind])
		require(consumed[kind]-stock(kind)+prepared_debit==delta,"%s debits precisely %s %s"%[id,delta,kind])
		totals[kind]=int(totals.get(kind,0))+delta
	if partial: return
	require(game.inventory.settlement.survivor_paid if id=="survivor_plot" else game.inventory.complete(id),"purchased "+id)
	if id==game.Progress.HEARTH:
		for i in 90:pad_tick()

func deliver_partial_wood(id: String, target: int) -> void:
	var carry = game.carry
	var distance: float = game.Reach.payment_distance(carry.receivers[id], game.actor.global_position, game.layout.actor_radius)
	if not require(distance <= game.context.NEAR and game.inventory.offer_open(id), "partial payment visits an open physical pad"):
		return
	# The scenario interrupts this shipment after an exact number of wood
	# parcels. Use the live sender and landing path with the other stock idle.
	while int(paid(id).wood) < target:
		var before := int(paid(id).wood)
		var source: String = carry.HAND if carry.available_to_station("wood") > 0 else carry.STOCK
		if not require(carry._send("wood", source, id, 0), "launched one wood parcel to " + id):
			return
		for tick in 60:
			carry.advance(DT)
			simulated += DT
			if int(paid(id).wood) != before: break
		if not require(int(paid(id).wood) == before + 1, "partial parcel landed exactly once"):
			return

func produce(raw: String, amount: int) -> void:
	if amount<=0:return
	var loop=game.settlement_loop
	var journal:Dictionary=game.inventory.settlement
	var product:String={"wood":"planks","stone":"blocks","meat":"meal"}[raw]
	collect(raw,amount)
	var apr:Vector3=game.lakeshore.apron_position() if raw=="meat" else game.processors.apron_position(raw)
	place(apr)
	loop.exchange.visit(DT, "")
	var before:=int(game.inventory.hand_goods()[product])
	for tick in (amount+1)*300:
		if int(game.inventory.hand_goods()[product])-before>=amount:break
		loop.works.advance(DT)
		game.carry.advance(DT)
		loop._advance_production(DT)
		loop.exchange.collect_station(raw)
		loop.exchange.advance(DT)
		simulated+=DT
		if game.persist_blocked:break
		# While all deliveries are stationary, wait on the earliest running
		# recipe. Both its completion and the next transfer still use normal ticks.
		if game.carry.flights.is_empty() and loop.exchange.flights.is_empty() and loop.exchange.pending.is_empty():
			var quiet := INF
			for kind: String in loop.Rules.KINDS:
				if loop._running(kind):
					quiet = minf(quiet,float(loop.Rules.CYCLE_SECONDS[kind])-float(journal.work_seconds[kind])-DT)
			if is_finite(quiet) and quiet>DT:
				game.carry.advance(quiet)
				loop._advance_production(quiet)
				loop.exchange.advance(quiet)
				simulated+=quiet
	require(int(game.inventory.hand_goods()[product])-before>=amount,"processed raw %s into %d carried %s"%[raw,amount,product])

func produce_goods(product: String, amount: int, carry_to_plot := false) -> void:
	produce("wood" if product=="planks" else "stone",maxi(0,amount-stock(product)))
	if carry_to_plot:
		if int(game.inventory.hand_goods()[product]) < amount:
			var exchange = game.settlement_loop.exchange
			place(exchange.pickup_position(product))
			require(exchange.withdraw(product), "withdraw construction goods for the exterior plot")
		return
	if amount>0 and game.inventory.hand_goods()[product]>0:
		place(game.depot.apron.global_position)
		game.settlement_loop.exchange.visit(DT,"pad:"+game.carry.STOCK)
		require(game.inventory.house_goods()[product]>=amount,"produced construction goods are on the shelf")

func rescue_and_deliver() -> void:
	place(game.survivor.RESCUE)
	require(game.rescue_survivor(),"paid survivor recruited")
	place(game.field_env.hearth_footprint.global_position)
	for tick in 6000:
		if game.inventory.settlement.worker_deliveries>0:break
		game.lifecycle.advance(DT)
		game.step_tree(DT)
		game.step_technical_gates(DT)
		game.survivor.advance(DT)
		game._step_drops(DT)
		game.carry.advance(DT)
		simulated+=DT
	require(game.inventory.settlement.worker_deliveries>0,"worker delivered earned wood")

func check_crew() -> void:
	var journal: Dictionary=game.inventory.settlement
	var second=game.settlement_loop.second_survivor
	if not require(is_instance_valid(second),"paid second survivor present"):return
	var crew:Dictionary=journal.campaign.crew2
	require(second.worker_id==crew.id and second.worker_id!=game.survivor.worker_id,"workers have distinct durable IDs")
	require(journal.survivor_hp>0 and crew.hp>0,"both survivors alive")
	var receipts_before:int=crew.receipts.size()
	place(Vector3(62,0,62))
	var drops: Array=game._make_drops("wood",second.actor.global_position,1)
	var token:String=drops[0]
	var had_distinct_jobs:=false
	for tick in 3000:
		game._step_drops(DT)
		game.step_technical_gates(DT)
		game.survivor.advance(DT)
		second.advance_hauler(DT)
		simulated+=DT
		if second.phase=="deliver" and not game.survivor.phase.is_empty() and game.survivor.phase!="idle":
			had_distinct_jobs=journal.worker_carry_token!=crew.carry_token
		if token in crew.receipts: break
	require(had_distinct_jobs and crew.receipts.size()==receipts_before+1 and token in crew.receipts,"independent hauler deposited original loose log once")
	require(not second.deliver_hauler_receipt(token) and token not in journal.worker_receipts,"duplicate hauler receipt rejected")

func check_supply_line() -> void:
	var layout = game.camp_layout
	var belt = game.settlement_loop.conveyors
	var journal: Dictionary = game.inventory.settlement
	belt.refresh_paths()
	place(Vector3(62,0,62))
	for lanes: Array in [["wood", "planks"], ["stone", "blocks"]]:
		var outbound: PackedVector3Array = belt.network.routes.get(lanes[0], PackedVector3Array())
		var inbound: PackedVector3Array = belt.network.routes.get(lanes[1], PackedVector3Array())
		outbound.reverse()
		require(inbound.size() >= 3 and inbound == outbound, "shared physical track for " + lanes[0])
	var route: PackedVector3Array = belt.paths.wood.duplicate()
	if not require(route.size() >= 3, "paid saw route is connected"): return
	collect("wood",1)
	require(game.inventory.deposit("wood"),"stocked one log")
	place(Vector3(62,0,62))
	var before:int=journal.hoppers.wood
	for tick in 900:
		belt.advance(DT)
		simulated+=DT
		if journal.line_load.wood==1 and journal.line_progress.wood>.02:break
	if not require(journal.line_load.wood==1,"one wood bundle dispatched"): return
	var home: Vector2 = layout.center("saw_bench")
	var blocked := Vector2(0.0, game.field_env.south_gate_z())
	require(not layout.relocate("saw_bench", blocked) and layout.center("saw_bench") == home,
		"the south gate cannot be occupied by a paid machine")
	require(belt.paths.wood == route and not belt._launch("planks"),
		"rejected relocation preserves the route and an occupied track holds returns")
	var shelf:int=game.inventory.stored.wood
	for tick in 1800:
		belt.advance(DT)
		simulated+=DT
		if journal.hoppers.wood>before:break
	require(journal.hoppers.wood==before+1 and shelf==int(game.inventory.stored.wood),"same bundle arrived without a second debit")
	simulated+=2.

func serve_orders() -> void:
	var book=game.inventory
	var loop=game.settlement_loop
	var counter=game.counter
	counter.set_active(true,int(book.settlement.served))
	var unattended := level==7
	var direct_arrivals := 0
	var last_progress := 0.0
	var last_order_at:=simulated
	for portion in spec.order_sizes_frozen:
		var order_id:int=int(book.settlement.served)+1
		var cash_before:int=book.settlement.market.earned
		if unattended:
			var needed := maxi(0,int(portion)-int(book.settlement.counter_stock))
			if needed>0:
				collect("meat",needed)
				require(book.deposit("meat",needed),"stored raw meat for unattended cooker")
			place(Vector3(62,0,62))
			require(book.settlement.held_meal==0 and game.actor.global_position.distance_to(counter.service_point.global_position)>=6.0,"player is clear of meal receiver")
		else:
			produce("meat",int(portion))
			if not failures.is_empty():return
			place(counter.service_point.global_position)
			require(loop.exchange.visit_counter(false,game.actor.global_position),"finished food reaches public counter")
		var observed:=false
		for tick in 15000:
			# Advance the real demand countdown in an idle gap when the complete
			# order is already held at the counter. Automated L7 runs every tick.
			if level>1 and not unattended and counter.queue.is_empty() and counter.leaving.is_empty() \
				and book.settlement.market.order.is_empty() and int(book.settlement.counter_stock)>=int(portion):
				var quiet := maxf(0.0,float(book.settlement.campaign.next_order_in)-DT)
				if quiet>0.0:
					loop.advance_campaign_demand(quiet)
					simulated+=quiet
			game.step_technical_gates(DT)
			loop.advance(DT)
			game.carry.advance(DT)
			simulated+=DT
			if unattended:
				var progress:=float(book.settlement.line_progress.meal)
				if last_progress>0. and progress==0. and book.settlement.line_load.meal==0:
					direct_arrivals+=1
				last_progress=progress
			var order:Dictionary=book.settlement.market.order
			if not order.is_empty() and int(order.id)==order_id:
				require(order.goods=={"meal":int(portion)},"frozen order size %d"%order_id)
				if level>1 and not observed:
					require(simulated-last_order_at+DT>=70.0,"frozen order cannot arrive before 70 simulated seconds")
				observed=true
			if book.settlement.served==order_id or not failures.is_empty():break
		if unattended:
			require(book.settlement.held_meal==0 and book.settlement.market.earned>cash_before,"the unattended customer paid")
		last_order_at=simulated
		require(observed and book.settlement.served==order_id and not game.serve_meal(order_id),"earned exactly one service receipt %d"%order_id)
		if not failures.is_empty():return
	if unattended and direct_arrivals==0:
		# A carried-over buffer can cover every scheduled order. After those
		# customers make space, feed one fresh roast and observe the refill.
		collect("meat",1)
		require(book.deposit("meat"),"stored meat for the unattended counter refill")
		place(Vector3(62,0,62))
		var stock_before: int = book.settlement.counter_stock
		for tick in 3600:
			game.step_technical_gates(DT)
			loop.advance(DT)
			game.carry.advance(DT)
			simulated+=DT
			var progress:=float(book.settlement.line_progress.meal)
			if last_progress>0. and progress==0. and book.settlement.line_load.meal==0:
				direct_arrivals+=1
				break
			last_progress=progress
		require(book.settlement.counter_stock==stock_before+1,"direct delivery added exactly one meal to the counter")
	if unattended:
		require(direct_arrivals>0,"direct cooker-to-counter lane replenished the unattended counter")

func check_locked_vehicles() -> void:
	require(not game.inventory.offer_open("snow_garage") and not game.inventory.offer_open("snow_truck"),"vehicles stay locked")

func check_raid() -> void:
	var raid=game.encounters.raids
	var clock=raid.clock
	var before: Dictionary=clock.snapshot()
	place(Vector3(62,0,62))
	if level==1:
		raid.advance(1201.)
		require(clock.snapshot()==before and not game.inventory.complete("watchtower"),"watchtower absent; raid clock never arms")
		return
	require(game.inventory.complete("watchtower"),"watchtower complete before armed fixture")
	if level==2:require(is_equal_approx(clock.seconds_left,1200.),"new tower grants first quiet interval")
	# Spec §2 / §11: the live loop is the pressure scheduler, not the 300 s legacy warning.
	game.encounters.rng.seed=int(spec.raid.test_fixture.seed)
	raid.pressure.rng.seed=game.encounters.rng.seed
	raid.pressure.armed=false
	var sides:Array=game.field_env.camp_plan().raid_sides
	require(not sides.is_empty(),"catalog publishes raid_sides")
	raid.advance(0.25)
	require(raid.pressure.armed and clock.phase=="quiet","built watchtower arms continuous pressure without a legacy warning")
	var targets:Array=raid._pressure_targets()
	require(not targets.is_empty() and targets.all(func(row):return String(row.side) in sides),"spawns only use catalog raid_sides")
	require(raid.hp("gate-east")==26 and raid.hp("gate-south")==26,"both gates have 26 HP")
	game.encounters.serial+=1
	var wolf=game.encounters._add(Vector3(80,0,80),false,game.encounters.serial,Vector3(80,0,80),true,"wolf")
	game.encounters.serial+=1
	var alpha=game.encounters._add(Vector3(84,0,80),true,game.encounters.serial,Vector3(84,0,80),true,"alpha_wolf")
	require(raid.gate_damage_for(wolf,99)==2 and raid.gate_damage_for(alpha,99)==5,"wolf 2 and alpha 5 gate damage, no x2 multiplier")
	game.encounters._remove(wolf)
	game.encounters._remove(alpha)
	if level==2:
		clock.phase="attack"
		clock.entrance="gate-south"
		for missing in [3,6]:
			require(raid.damage_site("drill",missing),"raid damaged operating quarry drill")
			var fraction:=float(missing)/30.0
			var bill:Dictionary={"wood":ceili(.35*10.*fraction),"stone":ceili(.35*12.*fraction)}
			require(clock.repair_bill("drill")==bill,"90% and 80% drill repairs use proportional price")
			for kind:String in bill:collect(kind,int(bill[kind]))
			place(raid.sites.repair_position("drill"))
			require(raid.sites.repair("drill") and raid.hp("drill")==30,"partly damaged drill repaired")
		require(raid.damage_site("cooker",28),"raid destroyed the cooker")
		require(clock.repair_bill("cooker")=={"wood":12,"stone":8},"cooker rebuild has full original bill")
		collect("wood",12)
		collect("stone",8)
		var start_wood:=stock("wood")
		var start_stone:=stock("stone")
		place(raid.sites.repair_position("cooker"))
		require(raid.sites.repair("cooker") and raid.hp("cooker")==28,"paid repair restores cooker")
		require(stock("wood")==start_wood-12 and stock("stone")==start_stone-8,"rebuild debits exact inputs")
		clock.phase="quiet"
		clock.entrance=""
		clock.breaches_during_attack=false
	for enemy in game.enemies.duplicate():
		if enemy.raid_member:game.encounters._remove(enemy)
	clock.phase="quiet"
	clock.entrance=""
	clock.breaches_during_attack=false

func check_pieces() -> void:
	for item: Dictionary in spec["items"]:
		if not item.has("visible_piece"): continue
		var piece=game.campaign_pieces.get(item.id)
		require(is_instance_valid(piece) and piece.is_visible_in_tree(),"visible completion piece for "+item.id)

func check_level_two_works(complete: bool) -> void:
	const ID := "L2_project_1"
	var pad: Node3D = game.offer_floors.get(ID)
	var stacks: Array[Node] = game.field_env.find_children("log_stack_storehouse", "Node3D", true, false)
	var visible_stacks := stacks.filter(func(node): return node.is_visible_in_tree())
	if complete:
		require(bill_paid(ID, spec.items[0].bill), "Level 2 keeps the exact completed works receipt")
		require(visible_stacks.is_empty() and game.campaign_pieces.get(ID) == game.depot.house, "Level 2 uses the existing storehouse without a duplicate log pile")
	else:
		require(is_instance_valid(pad) and pad.is_visible_in_tree() and game.carry.receivers.get(ID)==pad,
			"first Level 2 build pad is visible and receives payments")
		require(paid(ID)=={"wood":1,"stone":0,"meat":0}, "first Level 2 build pad records exactly one tendered wood")
		require(visible_stacks.is_empty(), "partial Level 2 payment has no finished log stack")

func play(stage: String) -> void:
	if not is_instance_valid(game): enter_field()
	var book=game.inventory
	require(int(inventory_state().version)==18,"current campaign persists version 18")
	var checkpoint:="partial-%02d.json"%level
	var result_path:=directory.path_join("result-%02d.json"%level)
	if stage=="verify":
		if level==6:
			require(is_instance_valid(game.settlement_loop.second_survivor) and book.settlement.campaign.crew2.receipts.size()>0,"both workers and receipts survived cold start")
		verify_checkpoint("earned-start-%02d.json"%(level+1))
		check_pieces()
		if level==2:check_level_two_works(true)
		require(book.settlement.level==level+1 and not game.enter_next_level(),"one durable level-up")
		return
	require(book.settlement.level==level,"expected starting level")
	check_locked_vehicles()
	if stage=="partial":
		require(not game.enter_next_level(),"incomplete level refused")
		game.set_physics_process(true)
		pay(spec["items"][0],true)
		if level==2:check_level_two_works(false)
		if level==6:
			for item: Dictionary in spec["items"]:
				if item.id==game.Progress.Levels.LevelDef.RECRUIT_ID:pay(item,true)
		game.set_physics_process(false)
		record_checkpoint(checkpoint)
		write_text(result_path,JSON.stringify({"seconds":simulated,"bill":totals}))
		return
	verify_checkpoint(checkpoint)
	if level==2:check_level_two_works(false)
	if level==6:
		var key: String = game.Progress.Levels.SECOND_SURVIVOR_KEY
		require(paid(key)=={"wood":1} and not book.complete(key) and not is_instance_valid(game.settlement_loop.second_survivor),
			"cold start keeps the partial recruit payment on its own receipt")
	if level==5:
		require(book.remaining("L5_project_1")=={"wood":36,"stone":42,"meat":17,"planks":3,"blocks":2},"20-wood partial pledge kept precise balance")
		require(wire(book.remaining("L5_project_2"))==spec["items"][1].bill,"neighbor pad received no credit")
	var prior: Dictionary=json_at(result_path)
	totals=prior.bill
	simulated=float(prior.seconds)
	for item: Dictionary in spec["items"]:
		if item.id=="watchtower":
			var raid=game.encounters.raids
			var left:float=raid.clock.seconds_left
			raid.advance(1.)
			require(raid.clock.phase=="quiet" and is_equal_approx(left,raid.clock.seconds_left),"unpaid tower never starts countdown")
		# These calls drive the live transaction path synchronously with no
		# await between them. Keep its normal coalescing enabled, then flush
		# the completed payment before yielding to the next real engine frame.
		game.set_physics_process(true)
		pay(item)
		game.set_physics_process(false)
		game.flush_saves()
		await process_frame
		for frame in 90:
			if not game.showing_plot: break
			await process_frame
		require(not game.showing_plot, "paid plot presentation completed before the next works order")
		if not failures.is_empty():return
	if level==4 or level==8:
		var axes:=5 if level==4 else 7
		require(book.equipped_axes()==axes and game.character_kit.count==axes,"equipped axes match paid upgrade")
	check_raid()
	if level==2:check_level_two_works(true)
	if level==2:produce("stone",1)
	if level==6:check_crew()
	if level==9:check_supply_line()
	if level==10:
		var house = game.depot.house
		require(is_instance_valid(house.tier_two) and house.tier_two.is_visible_in_tree()
			and not house.tier_two.fallback_used and not house.model.visible
			and house.tier_two.collision.collision_layer == 1 and house.collision.collision_layer == 0,
			"the paid L10 storehouse uses the imported T2 shell and its collision")
		require(is_equal_approx(game.camp_layout.building_height("storage_wood"), 5.09),
			"the T2 slot reports 5.09 m")
	if level==1:
		produce("wood",1)
		rescue_and_deliver()
	if not failures.is_empty():return
	check_locked_vehicles()
	if level==1:require(not book.offer_open("watchtower") and not book.offer_open("quarry_drill") and book.settlement.owl_hits==0,"L1 preserves L2 unlocks and needs no owl combat")
	require(not game.enter_next_level(),"paid projects still need earned orders")
	game.set_physics_process(true)
	serve_orders()
	game.set_physics_process(false)
	game.flush_saves()
	if not failures.is_empty():return
	require(wire(totals)==spec.bill_bundles,"observed pad debits match the published bill")
	require(simulated<=float(spec.minutes.max_allowed)*60.0,"level completed within simulated time budget")
	var raid_clock:Dictionary=game.encounters.raids.clock.snapshot()
	if not require(await CompletionSession.wait_for_continue(self, game),"offline level exit is ready"): return
	var sequence = game.settlement_loop.completion
	require(sequence.local_continue and sequence.grants.is_empty() and sequence.retry.is_empty(), "no transport wait or unconfirmed reward")
	require(book.settlement.owl_hits == 0 and not game.owl.Crew.ever_owned_owl(book.settlement), "campaign completes without owl ownership or combat")
	var exit_hash: String = sequence.request.exit_receipt_hash
	check_pieces()
	require(game.enter_next_level(),"earned level exit")
	game.flush_saves()
	require(book.settlement.level==level+1 and not game.enter_next_level(),"exit cannot be claimed again")
	var pending: Dictionary = disk_state().get("world", {}).get(sequence.PENDING_REWARDS, {})
	require(pending.get(str(level), {}).get("exit_receipt_hash") == exit_hash, "the cold ledger retains this level's pending reward")
	for previous in range(first_level(), level):
		require(pending.has(str(previous)), "the cold ledger retains pending rewards for earlier exits")
	require(game.encounters.raids.clock.snapshot()==raid_clock,"transition preserves raid clock")
	require(int(book.vehicle_state().purchases) == 0 and not book.complete("snow_truck"),"no campaign truck")
	record_checkpoint("earned-start-%02d.json"%(level+1))
	write_text(result_path,JSON.stringify({"seconds":simulated,"bill":totals}))
	print("W1_LEVEL ",JSON.stringify({"level":level,"simulated_seconds":simulated,"debit":totals,"failures":failures}))

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var guard:=Store.Profile.new()
	for arg in args:
		if arg.begins_with(Store.Profile.FLAG):directory=arg.trim_prefix(Store.Profile.FLAG)
		if arg.begins_with(STEP):
			var options:=arg.trim_prefix(STEP).split(",")
			if options.size()!=2:
				quit(2)
				return
			level=options[0].to_int()
			phase=options[1]
	if phase.is_empty():
		isolated_run()
		return
	scene = load("res://field_opening.tscn")
	if WAIT_FOR_PREVIOUS in args and OS.read_string_from_stdin().strip_edges() != "start":
		quit(2)
		return
	if not guard.configure(args) or level<first_level() or level>last_level() or phase not in ["partial","finish","verify"]:
		quit(2)
		return
	if "--await-turn" in args:
		var signal_path := directory.path_join("start-%d-%s" % [level, phase])
		var message := ""
		var deadline := Time.get_ticks_msec() + 240000
		while message.is_empty() and Time.get_ticks_msec() < deadline:
			if FileAccess.file_exists(signal_path): message = FileAccess.get_file_as_string(signal_path)
			if message.is_empty(): OS.delay_msec(20)
		if message != "ready":
			quit(2)
			return
		DirAccess.remove_absolute(signal_path)
	plan=json_at(PLAN)
	spec=plan.levels[level-1]
	if phase=="partial" and VERIFY_PRIOR in args and level>first_level():
		level-=1
		spec=plan.levels[level-1]
		phase="verify"
		await play(phase)
		print("W1_PHASE ",JSON.stringify({"level":level,"phase":phase,"failures":failures}))
		level+=1
		spec=plan.levels[level-1]
		phase="partial"
	if failures.is_empty(): await play(phase)
	# The Dummy renderer consults surface RIDs as scene instances are released.
	var held_surfaces: Array[Resource] = []
	if is_instance_valid(game):
		for geom: MeshInstance3D in game.find_children("*","MeshInstance3D",true,false):
			if geom.mesh == null:continue
			held_surfaces.append(geom.mesh)
			for i in geom.mesh.get_surface_count():
				var m := geom.get_active_material(i)
				if m:held_surfaces.append(m)
		await Session.drain_field_audio(self,game)
		game.queue_free()
		await process_frame
	print("W1_PHASE ",JSON.stringify({"level":level,"phase":phase,"failures":failures}))
	quit(0 if failures.is_empty() else 1)
