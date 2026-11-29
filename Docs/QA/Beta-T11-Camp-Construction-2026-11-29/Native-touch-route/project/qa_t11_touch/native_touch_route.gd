extends SceneTree
const Session = preload("res://tests/lifecycle_test_profile.gd")
const Scene = preload("res://field_opening.tscn")
const Profile = preload("res://opening_save.gd")
const Store = preload("res://field_save.gd")
const Contract = preload("res://qa_t11_single/synthetic_contract.gd")
const Adapter = preload("res://qa_t11_single/prototype_adapter.gd")
const Admission = preload("res://qa_t11_touch/arrival_admission.gd")
const ASSET := "res://tests/fixtures/t11_shelter/Havenline-T11-Starter-Shelter-Detail.glb"
const FIXTURE := "dba6a4d33356d15ff52997fb200730d0bd07cdf872ab7c993a72cc713745d88e"
const TOUCH_MARK := "T11-SINGLE-LEDGER-TOUCH-DISPOSABLE\n"
const STICK := 23
const HUD := 24
var world
var adapter := Adapter.new()
var admission := Admission.new()
var primary := ""
var checks := {}
var trace := []
var total_motion := 0.0
var max_tick_motion := 0.0
var delta_samples := 0
var native_owner_seen := false
var safe_stick := Vector2.ZERO
var last_position := Vector2.ZERO

func _initialize() -> void:
	call_deferred("run")

func check(k: String,v: bool) -> bool:
	checks[k]=v
	return v

func done(stage: String,extra := {}) -> void:
	var result := {"checks":checks,"count":checks.size(),"passed":not checks.values().has(false),
		"stage":stage,"qa_only":true,"movement":trace,"total_motion_m":total_motion,
		"max_single_tick_motion_m":max_tick_motion,"total_physics_samples":delta_samples}
	result.merge(extra,true)
	print("T11_NATIVE_TOUCH_ROUTE " + JSON.stringify(result))
	if is_instance_valid(world):
		world.set_physics_process(false)
		await Session.drain_field_audio(self,world)
		root.remove_child(world)
		world.free()
		admission.field=null
		admission.adapter=null
		await process_frame
	quit(0 if result.passed else 1)

func pos2() -> Vector2:
	var feet: Vector3=world.actor.global_position
	return Vector2(feet.x,feet.z)

func sample_tick() -> void:
	await physics_frame
	var now:=pos2()
	var step:=now.distance_to(last_position)
	total_motion+=step
	max_tick_motion=maxf(max_tick_motion,step)
	last_position=now
	delta_samples+=1
	admission.sample()

func frames(n: int) -> void:
	for _i: int in n:
		await sample_tick()

func screen(point: Vector2) -> Vector2:
	return root.get_final_transform()*point

func touch(id: int,point: Vector2,pressed: bool) -> void:
	var event:=InputEventScreenTouch.new()
	event.index=id
	event.position=screen(point)
	event.pressed=pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(point: Vector2) -> void:
	touch(HUD,point,true)
	await sample_tick()
	touch(HUD,point,false)
	await sample_tick()

func drag(id: int,point: Vector2) -> void:
	var event:=InputEventScreenDrag.new()
	event.index=id
	event.position=screen(point)
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func walk(label: String,goal: Vector2,tolerance := .32,budget := 156) -> bool:
	var start:=pos2()
	var nearest:=start.distance_to(goal)
	var local_peak:=0.0
	var entered_arrival:=false
	touch(STICK,safe_stick,true)
	var i:=0
	while i<budget and pos2().distance_to(goal)>tolerance:
		var d:Vector2=goal-pos2()
		var wish:=Vector3(d.x,0,d.y).normalized()
		var right:Vector3=world.camera.global_basis.x
		var near:=right.cross(Vector3.UP)
		var stick_delta:=Vector2(wish.dot(right),wish.dot(near))*80.0
		drag(STICK,safe_stick+stick_delta)
		var old:=pos2()
		await sample_tick()
		native_owner_seen=native_owner_seen or world.touch_id==STICK
		entered_arrival=entered_arrival or pos2().distance_to(Admission.ARRIVAL)<=Admission.RADIUS
		nearest=minf(nearest,pos2().distance_to(goal))
		local_peak=maxf(local_peak,pos2().distance_to(old))
		i+=1
	touch(STICK,safe_stick,false)
	await sample_tick()
	var arrived:=nearest<=tolerance and local_peak>.001
	trace.append({"leg":label,"from":[start.x,start.y],"to":[pos2().x,pos2().y],"goal":[goal.x,goal.y],
		"closest_m":nearest,"ticks":i,"max_step_m":local_peak,"passed":arrived,"crossed_exterior_arrival":entered_arrival})
	return arrived

