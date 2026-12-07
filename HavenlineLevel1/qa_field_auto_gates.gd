extends SceneTree
## Use a sentinel-marked --l1-disposable-profile. Each crossing uses the normal
## movement motor and the field gate tick; it sends no interact key or touch.
const DT := 1./60.
var game
var failures: Array[String] = []
var assertions := 0
var crossings: Array = []

func _initialize() -> void: run.call_deferred()

func check(condition:bool,message:String) -> void:
	assertions += 1
	if not condition: failures.append(message)

func pay(id:String) -> void:
	for kind:String in game.inventory.remaining(id):
		for n in int(game.inventory.remaining(id)[kind]):
			game.inventory.collect("gate-%s-%s-%d"%[id,kind,n],kind)
			check(game.inventory.payment(id,kind,false),"fixture price "+id)
	game._finish_purchase(id)

func move_to(at:Vector3) -> void:
	game.actor.global_position=at
	game.previous_dry_position=at
	game.actor.velocity=Vector3.ZERO

func clear_gate() -> void:
	move_to(Vector3(2,0,-2))
	for j in 108: game.step_technical_gates(DT)
	await physics_frame

func on_snow(feet: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.1, feet + Vector3.DOWN * 0.1)
	var exclude: Array[RID] = [game.actor.get_rid()]
	var snow: StaticBody3D = game.get_node("SnowGround_NoPaintedPaths")
	var space: PhysicsDirectSpaceState3D = game.actor.get_world_3d().direct_space_state
	# A payment pad or a gate foot may sit above the shared ground mesh.
	while true:
		ray.exclude = exclude
		var hit := space.intersect_ray(ray)
		if hit.is_empty(): return false
		if hit.collider == snow: return absf(hit.position.y - feet.y) < 0.001
		exclude.append(hit.rid)
	return false

func cross(gate,stage:int,side:float,at_speed:bool) -> void:
	await clear_gate()
	var title: String="%s stage %d from %s"%[gate.gate_id,stage,("outside" if side>0 else "inside")]
	title += " at full run" if at_speed else " from rest"
	check(is_zero_approx(gate.angle),title+" starts latched")
	var normal:Vector3=gate.global_basis.z
	var distance := 3.10 if at_speed else 2.36
	var start:Vector3=gate.global_position+normal*side*distance
	var heading := -side*normal
	var right:Vector3=game.camera.global_basis.x
	var input:=Vector2(heading.dot(right),heading.dot(right.cross(Vector3.UP))).normalized()
	move_to(start)
	game.actor.rotation.y=atan2(heading.x,heading.z)
	if at_speed:
		game.actor.velocity=heading*game.gait_motor.top_speed
	var ticks:=0
	var touched_leaf:=false
	var stayed_on_snow := true
	while ticks<240:
		await physics_frame
		var previous:Vector3=game.actor.global_position
		game.previous_dry_position=previous
		game.move_actor(input,DT)
		game.step_technical_gates(DT)
		# The gate centreline can lie exactly on the snow triangles' shared edge.
		# Sample beneath both sides of the actual capsule footprint.
		var sole: Vector3 = game.actor.global_basis.x * float(game.layout.actor_radius) * 0.5
		stayed_on_snow = stayed_on_snow and on_snow(game.actor.global_position + sole) and on_snow(game.actor.global_position - sole)
		for i in game.actor.get_slide_collision_count():
			var obstacle = game.actor.get_slide_collision(i).get_collider()
			if obstacle is AnimatableBody3D and gate._leaf_bodies.has(obstacle):
				touched_leaf=true
		ticks+=1
		if gate.to_local(game.actor.global_position).z*side < -1.85: break
	check(ticks<240,title+" passes straight through")
	check(stayed_on_snow,title+" keeps the floating motor feet at the physical snow surface")
	check(gate._pivots.all(func(hinge):return on_snow(hinge.global_position)),title+" seats both working hinges on the physical snow surface")
	check(not touched_leaf,title+" maintains capsule clearance")
	check(not game.gate_button.visible,title+" has no gate button")
	check(is_equal_approx(gate.angle,PI*.5),title+" is fully open")
	check(is_equal_approx(gate.swing_direction,side),title+" opens away")
	crossings.append({"gate":gate.gate_id,"stage":stage,"from":"outside" if side>0 else "inside","approach":"full run" if at_speed else "from rest","open_degrees":rad_to_deg(gate.angle),"safety_hold":gate.holding_for_occupancy,"physics_ticks":ticks,"leaf_contact":touched_leaf})

