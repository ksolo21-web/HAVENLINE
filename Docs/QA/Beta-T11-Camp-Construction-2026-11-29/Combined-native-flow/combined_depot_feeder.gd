extends "res://qa_t11_delivery/real_depot_delivery.gd"
## Only fixture-seeds carried stock. Storage, feeder and ordinary journal run natively.
var changes := []
var last := {}
var first_feeder := -1
var first_stone_feeder := -1
var entered := -1
var commit_tick := -1
var pre_commit := {}
var post_commit := {}

func buckets() -> Dictionary:
	var inv=world.inventory
	var ss:Dictionary=inv.settlement
	return {"goods":cargo(),"line":ss.line_load.wood,"hopper":ss.hoppers.wood,
		"processed":ss.processed_wood,"stone_line":ss.line_load.stone,"stone_hopper":ss.hoppers.stone,"stone_processed":ss.processed_stone,"revision":world.field_save.revision,
		"construction":inv.qa_single_completed.duplicate(true)}

func sample_tick() -> void:
	var prior := buckets()
	var n:=int(admission.commits)
	await super()
	var state:=buckets()
	if state!=last:
		changes.append({"tick":delta_samples,"state":state})
		last=state
	if first_feeder<0 and state.line>0:
		first_feeder=delta_samples
	if first_stone_feeder<0 and state.stone_line>0:
		first_stone_feeder=delta_samples
	if entered<0 and pos2().distance_to(Admission.ARRIVAL)<=Admission.RADIUS:
		entered=delta_samples
	if n==0 and admission.commits==1:
		pre_commit=prior
		post_commit=state
		commit_tick=delta_samples

func writer_route() -> void:
	var args:=OS.get_cmdline_user_args()
	var funded:=not args.has("--t11-exact-shortage")
	var start_sha:=FileAccess.get_sha256(primary)
	if not check("guard: only dedicated sandbox, ordinary native saving enabled, no paused work",
			FileAccess.get_file_as_string("res://QA_COMBINED_FLOW_MARK")=="T11-COMBINED-FLOW-DISPOSABLE\n"
			and args.has("--t11-combined-flow") and world.persist_requested and world.carry.is_physics_processing()
			and not args.has("--t11-depot-only-step") and not args.has("--t11-freeze-fixture-work")):
		done("guard")
		return
	world.carry.unit_landed.connect(observed_landing)
	await frames(8)
	if not check("natural spawn reached inner lane by native touch",
		await walk("south gate",Vector2(0,4.25),.35) and await walk("south inner",Vector2(-2.30,4.25),.38)):
		done("movement")
		return
	var book=world.inventory
	var amount:=3
	var stones:=2 if funded else 1
	var seeded:=true
	for i in range(amount):
		seeded=book.collect("qa-combined-carried-wood-"+str(i),"wood") and seeded
	for i in range(stones):
		seeded=book.collect("qa-combined-carried-stone-"+str(i),"stone") and seeded
	world.carry.sync(true)
	check("only carried stock seeded, starting stores and line empty",seeded and cargo().carried=={"wood":amount,"stone":stones}
		and cargo().stored=={"wood":0,"stone":0} and buckets().line==0)
	var pos:Vector3=world.depot.apron.global_position
	sampling=true
	if not check("actual touch walk navigates occupied native rail aisles to depot apron",
		await through_native_waypoints("native route to depot apron",Vector2(pos.x,pos.z),.30)):
		done("approach")
		return
	var waited:=0
	while (landed_amount.wood<amount or landed_amount.stone<stones) and waited<130:
		await sample_tick()
		waited+=1
	sampling=false
	var flight_all:=true
	for row:Dictionary in shots.values():
		flight_all=flight_all and row.visible and row.peak_t>.35 and row.greatest_motion_m>.15
	check("every resource uses a moving hand-to-storage packet and typed native landing",
		shots.size()==amount+stones and landings.size()==amount+stones and landed_amount=={"wood":amount,"stone":stones} and flight_all)
	check("native depot autosave occurred before construction with receipt absent",
		FileAccess.get_sha256(primary)!=start_sha and not world.persist_blocked
		and book.qa_single_completed.is_empty() and world.field_save.committed_state.get(Contract.FIELD,{}).is_empty())
	if not check("walk from depot to exterior admission by native touch",await through_native_waypoints("depot to exterior",Admission.ARRIVAL,.24)):
		done("exterior")
		return
	check("ordinary conveyor claimed wood before exterior and stone before construction decision",first_feeder>=0 and first_feeder<entered and first_stone_feeder>=0)
	check("leave separate unspent carried wood outside depot",
		not world.depot.at_loading_area(world.actor.global_position) and book.collect("qa-combined-spare","wood"))
	await frames(72)
	check("motion continuous and stick owned native input",native_owner and max_tick_motion<.5 and world.touch_id<0)
	if funded:
		check("residual stock spent exactly once after native delivery and ordinary work",admission.commits==1
			and admission.trips==1 and first_stone_feeder<commit_tick and pre_commit.get("goods",{}).get("stored",{})==Contract.COST)
		check("commit changes only stored debit, not carried, feeder or hopper",
			not post_commit.is_empty() and post_commit.goods.stored=={"wood":0,"stone":0}
			and post_commit.goods.carried=={"wood":1,"stone":0} and pre_commit.line==post_commit.line
			and pre_commit.hopper==post_commit.hopper and pre_commit.stone_line==post_commit.stone_line
			and Contract.valid_receipt(post_commit.construction))
		check("journal persisted one debit alongside native cargo",world.field_save.committed_state.settlement.line_load.stone==1
			and Contract.valid_receipt(world.field_save.committed_state.get(Contract.FIELD,{})))
	else:
		check("same route with one less wood refuses purchase, no synthetic attempt or receipt",
			admission.reason=="stored shortage" and admission.trips==0 and admission.commits==0 and book.qa_single_completed.is_empty()
			and cargo().stored=={"wood":2,"stone":0} and buckets().stone_line==1)
	var hash:=FileAccess.get_sha256(primary)
	await frames(16)
	check("ordinary autosaves remain enabled; never duplicate construction and no persistence error",
		world.persist_requested and not world.persist_blocked and admission.trips==(1 if funded else 0)
		and total_motion>12.0)
	done("funded" if funded else "exact-shortage",{"changes":changes,"first_feeder":first_feeder,"first_stone_feeder":first_stone_feeder,"entered":entered,
		"commit_tick":commit_tick,"pre_commit":pre_commit,"post_commit":post_commit,"native_carry_flights":shots,
		"landings":landings,"admission_reason":admission.reason,"completed_primary":FileAccess.get_sha256(primary),
		"post_confirmation_primary":hash,"writer_pid":OS.get_process_id()})

func cold_load(before_hash: String) -> void:
	var args:=OS.get_cmdline_user_args()
	if args.has("--t11-exact-shortage"):
		check("shortage persisted native stock, live cargo and no receipt",
			cargo().stored=={"wood":2,"stone":0} and cargo().carried=={"wood":1,"stone":0}
			and buckets().stone_line==1 and world.inventory.qa_single_completed.is_empty())
		check("opening storage-short profile neither spent nor wrote",admission.trips==0 and FileAccess.get_sha256(primary)==before_hash)
		done("cold-shortage",{"completed_primary":before_hash,"cold_pid":OS.get_process_id()})
		return
	check("cold store has exact native stone cargo during loaded completion",buckets().stone_line==1)
	super(before_hash)
