extends SceneTree
const QA = preload("res://tests/lifecycle_test_profile.gd")
const SHELL := Rect2(-4.89,1.055,2.78,2.54)
const MID := Vector3(-3.5,0,2.325)
const WEST := Vector3(-5.5,0,2.325)
const EAST := Vector3(-1.37,0,2.325)
var field
var checks := {}
var events := []

func _initialize() -> void: call_deferred("run")

func intersects_disk(at:Vector3, radius:float) -> bool:
	var foot := Vector2(at.x,at.z)
	var closest := foot.clamp(SHELL.position,SHELL.end)
	return foot.distance_squared_to(closest)<=radius*radius+0.0000001

func current_blockers() -> Array[String]:
	var out: Array[String] = []
	if intersects_disk(field.actor.global_position,float(field.layout.actor_radius)+.07):out.append("player")
	if field.survivor.can_defend() and intersects_disk(field.survivor.actor.global_position,field.survivor.FOOT_RADIUS+.07):
		out.append("survivor")
	for enemy in field.enemies:
		if not is_instance_valid(enemy) or not enemy.active or enemy.hp<=0 or not enemy.is_visible_in_tree():continue
		if intersects_disk(enemy.global_position,.39*enemy.size_factor()+.07):
			out.append("active_enemy")
	return out

# This stage never calls debit or marks ownership; it binds the intended
# admission timing. Caller must invoke this afresh at the atomic handoff.
func observe(stage:String) -> Dictionary:
	var seen := current_blockers()
	var result := {"stage":stage,"blockers":seen,"eligible":stage=="before_commit" and seen.is_empty()}
	events.append(result)
	return result

func walk_touch(goal:Vector3) -> bool:
	const ORIGIN := Vector2(350.,440.)
	var start := InputEventScreenTouch.new()
	start.index=4
	start.position=ORIGIN
	start.pressed=true
	field._input(start)
	var reached := false
	for n in 350:
		var dx: Vector3 = goal-field.actor.global_position
		dx.y=0
		if dx.length()<.16:
			reached=true
			break
		var right: Vector3 = field.camera.global_basis.x
		var toward := right.cross(Vector3.UP)
		var drag := InputEventScreenDrag.new()
		drag.index=4
		drag.position=ORIGIN+Vector2(dx.dot(right),dx.dot(toward)).normalized()*72.
		field._input(drag)
		await physics_frame
	var end := InputEventScreenTouch.new()
	end.index=4
	end.position=ORIGIN
	end.pressed=false
	field._input(end)
	for i in 12:await physics_frame
	return reached

func native_timing() -> void:
	var route := []
	for goal in [Vector3(4.7,0,1.82),Vector3(4.7,0,2.8),Vector3(2.4,0,2.8),Vector3(-1.45,0,2.8)]:
		var reached := await walk_touch(goal)
		route.append({"target":str(goal),"actual":str(field.actor.global_position),"reached":reached})
		if not reached:break
	checks["native touch reaches clear east-side approach"] = route.size()==4 and route.back().reached and observe("preview").blockers.is_empty()
	if checks["native touch reaches clear east-side approach"]:
		checks["pending preview still permits actual input movement into shell site"] = not observe("pending").eligible and await walk_touch(Vector3(-3.45,0,2.82))
		checks["a fresh commit-time guard sees player after native input"] = "player" in observe("before_commit").blockers
		checks["after native backward movement the guard releases"] = await walk_touch(Vector3(-1.45,0,2.8)) and observe("before_commit").eligible
	print("T11_SHELTER_NATIVE_TOUCH ",JSON.stringify({"checks":checks,"events":events,"initial_walk":route,"input_result":str(field.actor.global_position),"persistence_blocked":field.persist_blocked}))

