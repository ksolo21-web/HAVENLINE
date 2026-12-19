extends "res://tests/field_route.gd"
const Profile=preload("res://tests/lifecycle_test_profile.gd")
const WorkshopProfile = preload("res://tests/qa_workshop_profile.gd")
const Store = preload("res://field_save.gd")
var samples: Array = []
var placement_failures: Array[String] = []
var media := OS.get_environment("HL_GATE_MEDIA")
var shot_num:=0
func _initialize() -> void:
	Profile.prepare_headless_fields(self)
	var guard := preload("res://opening_save.gd").new()
	if guard.configure(OS.get_cmdline_user_args()):call_deferred("run")
	elif not Profile.isolated(self,"res://tests/qa_gate_corner_controls.gd"):call_deferred("run")

func pay(station:String)->void:
	for k:String in field.inventory.remaining(station):
		var qty:int=field.inventory.remaining(station)[k]
		for i in qty: field.inventory.collect("gate9-"+station+k+str(i),k)
		field.inventory.payment(station,k,false,qty)
	field._finish_purchase(station)

func capture(tag:String)->void:
	if media.is_empty():return
	await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg(media.path_join("%s-%03d.jpg"%[tag,shot_num]),.83)
	shot_num+=1

# The old rectangle accepted all nominal starts. An angled authored wall can
# land exactly on one of those feet, or place it on the wrong side entirely.
# Keep the nominal lateral offset and gate-plane intent; adjust only setback.
func scout_start(g, side: float, start_x: float, nominal: float) -> float:
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = field.actor_collider.shape
	probe.collision_mask = field.actor.collision_mask
	probe.exclude = [field.actor.get_rid()]
	var space: PhysicsDirectSpaceState3D = field.get_world_3d().direct_space_state
	for step in 26:
		for nudge in [0.0] if step == 0 else [.1 * step, -.1 * step]:
			var setback: float = nominal + nudge
			if setback < 1.20: continue
			var feet: Vector3 = g.to_global(Vector3(start_x, 0., side * setback))
			if field.field_env.is_inside_camp(feet) != (side < 0.): continue
			if not field.field_env.travel_clear(feet, feet, float(field.layout.actor_radius)): continue
			probe.transform = Transform3D(Basis.IDENTITY, feet + field.actor_collider.position)
			var structure_hit := false
			for hit in space.intersect_shape(probe, 16):
				if hit.collider is StaticBody3D and String(hit.collider.name) != "WolfTorso":
					structure_hit = true
					break
			if not structure_hit: return setback
	return -1.0

# The rescued forester's own trips use the same gates. While he stands in a
# passage, field_opening._keep_gate_travelers_apart() holds the player at
# previous_dry_position (0.71 m separation). Measured after the 3.0 m south
# gate move (seed 89, phase 6, East, held-diagonal): he paused at gate-local
# (-0.42, -0.30) for 0.8 s and held the player at (-0.53, -1.00) for 70 of the
# 132 ticks, so the approach stopped 2.61 m in, short of the 4.05 m crossing.
# That is the worker-yield rule, not a gate control. Let a transit already in
# the probed passage clear before the approach, and do not charge ticks spent
# yielding to him against the 132-tick unobstructed budget.
const WORKER_SEPARATION := 0.71
const WORKER_WAIT_LIMIT := 240
const WORKER_YIELD_LIMIT := 240

func worker_in_passage(g = null) -> bool:
	if not field.survivor or not is_instance_valid(field.survivor.actor) or not field.survivor.can_defend(): return false
	var worker: Vector3 = field.survivor.actor.global_position
	for gate in field.gates:
		if not gate.active or (g != null and gate != g): continue
		var at: Vector3 = gate.to_local(worker)
		var margin := WORKER_SEPARATION if g != null else 0.0
		if absf(at.x) <= gate.HALF_SPAN + margin and absf(at.z) <= gate.APPROACH_DEPTH: return true
	return false

