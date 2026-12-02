extends "res://tests/qa_t11_basic_placement.gd"

func writer(_profile:String)->void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	var fixed:= "--corrected" in OS.get_cmdline_user_args()
	var overlay=layout.overlay
	var tooltip:String=overlay.launcher.tooltip_text
	verify("launcher tooltip matches variant",tooltip.ends_with("(L)" if fixed else "(M)"))
	key(KEY_M)
	verify("M opens World Map, not Camp Move",field.world_map.expanded and not layout.active)
	key(KEY_ESCAPE)
	key(KEY_L)
	verify("L opens Camp Move, not World Map",layout.active and not field.world_map.expanded)
	key(KEY_ESCAPE)
	verify("Escape returns to ordinary play",not layout.active and not field.world_map.expanded)
	report={"tooltip":tooltip}
	field._persist_world()
	field.flush_saves()

func placement_cold(_profile:String)->void:
	verify("fresh process restores camp without opening either overlay",not field.persist_blocked and field.camp_active and not layout.active and not field.world_map.expanded)
