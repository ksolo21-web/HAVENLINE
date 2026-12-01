extends "res://tests/qa_t11_basic_placement.gd"
const GATE := "gate-south"

func in_repair_leaf(gate: Node3D, at:Vector3) -> bool:
	for body:AnimatableBody3D in gate._leaf_bodies:
		var shape:CollisionShape3D=body.get_child(0)
		var local:Vector3=shape.to_local(at)
		var half:Vector3=shape.shape.size*.5
		if absf(local.x)<half.x and absf(local.z)<half.z:return true
	return false

# Proposal only: compare an occupied body's ground envelope with the
# exact disabled, already-open leaves before their collision is restored.
func open_panels_clear(gate:Node3D, feet:Vector3, radius:float) -> bool:
	for body:AnimatableBody3D in gate._leaf_bodies:
		var shape:CollisionShape3D=body.get_child(0)
		var local:Vector3=shape.to_local(feet)
		var half:Vector3=shape.shape.size*.5
		var closest:=Vector2(clampf(local.x,-half.x,half.x),clampf(local.z,-half.z,half.z))
		if closest.distance_to(Vector2(local.x,local.z))<=radius+.02:return false
	return true

func writer(profile: String) -> void:
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	for id in ["center_hearth","expansion_1","storage_wood","storage_stone","storage_meat","expansion_2"]:open_site(id)
	var raid=field.encounters.raids
	var gate:Node3D=raid.sites.gate(GATE)
	raid.clock.advance(raid.clock.FIRST_WARNING_AFTER,true,true,func():return GATE)
	raid.clock.begin_attack()
	verify("the native raid opens a paid gate with neither panel colliding",gate.active and raid.damage_site(GATE,raid.clock.hp(GATE)) and raid.clock.is_down(GATE) and gate.breached and gate._leaf_bodies.all(func(b):return b.collision_layer==0))
	raid.clock.end_attack(false,2800.)
	var tested:bool="--leaf" in OS.get_cmdline_user_args()
	var target:Vector3=gate.global_position
	if tested:
		target=gate._leaf_bodies[0].global_position
		target.y=gate.global_position.y
	var wolf=field.encounters._add(target,false,987,target)
	wolf.global_position=target
	var wallet:Dictionary=raid.clock.repair_bill(GATE)
	for kind in wallet:supply(kind,wallet[kind])
	field.actor.global_position=raid.sites.repair_position(GATE)
	field._persist_world()
	field.flush_saves()
	verify("real wolf is centered on the selected gap or open panel footprint before request",wolf in field.enemies and in_repair_leaf(gate,wolf.global_position)==tested)
	verify("candidate footprint screen permits center but refuses occupied open leaf",open_panels_clear(gate,wolf.global_position,.38)!=tested)
	verify("existing funded gate repair admits occupied center as well as occupied leaf",raid.sites.repair(GATE) and not raid.clock.is_down(GATE) and not gate.breached and not field.persist_blocked)
	verify("both restored leaf colliders are active immediately at fully open angle",is_equal_approx(gate.angle,PI*.5) and gate._leaf_bodies.all(func(b):return b.collision_layer==1))
	verify("real wolf position remains in the restored leaf only in the side control",in_repair_leaf(gate,wolf.global_position)==tested and wolf.global_position.distance_to(target)<.001)
	verify("repair was paid exactly once",raid.clock.spend==wallet and wallet.keys().all(func(k):return field.inventory.carried[k]==0) and not raid.sites.repair(GATE))
	var wolf_at:=str(wolf.global_position)
	# The synthetic runtime wolf is not a canonical saved roster member.
	# Remove it after the geometric observation, before the persistence check.
	field.encounters._remove(wolf)
	field._persist_world()
	field.flush_saves()
	report={"occupied_leaf":tested,"bill":wallet,"journal":FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY)),"wolf":wolf_at,"gate":str(gate.global_position)}
	var f:=FileAccess.open(profile.path_join("gate-repair.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report));f.close()

func placement_cold(profile:String) -> void:
	report=JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("gate-repair.json")))
	var raid=field.encounters.raids
	verify("restored gate HP and spend persist after a fresh process",not field.persist_blocked and not raid.clock.is_down(GATE) and report.bill.keys().all(func(k):return raid.clock.spend[k]==int(report.bill[k])))
	report["cold_journal_matches"]=FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY))==report.journal
	report["cold_error"]=field.persist_error