func yielding_to_worker() -> bool:
	if not worker_in_passage(): return false
	var gap: Vector3 = (field.actor.global_position - field.survivor.actor.global_position).slide(Vector3.UP)
	return gap.length() <= WORKER_SEPARATION + .02

func travel(stage:int, g, side:float,sign_x:float, spec:Array, filmmable:bool)->void:
	steer(Vector2.ZERO)
	# Each independent approach starts with healthy feet and a neutral release.
	for i in 18: await physics_frame
	var worker_wait := 0
	while worker_wait < WORKER_WAIT_LIMIT and worker_in_passage(g):
		await physics_frame
		worker_wait += 1
	field.player_hp=field.MAX_HP
	var far:=Vector3(50,0,48)
	var visitors: Array[Vector4] = []
	if g.gate_id == "gate-west-civilian": visitors = field.counter.gate_visitors()
	var request := Vector3.INF
	for visitor in visitors:
		var feet := Vector3(visitor.x, visitor.y, visitor.z)
		if feet.distance_squared_to(g.global_position) < request.distance_squared_to(g.global_position):
			request = feet
	# Reset the empty leaves for each test. In the live civilian queue the
	# gate must preserve its occupied angle, not close through waiting NPCs
	# as the old empty-bystander fixture did.
	for i in 100:g.advance_automatic(1./60.,far,.31,Vector3.INF,visitors,request)
	var startx:float=spec[0]*sign_x
	var distance:float=spec[1]
	var slope:float=spec[2]*sign_x
	var nominal := distance
	var nominal_lateral := startx
	var target_lateral := nominal_lateral + slope * nominal
	distance = scout_start(g, side, startx, nominal)
	# At z=9.8 the inside south jamb has only 1.2 m to the return wall.
	# Start the capsule clear of that wall, preserving the original aim at
	# the gate plane and the nominal coordinates in the evidence.
	if distance < 0.0 and g.gate_id == "gate-west-civilian" and side < 0 and startx > 0:
		for step in range(1, ceili(nominal_lateral / .05)):
			startx = nominal_lateral - step * .05
			if startx <= 0: break
			distance = scout_start(g, side, startx, nominal)
			if distance >= 0: break
	if distance < 0.0:
		placement_failures.append("%s phase %d side %d %s sign %d: no clear fixture start" % [g.gate_id,stage,side,spec[3],sign_x])
		distance = nominal
		startx = nominal_lateral
	slope = (target_lateral - startx) / distance
	var offset:=Vector3(startx,0,side*distance)
	var start:Vector3=g.to_global(offset)
	var dir:Vector3=(g.global_basis*Vector3(slope,0,-side)).normalized()
	field.actor.global_position=start
	field.previous_dry_position=start
	field.actor.velocity=Vector3.ZERO
	field.actor.rotation.y=atan2(dir.x,dir.z)
	field.gait_motor.travel_speed=0
	field.camera.position=start+field.camera_follow_offset
	var right:Vector3=camera.global_basis.x
	var u:=Vector2(dir.dot(right),dir.dot(right.cross(Vector3.UP))).normalized()
	var progress:=0.
	var blocked:=0
	var max_hold:=0
	var max_still:=0
	var peak_step:=0.
	var reset_seen:=false
	var solid_crossings:=0
	var seam_step:=0.
	var stationary_obstacles:Dictionary={}
	var still:=0
	var crossed:=false
	var tick_index:=0
	var first:=Vector3.INF
	var inspect:=filmmable and not media.is_empty()
	if inspect:
		if OS.get_environment("HL_GATE_PINCH")=="1":field.set_zoom_ratio(2)
		shot_num=0
	var worker_yield:=0
	var i:=-1
	while i+1 < 132+worker_yield:
		i+=1
		steer(u)
		var last_pos:Vector3=field.actor.position
		await physics_frame
		tick_index=i
		var l:Vector3=g.to_local(field.actor.global_position)
		progress=distance-side*l.z
		if g.holding_for_occupancy:blocked+=1
		max_hold=maxi(max_hold,blocked)
		peak_step=maxf(peak_step,field.actor.position.distance_to(last_pos))
		reset_seen=reset_seen or field.reset_time>0.
		if not field.field_env.travel_clear(last_pos,field.actor.position,0.): solid_crossings+=1
		if field.actor.position.distance_squared_to(last_pos)<.00004 and worker_yield<WORKER_YIELD_LIMIT and yielding_to_worker():
			worker_yield+=1
		elif field.actor.position.distance_squared_to(last_pos)<.00004:
			still+=1
			if still>3:
				for c in field.actor.get_slide_collision_count():
					var collider=field.actor.get_slide_collision(c).get_collider()
					if collider:stationary_obstacles[String(collider.name)]=true
		else:still=0
		max_still=maxi(max_still,still)
		if not first.is_finite() and l.z*side<=0:
			first=l
			seam_step=field.actor.position.distance_to(last_pos)
		if inspect and i%5==0:await capture("cross")
		if l.z*side<=-1.65:
			crossed=true;break
	steer(Vector2.ZERO)
	samples.append({"stage":stage,"gate":g.gate_id,"from":int(side),"sign":int(sign_x),"style":spec[3],"setback":snappedf(distance,.01),"nominal_setback":nominal,"start_lateral":snappedf(startx,.01),"nominal_lateral":nominal_lateral,"aim_lateral":snappedf(target_lateral,.01),"crossed":crossed,"ticks":tick_index+1,"advance":snappedf(progress,.01),"still":max_still,"held":max_hold,"peak_step":snappedf(peak_step,.001),"seam_step":snappedf(seam_step,.001),"solid_crossings":solid_crossings,"worker_wait":worker_wait,"worker_yield":worker_yield,"reset_seen":reset_seen,"stationary_obstacles":stationary_obstacles.keys(),"lateral_at_plane":snappedf(first.x,.01) if first.is_finite() else null,"end":str(g.to_local(field.actor.position))})

