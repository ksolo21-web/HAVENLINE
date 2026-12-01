extends "res://tests/field_route.gd"

const Profile = preload("res://tests/lifecycle_test_profile.gd")
const TestScript := "res://tests/qa_snow_truck.gd"
var checks := {}
var truck

func _assert(key:String, predicate:bool) -> void:
	checks[key] = predicate
	if not predicate: print("FAILED TRUCK: ",key)

func _fund(id:String) -> bool:
	for kind in field.inventory.remaining(id):
		var due: int = field.inventory.remaining(id)[kind]
		if kind in field.inventory.KINDS:
			for index in due:
				field.inventory.collect("%s-%s-fixture-%d"%[id,kind,index],kind)
			if not field.inventory.payment(id,kind,false,due):return false
		else:
			var raw := "wood" if kind=="planks" else "stone"
			field.inventory.settlement["processed_"+raw] += due
			for index in due:
				var token := "%s-%s-fixture-%d"%[id,kind,index]
				field.inventory.collected[token] = raw
			field.inventory.settlement.hand_products[kind] += due
			if not field.inventory.payment(id,kind,false,due):return false
	field._inventory_changed()
	if field.persist_blocked: return false
	field._finish_purchase(id)
	return field.inventory.complete(id)

func _heading(direction: Vector3) -> Vector2:
	var right := camera.global_basis.x
	return Vector2(direction.dot(right), direction.dot(right.cross(Vector3.UP))).normalized()

func _hold(direction: Vector3,ticks:int) -> void:
	steer(_heading(direction))
	for count in ticks:await physics_frame
	steer(Vector2.ZERO)
	for count in 23:
		await physics_frame

func _key() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_T
	event.pressed = true
	root.push_input(event,true)
	await physics_frame

