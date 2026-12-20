extends SceneTree
## Exercise the live wall and leaf physics in every authored expansion size.
const Session := preload("res://tests/lifecycle_test_profile.gd")
var failures: Array[String] = []
var rows := []

func check(ok: bool, label: String) -> void:
	if not ok: failures.append(label)

func _initialize() -> void:
	var profile := preload("res://opening_save.gd").new()
	if profile.configure(OS.get_cmdline_user_args()):
		Session.prepare_headless_fields(self)
		run.call_deferred()
	elif not Session.isolated(self, "res://qa_world_perimeter.gd"):
		run.call_deferred()

func pay_fixture(game: Node, id: String) -> void:
	for kind: String in game.inventory.remaining(id):
		for n in int(game.inventory.remaining(id)[kind]):
			game.inventory.collect("perimeter-%s-%s-%s" % [id,kind,n],kind)
			check(game.inventory.payment(id,kind,false),"fixture transaction "+id)
	game._finish_purchase(id)

func save_frame(folder: String, label: String) -> void:
	RenderingServer.force_draw()
	root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.94)

func stand(game,feet:Vector3,ticks:int) -> void:
	game.actor.global_position=feet
	game.previous_dry_position=feet
	game.actor.velocity=Vector3.ZERO
	for i in ticks:
		await physics_frame
		game.step_technical_gates(1.0 / 60.0)

func detail_views(game, folder: String) -> void:
	game.set_zoom_ratio(2.)
	for i in 3: await physics_frame
	save_frame(folder,"stage-1-gameplay-2x")
	game.set_zoom_ratio(1.)
	# These reverse-side construction views inspect the actual earned gate.
	# Gameplay captures keep using the original camera.
	var original_feet: Vector3 = game.actor.position
	game.actor.position = Vector3(-4.,0,8.)
	for i in 12: await physics_frame
	game.opening_hud.hide()
	var eye := Camera3D.new()
	game.add_child(eye)
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 2.35
	eye.current = true
	var gate: Vector3 = game.gates[0].global_position
	for view in [{"name":"gate-front","z":1.84},{"name":"gate-rear","z":-1.84}]:
		eye.global_position = gate+Vector3(.19,1.49,view.z)
		eye.look_at(gate+Vector3(0,.79,0))
		await process_frame
		save_frame(folder,view.name)
	for view in [{"name":"wall-front","z":1.84},{"name":"wall-rear","z":-1.84}]:
		var at := gate+Vector3(3.25,0,0)
		eye.global_position = at+Vector3(.28,1.2,view.z)
		eye.look_at(at+Vector3(0,.64,0))
		await process_frame
		save_frame(folder,view.name)
	eye.global_position = gate+Vector3(.33,1.64,2.05)
	eye.look_at(gate+Vector3(0,.79,0))
	var outside := gate+Vector3(0,0,1.95)
	await stand(game,outside,15)
	await process_frame
	save_frame(folder,"gate-unlatching")
	await stand(game,outside,60)
	await process_frame
	save_frame(folder,"gate-open")
	await stand(game,original_feet,100)
	game.opening_hud.show()
	game.camera.current = true
	eye.queue_free()