func load_cargo() -> void:
	if OS.get_environment("HL_GATE_LOADED") != "1": return
	for kind in ["wood","stone","meat"]:
		for unit in 6: field.inventory.collect("gate-cargo-%s-%d" % [kind,unit],kind)
	field.carry.sync()

func start_level_eleven(seed_number: int) -> bool:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	field.flush_saves()
	await Profile.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	# Archive both early-stage slots in the verified disposable directory.
	# A surviving backup would still own this profile at the L10 handoff.
	var store := Store.new()
	var args := OS.get_cmdline_user_args()
	if not store.requested(args) or not store.configure(args): return false
	var profile := DirAccess.open(store.directory)
	if profile.file_exists(store.PRIMARY):
		if profile.file_exists("gate-legacy-phases.json"): return false
		if profile.rename(store.PRIMARY, "gate-legacy-phases.json") != OK: return false
	if profile.file_exists(store.BACKUP):
		if profile.file_exists("gate-legacy-phases.bak"): return false
		if profile.rename(store.BACKUP, "gate-legacy-phases.bak") != OK: return false
	if not WorkshopProfile.install_earned_start(args, 10): return false
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	camera=field.camera
	for wolf in field.enemies.duplicate(): field.encounters._remove(wolf)
	field.encounters.rng.seed = seed_number
	field.encounters.serial = 0
	field.encounters.wave = 0
	field.encounters.launch(false)
	# The geometry/direct movement probe starts at the next level, not
	# at a reward/mission exit. Like qa_w1_camp_followup, do not ask the save
	# validator to persist a deliberately non-earned level in this probe.
	# The early phases still use the real save path.
	field.persist_requested = false
	field.inventory.settlement.level = 11
	field._sync_camp_plan(false)
	field._refresh_field()
	load_cargo()
	return field.gates[1].active and field.field_env.camp_layout_level == 11

