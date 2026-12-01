extends "res://tests/qa_t11_basic_placement.gd"
const EDGE:=Vector2(-8.25,3.25)
const INNER:=Vector2(3.75,0.)
const WHY:="Keep the repair point inside the camp"

func writer(profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	var legacy:bool="--legacy" in OS.get_cmdline_user_args()
	if not legacy:
		for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2",COOKER]:open_site(id)
	field.actor.global_position=Vector3(-.6,0.,1.8)
	if legacy:
		verify("older journal opens without rejection or an automatic move",not field.persist_blocked and layout.center(COOKER).is_equal_approx(EDGE))
	else:
		verify("known central position is still accepted",layout.relocate(COOKER,INNER))
	field.flush_saves()
	var disk:String=profile.path_join(field.FieldSave.PRIMARY)
	var before_sha:=FileAccess.get_sha256(disk)
	var before:Vector2=layout.center(COOKER)
	var counts:Dictionary={"legacy_geometry":0,"guard_denied":0}
	var test_edge:=EDGE
	for z in [3.,3.25,3.5,3.75]:
		for i in range(-39,40):
			var at:=Vector2(i*.25,z)
			if field.field_env.is_inside_camp(Vector3(at.x,0.,at.y+2.4)):continue
			if layout.reason(COOKER,at,{},false).is_empty():
				counts.legacy_geometry+=1
				if layout.reason(COOKER,at)==WHY:
					counts.guard_denied+=1
					if legacy and not at.is_equal_approx(before):test_edge=at
	verify("candidate prevents every sampled legacy-legal edge coordinate while preserving old validation",counts.legacy_geometry>0 and counts.legacy_geometry==counts.guard_denied)
	key(KEY_L)
	verify("select cooker through normal placement controls",layout.active and select_cooker_by_keys())
	tap(layout.map_camera.unproject_position(layout.on_ground(test_edge)))
	verify("both the preview and accessible hint carry the boundary reason",layout.preview_set and layout.candidate_reason==WHY and layout.overlay.hint.accessibility_name.contains(WHY) and layout.overlay.place.disabled)
	key(KEY_ENTER)
	verify("keyboard confirmation cannot move or update the journal",layout.center(COOKER).is_equal_approx(before) and FileAccess.get_sha256(disk)==before_sha)
	key(KEY_ESCAPE)
	verify("direct admission fails without mutation",not layout.relocate(COOKER,test_edge) and layout.center(COOKER).is_equal_approx(before) and FileAccess.get_sha256(disk)==before_sha)
	var receipts:=ledger()
	verify("a legal inside move remains possible and does not alter purchase receipt or stock",layout.relocate(COOKER,DEST) and ledger()==receipts)
	field.flush_saves()
	verify("legal move persists with inside repair point",not field.persist_blocked and field.field_env.is_inside_camp(field.encounters.raids.sites.repair_position("cooker")) and FileAccess.get_sha256(disk)!=before_sha)
	report={"old_journal":legacy,"counts":counts,"center_now":[layout.center(COOKER).x,layout.center(COOKER).y],"sha":FileAccess.get_sha256(disk)}

func placement_cold(_profile:String)->void:
	verify("cold candidate opens the replacement placement without duplicating ownership",not field.persist_blocked and layout.center(COOKER).is_equal_approx(DEST) and field.inventory.build_order.count(COOKER)==1)
