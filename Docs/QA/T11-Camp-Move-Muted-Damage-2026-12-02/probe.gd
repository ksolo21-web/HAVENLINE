extends "res://tests/qa_t11_basic_placement.gd"

func writer(_profile: String) -> void:
	var modal := "--damage-in-camp-move" in OS.get_cmdline_user_args()
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:
		open_site(id)
	field.access.values.captions = true
	field.access.values.reduced_motion = true
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"),true)
	field.actor.global_position=Vector3(45,0,0)
	await process_frame
	if modal: key(KEY_L)
	await process_frame
	verify("the requested mode and camera are active",layout.active==modal and (layout.map_camera.current if modal else field.camera.current))
	var before:int=field.player_hp
	field._player_hit(1)
	var events: Array = field.events.filter(func(e): return e.event=="player_hurt")
	var caption: Label=field.opening_hud.get_node_or_null("GameplayCaption")
	var damage: Label=field.opening_hud.damage_text
	var draw_camera: Camera3D=root.get_camera_3d()
	var world_damage_on_screen := draw_camera.is_position_in_frustum(field.actor.position + Vector3.UP*2.16)
	verify("native hit costs one HP and emits damage once",field.player_hp==before-1 and events.size()==1 and field.hurt_time>0)
	verify("muted and reduced motion produce no sound or motion flash cue",AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")) and field.flash.color.a==0.0)
	verify("both text cues were actually populated",caption!=null and caption.text=="You took damage" and damage.accessibility_name=="1 damage received")
	verify("damage caption and numeric notice visibility match the HUD mode",caption!=null and caption.is_visible_in_tree()==not modal and damage.is_visible_in_tree()==not modal)
	if modal:
		verify("world-space damage origin is outside the placement camera",not world_damage_on_screen)
		verify("placement remains responsive and does not close itself",layout.active and select_cooker_by_keys())
	report={"modal":modal,"hp_before":before,"hp_after":field.player_hp,
		"caption_visible":caption!=null and caption.is_visible_in_tree(),"damage_visible":damage.is_visible_in_tree(),
		"world_damage_on_screen":world_damage_on_screen,"flash_alpha":field.flash.color.a}