func run()->void:
	var encounter_seed := 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			encounter_seed = arg.trim_prefix("--seed=").to_int()
	seed(encounter_seed)
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field);camera=field.camera
	# The opening scene starts a randomly seeded pack in _ready. Recreate
	# it before the first tick so the entire route can replay a given seed.
	var encounters = field.encounters
	for wolf in field.enemies.duplicate():
		encounters._remove(wolf)
	encounters.rng.seed = encounter_seed
	encounters.serial = 0
	encounters.wave = 0
	encounters.launch(false)
	origin=root.get_visible_rect().size*Vector2(.30,.72)
	for i in 4:await physics_frame
	load_cargo()
	var stg:=OS.get_environment("HL_GATE_STAGE").to_int()
	var only:=not media.is_empty() or OS.get_environment("HL_GATE_SINGLE")=="1"
	for stage in [1,2,3,4,5,6]:
		if stg != 0 and stage > stg: break
		if stage==1:pay("center_hearth");field._apply_hearth(true,false)
		if stage==2:pay("expansion_1")
		if stage==3:
			for id in ["storage_wood","storage_stone","storage_meat","expansion_2"]:pay(id)
		if stage==4 and not await start_level_eleven(encounter_seed):
			placement_failures.append("Level 11 opener needs a real campaign boot and commissioned East gate")
			break
		# Preserve three independent East matrices, now at the level with
		# a real East gate. The alternate profiles progressively burden the
		# character's actual carry and gait rather than using a dormant door.
		if stage in [5,6]:
			for kind in ["wood","stone","meat"]:
				for piece in (2 if stage == 5 else 4):
					if not field.inventory.collect("east-gate-load-%d-%s-%d" % [stage,kind,piece], kind):
						placement_failures.append("cargo profile %d could not load %s" % [stage,kind])
			field.carry.sync()
		for i in 5:await physics_frame
		if (stage >= 4) != bool(field.gates[1].active):
			placement_failures.append("east gate activation at phase %d" % stage)
		if stg!=0 and stage!=stg:continue
		var phase_before := samples.size()
		var media_gate:int = 2 if stg in [1,2,3] else 1
		for g in field.gates:
			if not g.active:continue
			if stage >= 4 and g != field.gates[1]:continue
			if only and g!=field.gates[media_gate]:continue
			for side:float in [-1.,1.]:
				if only and side!=1.:continue
				for sign_x:float in [-1.,1.]:
					if only and sign_x!=1.:continue
					for entry:Array in [[1.06,2.50,.0,"grazing-post"],[1.64,2.48,-.22,"grazing-diagonal"],[.0,2.5,.0,"straight"],[.78,2.6,.02,"near-hinge"],[2.40,2.60,-.64,"corner"],[-1.36,2.4,.85,"held-diagonal"],[-.42,2.45,.56,"outer-tip"]]:
						if only and entry[3]!="grazing-diagonal":continue
						await travel(stage,g,side,sign_x,entry,only)
		print("GATE_PHASE seed=",encounter_seed," phase=",stage," completed=",samples.size() - phase_before,
			" cargo=",JSON.stringify(field.inventory.carried))
	var blocked:=samples.filter(func(pass_sample):return not pass_sample.crossed or pass_sample.reset_seen or pass_sample.solid_crossings>0 or pass_sample.seam_step>.24 or pass_sample.lateral_at_plane==null or absf(pass_sample.lateral_at_plane)>1.05)
	print("PERIMETER_ROUTE ",JSON.stringify(samples))
	print("GATE_CONTROLS cases=",samples.size()," failed=",blocked.size()," cargo=",JSON.stringify(field.inventory.carried))
	if is_instance_valid(field):
		field.set_physics_process(false);field.carry.set_physics_process(false)
		await Profile.drain_field_audio(self,field)
		field.queue_free()
	for i in 4:await process_frame
	var count_ok := not samples.is_empty() if only or stg != 0 else samples.size() == 252
	if not placement_failures.is_empty(): push_error(str(placement_failures))
	quit(0 if blocked.is_empty() and count_ok and placement_failures.is_empty() else 1)
