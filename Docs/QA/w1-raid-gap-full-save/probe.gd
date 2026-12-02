extends "res://tests/qa_t11_basic_placement.gd"

func writer(profile:String)->void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	supply("wood",4)
	var raid=field.encounters.raids
	raid.clock.advance(1200.,true,true,func():return "gate-east")
	raid.clock.begin_attack()
	raid.damage_site("gate-east",1)
	raid.clock.end_attack(false,3175.)
	field._checkpoint_lifecycle()
	field.flush_saves()
	verify("legacy native save contains paid camp, resources, gate and live quiet clock",field.camp_active and field.inventory.carried.wood==4 and raid.clock.hp("gate-east")==25 and raid.clock.seconds_left==3175. and FileAccess.file_exists(profile.path_join(field.FieldSave.PRIMARY)) and not field.persist_blocked)
	report={"sha":FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))}

func placement_cold(profile:String)->void:
	var raid=field.encounters.raids
	var ticket=FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))
	var bad:bool="--constants-only" in OS.get_cmdline_user_args()
	var intact:bool=not field.persist_blocked and field.camp_active and field.inventory.carried.wood==4 and raid.clock.hp("gate-east")==25 and is_equal_approx(raid.clock.seconds_left,3175.)
	verify("loaded old camp and exact clock only if legacy timer is admitted",intact!=bad)
	report={"blocked":field.persist_blocked,"error":field.persist_error,"camp":field.camp_active,"wood":field.inventory.carried.wood,"gate":raid.clock.hp("gate-east"),"remaining":raid.clock.seconds_left,"sha":ticket}
