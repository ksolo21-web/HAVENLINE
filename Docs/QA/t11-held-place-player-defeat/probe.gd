extends "res://tests/qa_t11_basic_placement.gd"

func writer(_profile:String)->void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	field.set_physics_process(false)
	field.actor.global_position=Vector3(45,0,0)
	var initial:Vector2=layout.center(COOKER)
	key(KEY_L)
	verify("player outside camp can arm a legal cooker move",not field.field_env.is_inside_camp(field.actor.global_position) and preview_cooker())
	var button:Vector2=layout.overlay.place.get_global_rect().get_center()
	touch(9,button,true)
	verify("hold does not move or spend",layout.pending_place and layout.center(COOKER)==initial and field.inventory.build_order.count(COOKER)==1)
	field.player_invulnerability=0.
	field._player_hit(field.player_hp)
	verify("loss of all health triggers defeat through native damage path",field.player_hp==0 and field.reset_time>0.)
	var delayed:bool="--delayed" in OS.get_cmdline_user_args()
	if delayed:
		for i in 3:await process_frame
		verify("HUD closes Camp Move when defeat receives a frame",not layout.active and layout.pointer==-2)
	touch(9,button,false)
	field.flush_saves()
	var fixed:bool="--fixed" in OS.get_cmdline_user_args()
	if fixed: verify("the stale release closes Camp Move immediately",not layout.active and layout.pointer==-2)
	var moved:bool=layout.center(COOKER)==DEST
	verify("observed placement matches the interruption variant",moved==(not delayed and not fixed) and not field.persist_blocked and field.inventory.build_order.count(COOKER)==1)
	report={"delayed":delayed,"moved":moved,"reset":field.reset_time,"center":str(layout.center(COOKER))}

func placement_cold(_profile:String)->void:
	var delayed:bool="--delayed" in OS.get_cmdline_user_args()
	verify("cold reopen preserves observed placement without another purchase",not field.persist_blocked and layout.center(COOKER)==(layout.original[COOKER] if delayed or "--fixed" in OS.get_cmdline_user_args() else DEST) and field.inventory.build_order.count(COOKER)==1)
