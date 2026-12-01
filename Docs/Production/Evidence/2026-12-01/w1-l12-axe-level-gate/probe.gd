extends "res://tests/qa_t11_basic_placement.gd"
const NINE:="orbit_upgrade_9"

func writer(profile:String) -> void:
	var tab_path:=OS.get_environment("W1_TABLE")
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(tab_path))
	verify("exact pinned table reserves seven axes until the L12 paid offer",FileAccess.get_sha256(tab_path)=="e8f80712403dc8f755a9b68c0a639a1129239f6fe3035e974941f079138483aa" and parsed.levels[0].end_state.axes==7 and NINE not in parsed.levels[0].unlocks and parsed.levels[1].start_state.axes==7 and parsed.levels[1].end_state.axes==9 and NINE in parsed.levels[1].unlocks)
	var planned:Dictionary={}
	for entry:Dictionary in parsed.levels[1].items:
		if entry.id==NINE: planned={"stone":int(entry.bill.stone),"meat":int(entry.bill.meat)}
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","orbit_upgrade","orbit_upgrade_5"]:
		open_site(id)
	var inv=field.inventory
	verify("native ladder correctly refuses the ninth axe before prior purchase",not inv.offer_open(NINE))
	open_site("orbit_upgrade_7")
	verify("seven-axe predecessor opens native offer with the exact draft L12 charge",inv.equipped_axes()==7 and inv.offer_open(NINE) and inv.remaining(NINE)==planned and planned=={"stone":18,"meat":8})
	for kind in planned:
		supply(kind,int(planned[kind])+1)
	field.carry.sync(true)
	field.opening_hud.camp_dock.choose(NINE)
	var plot:Node3D=field.carry.receivers[NINE]
	verify("existing Build selection shows the nine-axe paid plot in native Level 1",inv.settlement.level==1 and field.opening_hud.camp_dock.tracking==NINE and plot.is_visible_in_tree())
	field.actor.global_position=Vector3(plot.global_position.x,0,plot.global_position.z-.20)
	field.set_physics_process(true)
	field.carry.set_physics_process(true)
	for i in 640:
		await physics_frame
		if inv.complete(NINE): break
	field.flush_saves()
	verify("normal native plot tender equipped nine axes before any level transition",not field.persist_blocked and inv.settlement.level==1 and inv.equipped_axes()==9 and inv.complete(NINE) and field.character_kit.count==9)
	verify("plot consumed exact carried stone and meat once",inv.paid[NINE]==planned and inv.carried.stone==1 and inv.carried.meat==1 and inv.build_order.count(NINE)==1)
	for i in 55: await physics_frame
	field.flush_saves()
	verify("continuing to stand at plot cannot charge again",inv.carried.stone==1 and inv.carried.meat==1 and inv.build_order.count(NINE)==1)
	var disk:String=profile.path_join(field.FieldSave.PRIMARY)
	report={"level":inv.settlement.level,"bill":inv.paid[NINE],"axes":inv.equipped_axes(),"sha":FileAccess.get_sha256(disk)}
	var f:=FileAccess.open(profile.path_join("axes-result.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report))
	f.close()

func placement_cold(profile:String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("axes-result.json")))
	var inv=field.inventory
	verify("fresh process recovers nine axes, stage one, exact receipt and leftover units",not field.persist_blocked and inv.settlement.level==1 and inv.equipped_axes()==9 and field.character_kit.count==9 and inv.build_order.count(NINE)==1 and int(inv.paid[NINE].stone)==int(report.bill.stone) and int(inv.paid[NINE].meat)==int(report.bill.meat) and inv.carried.stone==1 and inv.carried.meat==1 and FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))==report.sha)
