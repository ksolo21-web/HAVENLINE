extends "res://tests/qa_camp_layout.gd"
const Save = preload("res://field_save.gd")

func run() -> void:
	var guard := Save.new()
	var args := OS.get_cmdline_user_args()
	if not guard.requested(args) or not guard.configure(args):
		quit(2)
		return
	await super.run()

func live() -> void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker"]:
		open_site(id)
	field.actor.global_position=Vector3(1.72,0,1.8)
	await physics_frame
	if "--prior-back-disabled" in OS.get_cmdline_user_args():
		quit_on_go_back=false
	var original_policy := quit_on_go_back
	var map = field.world_map
	var paid:Dictionary = field.inventory.paid.duplicate(true)
	var home:Vector2 = layout.center(COOKER)
	await tap(map.mini.get_global_rect().get_center())
	verify("Map takes platform Back ownership",map.expanded and not quit_on_go_back and not layout.active)
	field.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	verify("Native Map closes and restores prior policy",not map.expanded and quit_on_go_back==original_policy)
	await open_layout()
	verify("Camp Move opens from dock and protects Back",layout.active and not map.expanded and not quit_on_go_back)
	if checks.values().has(false):
		log_entries.append(layout.snapshot())
		return
	await select_building(COOKER)
	var target := Vector2(4.75,2.75)
	await tap(layout.map_camera.unproject_position(layout.on_ground(target)))
	var point:Vector2 = layout.overlay.place.get_global_rect().get_center()
	verify("Own cooker has legal touch preview",layout.preview_set and layout.candidate.is_equal_approx(target) and not layout.overlay.place.disabled)
	touch(7,point,true)
	verify("Place is held without committing",layout.pointer==7 and layout.center(COOKER)==home)
	field.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	field.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	verify("Back keeps native quit disabled until deferred consumption",layout.active and not quit_on_go_back and not map.expanded)
	await process_frame
	verify("Repeated Back closes only Camp Move and restores prior policy",not layout.active and not map.expanded and field.camera.current and quit_on_go_back==original_policy)
	touch(7,point,false)
	verify("Old Place release has no payment, position or input effect",layout.center(COOKER)==home and layout.snapshot().is_empty()
		and field.inventory.paid==paid and layout.pointer==-2 and not layout.preview_set and not map.expanded)
	await process_frame
	await tap(map.mini.get_global_rect().get_center())
	verify("New Map tap works after closing Camp Move",map.expanded and not quit_on_go_back)
	field.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	verify("Map can release its Back ownership again",not map.expanded and quit_on_go_back==original_policy)
	await open_layout()
	verify("A second dock open owns Back again",layout.active and not quit_on_go_back)
	field.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	layout.close()
	layout.open() # Fixture-only synchronous mode switch before deferred handler.
	await process_frame
	verify("Stale deferred Back does not close a new Camp Move",layout.active and not quit_on_go_back and not map.expanded)
	field.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame
	verify("Fresh Back closes the replacement overlay",not layout.active and not map.expanded and quit_on_go_back==original_policy)
	print("BACK_PORT_SAMPLE ",JSON.stringify({"original_policy":original_policy,"closed":not layout.active}))
	log_entries.append(layout.snapshot())
