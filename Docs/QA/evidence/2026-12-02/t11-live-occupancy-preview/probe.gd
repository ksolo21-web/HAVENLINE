extends "res://tests/qa_t11_basic_placement.gd"

func writer(_profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	var fixed:bool="--fixed" in OS.get_cmdline_user_args()
	for w in field.enemies.duplicate():field.encounters._remove(w)
	field.actor.global_position=Vector3(1.72,0,1.8)
	var initial:Vector2=layout.center(COOKER)
	var before:=ledger()
	var at:=Vector3(DEST.x,0,DEST.y)
	var wolf=field.encounters._add(at,true,778,at)
	wolf.active=true
	wolf.show()
	key(KEY_L)
	verify("keys select the paid cooker",select_cooker_by_keys())
	tap(layout.map_camera.unproject_position(layout.on_ground(DEST)))
	verify("native blocked preview sees the active wolf",layout.candidate_reason=="Someone is standing here" and layout.overlay.place.disabled and layout.center(COOKER)==initial)
	var button:Vector2=layout.overlay.place.get_global_rect().get_center()
	touch(7,button,true)
	field.encounters._remove(wolf)
	layout.overlay._process(.2)
	verify("button does not arm an already-held touch after vacancy",not layout.pending_place)
	touch(7,button,false)
	verify("stale release does not move the cooker",layout.center(COOKER)==initial and not layout.placement_pending())
	layout.overlay._process(.2)
	verify("standing-here preview recovers without another selection only on candidate",layout.overlay.place.disabled!=fixed)
	if not fixed:
		tap(layout.map_camera.unproject_position(layout.on_ground(DEST)))
	verify("clear preview can be deliberately confirmed",not layout.overlay.place.disabled and layout.candidate.is_equal_approx(DEST))
	wolf=field.encounters._add(at,true,779,at)
	wolf.active=true
	wolf.show()
	field.set_physics_process(true)
	key(KEY_ENTER)
	verify("last-moment native occupancy still does not enqueue or spend",not layout.placement_pending() and layout.center(COOKER)==initial and ledger()==before)
	verify("player gets an accurate reason from last-moment refusal only on candidate",(layout.candidate_reason=="Someone is standing here" and layout.overlay.place.disabled)==fixed)
	field.encounters._remove(wolf)
	layout.overlay._process(.2)
	key(KEY_ENTER)
	verify("fresh confirmation starts a save, not immediate movement",layout.placement_pending() and layout.center(COOKER)==initial)
	field.flush_saves()
	verify("durable save moves the cooker without another charge",not field.persist_blocked and not layout.placement_pending() and layout.center(COOKER).is_equal_approx(DEST) and ledger()==before)
	report={"candidate":fixed,"x":layout.center(COOKER).x,"z":layout.center(COOKER).y}

func placement_cold(_profile:String)->void:
	verify("cold boot restores the intended position and one original purchase",not field.persist_blocked and layout.center(COOKER).is_equal_approx(DEST) and field.inventory.build_order.count(COOKER)==1)