func safety(gate) -> void:
	await clear_gate()
	var none:Array[Vector4]=[]
	var far:=Vector3(60,0,60)
	var near:Vector3=gate.to_global(Vector3(0,0,-1.3))
	var throat:Vector3=gate.global_position
	for i in 55: gate.advance_automatic(DT,far,.31,near,none)
	check(gate.angle>1.56,"survivor independently opens gate")
	for i in 85: gate.advance_automatic(DT,throat,.31,far,none)
	check(gate.angle>1.56,"standing player keeps both leaves open")
	for i in 18: gate.advance_automatic(DT,far,.31,far,none)
	check(gate.target_open and gate.angle>1.56,"brief clearance does not trigger closing")
	var side:Vector3=gate.to_global(Vector3(.76,0,.50))
	var blockers:Array[Vector4]=[Vector4(side.x,0,side.z,.42)]
	var held:=false
	for i in 100:
		gate.advance_automatic(DT,far,.31,far,blockers)
		held = held or gate.holding_for_occupancy
	check(held and gate.angle>0.,"closing stops before a living bystander")
	for i in 110: gate.advance_automatic(DT,far,.31,far,none)
	check(is_zero_approx(gate.angle),"gate relatches after clearance")
	for i in 65: gate.advance_automatic(DT,far,.31,far,blockers)
	check(not gate.target_open and is_zero_approx(gate.angle),"hostiles never unlatch a closed camp")
	for i in 62: gate.advance_automatic(DT,near,.31,far,none)
	for i in 60: gate.advance_automatic(DT,far,.31,far,none)
	var closing_angle:float=gate.angle
	for i in 62: gate.advance_automatic(DT,gate.to_global(Vector3(0,0,1.9)),.31,far,none)
	check(closing_angle>0. and closing_angle<PI*.5 and gate.angle>1.56,"returning player reopens closing leaves")
	for i in 110: gate.advance_automatic(DT,far,.31,far,none)
	for i in 60: gate.advance_automatic(DT,gate.global_position,.31,far,none)
	check(gate.angle>1.56,"saved player at center seam is released")

func check_field_gate_art(earned: bool) -> void:
	for gate in game.gates:
		check(gate._leaf_bodies.size() == 2, gate.gate_id + " has two moving leaves")
		var available: bool = earned and game.field_env.Catalog.gate_position(game.field_env.camp_plan(), gate.gate_id).is_finite() and (gate.gate_id != "gate-east" or game.field_env.camp_layout_level >= 11)
		check(gate.active == available, gate.gate_id + " follows the authored opening")
		for leaf: AnimatableBody3D in gate._leaf_bodies:
			var panels := 0
			for child in leaf.get_children():
				if not child is MeshInstance3D or not child.mesh: continue
				if child.mesh.resource_path == "res://assets/field_camp/opening_gate_leaf.obj":
					check(not child.visible, gate.gate_id + " technical panel stays hidden behind field art")
				if child.mesh.resource_path == "res://assets/field_camp/snowbound_gate_leaf.obj":
					panels += 1
					check(child.is_visible_in_tree() == available, gate.gate_id + " authored panel follows earned visibility")
			check(panels == 1 and (leaf.collision_layer != 0) == available, gate.gate_id + " panel and collision share a moving leaf")

func run() -> void:
	var guard:=preload("res://opening_save.gd").new()
	if not guard.configure(OS.get_cmdline_user_args()):
		printerr("A marked disposable profile is required.")
		quit(2);return
	game=load("res://field_opening.tscn").instantiate()
	root.add_child(game)
	for i in 8: await physics_frame
	game.set_physics_process(false)
	# The gate-only loop suspends combat and AI. A randomly frozen wolf in
	# the aperture would deflect a runner into the fence for the entire test.
	# The occupied sweep is exercised independently below.
	for wolf in game.enemies.duplicate():
		game.encounters._remove(wolf)
	await physics_frame
	check(not game.gates[0].active and not game.gates[1].active,"unpaid gates stay inactive")
	check([game.gates[0].gate_id, game.gates[1].gate_id] == ["gate-south", "gate-east"], "both field gate routes remain distinct")
	check_field_gate_art(false)
	pay("center_hearth")
	game._apply_hearth(true,false)
	check_field_gate_art(true)
	for stage in [1,2,3]:
		if stage==2: pay("expansion_1")
		if stage==3:
			for id in ["storage_wood","storage_stone","storage_meat","expansion_2"]: pay(id)
		check(game.field_env.perimeter_stage==stage,"earned perimeter "+str(stage))
		for gate in game.gates:
			if not gate.active: continue
			for side:float in [-1.,1.]:
				await cross(gate,stage,side,false)
				await cross(gate,stage,side,true)
	# The east gate first becomes a real opening on the L11 fence.
	game.inventory.settlement.level = 11
	game._sync_camp_plan(false)
	check_field_gate_art(true)
	for side:float in [-1.,1.]:
		await cross(game.gates[1],11,side,false)
		await cross(game.gates[1],11,side,true)
	await safety(game.gates[0])
	print("AUTO_GATES ",JSON.stringify({"assertions":assertions,"crossings":crossings,"failures":failures,"pass":failures.is_empty()}))
	await preload("res://tests/lifecycle_test_profile.gd").drain_field_audio(self,game)
	game.queue_free()
	for i in 3: await process_frame
	quit(0 if failures.is_empty() else 1)
