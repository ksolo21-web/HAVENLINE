extends "res://tests/qa_camp_layout.gd"

const Save = preload("res://field_save.gd")
const TARGET := Vector2(4.75,2.75)

func run() -> void:
	var guard := Save.new()
	var args := OS.get_cmdline_user_args()
	if not guard.requested(args) or not guard.configure(args):
		quit(2)
		return
	root.size=Vector2i(492,546)
	await super.run()

func preview_target() -> void:
	await tap(layout.map_camera.unproject_position(layout.on_ground(TARGET)))

func resize_during_hold(label: String, to: Vector2i, home:Vector2, paid:Dictionary) -> void:
	await preview_target()
	var old_rect:Rect2 = layout.overlay.place.get_global_rect()
	verify(label+" starts on legal Place",layout.preview_set and layout.overlay.place.visible and layout.candidate.is_equal_approx(TARGET))
	touch(9,old_rect.get_center(),true)
	verify(label+" press remains a preview",layout.pointer==9 and layout.center(COOKER)==home)
	root.size=to
	for i in 4: await process_frame
	verify(label+" viewport actually changed",root.size==to)
	verify(label+" resize clears the capture and old preview",layout.active and layout.pointer==-2
		and not layout.preview_set and not layout.overlay.place.visible and layout.center(COOKER)==home)
	touch(9,old_rect.get_center(),false)
	verify(label+" stale release on old coordinates does not commit",layout.center(COOKER)==home and field.inventory.paid==paid)
	await preview_target()
	var new_rect:Rect2 = layout.overlay.place.get_global_rect()
	verify(label+" deliberate preview reflows within safe canvas",layout.preview_set and layout.overlay.place.visible
		and not layout.overlay.place.disabled and new_rect!=old_rect and field.opening_hud._safe_rect().encloses(new_rect))
	touch(9,new_rect.get_center(),false)
	verify(label+" stale release on reflowed button does not commit",layout.center(COOKER)==home and field.inventory.paid==paid)

func live() -> void:
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2","camp_cooker"]:
		open_site(id)
	field.actor.global_position=Vector3(1.72,0,1.8)
	if "--large-ui" in OS.get_cmdline_user_args():
		verify("115 percent text/UI mode active",field.change_accessibility("large_ui") and is_equal_approx(root.content_scale_factor,1.15))
	await open_layout()
	await select_building(COOKER)
	verify("Fixture paid cooker and dock-driven Camp Move active",layout.active and field.inventory.build_order.count(COOKER)==1 and layout.chosen==COOKER)
	if checks.values().has(false):
		log_entries.append(layout.snapshot())
		return
	var home:Vector2=layout.center(COOKER)
	var paid:Dictionary=field.inventory.paid.duplicate(true)
	await resize_during_hold("inner to cover",Vector2i(360,840),home,paid)
	await resize_during_hold("cover to inner",Vector2i(492,546),home,paid)
	if not checks.values().has(false):
		await tap(layout.overlay.place.get_global_rect().get_center())
		verify("A fresh deliberate tap commits once without a charge",layout.center(COOKER).is_equal_approx(TARGET) and layout.chosen.is_empty()
			and field.inventory.paid==paid and field.inventory.build_order.count(COOKER)==1)
	log_entries.append(layout.snapshot())