func verify_unchanged(label: String, wanted: String, inventory_state: Dictionary, revision: String) -> bool:
	return check(label,FileAccess.get_sha256(primary)==wanted and world.inventory.snapshot()==inventory_state
		and world.field_save.revision==revision and admission.trips==0 and admission.commits==0)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var guard:=Profile.new()
	if not check("private project and disposable profile positively marked",guard.configure(args)
		and guard._dir.begins_with("/tmp/havenline-l1-v3-t11-single-")
		and FileAccess.get_file_as_string("res://QA_SINGLE_LEDGER_TOUCH_MARK")==TOUCH_MARK):
		done("guard")
		return
	primary=guard._dir.path_join(Store.PRIMARY)
	root.size=Vector2i(1000,910)
	var writer:=args.has("--t11-touch-writer")
	var cold:=args.has("--t11-touch-cold")
	if not check("exactly one test stage selected",writer!=cold):
		done("guard")
		return
	if writer and not check("writer opens byte-exact synthetic fixture",FileAccess.get_sha256(primary)==FIXTURE):
		done("guard")
		return
	var before_hash:=FileAccess.get_sha256(primary)
	world=Scene.instantiate()
	# A loading-only cold process cannot advance gameplay before hydration.
	if cold:
		world.process_mode=Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	current_scene=world
	if not check("exact native field scene cold boots its configured journal",
		world.field_ready and not world.persist_blocked and adapter.setup(world.inventory,world.field_save)):
		done("boot")
		return
	# Isolate file writes to the admission transaction; native controllers and
	# real player movement/gate physics stay enabled. Resource seeding/deposit
	# are explicit fixture operations, not claimed as a traversal interaction.
	world.persist_requested=false
	world.carry.set_physics_process(false)
	admission.setup(world,adapter,writer and args.has("--t11-admit-synthetic-arrival"))
	last_position=pos2()
	safe_stick=root.get_visible_rect().get_center()
	if cold:
		cold_load(before_hash)
		return
	if not check("writer explicitly authorizes only the synthetic arrival test",admission.armed):
		done("guard")
		return
	await writer_route()

