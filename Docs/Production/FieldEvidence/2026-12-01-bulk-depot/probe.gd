extends "res://tests/qa_t11_basic_placement.gd"

var wood:=32
var stone:=32
var samples: Array[Dictionary] = []
func contact(kind: String, destination: String, units: int, sequence: int) -> void:
	if destination == field.carry.STOCK:
		samples.append({"kind":kind,"units":units,"sequence":sequence,"time":field.simulation_time})

func writer(profile: String) -> void:
	for switch:String in OS.get_cmdline_user_args():
		if switch.begins_with("--load="):
			var amount:=int(switch.trim_prefix("--load="))
			if amount not in [64,65,128]:
				verify("supported test size (64, 65 or 128)",false)
				return
			wood=amount/2
			stone=amount-wood
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone"]: open_site(id)
	field.actor.position=field.depot.APRON + Vector3(0,0,2.07)
	supply("wood",wood)
	supply("stone",stone)
	field.carry.sync(true)
	field._persist_world()
	var before:Dictionary=field.inventory.paid.duplicate(true)
	var progress_start:float=field.simulation_time
	var input_pos:Vector3=field.actor.position
	field.carry.raw_landed.connect(contact)
	var peak:=0
	var first_depart:=-1.
	var first_arrival:=-1.
	var final_arrival:=-1.
	var reached_tick:=-1.
	var tile:Vector3=field.depot.SITE+Vector3(.03,0,.43)
	for tick in 780:
		if reached_tick<0 and move_to([tile.x,tile.z],.18):
			reached_tick=field.simulation_time
		peak=maxi(peak,field.carry.flights.size())
		if first_depart < 0 and field.carry.flights.any(func(f):return f.to==field.carry.STOCK):
			first_depart=field.simulation_time
		if first_arrival < 0 and not samples.is_empty(): first_arrival=samples[0].time
		if final_arrival < 0 and field.inventory.stored.wood==wood and field.inventory.stored.stone==stone and not samples.is_empty():
			final_arrival=samples.back().time
		if reached_tick>=0 and final_arrival>=0: break
		await physics_frame
	steer(Vector2.ZERO)
	verify("joystick walks to actual stockhouse while transfer flights overlap",reached_tick>=0 and peak>1 and input_pos.distance_to(field.actor.position)>1.8)
	verify("all held items bank at their exact typed counts without a new payment",field.inventory.stored.wood==wood and field.inventory.stored.stone==stone and field.inventory.carried.wood==0 and field.inventory.carried.stone==0 and field.inventory.paid==before)
	var sums:Dictionary={"wood":0,"stone":0}
	var seqs:Dictionary={}
	for sample:Dictionary in samples:
		if sums.has(sample.kind): sums[sample.kind]+=sample.units
		seqs[sample.sequence]=true
	verify("all credited units match native arrivals with one unique event per flight",sums.wood==wood and sums.stone==stone and seqs.size()==samples.size() and samples.size()>1)
	var present:Array=field.events.filter(func(e):return e.event in ["deposit_wood","deposit_stone"])
	verify("each landed flight also emits its own typed gameplay presentation event",present.size()==samples.size() and present.map(func(e):return e.event)==samples.map(func(s):return "deposit_"+s.kind))
	verify("departure, first arrival, and final arrival are strictly ordered",progress_start<=first_depart and first_depart<first_arrival and first_arrival<final_arrival)
	if checks.values().has(false):return
	for tick in 45: await physics_frame
	verify("remaining at the same depot does not restart or duplicate any flight",field.carry.flights.is_empty() and samples.size()==seqs.size() and field.inventory.stored.wood==wood and field.inventory.stored.stone==stone)
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify("native save accepted both exact balances",not field.persist_blocked and field.last_good.stored.wood==wood and field.last_good.stored.stone==stone)
	report={"elapsed_depart_to_finish_s":final_arrival-first_depart,"elapsed_first_to_last_s":final_arrival-first_arrival,"elapsed_input_to_first_s":first_arrival-progress_start,"elapsed_walk_to_target_s":reached_tick-progress_start,"peak_concurrent_flights":peak,"finish_pos":[field.actor.position.x,field.actor.position.z],"units":sums,"arrivals":samples}
	var witness:=FileAccess.open(profile.path_join("bulk-deposit.json"),FileAccess.WRITE)
	witness.store_string(JSON.stringify(report))
	witness.close()

func placement_cold(profile: String) -> void:
	var path:=profile.path_join("bulk-deposit.json")
	if not FileAccess.file_exists(path):
		verify("native journey wrote its evidence only after all phases",false)
		return
	report=JSON.parse_string(FileAccess.get_file_as_string(path))
	wood=int(report.units.wood)
	stone=int(report.units.stone)
	var book=field.inventory
	var expected:=Vector2(report.finish_pos[0],report.finish_pos[1])
	var actual:=Vector2(field.actor.position.x,field.actor.position.z)
	verify("fresh game process restores exact typed stocks and a completely empty pack",not field.persist_blocked and book.stored.wood==wood and book.stored.stone==stone and book.carried.wood==0 and book.carried.stone==0 and actual.distance_to(expected)<.25)
	for tick in 45: await physics_frame
	verify("continued proximity after restart cannot duplicate any of the delivered units",book.stored.wood==wood and book.stored.stone==stone and field.events.filter(func(e):return e.event in ["deposit_wood","deposit_stone"]).is_empty())

# The shared placement entry point does not await the cold callback. Own
# startup for this probe so the 45-frame post-reopen guard actually runs.
func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var write:bool="--t11-place-write" in args
	var read:bool="--t11-place-read" in args
	var profile:=Session.Profile.new()
	if write==read or not profile.configure(args):
		quit(2)
		return
	field=Scene.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	layout=field.camp_layout
	await physics_frame
	if read: await placement_cold(profile._dir)
	else: await writer(profile._dir)
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	print("T11_BASIC_PLACEMENT ",JSON.stringify({"pid":OS.get_process_id(),"checks":checks,"checkpoint":report}))
	quit(1 if checks.size()!=(2 if read else 7) or checks.values().has(false) else 0)
