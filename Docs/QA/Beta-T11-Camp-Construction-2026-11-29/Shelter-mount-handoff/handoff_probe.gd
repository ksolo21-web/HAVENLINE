extends SceneTree
const QA = preload("res://tests/lifecycle_test_profile.gd")
const SHELL := Rect2(-4.89,1.055,2.78,2.54)
const MID := Vector3(-3.5,0,2.325)
var field
var checks := {}

func _initialize() -> void: call_deferred("run")

func intersects_disk(at:Vector3, radius:float) -> bool:
	var foot := Vector2(at.x,at.z)
	var closest := foot.clamp(SHELL.position,SHELL.end)
	return foot.distance_squared_to(closest)<=radius*radius+0.0000001

class ShelterLayout extends "res://field_camp_layout.gd":
	var shelter := Rect2()
	func obstacles() -> Array[Rect2]:
		var list := super()
		list.append(shelter)
		return list
	func _clear(a:Vector2,b:Vector2) -> bool:
		# Stock route visibility allows ends in ordinary service footprints.
		# The closed shell has no interior destination or edge service target.
		var padded := shelter.grow(route_radius + .05)
		if padded.has_point(a) or padded.has_point(b): return false
		return super(a,b)
	func next_waypoint(from:Vector3,to:Vector3,radius:=.26) -> Vector3:
		if shelter.grow(radius+.05).has_point(xz(to)): return from
		return super(from,to,radius)

const FRONT := Vector2(-3.5,4.28)
const INNER := Vector2(-3.5,2.84)
const A := Vector3(-5.32,0,2.325)
const B := Vector3(-1.67,0,2.325)
var candidate
var hull:StaticBody3D
var base_layout
var mount_count:=0

func player_clear() -> bool:
	return not intersects_disk(field.actor.global_position,float(field.layout.actor_radius)+.07)

func worker_clear() -> bool:
	return not field.survivor.can_defend() or not intersects_disk(field.survivor.actor.global_position,field.survivor.FOOT_RADIUS+.07)

func sweep() -> String:
	var actor:CharacterBody3D=field.actor
	var trans:=actor.global_transform
	trans.origin=Vector3(FRONT.x,0.,FRONT.y)
	var c:=KinematicCollision3D.new()
	var d:=INNER-FRONT
	if not actor.test_move(trans,Vector3(d.x,0,d.y),c,actor.safe_margin):return ""
	return str(c.get_collider().name)

func routes_cross(layout):
	var path:PackedVector2Array=layout.walking_path(A,B,.31)
	return path.size()==2

# Prepare private state only. The disabled, invisible test hull is not artwork.
func stage() -> void:
	base_layout=field.camp_layout
	candidate=ShelterLayout.new()
	candidate.world=field
	candidate.original=base_layout.original.duplicate()
	candidate.positions=base_layout.positions.duplicate()
	candidate.shelter=SHELL
	field.add_child(candidate)
	candidate.add_child(candidate.map_camera)
	candidate.add_child(candidate.ghost)
	hull=StaticBody3D.new()
	hull.name="QAOwnedShelterHull"
	hull.collision_layer=0
	hull.collision_mask=0
	var shape:=BoxShape3D.new()
	shape.size=Vector3(SHELL.size.x,1.7,SHELL.size.y)
	var c:=CollisionShape3D.new()
	c.shape=shape
	hull.add_child(c)
	field.add_child(hull)
	hull.global_position=Vector3(SHELL.get_center().x,.85,SHELL.get_center().y)

# No await, ledger operation or real ownership assignment in this probe.
func expose(scoped_receipt:bool, graph_ready:bool) -> String:
	if not scoped_receipt:return "unverified"
	if mount_count>0:return "already_active"
	if not player_clear() or not worker_clear():return "occupied"
	if not graph_ready or routes_cross(candidate):return "keep_original"
	field.camp_layout=candidate
	hull.collision_layer=1
	mount_count+=1
	return "active"

func run() -> void:
	var q=QA.Profile.new()
	if not q.configure(OS.get_cmdline_user_args()) or change_scene_to_file("res://field_opening.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	field=current_scene
	field.set_physics_process(false)
	var save:String=q._dir.path_join(field.FieldSave.PRIMARY)
	var bytes:=FileAccess.get_file_as_bytes(save)
	var inventory:=JSON.stringify(field.inventory.snapshot())
	var player_mark:Transform3D=field.actor.global_transform
	var survivor_mark:Transform3D=field.survivor.actor.global_transform
	var net=field.settlement_loop.conveyors.network
	checks["earned second expansion with real survivor and fallback routing (no belts)"] = not field.persist_blocked and field.inventory.complete("expansion_2") and field.survivor.can_defend() and net.aisles==null
	field.actor.global_position=B
	field.survivor.actor.global_position=A
	stage()
	var belt_signature:String=net._signature(["wood"])
	var belt_boxes:Array=net._boxes()
	for i in 4:await physics_frame
	checks["staged shell has no collision and does not change live route"] = sweep()=="" and field.camp_layout==base_layout and routes_cross(base_layout) and not routes_cross(candidate)
	checks["no test receipt, no publication"] = expose(false,true)=="unverified"
	checks["injected graph-stage rejection leaves old graph and body disabled"] = expose(true,false)=="keep_original" and field.camp_layout==base_layout and hull.collision_layer==0
	field.survivor.actor.global_position=MID
	checks["late arrival between stage and publication prevents activation"] = expose(true,true)=="occupied" and field.camp_layout==base_layout and hull.collision_layer==0
	field.survivor.actor.global_position=A
	var first := expose(true,true)
	var retry := expose(true,true)
	checks["valid retry commits both guards once"] = first=="active" and retry=="already_active" and mount_count==1 and field.camp_layout==candidate and hull.collision_layer==1
	for i in 4:await physics_frame
	var blocked := sweep()
	checks["next physics boundary and live fallback both reject the crossing"] = blocked=="QAOwnedShelterHull" and not routes_cross(field.camp_layout)
	checks["native belt cache key and planner boxes do not yet see this new shell"] = net._signature(["wood"])==belt_signature and net._boxes()==belt_boxes
	var p:PackedVector2Array=field.camp_layout.walking_path(A,B,.31)
	checks["live fallback still offers a detour with at least three waypoints"] = p.size()>=3
	for target in [field.depot.apron.global_position,field.counter.service_point.global_position,field.lakeshore.apron_position(),field.lakeshore.output_apron_position()]:
		checks["reachable service "+str(target)] = not field.camp_layout.next_waypoint(B,target,.31).is_equal_approx(B)
	# Test removal cleanup. This is not player destruction or a refund feature.
	field.camp_layout=base_layout
	hull.collision_layer=0
	for i in 4:await physics_frame
	checks["QA rollback releases both guards"] = sweep()=="" and routes_cross(field.camp_layout)
	field.actor.global_transform=player_mark
	field.survivor.actor.global_transform=survivor_mark
	checks["no journal or save mutation"] = inventory==JSON.stringify(field.inventory.snapshot()) and FileAccess.get_file_as_bytes(save)==bytes
	print("T11_MOUNT_HANDOFF ",JSON.stringify({"checks":checks,"mounts":mount_count,"detour_points":p.size(),"collision":blocked}))
	await QA.drain_field_audio(self,field)
	field.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
