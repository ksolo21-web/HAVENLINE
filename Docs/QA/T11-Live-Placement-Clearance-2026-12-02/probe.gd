extends "res://tests/qa_t11_basic_placement.gd"

const EXPECT_COUNTERFACTUAL := false

func writer(profile: String) -> void:
	for id in ["center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat", "expansion_2", COOKER]:
		open_site(id)
	field.actor.global_position = Vector3(-.60, 0, 1.8)
	field.flush_saves()
	await physics_frame
	var original: Vector2 = layout.center(COOKER)
	var paid := ledger()
	var route_before: int = layout.route_revision
	key(KEY_L)
	verify("Camp Move and paid cooker available", layout.active and field.lakeshore.available and select_cooker_by_keys())
	verify("destination is legal before the actor enters", layout.reason(COOKER, DEST).is_empty())
	var disk := profile.path_join(field.FieldSave.PRIMARY)
	field.actor.global_position = layout.on_ground(DEST)
	var point: Vector2 = layout.map_camera.unproject_position(layout.on_ground(DEST))
	tap(point)
	verify("an occupied destination disables Place", layout.preview_set and layout.candidate.distance_to(DEST) < .001 and layout.candidate_reason == "Someone is standing here" and layout.overlay.place.disabled)
	field.actor.global_position = Vector3(-.60, 0, 1.8)
	for i in 16: await physics_frame
	verify("placement rule changes to clear without new player input", layout.reason(COOKER, DEST).is_empty())
	if EXPECT_COUNTERFACTUAL:
		verify("the same preview updated automatically", layout.candidate_reason.is_empty() and not layout.overlay.place.disabled)
	else:
		verify("the old blocked preview remains stale", layout.candidate_reason == "Someone is standing here" and layout.overlay.place.disabled)
		var before_enter := FileAccess.get_sha256(disk)
		key(KEY_ENTER)
		verify("stale preview refuses Enter despite a clear destination", layout.center(COOKER) == original and layout.route_revision == route_before and FileAccess.get_sha256(disk) == before_enter)
		tap(point)
		verify("manual re-aim refreshes the unchanged preview", layout.candidate_reason.is_empty() and not layout.overlay.place.disabled)
	var button: Vector2 = layout.overlay.place.get_global_rect().get_center()
	var before_touch := FileAccess.get_sha256(disk)
	touch(9, button, true)
	field.actor.global_position = layout.on_ground(DEST)
	touch(9, button, false)
	verify("commit rechecks occupation if actor enters after press", layout.center(COOKER) == original and layout.route_revision == route_before and FileAccess.get_sha256(disk) == before_touch)
	field.actor.global_position = Vector3(-.60, 0, 1.8)
	for i in 16: await physics_frame
	if not EXPECT_COUNTERFACTUAL: tap(point)
	var fresh_button: Vector2 = layout.overlay.place.get_global_rect().get_center()
	tap(fresh_button, 10)
	field.flush_saves()
	verify("deliberate fresh tap moves one time without charging again", layout.center(COOKER).distance_to(DEST) < .001 and layout.route_revision == route_before+1 and ledger() == paid and field.inventory.build_order.count(COOKER) == 1 and not field.persist_blocked)
	var witness := FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
	witness.store_string(JSON.stringify({"xy":[DEST.x,DEST.y],"sha":FileAccess.get_sha256(disk),"bill":paid.paid[COOKER]}))
	witness.close()
