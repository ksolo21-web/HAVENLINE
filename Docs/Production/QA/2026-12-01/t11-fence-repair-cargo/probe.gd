extends "res://tests/qa_t11_basic_placement.gd"

const Admission := preload("res://t11/fence_repair_admission.gd")
const RepairProjection := preload("res://t11/partial_repair_projection.gd")
const Native := preload("res://field_inventory.gd")
const Save := preload("res://field_save.gd")
const FENCE := "fence-east-north"

func attempt(sites, quote: Dictionary) -> Dictionary:
	# Test seam, not UI code. The host and carry ticks are held by the
	# fixture. There is intentionally no yield between checking occupancy,
	# native publication, and applying the accepted collision update.
	var captured: Dictionary = field._capture_save().state
	var permit := Admission.evaluate(field, sites, captured, quote)
	if permit.status != "ready": return permit
	var projected := RepairProjection.prepare(captured, field.field_save.revision, quote)
	if projected.status != "ready": return projected
	var detached := Native.new()
	detached.configure(field.inventory.configured_costs)
	if not detached.restore(projected.snapshot): return {"status":"invalid_fixture"}
	var result: int = field.field_save.commit(detached)
	if result != OK: return {"status":"save_failed","error":result}
	var accepted: Dictionary = field.field_save.committed_state
	field.last_good = accepted.duplicate(true)
	if not field.inventory.restore(accepted) or not sites.director.restore(accepted.world.pack.raid):
		return {"status":"apply_failed"}
	sites.apply_condition()
	return {"status":"done"}

