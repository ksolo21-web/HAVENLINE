extends "res://tests/qa_t11_basic_placement.gd"

const Admission:=preload("res://t11/fence_repair_admission.gd")
const RepairProjection:=preload("res://t11/partial_repair_projection.gd")
const Save:=preload("res://field_save.gd")
const FENCE:="fence-east-north"

func writer(profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]: open_site(id)
	var raid=field.encounters.raids
	raid.clock.advance(1200.,true,true,func():return FENCE)
	raid.clock.begin_attack()
	verify("native damage opens the east fence",raid.damage_site(FENCE,30) and raid.clock.is_down(FENCE))
	raid.clock.end_attack(false,2800.)
	supply("wood",8)
	supply("stone",3)
	var near:Vector3=raid.sites.repair_position(FENCE)
	field.actor.global_position=near
	field._persist_world()
	var state:Dictionary=field._capture_save().state
	var quote:=RepairProjection.intent(state,field.field_save.revision,FENCE)
	var primary:=profile.path_join(Save.PRIMARY)
	var hash_before:=FileAccess.get_sha256(primary)
	verify("clear and nearby fence repair can be prepared",Admission.evaluate(field,raid.sites,state,quote).status=="ready")
	var breach:Vector3=raid.sites.site_position(FENCE)
	var enemy=field.encounters._add(breach,false,987,breach)
	verify("the exact same confirmation refuses if a wolf enters the opening",Admission.evaluate(field,raid.sites,state,quote).status=="unsafe_or_out_of_reach")
	field.encounters._remove(enemy)
	verify("leaving the breach restores eligibility without charging or re-quoting",Admission.evaluate(field,raid.sites,state,quote).status=="ready")
	field.actor.global_position=Vector3(40.,0.,30.)
	verify("a player who walked away cannot repair from that same confirmation",Admission.evaluate(field,raid.sites,state,quote).status=="unsafe_or_out_of_reach")
	field.actor.global_position=near
	var changed:Dictionary=state.duplicate(true)
	changed.carried.wood-=1
	verify("mismatched captured and live wallets are rejected",Admission.evaluate(field,raid.sites,changed,quote).status=="stale_checkpoint")
	changed=state.duplicate(true)
	changed.world.pack.raid.condition[FENCE]=1
	verify("mismatched captured and live site damage is rejected",Admission.evaluate(field,raid.sites,changed,quote).status=="stale_checkpoint")
	changed=quote.duplicate(true)
	changed.revision="older".sha256_text()
	verify("a confirmation for a previous save revision is rejected",Admission.evaluate(field,raid.sites,state,changed).status=="stale")
	verify("no admission outcome touched real wallet, fence health or disk",field.inventory.carried==state.carried and raid.clock.is_down(FENCE) and not hash_before.is_empty() and FileAccess.get_sha256(primary)==hash_before)
	report={"site":FENCE,"bill":quote.get("bill",{}),"journal_unchanged":FileAccess.get_sha256(primary)==hash_before}
