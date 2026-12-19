extends "res://tests/qa_camp_overview.gd"

const Records = preload("res://campaign/records.gd")
const Orders = preload("res://levels/world_orders.gd")

func run() -> void:
	if not shots and Session.isolated(self,"res://tests/qa_campaign_pages.gd"): return
	if shots and not Session.Profile.new().configure(OS.get_cmdline_user_args()):
		quit(2)
		return
	await boot_camp()
	var inventory = world.inventory
	var clock := Clock.new()
	clock.phase = "attack"
	clock.entrance = "gate-east"
	clock.raids_started = 1
	clock.damage(clock.entrance,9)
	Records.begin(inventory,clock)
	Records.add(inventory,"damage",clock.entrance,9)
	Records.add(inventory,"defeated","wolf",3)
	Records.finish(inventory,clock,"Held")
	# Projection fixtures for layout only. The ledger suite earns every receipt
	# in order and runs a full v18 cold restore.
	var state := Orders.initial(11)
	inventory.world_state[Orders.KEY] = state
	check(world.settlement_loop.recruits.is_empty(),"no extra L10 crew")
	for level in [12,14,19,22,30,38,50]:
		await show_level(level,state)
		check(world.settlement_loop.recruits.size() == Orders.recruits(state),"receipt crew L%d" % level)
		check(world.processors.mills.sites.size()==(1 if level<19 else 2),"paid mills")
		if level == 14: await delivery()
	var mills = world.processors.mills
	for id in mills.footprints:
		var center: Vector2 = mills.footprints[id].get_center()
		check(world.processors.reserves(Vector3(center.x,0,center.y)),"occupied mill")
	check(not inventory.works_finished(),"L50 entry does not imply completion")
	state.finished = true
	var before: Dictionary = inventory.snapshot().duplicate(true)
	for spec in SCREENS:
		if shots and spec[0]!=948: continue
		for mode in ["Light","Dark"]:
			await display_for(spec,mode)
			await pages(mode)
	check(before==inventory.snapshot(),"viewing never spends or grants")
	print("CAMPAIGN_PAGES checks=",passed," failed=",failed)
	await Session.drain_field_audio(self,world)
	world.queue_free()
	await process_frame
	quit(int(failed>0))

