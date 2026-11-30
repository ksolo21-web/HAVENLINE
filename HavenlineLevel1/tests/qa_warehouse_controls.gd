extends "res://tests/field_route.gd"
## Replay a current (v17) paid camp with seven banked notes; a pre-v17 copy of it must reset.
const Profile=preload("res://tests/lifecycle_test_profile.gd")
const Save=preload("res://field_save.gd")
const Guard=preload("res://opening_save.gd")
const SELF="res://tests/qa_warehouse_controls.gd"
const FIXTURE="res://tests/fixtures/storehouse-cash-v17.json"
const LEGACY_FIXTURE="res://tests/fixtures/storehouse-cash-build11.json"
const Progress=preload("res://field_progression.gd")
var dock
var checks:Dictionary={}
func check(label:String,value:bool)->void:
	checks[label]=value
	if not value:push_error(label)

func tap(at:Vector2)->void:
	for down in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.index=2
		event.position=at
		event.pressed=down
		root.push_input(event,true)
		await physics_frame

func pick(id:String)->bool:
	await process_frame
	var visited := {}
	while not visited.has(dock.list_page):
		visited[dock.list_page] = true
		var more: Button = null
		for entry in dock.commands:
			if entry[1] == id:
				await tap(entry[0].get_global_rect().get_center())
				return true
			if entry[1] == "list_next":
				more = entry[0]
		if more == null: break
		await tap(more.get_global_rect().get_center())
		await process_frame
	return false

func photo(label:String)->void:
	var directory:=OS.get_environment("WAREHOUSE_EVIDENCE")
	if directory.is_empty():return
	RenderingServer.force_draw(false,0.)
	root.get_texture().get_image().save_jpg(directory.path_join(label+".jpg"),.9)

func walk_to(target:Vector3)->bool:
	for frame in 300:
		if move_to([target.x,target.z],.055):return true
		await physics_frame
	steer(Vector2.ZERO)
	return false