func writer_route() -> void:
	var boot:=pos2()
	var fixed_hash:=FileAccess.get_sha256(primary)
	var fixed_revision:String=world.field_save.revision
	await frames(8)
	# Spawn from the unchanged paid fixture; no actor position assignment.
	check("fixture starts naturally outside the exterior arrival",boot.distance_to(Admission.ARRIVAL)>2.0)
	if not check("actual touch drives native actor through the west approach lane",
		await walk("south approach",Vector2(0,4.25),.35)
		and await walk("south inner lane",Vector2(-2.30,4.25),.38)):
		done("approach")
		return
	var book=world.inventory
	check("isolated test carry seeded as native inventory only",
		book.collect("qa-native-touch-wood-1","wood") and book.collect("qa-native-touch-wood-2","wood")
		and book.collect("qa-native-touch-stone-1","stone"))
	if not check("actual short route reaches exterior shelter arrival",
		await walk("short exterior arrival",Admission.ARRIVAL,.24)):
		done("short")
		return
	await frames(58)
	var short_state:Dictionary=world.inventory.snapshot()
	check("standing with carried-only stock is a real stored shortage",
		admission.reason=="stored shortage" and world.inventory.carried.wood==2 and world.inventory.carried.stone==1)
	verify_unchanged("carried-only standing produces no debit or save",fixed_hash,short_state,fixed_revision)
	var away:=Vector2(-2.20,4.30)
	if not check("native touch leaves exterior arrival",await walk("leave before funded",away,.32)):
		done("departure")
		return
	check("deliver complete synthetic bundle into real native stored custody via fixture API",
		book.deposit("wood",2) and book.deposit("stone",1) and book.stored.wood==2 and book.stored.stone==1
		and book.collect("qa-native-touch-spare","wood"))
	var funded:Dictionary=world.inventory.snapshot()
	if not check("funded actor reaches and immediately steps away without a dwell",
		await walk("funded near arrival",Admission.ARRIVAL,.32)
		and await walk("funded step-away",away,.33)):
		done("pass-through")
		return
	await frames(30)
	verify_unchanged("genuine step-away never opens a write while fully funded",fixed_hash,funded,fixed_revision)
	if not check("actual native touch walks back to exterior arrival",await walk("final exterior return",Admission.ARRIVAL,.24)):
		done("return")
		return
	var dock=world.opening_hud.camp_dock
	await tap(dock.build.get_global_rect().get_center())
	await frames(55)
	check("actual native Build control owns input and blocks construction dwell",dock.tab=="Build" and admission.reason=="native HUD owns input")
	verify_unchanged("native Build HUD interaction writes nothing",fixed_hash,funded,fixed_revision)
	await tap(dock.close.get_global_rect().get_center())
	check("actual native HUD close returns ownership",dock.tab.is_empty())
	await frames(78)
	var final_state:Dictionary=world.inventory.snapshot()
	check("standing at exterior arrival publishes exactly one durable stored-only commit",
		admission.commits==1 and admission.trips==1 and Contract.valid_receipt(world.inventory.qa_single_completed)
		and final_state.stored.wood==0 and final_state.stored.stone==0 and final_state.carried.wood==1)
	check("native offer bills, chronology and save hash prove only synthetic row installed",
		final_state.paid==funded.paid and final_state.build_order==funded.build_order
		and FileAccess.get_sha256(primary)!=fixed_hash)
	var completion_hash:=FileAccess.get_sha256(primary)
	await frames(48)
	check("continued standing creates no second debit, commit or save",
		admission.trips==1 and world.inventory.snapshot()==final_state and FileAccess.get_sha256(primary)==completion_hash)
	check("route uses real native controlled physics, continuity-bounded motion",
		native_owner_seen and trace.size()>=6 and total_motion>=5.0 and max_tick_motion<.5 and world.touch_id<0)
	done("writer",{"admission_reason":admission.reason,"completed_primary":completion_hash,"writer_pid":OS.get_process_id(),
		"arrival":[Admission.ARRIVAL.x,Admission.ARRIVAL.y],"anchor":[Admission.SITE.x,Admission.SITE.z],"dwell_ticks":Admission.DWELL_TICKS,
		"optional_reveal":false,"native_root":str(root.size),"final_store":final_state.stored,"fixture_work_paused":true})

func cold_load(before_hash: String) -> void:
	var receipt:Dictionary=world.inventory.qa_single_completed
	check("cold journal restores one valid completed receipt and exact carried/stored",
		Contract.valid_receipt(receipt) and world.inventory.stored.wood==0 and world.inventory.stored.stone==0 and world.inventory.carried.wood==1)
	var model:Node3D
	var state:=GLTFState.new()
	var reader:=GLTFDocument.new()
	if Contract.valid_receipt(receipt) and FileAccess.get_sha256(ASSET)==receipt.mesh_sha256 and reader.append_from_file(ProjectSettings.globalize_path(ASSET),state)==OK:
		model=reader.generate_scene(state) as Node3D
	if is_instance_valid(model):
		world.add_child(model)
		# GLB model is registered to the same review height/ground and yaw as
		# the verified placement lane. No native door/physics collision added.
		var one:=model.find_children("*","MeshInstance3D",true,false)
		if one.size()==1:
			var mesh := one[0] as MeshInstance3D
			var aabb:AABB=(model.global_transform.affine_inverse()*mesh.global_transform)*mesh.get_aabb()
			model.scale=Vector3.ONE*(2.8/aabb.size.y)
			model.position=Admission.SITE-aabb.position.y*model.scale.y*Vector3.UP
	check("cold exact full authored shell hydrated at shared anchor without reveal",
		is_instance_valid(model) and model.visible and model.find_children("*","MeshInstance3D",true,false).size()==1
		and Vector2(model.position.x,model.position.z).distance_to(Vector2(Admission.SITE.x,Admission.SITE.z))<.001)
	check("cold body hydration leaves bytes and admission untouched",FileAccess.get_sha256(primary)==before_hash and admission.trips==0)
	done("cold",{"completed_primary":before_hash,"cold_pid":OS.get_process_id(),"optional_reveal":false,
		"asset_sha256":FileAccess.get_sha256(ASSET),"anchor":[Admission.SITE.x,Admission.SITE.z]})