func writer(profile:String) -> void:
	field = load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	camera = field.camera
	truck = field.snow_truck
	origin = root.get_visible_rect().size * Vector2(.30,.72)
	for count in 6:await physics_frame
	_assert("a fresh camp boots",not field.persist_blocked)
	_assert("garage and truck begin locked",not field.inventory.offer_open("snow_garage") and not field.inventory.offer_open("snow_truck"))
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:
		_assert("setup: "+id,_fund(id))
		if id=="center_hearth":
			for count in 14:await physics_frame
	_assert("truck stays locked until garage is built",field.inventory.offer_open("snow_garage") and not field.inventory.offer_open("snow_truck"))
	_assert("pay separate garage offer",_fund("snow_garage"))
	_assert("garage replaces a fence section and keeps both walk gates",field.layout.walls_xz.size()==7 and field.gates.size()==2 and truck.garage.visible)
	_assert("pay separate truck offer",_fund("snow_truck"))
	for count in 5:await physics_frame
	_assert("durable owned truck starts at full health",truck.state().purchases==1 and truck.state().hp==truck.MAX_HP and not field.persist_blocked)
	_assert("whole new truck is parked in the bay",truck.parked())
	field.actor.global_position = truck.body.position + Vector3(0,0,-1.9)
	await physics_frame
	await _key()
	_assert("mounted using player input",truck.mounted)
	await _hold(Vector3.BACK,100)
	print("SNOW TRUCK OUT ",truck.body.position, " door=",truck.opening, " hp=",truck.state().hp)
	_assert("normal thumbstick drives out through garage",truck.body.position.z>8. and not field.field_env.is_inside_camp(truck.body.position))
	var target: Dictionary = {"metal":8, "slate":7}
	for kind:String in target:
		var id:="mixed-probe-"+kind
		var at:=Vector2(truck.body.position.x,truck.body.position.z+3.32)
		var ore:Node3D=field.add_resource_source(id,kind,at)
		steer(_heading(Vector3.BACK))
		for i in 114:
			await physics_frame
			if field.lifecycle.cooling.has(id):break
		steer(Vector2.ZERO)
		for i in 29:await physics_frame
		_assert("blades deplete real "+kind+" bank and collect exact cargo",is_instance_valid(ore) and field.lifecycle.cooling.has(id) and truck.state().cargo.get(kind,0)==target[kind])
		print("CARGO ",kind," ",truck.body.position," ",truck.state().cargo)
		field.unload_resource_source(id)
	_assert("both kinds loaded, none banked or in pack",target.keys().all(func(k):return truck.state().cargo.get(k,0)==target[k] and field.inventory.stored[k]==0 and field.inventory.carried[k]==0))
	target["wood"]=3
	_assert("ordinary trip also collects exactly three wood without seeding it",truck.state().cargo.get("wood",0)==3 and field.inventory.stored.wood==0)
	if checks.values().has(false):return
	steer(_heading(Vector3.FORWARD))
	for i in 340:
		await physics_frame
		if truck.parked():break
	steer(Vector2.ZERO)
	_assert("normal controls return to bay before unload dwell",truck.parked() and truck.park_elapsed < .34 and not truck.state().cargo.is_empty())
	if checks.values().has(false):return
	target["wood"]=6
	_assert("return trip has six wood alongside the two minerals",truck.state().cargo.get("wood",0)==6 and field.inventory.stored.wood==0)
	field._persist_world()
	field.flush_saves()
	var disk:String=profile.path_join(field.FieldSave.PRIMARY)
	var before:=FileAccess.get_sha256(disk)
	print("PRE ",truck.state().cargo," ",field.last_good.settlement.vehicle.cargo," ",field.inventory.stored)
	_assert("native save preserves both cargo kinds before interruption",target.keys().all(func(k):return field.last_good.settlement.vehicle.cargo.get(k,0)==target[k]))
	var lock:String=profile.path_join(field.FieldSave.LOCK)
	_assert("acquire disposable lock at unload",DirAccess.make_dir_absolute(lock)==OK)
	var owner:=lock.path_join("owner-%d"%OS.get_process_id())
	var marker:=FileAccess.open(owner,FileAccess.WRITE)
	if marker==null:
		_assert("create lock owner file",false)
		return
	marker.close()
	for i in 26:await physics_frame
	field.flush_saves()
	print("POST ",truck.state().cargo," ",field.inventory.stored)
	_assert("failed unload restores cargo and bank without changing journal",field.persist_blocked and FileAccess.get_sha256(disk)==before and target.keys().all(func(k):return truck.state().cargo.get(k,0)==target[k] and field.inventory.stored[k]==0))
	var announced:int=field.events.filter(func(e):return e.event=="truck_unload").size()
	print("UNLOAD_ANNOUNCEMENTS_BEFORE_DURABLE_SUCCESS ",announced)
	var out:=FileAccess.open(profile.path_join("truck-probe.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify({"sha":before,"writer":OS.get_process_id(),"announced":announced,"cargo":target}))
	out.close()
	DirAccess.remove_absolute(owner)
	DirAccess.remove_absolute(lock)

func reader(profile:String, final:bool) -> void:
	var proof:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("truck-probe.json")))
	var disk:String=profile.path_join(field.FieldSave.PRIMARY)
	_assert("independent process loaded durable truck",proof.writer!=OS.get_process_id() and not field.persist_blocked and truck.state().purchases==1)
	if not final:
		_assert("cold boot sees original retained cargo and zero bank",proof.cargo.keys().all(func(k):return truck.state().cargo.get(k,0)==int(proof.cargo[k]) and field.inventory.stored[k]==0) and FileAccess.get_sha256(disk)==proof.sha)
		for i in 100:await physics_frame
		field.flush_saves()
		_assert("automatic bay retry fires exactly once",field.events.filter(func(e):return e.event=="truck_unload").size()==1 and not field.persist_blocked)
	else:
		for i in 70:await physics_frame
		_assert("third process never repeats unload",field.events.filter(func(e):return e.event=="truck_unload").is_empty())
	_assert("metal, slate and wood appear in bank exactly once",truck.state().cargo.is_empty() and proof.cargo.keys().all(func(k):return field.inventory.stored[k]==int(proof.cargo[k])))
	_assert("journal agrees with exact typed post-unload totals",proof.cargo.keys().all(func(k):return field.last_good.stored[k]==int(proof.cargo[k])) and not field.persist_blocked)

func _initialize() -> void: run.call_deferred()

func run() -> void:
	var save:=Profile.Profile.new()
	if not save.configure(OS.get_cmdline_user_args()):
		quit(2)
		return
	if "--write" in OS.get_cmdline_user_args():await writer(save._dir)
	else:
		field=load("res://field_opening.tscn").instantiate()
		root.add_child(field)
		truck=field.snow_truck
		await reader(save._dir,"--final" in OS.get_cmdline_user_args())
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	await Profile.drain_field_audio(self,field)
	print("W1_TRUCK_ORE ",JSON.stringify({"checks":checks,"pid":OS.get_process_id()}))
	quit(0 if not checks.values().has(false) else 1)