func run() -> void:
	var game = preload("res://field_opening.tscn").instantiate()
	root.add_child(game)
	for i in 8: await physics_frame
	var env = game.field_env
	check(not env.is_inside_camp(Vector3.ZERO),"unpaid center must be outdoors")
	check(game.gates.all(func(g): return not g.active),"unpaid gate must be inactive")
	for wolf in game.enemies.duplicate(): game.encounters._remove(wolf)
	game.encounters.remaining = 120.0
	pay_fixture(game,"center_hearth")
	game._apply_hearth(true,false)
	game.set_physics_process(false)
	game.carry.set_physics_process(false)
	game.persist_requested = false
	var tree: Node3D = game.resource_tree
	var rooted: Vector3 = tree.global_position
	check(tree.strike(tree.TREE_ID, tree.last_sequence + 1, rooted, Vector3.FORWARD, Vector3.ZERO, rooted, true), "center contact accepted without horizontal recoil")
	tree.advance(1.0 / 60.0, rooted, float(game.layout.actor_radius))
	check(tree._pivot.basis.is_equal_approx(Basis.IDENTITY), "zero travel retains a valid neutral recoil pose")
	for level in [1, 2, 3, 11, 1]:
		game.inventory.settlement.level = level
		var plot: String = env.Catalog.PLOT_RECEIPTS.get(level, "")
		if not plot.is_empty():
			game.inventory.paid[plot] = game.inventory.costs[plot].duplicate()
			game.inventory.build_order.append(plot)
		env.set_perimeter(mini(level, 3), false)
		game._rebuild_campaign_pads()
		for i in 3: await physics_frame
		var box: Rect2 = env.Catalog.bounds(env.camp_fence)
		check(env.camp_layout_level == level and env.camp_fence == env.Catalog.polygon(env.Catalog.plan(level).fence), "authored fence at L%d" % level)
		check(env.is_inside_camp(Vector3.ZERO), "center")
		check(not env.is_inside_camp(Vector3(box.end.x + .01, 0, 0)), "outside east bound")
		check(env.is_inside_camp(Vector3(box.end.x - .01, 0, box.position.y + .01)), "square northeast corner")
		check(not env.is_inside_camp(Vector3(box.end.x - .01, 0, box.end.y - .01)), "outside recessed south gate")
		var record := {"stage":env.perimeter_stage,"level":level,"rect":game.layout.camp_rect_xz.duplicate(),"panel_modules":env.palisade_transforms.size(),"gates":[]}
		for wall in game.layout.walls_xz:
			var at := Vector3(wall[0],.5,wall[1])
			var query := PhysicsPointQueryParameters3D.new()
			query.position = at
			query.collision_mask = 1
			check(not game.get_world_3d().direct_space_state.intersect_point(query).is_empty(),"wall collider %s" % at)
		for gate in game.gates:
			check(gate.active == (gate.gate_id != "gate-east" or level >= 11), "%s availability at L%d" % [gate.name, level])
			if not gate.active: continue
			var normal: Vector3 = gate.global_basis.z
			var start: Vector3 = gate.position+Vector3.UP*.55+normal*1.8
			var end: Vector3 = gate.position+Vector3.UP*.55-normal*1.8
			var query := PhysicsRayQueryParameters3D.create(start,end,1)
			# Probe the gate and fence. A mobile wolf may occupy the exterior
			# approach while the leaves are open.
			var actors: Array[RID] = [game.actor.get_rid()]
			for wolf in game.enemies:
				for body in wolf.find_children("*", "CollisionObject3D", true, false):
					actors.append(body.get_rid())
			query.exclude = actors
			# Offset from the narrow gap between both opposing leaf tips.
			var offset: Vector3 = gate.global_basis.x*.20
			query.from += offset
			query.to += offset
			await stand(game,Vector3(2,0,-2),105)
			check(is_zero_approx(gate.angle) and not game.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),gate.name+" closed")
			await stand(game,start-Vector3.UP*.55,65)
			check(gate.target_open and gate.angle>1.56,gate.name+" opens automatically")
			var blockage: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
			check(blockage.is_empty(),"%s L%d open (%s)" % [gate.name,level,blockage.collider.get_path() if not blockage.is_empty() else "clear"])
			query.from=end+offset
			query.to=start+offset
			check(game.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),gate.name+" inbound open")
			record.gates.append({"id":gate.gate_id,"center":str(gate.position)})
			await stand(game,Vector3(2,0,-2),105)
		rows.append(record)
		if OS.get_environment("CAMP_STAGE_STILLS") != "" and rows.size() <= 3:
			await stand(game, Vector3(1.7, 0., box.end.y + 1.45), 65)
			var folder := OS.get_environment("CAMP_STAGE_STILLS")
			save_frame(folder,"stage-%d"%level)
			if level == 1: await detail_views(game,folder)
	print(JSON.stringify({"perimeter":rows,"failures":failures}))
	await preload("res://tests/lifecycle_test_profile.gd").drain_field_audio(self, game)
	game.queue_free()
	for tick in 5: await process_frame
	quit(1 if not failures.is_empty() else 0)