func run()->void:
	var stage_args:=OS.get_cmdline_user_args()
	if not ("--warehouse-ui" in stage_args or "--warehouse-reset" in stage_args):
		var directory:=Profile.make_directory()
		if directory.is_empty():quit(2);return
		var file:=FileAccess.open(directory.path_join(Save.PRIMARY),FileAccess.WRITE)
		file.store_buffer(FileAccess.get_file_as_bytes(FIXTURE))
		file.close()
		var code_v17:=Profile.child(SELF,directory,"--warehouse-ui")
		Profile.remove_owned(directory)
		# Second stage: the same camp as a pre-v17 (v9) save starts fresh with no cash.
		var legacy:=FileAccess.get_file_as_bytes(LEGACY_FIXTURE)
		var dir2:=Profile.make_directory()
		if dir2.is_empty() or legacy.is_empty():quit(2);return
		var old:=FileAccess.open(dir2.path_join(Save.PRIMARY),FileAccess.WRITE)
		old.store_buffer(legacy)
		old.close()
		var code_reset:=Profile.child(SELF,dir2,"--warehouse-reset")
		var backup:=dir2.path_join(Progress.PLAYGROUND_RESET_BACKUP)
		var moved_aside:=FileAccess.file_exists(backup) and FileAccess.get_file_as_bytes(backup)==legacy
		print("CAMP_WAREHOUSE_LEGACY ",JSON.stringify({"v9 save is moved aside byte-for-byte":moved_aside}))
		if not moved_aside:
			push_error("v9 save is moved aside byte-for-byte")
			code_reset=maxi(code_reset,1)
		Profile.remove_owned(dir2)
		quit(maxi(code_v17,code_reset))
		return
	if not Guard.new().configure(OS.get_cmdline_user_args()):quit(2);return
	if "--warehouse-reset" in OS.get_cmdline_user_args():
		await reset_stage()
		return
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene=field
	for i in 5:await physics_frame
	dock=field.opening_hud.camp_dock
	var book=field.inventory
	check("earned cash in a current save remains in the storehouse",book.house_goods().money==7 and book.hand_goods().money==0 and not field.field_save.playground_reset)
	camera=field.camera
	origin=root.get_visible_rect().size*Vector2(.29,.70)
	field.actor.global_position=field.depot.apron.global_position
	for i in 6:await physics_frame
	await tap(dock.tabs.Storage.get_global_rect().get_center())
	check("storage tab shows cash and other inventory",dock.tab=="Storage" and "$7" in dock.subtitle.text and "wood" in dock.subtitle.text)
	check("stock detail has navigation and no withdrawal commands",dock.commands.any(func(row):return row[1]=="depot") and not dock.commands.any(func(row):return str(row[1]).begins_with("stock_")))
	await tap(dock.close.get_global_rect().get_center())
	var house=field.depot.house
	var exchange=field.settlement_loop.exchange
	check("walk through the warehouse door",await walk_to(house.to_global(Vector3(0,0,1.2))))
	check("walk into the warehouse aisle",await walk_to(house.to_global(Vector3(0,0,.20))))
	check("no transaction popup on entry",dock.tab.is_empty() and not dock.sheet.visible)
	photo("Enter-storehouse")
	check("player reaches the actual cash shelf",await walk_to(exchange.pickup_position("money")))
	for i in 85:await physics_frame
	check("seven notes collected in one stop",book.hand_goods().money==7 and book.house_goods().money==0)
	check("screen remains available for gameplay",dock.tab.is_empty() and not dock.sheet.visible)
	check("real carried cash on HUD",field.opening_hud.outputs.cash.text=="7")
	var pack=field.carry.finished_goods
	check("bounded authored note stack on rack",pack.visible and pack.pools.get("money",[]).size() in [1,2,3,4])
	check("ordinary shelf receipt remains protected during the visit",int(book.settlement.withdrawn.get("money",0))==7)
	dock.dismiss()
	photo("Shelf-cash-in-pack")
	await tap(dock.tabs.Camp.get_global_rect().get_center())
	check("character customization reachable",await pick("character_open"))
	for n in [2,3,4]:
		check("character %d selector"%n,await pick("character_"+str(n)) and field.player_character()==n)
		check("portrait matches selected character %d"%n,field.opening_hud.portrait.texture==field.opening_hud.PORTRAITS[n])
		if n!=4:
			await tap(dock.tabs.Camp.get_global_rect().get_center())
			await pick("character_open")
	await tap(dock.tabs.Camp.get_global_rect().get_center())
	await pick("character_open")
	check("original model can be reselected",await pick("character_1") and field.player_character()==1)
	print("CAMP_WAREHOUSE_CONTROLS ",JSON.stringify(checks))
	await Profile.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(checks.values().has(false)))

func reset_stage()->void:
	field=load("res://field_opening.tscn").instantiate()
	root.add_child(field)
	current_scene=field
	for i in 5:await physics_frame
	var book=field.inventory
	# Inventory.configure() seeds paid with every offer at zero, so "no payments"
	# means every paid amount is 0.
	var unpaid:bool=book.paid.values().all(func(cost:Dictionary):return cost.values().all(func(n):return int(n)==0))
	check("v9 save starts fresh",field.field_save.playground_reset and book.build_order.is_empty() and unpaid)
	check("no cash carried from the v9 save",book.house_goods().money==0 and book.hand_goods().money==0 and int(book.settlement.house_cash)==0 and int(book.settlement.pocket_cash)==0)
	print("CAMP_WAREHOUSE_RESET ",JSON.stringify({"checks":checks,"playground_reset":field.field_save.playground_reset,"build_order":book.build_order,"paid":book.paid}))
	await Profile.drain_field_audio(self,field)
	field.queue_free()
	await process_frame
	await process_frame
	quit(int(checks.values().has(false)))
