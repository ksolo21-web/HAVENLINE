extends "res://tests/field_route.gd"
const QA=preload("res://tests/lifecycle_test_profile.gd")
var checks:={}
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var q=QA.Profile.new()
	if not q.configure(OS.get_cmdline_user_args()):
		quit(2)
		return
	var pre_sha:=FileAccess.get_sha256(q._dir.path_join("field-inventory-v1.json")) if FileAccess.file_exists(q._dir.path_join("field-inventory-v1.json")) else ""
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	camera=field.camera
	origin=root.get_visible_rect().size*Vector2(.30,.72)
	var donor=field.fuel_salvage
	var inv=field.inventory
	var start:Vector3=field.actor.position
	var found:=[]
	if "--reopen" in OS.get_cmdline_user_args():
		checks["cold restores untouched progression with exactly one loose typed fuel in pack"] = not field.persist_blocked and not field.camp_active and not field.snow_truck.owned() and donor.supply==9 and inv.carried.fuel==1 and inv.stored.fuel==0
	else:
		checks["starts without camp, truck or fuel"] = not field.persist_blocked and not field.camp_active and not field.snow_truck.owned() and donor.supply==10 and inv.carried.fuel==0 and inv.stored.fuel==0
		var direction:=Vector3.RIGHT
		var reached:=true
		for row in [[8.0,6.0],[16.5,6.0],[16.5,-12.10]]:
			var ok:=false
			for i in 600:
				if move_to(row,.13):
					ok=true
					break
				await physics_frame
			found.append([row,str(field.actor.position),ok])
			if not ok:
				reached=false
				break
		if reached:
			var right:Vector3=camera.global_basis.x
			var wish:=Vector3.LEFT
			steer(Vector2(wish.dot(right),wish.dot(right.cross(Vector3.UP))).normalized())
			for i in 80:
				await physics_frame
				if field.actor.position.x<=14.98:break
			reached=field.actor.position.x<=14.98
			found.append(["west approach",str(field.actor.position),reached])
		steer(Vector2.ZERO)
		checks["real touch route walked from initial spawn to donor approach"] = reached and start.distance_to(field.actor.position)>20. and not field.snow_truck.mounted
		for i in 90:
			await physics_frame
			if i%15==0: print("DIAG ",field.actor.position," ",field.actor.rotation.y," yaw ",field.context.selected()," ",donor.working_face(field.actor.position)," ",donor.last_contact_error)
			if donor.supply<10:break
		checks["native on-foot pry yielded exactly one can"] = donor.supply==9 and not field.snow_truck.mounted and not field.persist_blocked
		# Move away slightly to stop the work loop while the ejected can lands.
		var foot:Vector3=field.actor.position
		var target:=foot+direction*.62
		for i in 65:
			if move_to([target.x,target.z],.12):break
			await physics_frame
		steer(Vector2.ZERO)
		for i in 35:await physics_frame
		if inv.carried.fuel==0:
			for e in field.drops.values():
				if e.kind!="fuel":continue
				var pos:Vector3=e.mesh.position
				for i in 60:
					if move_to([pos.x,pos.z],.32):break
					await physics_frame
				steer(Vector2.ZERO)
				break
		for i in 15:await physics_frame
		checks["actual pickup carried one typed fuel without a vehicle or a warehouse"] = donor.supply==9 and inv.carried.fuel==1 and inv.stored.fuel==0 and not field.snow_truck.owned() and not field.camp_active and not field.persist_blocked
	var disk:String=q._dir.path_join(field.FieldSave.PRIMARY)
	print("T12_SALVAGE ",JSON.stringify({"checks":checks,"pid":OS.get_process_id(),"preload_sha":pre_sha,"start":str(start),"end":str(field.actor.position),"attempts":found,"carried":inv.carried.fuel,"stock":donor.supply,"events":field.events.filter(func(e):return str(e.event).contains("fuel")),"sha":FileAccess.get_sha256(disk)}))
	await QA.drain_field_audio(self,field)
	field.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
