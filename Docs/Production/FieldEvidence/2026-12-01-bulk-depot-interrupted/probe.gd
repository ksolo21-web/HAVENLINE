extends "res://tests/qa_t11_basic_placement.gd"
const Save = preload("res://field_save.gd")
const N := 64
var landing := {"wood":0,"stone":0}
var observed := {}

func observe(kind:String,dest:String,units:int,sequence:int) -> void:
	if dest == field.carry.STOCK and landing.has(kind):
		landing[kind] += units
		observed[sequence]=true

func position_xz() -> Array:
	return [field.actor.position.x,field.actor.position.z]

func close_to_door() -> bool:
	return field.actor.position.distance_to(field.depot.SITE)<2.65

func approach() -> void:
	var tile:Vector3=field.depot.SITE+Vector3(.03,0,.43)
	move_to([tile.x,tile.z],.18)

func writer(profile:String) -> void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone"]: open_site(id)
	field.actor.position=field.depot.APRON+Vector3(0,0,2.07)
	supply("wood",N)
	supply("stone",N)
	field._persist_world()
	field.flush_saves()
	field.carry.sync(true)
	field.carry.raw_landed.connect(observe)
	var book=field.inventory
	for i in 400:
		approach()
		await physics_frame
		if book.stored.wood>0 and book.stored.stone>0 and field.carry.flights.size()>0: break
	verify("paused after both kinds landed but before the rest finished",book.stored.wood>0 and book.stored.stone>0 and book.stored.wood<N and book.stored.stone<N and field.carry.flights.size()>0)
	if checks.values().has(false): return
	var primary:=profile.path_join(Save.PRIMARY)
	var old_hash:=FileAccess.get_sha256(primary)
	var flying:Array=field.carry.flights.map(func(f):return {"kind":f.kind,"units":f.units,"t":f.t,"seq":f.sequence})
	var stock:Dictionary=book.stored.duplicate(true)
	var held:Dictionary=book.carried.duplicate(true)
	verify("native landed events and combined pack plus stock conserve all typed units",landing.wood==stock.wood and landing.stone==stock.stone and stock.wood+held.wood==N and stock.stone+held.stone==N)
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify("real application-pause notification saves the split without counting in-flight packs early",not field.persist_blocked and field.last_good.stored==stock and field.last_good.carried==held and FileAccess.get_sha256(primary)!=old_hash and field.touch_id<0)
	report={"stock":stock,"held":held,"departures_at_pause":flying,"pos":position_xz(),"sha":FileAccess.get_sha256(primary)}
	var f:=FileAccess.open(profile.path_join("deposit-interrupt.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func same_counts(a:Dictionary,b:Dictionary) -> bool:
	return a.size()==b.size() and a.keys().all(func(k):return b.has(k) and int(a[k])==int(b[k]))

func resume(profile:String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("deposit-interrupt.json")))
	if report.is_empty():
		verify("first process wrote an interrupted checkpoint",false)
		return
	var primary:=profile.path_join(Save.PRIMARY)
	var book=field.inventory
	verify("fresh game loads the exact landed and carried split from the pause",not field.persist_blocked and same_counts(book.stored,report.stock) and same_counts(book.carried,report.held) and FileAccess.get_sha256(primary)==report.sha)
	verify("interrupted packets are not also reconstructed as live flights",field.carry.flights.is_empty() and close_to_door())
	field.carry.raw_landed.connect(observe)
	var native_paid:Dictionary=book.paid.duplicate(true)
	for i in 600:
		approach()
		await physics_frame
		if book.stored.wood==N and book.stored.stone==N: break
	steer(Vector2.ZERO)
	verify("normal movement finishes the interrupted deposit at the same depot",book.stored.wood==N and book.stored.stone==N and book.carried.wood==0 and book.carried.stone==0 and native_paid==book.paid and close_to_door())
	verify("new landing events credit exactly the original remainder, not the original total",landing.wood==int(report.held.wood) and landing.stone==int(report.held.stone) and observed.size()>0)
	for i in 45: await physics_frame
	verify("remaining by the shelves creates no duplicate deposit",landing.wood==int(report.held.wood) and landing.stone==int(report.held.stone))
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	report["resumed"]={"remaining_landings":landing,"sha":FileAccess.get_sha256(primary)}
	var f:=FileAccess.open(profile.path_join("deposit-interrupt.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func final_check(profile:String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("deposit-interrupt.json")))
	var book=field.inventory
	verify("third process retains complete 128-unit balance with no debt or replay",not field.persist_blocked and book.carried.wood==0 and book.carried.stone==0 and book.stored.wood==N and book.stored.stone==N and FileAccess.get_sha256(profile.path_join(Save.PRIMARY))==report.get("resumed",{}).get("sha",""))
	for i in 45: await physics_frame
	verify("third process remains stable at stockhouse",close_to_door() and field.events.filter(func(e):return e.event in ["deposit_wood","deposit_stone"]).is_empty() and book.stored.wood==N and book.stored.stone==N)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var modes: Array=Array(args).filter(func(x):return x in ["--write","--resume","--final"])
	var profile:=Session.Profile.new()
	if modes.size()!=1 or not profile.configure(args):
		quit(2)
		return
	var mode:String=modes[0]
	field=Scene.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	await physics_frame
	match mode:
		"--write":await writer(profile._dir)
		"--resume":await resume(profile._dir)
		"--final":await final_check(profile._dir)
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	print("DEPOT_INTERRUPT ",JSON.stringify({"pid":OS.get_process_id(),"checks":checks,"checkpoint":report}))
	var expected: int = {"--write":3,"--resume":5,"--final":2}[mode]
	quit(1 if checks.size()!=expected or checks.values().has(false) else 0)
