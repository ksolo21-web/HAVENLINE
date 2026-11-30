extends "res://tests/field_route.gd"
const QA=preload("res://tests/lifecycle_test_profile.gd")
var checks:={}
var truck

func _initialize() -> void:call_deferred("run")

func key_t() -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_T
	event.pressed=true
	root.push_input(event,true)
	await physics_frame

func loose_fuel() -> Dictionary:
	return {"player":field.inventory.carried.fuel,"warehouse":field.inventory.stored.fuel,"vehicle_cargo":truck.state().cargo.get("fuel",0)}

func no_tank(record:Dictionary) -> bool:
	return not record.keys().any(func(k):return str(k).to_lower().contains("tank") or str(k).to_lower().contains("fuel"))

func run() -> void:
	var q=QA.Profile.new()
	if not q.configure(OS.get_cmdline_user_args()):
		quit(2)
		return
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	camera=field.camera
	truck=field.snow_truck
	origin=root.get_visible_rect().size*Vector2(.30,.72)
	var before:=loose_fuel()
	checks["known purchased truck restored with no loose fuel and no native tank field"] = not field.persist_blocked and truck.owned() and truck.state().purchases==1 and before.values().all(func(n):return n==0) and no_tank(truck.state())
	var start:Vector3=truck.body.position
	var end:=start
	if "--reopen" in OS.get_cmdline_user_args():
		checks["fresh process restored parked-outside position without a tank or loose fuel"] = start.z>8. and not truck.mounted and no_tank(truck.state()) and before.values().all(func(n):return n==0)
	else:
		# Use the same actual boarding approach as the native vehicle suite;
		# setup positions the actor, driving itself is event-based.
		var boarding_points:=[]
		for local:Vector3 in [Vector3(0,0,1.75),Vector3(0,0,-1.9),Vector3(.94,0,1.45),Vector3(-.94,0,1.45),Vector3(1.28,0,.4),Vector3(-1.28,0,.4)]:
			field.actor.global_position=truck.body.to_global(local)
			for i in 5:await physics_frame
			boarding_points.append({"feet":str(field.actor.global_position),"near":truck._in_boarding_reach(),"hud":truck.hud.visible,"reset":field.reset_time})
			if truck.hud.visible and truck._in_boarding_reach():break
		print("T12_BOARDING ",JSON.stringify(boarding_points))
		await key_t()
		checks["vehicle boards using native key without loose fuel"] = truck.mounted
		var right:Vector3=camera.global_basis.x
		var wish:=Vector3.BACK
		steer(Vector2(wish.dot(right),wish.dot(right.cross(Vector3.UP))).normalized())
		for i in 105:await physics_frame
		steer(Vector2.ZERO)
		for i in 20:await physics_frame
		end=truck.body.position
		checks["native touch steering moved out of bay and camp with no fuel consumption"] = end.z>8. and not field.field_env.is_inside_camp(end) and start.distance_to(end)>5. and loose_fuel()==before
		await key_t()
		checks["native dismount wrote actual park position without creating fuel or a tank"] = not field.persist_blocked and not truck.mounted and truck.state().park.size()==3 and absf(truck.state().park[1]-end.z)<.01 and loose_fuel()==before and no_tank(truck.state())
	var digest:=FileAccess.get_sha256(q._dir.path_join(field.FieldSave.PRIMARY))
	print("T12_FUEL_BOUNDARY ",JSON.stringify({"checks":checks,"pid":OS.get_process_id(),"start":str(start),"end":str(end),"loose_fuel":before,"vehicle_keys":truck.state().keys(),"sha":digest}))
	await QA.drain_field_audio(self,field)
	field.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