func writer(profile:String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]: open_site(id)
	var raid=field.encounters.raids
	var sites=raid.sites
	var collider: CollisionObject3D=field.camp_colliders[sites.FENCE_IDS.find(FENCE)]
	raid.clock.advance(1200.,true,true,func():return FENCE)
	raid.clock.begin_attack()
	verify("native damage opens a traversable gap",raid.damage_site(FENCE,30) and raid.clock.is_down(FENCE) and collider.collision_layer==0)
	raid.clock.end_attack(false,2800.)
	supply("wood",9)
	supply("stone",3)
	field.actor.global_position=sites.repair_position(FENCE)
	field._persist_world()
	field.flush_saves()
	var state:Dictionary=field._capture_save().state
	var quote:=RepairProjection.intent(state,field.field_save.revision,FENCE)
	var primary:=profile.path_join(Save.PRIMARY)
	var before_hash:=FileAccess.get_sha256(primary)
	verify("warm native checkpoint has an exact feasible eight-wood three-stone quote",quote.get("bill")=={"wood":8,"stone":3} and not before_hash.is_empty() and Admission.evaluate(field,sites,state,quote).status=="ready")
	var breach:Vector3=sites.site_position(FENCE)
	var enemy=field.encounters._add(breach,false,987,breach)
	verify("a wolf arriving before commit aborts with no debit or restored barrier",attempt(sites,quote).status=="unsafe_or_out_of_reach" and collider.collision_layer==0 and field.inventory.carried==state.carried and FileAccess.get_sha256(primary)==before_hash)
	field.encounters._remove(enemy)
	var lock:=profile.path_join(Save.LOCK)
	var owner:=lock.path_join("owner-%d"%OS.get_process_id())
	if DirAccess.make_dir_absolute(lock)!=OK:
		verify("disposable lock setup",false)
		return
	var marker:=FileAccess.open(owner,FileAccess.WRITE)
	if marker==null:
		verify("disposable lock marker setup",false)
		return
	marker.close()
	var blocked:=attempt(sites,quote)
	DirAccess.remove_absolute(owner)
	DirAccess.remove_absolute(lock)
	verify("native lock rejection leaves collision, damage, wallet and journal unchanged",blocked.status=="save_failed" and blocked.error==ERR_BUSY and raid.clock.is_down(FENCE) and collider.collision_layer==0 and field.inventory.carried==state.carried and FileAccess.get_sha256(primary)==before_hash)
	if checks.values().has(false):return
	var repair_at:Vector3=sites.repair_position(FENCE)
	var initial_shelf:int=field.inventory.stored.wood
	field.actor.global_position=field.depot.APRON
	field.carry.sync(true)
	var launched:bool=field.carry.deposit_storage("wood")
	verify("native carry pipeline launches one wood into a live shelf flight",launched and field._transfer_in_flight() and field.inventory.carried.wood==9 and field.inventory.stored.wood==initial_shelf)
	field.actor.global_position=repair_at
	var held:=attempt(sites,quote)
	verify("repair is rejected precisely as busy without changing the wall, in-flight bundle, carried stock, or save",held.status=="busy" and field._transfer_in_flight() and raid.clock.is_down(FENCE) and collider.collision_layer==0 and field.inventory.carried==state.carried and FileAccess.get_sha256(primary)==before_hash)
	field.actor.global_position=field.depot.APRON
	for sample in 120:
		if not field._transfer_in_flight():break
		field.carry.advance(1./60.)
	field.flush_saves()
	field.actor.global_position=repair_at
	var post_deposit_hash:=FileAccess.get_sha256(primary)
	verify("uninterrupted native flight lands once and changes the durable save",not field._transfer_in_flight() and field.inventory.carried.wood==8 and field.inventory.stored.wood==initial_shelf+1 and post_deposit_hash!=before_hash)
	var old_intent:=attempt(sites,quote)
	verify("old repair confirmation is stale even though the fence and bill are unchanged",old_intent.status=="stale" and raid.clock.is_down(FENCE) and collider.collision_layer==0 and FileAccess.get_sha256(primary)==post_deposit_hash)
	state=field._capture_save().state
	quote=RepairProjection.intent(state,field.field_save.revision,FENCE)
	verify("fresh confirmation has the identical bill bound to the new journal",quote.get("bill")=={"wood":8,"stone":3} and Admission.evaluate(field,sites,state,quote).status=="ready")
	if checks.values().has(false):return
	var written:=attempt(sites,quote)
	verify("successful native retry restores the barrier and charges exactly once",written.status=="done" and collider.collision_layer==1 and raid.clock.hp(FENCE)==30 and field.inventory.carried.wood==state.carried.wood-8 and field.inventory.carried.stone==state.carried.stone-3 and FileAccess.get_sha256(primary)!=before_hash)
	var after_hash:=FileAccess.get_sha256(primary)
	verify("replaying the original confirmation cannot pay twice",attempt(sites,quote).status!="done" and FileAccess.get_sha256(primary)==after_hash and raid.clock.spend==quote.bill)
	report={"sha":after_hash,"wood":field.inventory.carried.wood,"stone":field.inventory.carried.stone,"shelf_wood":field.inventory.stored.wood}
	var file:=FileAccess.open(profile.path_join("fence-boundary.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()

func placement_cold(profile:String) -> void:
	var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("fence-boundary.json")))
	var raid=field.encounters.raids
	var collider: CollisionObject3D=field.camp_colliders[raid.sites.FENCE_IDS.find(FENCE)]
	verify("fresh process restores the same journal and repaired collision",not field.persist_blocked and raid.clock.hp(FENCE)==30 and collider.collision_layer==1 and FileAccess.get_sha256(profile.path_join(Save.PRIMARY))==saved.sha)
	verify("fresh process restores one bill and exact remaining stock",raid.clock.spend.size()==2 and int(raid.clock.spend.get("wood",-1))==8 and int(raid.clock.spend.get("stone",-1))==3 and field.inventory.carried.wood==int(saved.wood) and field.inventory.carried.stone==int(saved.stone))
	verify("fresh process preserves the deposited wood separately from the repair debit",field.inventory.stored.wood==int(saved.shelf_wood))
	report=saved
