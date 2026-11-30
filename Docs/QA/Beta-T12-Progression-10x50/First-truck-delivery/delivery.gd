extends "res://tests/field_route.gd"
const QA=preload("res://tests/lifecycle_test_profile.gd")
var checks:={}
var truck
var trace:=[]
var expected:={}
var baseline:={}
var field_load:={}
const KINDS:=["wood","stone","meat"]

func bank_stock() -> Dictionary:
	var result:={}
	for kind:String in KINDS:result[kind]=field.inventory.stored[kind]
	return result

func matched() -> bool:
	return KINDS.all(func(k):return field.inventory.stored[k]==baseline[k]+expected.get(k,0))
func _initialize() -> void:call_deferred("run")
func ticks(n:int) -> void:
	for i in n: await physics_frame
func heading(wish:Vector3) -> Vector2:
	var right:Vector3=camera.global_basis.x
	return Vector2(wish.dot(right),wish.dot(right.cross(Vector3.UP))).normalized()
func tap(button:Button) -> void:
	var at:=button.get_global_rect().get_center()
	touch(9,at,true)
	touch(9,at,false)
	await physics_frame
func walk(waypoints:Array) -> bool:
	for p:Array in waypoints:
		var reached:=false
		for i in 200:
			if move_to(p,.16):reached=true;break
			await physics_frame
		if not reached:return false
	return true
func truck_drive(wish:Vector3,n:int) -> void:
	steer(heading(wish))
	await ticks(n)
	steer(Vector2.ZERO)
	await ticks(18)
func drive_toward(target:Vector3, radius:float,n:int, wanted:String="") -> bool:
	var reached:=false
	for i in n:
		var at:Vector3=truck.body.position
		if not wanted.is_empty() and truck.state().cargo.get(wanted,0)>0:
			reached=true
			break
		if wanted.is_empty() and at.distance_to(target)<radius:
			reached=true
			break
		steer(heading(target-at))
		if i%90==0:trace.append([str(target),i,str(at),truck.body.rotation.y,truck.state().cargo.duplicate()])
		await physics_frame
	steer(Vector2.ZERO)
	await ticks(16)
	trace.append([str(target),"end",str(truck.body.position),truck.body.rotation.y,truck.state().cargo.duplicate()])
	return reached or (not wanted.is_empty() and truck.state().cargo.get(wanted,0)>0)
func run() -> void:
	var q=QA.Profile.new()
	if not q.configure(OS.get_cmdline_user_args()):
		quit(2)
		return
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	camera=field.camera
	origin=root.get_visible_rect().size*Vector2(.30,.72)
	truck=field.snow_truck
	await ticks(4)
	checks["earned truck and garage receipt"] = field.inventory.paid.snow_garage=={"wood":18,"stone":12} and field.inventory.paid.snow_truck=={"wood":24,"stone":16} and truck.parked()
	var disk:String=q._dir.path_join(field.FieldSave.PRIMARY)
	if "--reopen" in OS.get_cmdline_user_args():
		var witness:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(q._dir.path_join("delivery-proof.json")))
		checks["separate process restored one mixed warehouse credit"] = truck.parked() and truck.state().cargo.is_empty() and KINDS.all(func(k):return field.inventory.stored[k]==witness.after[k]) and FileAccess.get_sha256(disk)==witness.sha and not field.persist_blocked
		print("T12_DELIVERY ",JSON.stringify({"checks":checks,"cold":true,"pid":OS.get_process_id(),"sha":FileAccess.get_sha256(disk)}))
		await finish()
		return
	var reached:=await walk([[3.,-1.25],[5.85,-1.25],[5.85,.88]])
	await ticks(9)
	checks["native on-foot approach can reach board control"] = reached and truck.hud.visible and truck.action.visible and truck._in_boarding_reach()
	if checks["native on-foot approach can reach board control"]:
		await tap(truck.action)
		checks["boarded using touch"] = truck.mounted
		await truck_drive(Vector3.BACK,135)
		checks["drove out of garage"] = truck.body.position.z>9. and not field.field_env.is_inside_camp(truck.body.position)
		if checks["drove out of garage"]:
			checks["native pine adds wood to truck"] = await drive_toward(Vector3(5.57,0,13.4),.5,330,"wood")
			await drive_toward(Vector3(1.25,0,11.4),.75,230)
			checks["native quarry adds stone to same truck"] = await drive_toward(Vector3(-4.12,0,11.76),.5,330,"stone")

	if checks.values().all(func(v):return v):
		field_load=truck.state().cargo.duplicate()
		expected=field_load.duplicate()
		baseline=bank_stock()
		var outside:Vector3=truck.body.position
		await ticks(45)
		checks["parking outside does not bank earned cargo"] = truck.state().cargo==expected and bank_stock()==baseline and not truck.parked() and outside.distance_to(truck.body.position)<.08
		await drive_toward(Vector3(5.85,0,10.8),.83,260)
		steer(heading(Vector3.FORWARD))
		for i in 410:
			await physics_frame
			if i%90==0:trace.append(["dock",i,str(truck.body.position),truck.bay_approach,truck.parked()])
			if truck.body.position.z<=2.85:break
		# The return leg can collect more native drops. Snapshot after
		# the entire truck has entered the camp, before parking credits it.
		expected=truck.state().cargo.duplicate()
		baseline=bank_stock()
		checks["cargo still aboard at dock before parking"] = expected.get("wood",0)>=field_load.wood and expected.get("stone",0)>=field_load.stone and not truck.parked()
		steer(Vector2.ZERO)
		await ticks(60)
		checks["native dock banks exactly the earned wood and stone"] = truck.parked() and truck.state().cargo.is_empty() and matched() and not field.persist_blocked
		await ticks(125)
		var unloads:Array=field.events.filter(func(e):return e.event=="truck_unload")
		checks["remaining parked produces no duplicate unload"] = unloads.size()==1 and matched()
		if checks.values().all(func(v):return v):
			var out:=FileAccess.open(q._dir.path_join("delivery-proof.json"),FileAccess.WRITE)
			out.store_string(JSON.stringify({"sha":FileAccess.get_sha256(disk),"after":bank_stock()}))
			out.close()

	var nearby:=[]
	for kind:String in ["stone","wood"]:
		var rows:=[]
		var nodes:Array=field.rocks if kind=="stone" else field.trees
		for n:Node3D in nodes:
			if n.visible: rows.append([n.position.distance_to(truck.body.position),str(n.name),str(n.position)])
		rows.sort_custom(func(a,b):return a[0]<b[0])
		nearby.append([kind,rows.slice(0,12)])
	print("T12_DELIVERY ",JSON.stringify({"checks":checks,"pid":OS.get_process_id(),"sha":FileAccess.get_sha256(disk),"warehouse":bank_stock(),"field_load":field_load,"loaded":expected,"before":baseline,"nearby":nearby,"truck":str(truck.body.position),"feet":str(field.actor.position),"cargo":truck.state().cargo,"trace":trace}))
	await finish()

func finish() -> void:
	await QA.drain_field_audio(self,field)
	field.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