func run() -> void:
	var g = QA.Profile.new()
	if not g.configure(OS.get_cmdline_user_args()) or change_scene_to_file("res://field_opening.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	field=current_scene
	if "--native-walk" in OS.get_cmdline_user_args():
		await native_timing()
		await QA.drain_field_audio(self,field)
		field.queue_free()
		for i in 8:await process_frame
		quit(1 if checks.values().has(false) else 0)
		return
	field.set_physics_process(false)
	var disk_path: String = g._dir.path_join(field.FieldSave.PRIMARY)
	var before := FileAccess.get_file_as_bytes(disk_path)
	var journal := JSON.stringify(field.inventory.settlement)
	var ledger := JSON.stringify(field.inventory.snapshot())
	var original_graph = field.camp_layout
	var active_network = field.settlement_loop.conveyors.network
	var original_aisles = active_network.aisles
	var player: Node3D = field.actor
	var worker: Node3D = field.survivor.actor
	var p0 := player.global_transform
	var w0 := worker.global_transform
	var live_enemies: Array = field.enemies.filter(func(node):return is_instance_valid(node) and node.active and node.hp>0 and node.is_visible_in_tree())
	var enemy_marks := {}
	for e in live_enemies:
		enemy_marks[e] = e.global_transform
		# Move actual enemies away from the focus patch for these position probes.
		e.global_position=Vector3(14.,0.,7.)
	checks["authentic expanded paid camp, live rescued survivor and active wolf"] = not field.persist_blocked and field.inventory.complete("expansion_2") and field.survivor.can_defend() and live_enemies.size()>0
	player.global_position=WEST
	worker.global_position=EAST
	checks["empty preview has no admission and leaves routes alone"] = not observe("preview").eligible and observe("preview").blockers.is_empty() and field.camp_layout==original_graph and active_network.aisles==original_aisles
	checks["clear site can enter payment consideration at commit time"] = observe("before_commit").eligible
	player.global_position=MID
	checks["player crossing during pending blocks final handoff"] = not observe("pending").eligible and observe("before_commit").blockers==["player"] and not observe("before_commit").eligible
	player.global_position=Vector3(SHELL.position.x-.37,0,SHELL.get_center().y)
	checks["player's edge overlap blocks even with feet outside"] = not SHELL.has_point(Vector2(player.position.x,player.position.z)) and observe("before_commit").blockers==["player"]
	player.global_position=Vector3(SHELL.position.x-.42,0,SHELL.get_center().y)
	checks["player who clears full radius need not step farther"] = observe("before_commit").eligible
	player.global_position=Vector3(SHELL.position.x-.35,0,SHELL.position.y-.35)
	checks["diagonal outside circular clearance is not falsely blocked"] = observe("before_commit").eligible
	worker.global_position=MID+Vector3(.60,0,.20)
	checks["live survivor standing at the site blocks"] = observe("before_commit").blockers==["survivor"]
	player.global_position=MID-Vector3(.6,0,.2)
	checks["both occupants are counted without ordering loss"] = observe("before_commit").blockers==["player","survivor"]
	worker.global_position=EAST
	player.global_position=WEST
	if live_enemies.size()>0:
		var foe = live_enemies.front()
		foe.global_position = Vector3(SHELL.end.x+.30,0.,SHELL.get_center().y)
		checks["active wolf overlaps shell while its center is outside"] = observe("before_commit").blockers==["active_enemy"]
		foe.global_position = Vector3(14.,0.,7.)
	var end := observe("before_commit")
	checks["after everyone clears, only the fresh check becomes eligible"] = end.eligible and end.blockers.is_empty()
	player.global_transform=p0
	worker.global_transform=w0
	for e in live_enemies:e.global_transform=enemy_marks[e]
	checks["all tested transforms and undoable routing state retained"] = player.global_transform.is_equal_approx(p0) and worker.global_transform.is_equal_approx(w0) and live_enemies.all(func(e):return e.global_transform.is_equal_approx(enemy_marks[e])) and field.camp_layout==original_graph and active_network.aisles==original_aisles
	checks["no debit, receipt or write occurred at any stage"] = JSON.stringify(field.inventory.settlement)==journal and JSON.stringify(field.inventory.snapshot())==ledger and FileAccess.get_file_as_bytes(disk_path)==before
	print("T11_SHELTER_ADMISSION ",JSON.stringify({"checks":checks,"events":events,"enemy_count":live_enemies.size(),"footprint":str(SHELL),"actor_radius":field.layout.actor_radius}))
	await QA.drain_field_audio(self,field)
	field.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
