extends SceneTree
const QA = preload("res://tests/lifecycle_test_profile.gd")
const SHELL := Rect2(-4.89,1.055,2.78,2.54)
const A := Vector3(-5.32,0,2.325)
const B := Vector3(-1.67,0,2.325)
var field
var checks := {}

# Isolated route graph. The live Camp Move UI retains the original instance.
class ShelterLayout extends "res://field_camp_layout.gd":
	var shelter := Rect2()
	func obstacles() -> Array[Rect2]:
		var list := super()
		list.append(shelter)
		return list
	func _clear(a:Vector2,b:Vector2) -> bool:
		# Stock route visibility allows ends in ordinary service footprints.
		# The closed shell has no interior destination or edge service target.
		var padded := shelter.grow(route_radius + .05)
		if padded.has_point(a) or padded.has_point(b): return false
		return super(a,b)
	func next_waypoint(from:Vector3,to:Vector3,radius:=.26) -> Vector3:
		if shelter.grow(radius+.05).has_point(xz(to)): return from
		return super(from,to,radius)

func _initialize() -> void: call_deferred("run")

func walk(worker, start:Vector3, finish:Vector3, loaded:bool, gate_clock:=false) -> Dictionary:
	var actor: Node3D = worker.actor
	actor.global_position = start
	var bearing := start.direction_to(finish)
	actor.rotation.y = atan2(bearing.x,bearing.z)
	worker.travel_speed = 0.
	var min_margin := INF
	var m := 0.
	var contained := 0
	var done := false
	var n := 0
	for tick in 720:
		var before := actor.global_position
		if gate_clock: field.step_technical_gates(1./60.)
		done = worker._walk(finish,1./60.,loaded)
		var pos := actor.global_position
		var p := Vector2(pos.x,pos.z)
		min_margin = minf(min_margin,p.distance_to(p.clamp(SHELL.position,SHELL.end)))
		m += before.distance_to(pos)
		if SHELL.has_point(p): contained += 1
		n = tick+1
		if done: break
	return {"reached":done,"walked":m,"ticks":n,"inside":contained,"margin_m":min_margin,"last":str(actor.global_position)}

func walk_active_gate_plan(worker, start:Vector3, finish:Vector3) -> Dictionary:
	var plan: Array[Vector3] = worker._camp_route(start,finish)
	var probes := []
	var p := start
	for goal in plan:
		var witness := walk(worker,p,goal,false,true)
		probes.append({"goal":str(goal),"walk":witness})
		if not witness.reached: break
		p = worker.actor.global_position
	return {"reached":plan.size()>=3 and probes.size()==plan.size() and probes.back().walk.reached,"legs":probes,"inside_steps":probes.reduce(func(total,row):return total + row.walk.inside,0)}

func run() -> void:
	var guard = QA.Profile.new()
	if not guard.configure(OS.get_cmdline_user_args()) or change_scene_to_file("res://field_opening.tscn") != OK:
		quit(2)
		return
	await scene_changed
	field=current_scene
	field.set_physics_process(false)
	var worker = field.survivor
	var stock = field.camp_layout
	var actor: Node3D = worker.actor
	var pose := actor.global_transform
	var old_speed: float = worker.travel_speed
	var old_cycle: float = worker.step_cycle
	var savefile: String = guard._dir.path_join(field.FieldSave.PRIMARY)
	var disk := FileAccess.get_file_as_bytes(savefile)
	var inv := JSON.stringify(field.inventory.settlement)
	var purchases := JSON.stringify(field.inventory.build_order)
	checks["native paid expanded camp, rescued survivor and no conveyor purchase"] = not field.persist_blocked and field.inventory.settlement.rescued and field.inventory.complete("expansion_2") and worker._paid_walkways()==null and not field.inventory.complete("supply_conveyors") and not field.inventory.complete("meal_conveyor")
	checks["both test points are inside authorized camp bounds"] = field.field_env.is_inside_camp(A) and field.field_env.is_inside_camp(B)
	var cargo_on_restore: bool = worker._has_cargo()
	checks["expected genuine cargo state correct"] = cargo_on_restore == ("--expect-real-cargo" in OS.get_cmdline_user_args())
	var plain := walk(worker,A,B,false)
	checks["original camp graph routes through unregistered shell"] = plain.reached and plain.inside>0
	var candidate := ShelterLayout.new()
	candidate.world = field
	candidate.original = stock.original.duplicate()
	candidate.positions = stock.positions.duplicate()
	candidate.shelter = SHELL
	field.add_child(candidate)
	candidate.add_child(candidate.map_camera)
	candidate.add_child(candidate.ghost)
	var available: Array[Vector3] = [field.depot.apron.global_position,field.counter.service_point.global_position,field.lakeshore.apron_position(),field.lakeshore.output_apron_position()]
	var route_readback := []
	for p in available:
		var bline: Vector3 = stock.next_waypoint(A,p,.31)
		var changed := candidate.next_waypoint(A,p,.31)
		route_readback.append({"service":str(p),"original_first":str(bline),"candidate_first":str(changed),"not_stranded":changed.is_finite() and not changed.is_equal_approx(A)})
	checks["four existing service targets still yield a first route step"] = route_readback.all(func(v):return v.not_stranded)
	field.camp_layout=candidate
	var outward := walk(worker,A,B,false)
	var back := walk(worker,B,A,false)
	var service_walks := []
	for p in available:
		var probe := walk(worker,A,p,false)
		service_walks.append({"service":str(p),"walk":probe})
	checks["native motor reaches all four service markers without crossing the shell"] = service_walks.all(func(row):return row.walk.reached and row.walk.inside==0)
	var inside := walk(worker,A,Vector3(-3.50,0,2.325),false)
	var outside := Vector3(0.,0.,8.)
	var gate_run := walk_active_gate_plan(worker,A,outside)
	var gate_return := walk_active_gate_plan(worker,outside,A)
	checks["existing native gate plan leaves camp without crossing closed shell"] = gate_run.reached and gate_run.inside_steps==0
	checks["existing native gate plan returns to camp without crossing closed shell"] = gate_return.reached and gate_return.inside_steps==0
	checks["native outbound detour preserves padded shell clearance"] = outward.reached and outward.inside==0 and outward.margin_m>=.305
	checks["native return detour preserves padded shell clearance"] = back.reached and back.inside==0 and back.margin_m>=.305
	checks["interior target cannot pull survivor through closed shelter"] = not inside.reached and inside.inside==0 and inside.walked<.001
	field.camp_layout=stock
	actor.global_transform=pose
	worker.travel_speed=old_speed
	worker.step_cycle=old_cycle
	candidate.queue_free()
	checks["graph restored, no change to payable state or save"] = field.camp_layout==stock and JSON.stringify(field.inventory.settlement)==inv and JSON.stringify(field.inventory.build_order)==purchases and FileAccess.get_file_as_bytes(savefile)==disk and actor.global_transform.is_equal_approx(pose)
	print("T11_FALLBACK_SHELL ", JSON.stringify({"checks":checks,"plain":plain,"candidate_out":outward,"candidate_return":back,"blocked_goal":inside,"service_routes":route_readback,"service_walks":service_walks,"gate_out":gate_run,"gate_in":gate_return,"restored_actor_has_cargo":cargo_on_restore,"restored_level":field.inventory.settlement.level}))
	await QA.drain_field_audio(self,field)
	field.queue_free()
	for until_exit in 6: await process_frame
	quit(1 if checks.values().has(false) else 0)