func boot_camp() -> void:
	root.gui_embed_subwindows = true
	root.size = Vector2i(948,1048)
	if shots: RenderingServer.render_loop_enabled = false
	world = Scene.instantiate()
	root.add_child(world)
	if not shots: Session._prime_headless_models(world.get_instance_id())
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	world.persist_requested = false
	hud = world.opening_hud
	dock = hud.camp_dock
	hud.display_metrics = Display.new()
	hud.display_metrics.mobile = true
	if shots:
		while is_instance_valid(world.boot_warmup.cover):
			RenderingServer.force_draw(false)
			await process_frame
	var inventory = world.inventory
	check(inventory.restore(JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/w1_l10_start_v18.json"))),"restore camp")
	check(world.encounters.raids.clock.restore(inventory.world_state.pack.raid),"restore raid")
	world._apply_hearth(inventory.complete(world.HEARTH_OFFER),false)
	world.depot.refresh(world.camp_active)
	world.counter.set_active(true,int(inventory.settlement.served))
	world.processors.refresh_ownership(false)
	await display_for(SCREENS[0],"Light")

func show_level(level: int,state: Dictionary) -> void:
	var inventory = world.inventory
	inventory.settlement.level = level
	state.done = Orders._offsets[level+1]
	# A cold restore installs the paid floor and reconnects public aisles
	# before anyone walks. Conveyor rebuilds defer by a physics frame.
	world._sync_camp_plan(false)
	world._refresh_field()
	world.settlement_loop.conveyors.refresh_paths()
	await physics_frame
	await process_frame
	world.settlement_loop.conveyors.refresh_paths()
	world.settlement_loop.sync_second_survivor()
	world.settlement_loop.sync()

func display_for(spec: Array, mode: String) -> void:
	root.size = Vector2i(spec[0],spec[1])
	var metrics = hud.display_metrics
	metrics.font_scale = 1.3 if spec[0]==1968 else 1.0
	metrics.safe = Rect2(Vector2.ZERO,Vector2(root.size))
	metrics.density = float(spec[2])/160.0
	metrics.physical_density = metrics.density
	metrics.foldable = spec[2] in [422,368]
	await process_frame
	hud._refresh_display()
	hud.apply_aurora(mode)
	hud.reflow()
	await process_frame

func delivery() -> void:
	var worker = world.settlement_loop.recruits.front()
	var journal: Dictionary = world.inventory.settlement
	var previous := int(journal.product_store.planks)
	journal.processed_wood += 1
	var start: Vector3 = worker.actor.global_position
	var shell: Rect2 = world.depot.house.TierTwo.FOOTPRINT
	shell.position += Vector2(world.depot.SITE.x,world.depot.SITE.z)
	check(world.depot.t2_balance_mounts,"physical Tier 2 shell")
	var nearest := INF
	# Capture from two fixed positions on the paid route. Reposition only
	# the test observer between shots. Never steer the worker.
	if shots:
		world.actor.global_position = worker._supply_apron("wood") + Vector3(0,0,1.25)
		world.camera.global_position = world.actor.global_position + world.camera_follow_offset
	var furthest := 0.0
	for i in 900:
		if shots and i==405:
			world.actor.global_position = worker._shelf_apron() + Vector3(-1.0,0,1.3)
			world.camera.global_position = world.actor.global_position + world.camera_follow_offset
		worker.work(1.0/60.0)
		var feet := Vector2(worker.actor.global_position.x,worker.actor.global_position.z)
		nearest = minf(nearest,feet.distance_to(feet.clamp(shell.position,shell.end)))
		furthest = maxf(furthest,start.distance_to(worker.actor.global_position))
		if shots and i in [0,45,90,135,180,225,270,315,360,405,450,495,540,585,630,675,720,765,810,855]:
			print("shift frame ",i," ",worker.phase," ",worker.actor.global_position)
			await snap("Shift-%03d-Camp" % i)
		if worker._has_cargo() and i%15==0:
			for side in ["L","R"]:
				var palm: Vector3 = worker.actor.skeleton.get_bone_global_pose(worker.actor.bones["Palm."+side]).origin
				var local: Vector3 = worker.actor.rig_point_to_actor(palm)
				check(absf(local.y-worker.parcel.position.y)<0.05 and absf(local.z-worker.parcel.position.z)<0.05,"palm at cargo")
		if worker.completed > 0: break
	print("shift distance ",furthest," phase ",worker.phase," from ",start," to ",worker.actor.global_position," target ",worker._shelf_apron())
	check(furthest>0.1 and worker.completed==1 and journal.product_store.planks==previous+1,"walk, collect and unload")
	check(not worker.try_delivery(),"no repeat drop")
	var flights: Array = world.settlement_loop.exchange.flights
	check(not flights.is_empty() and flights.back().from.distance_to(worker.actor.global_position)<1.1,"stream starts at carrier")
	check(not flights.is_empty() and flights.back().dock.is_equal_approx(world.depot.APRON),"stream lands outside closed doors")
	check(worker.actor.global_position.distance_to(worker._shelf_apron()) <= 1.18,"delivered at front apron")
	var hauler = world.settlement_loop.second_survivor
	if hauler: check(worker.actor.global_position.distance_to(hauler.actor.global_position)>worker.FOOT_RADIUS*2,"clear handoff")
	if shots:
		await snap("Shift-Arrival-Camp")
		for i in 45:
			world.settlement_loop.exchange.advance(1.0/60.0)
			if i in [7,16,35]: await snap("Drop-%02d-Camp" % i)
		world.set_zoom_ratio(2.0)
		await snap("Shift-Pinch-Camp")
		world.set_zoom_ratio(1.0)
	journal.processed_wood += 1
	for i in 900:
		worker.work(1.0/60.0)
		var feet := Vector2(worker.actor.global_position.x,worker.actor.global_position.z)
		nearest = minf(nearest,feet.distance_to(feet.clamp(shell.position,shell.end)))
		if worker.phase == "lift": break
	print("round trip minimum shell clearance ",nearest," m")
	check(nearest >= worker.FOOT_RADIUS,"both trips clear Tier 2")
	check(worker.phase=="lift" and worker.actor.global_position.distance_to(start)<0.42,"return to machine")
	check(worker.completed==1 and journal.product_store.planks==previous+1,"return never repeats transfer")

func visible_action(panel, text: String) -> Button:
	for button: Button in panel.body.find_children("*","Button",true,false):
		if button.text == text:
			check(panel.scroll.get_global_rect().grow(1).encloses(button.get_global_rect()),"on screen "+text)
			return button
	check(false,"missing "+text)
	return panel.close

func pages(mode: String) -> void:
	dock.choose("overview")
	var panel = dock.planning_panel
	for i in 4: await process_frame
	press(panel,panel.tabs[3])
	await snap(mode+"-Journal")
	check(panel.selected==3 and panel.colors==dock.Aurora.palette(mode),"Journal "+mode)
	if not panel.journal: return
	var journal = panel.journal
	for title in ["Raid reports","Wardrobe","Siege Night","Workshops","The Signal","Guard"]:
		if title=="Guard": journal.start(panel,1)
		else: journal.go(panel,title)
		await snap(mode+"-"+title.replace(" ","-"))
		check(panel.scroll.size.y>0 and panel.body.get_child_count()>1,title+" scroll")
		for control: Button in panel.layer.find_children("*","Button",true,false):
			check(control.size.x>=panel.touch and control.size.y>=panel.touch,"target "+control.text)
		for line: Label in panel.layer.find_children("*","Label",true,false):
			check(line.get_visible_line_count()>=line.get_line_count(),"readable "+line.text)
		if title=="Raid reports":
			var views = panel.body.find_children("*","Button",true,false).filter(func(b): return b.text.ends_with("View"))
			check(views.size()==1,"recorded opponent available")
			if views.size()==1:
				panel.scroll.ensure_control_visible(views[0])
				await process_frame
				press(panel,views[0])
				await snap(mode+"-Recorded-Wolf")
				var models = panel.body.find_children("*","SubViewportContainer",true,false)
				check(models.size()==1,"one active report model")
				if models.size()==1:
					var area: Rect2 = models[0].get_global_rect()
					check(area.has_area() and panel.scroll.get_global_rect().grow(1).encloses(area),"expanded model entirely in view")
				journal.go(panel,"Raid reports")
				await process_frame
				check(panel.body.find_children("*","SubViewport",true,false).is_empty(),"release report model")
		if title=="Guard":
			for action in journal.Siege.ACTIONS:
				visible_action(panel,action)
			press(panel,visible_action(panel,"Brace"))
			await snap(mode+"-Counter")
			check(journal.siege.step==1,"real counter button")
		if title=="The Signal":
			for i in 3:
				press(panel,visible_action(panel,"Continue"))
				for frame in 4: await process_frame
			visible_action(panel,"Return to camp")
			check(journal.beat==3,"finale replay")
			await snap(mode+"-World-1")
	press(panel,panel.close)
	await process_frame
	check(not is_instance_valid(panel),"freed journal")
	if root.size.x==948:
		dock.choose("Missions")
		var missions = dock.get_child(-1)
		await process_frame
		missions.show_page(1)
		await snap(mode+"-Works")
		check(missions.works_level==50,"open on current Works Sets")
		for button: Button in missions.body.find_children("*","Button",true,false):
			if button.text=="Previous":
				button.pressed.emit()
				break
		check(missions.works_level==49,"browse previous sets")
		missions.hide()
		await process_frame
