extends SceneTree
const QA = preload("res://tests/lifecycle_test_profile.gd")
const SHELL := Rect2(-4.89,1.055,2.78,2.54)
const MID := Vector3(-3.5,0,2.325)
const WEST := Vector3(-5.5,0,2.325)
const EAST := Vector3(-1.37,0,2.325)
var field
var checks := {}
var events := []

func _initialize() -> void: call_deferred("run")

func intersects_disk(at:Vector3, radius:float) -> bool:
	var foot := Vector2(at.x,at.z)
	var closest := foot.clamp(SHELL.position,SHELL.end)
	return foot.distance_squared_to(closest)<=radius*radius+0.0000001

func walk_touch(goal:Vector3) -> bool:
	const ORIGIN := Vector2(350.,440.)
	var start := InputEventScreenTouch.new()
	start.index=4
	start.position=ORIGIN
	start.pressed=true
	field._input(start)
	var reached := false
	for n in 350:
		var dx: Vector3 = goal-field.actor.global_position
		dx.y=0
		if dx.length()<.16:
			reached=true
			break
		var right: Vector3 = field.camera.global_basis.x
		var toward := right.cross(Vector3.UP)
		var drag := InputEventScreenDrag.new()
		drag.index=4
		drag.position=ORIGIN+Vector2(dx.dot(right),dx.dot(toward)).normalized()*72.
		field._input(drag)
		await physics_frame
	var end := InputEventScreenTouch.new()
	end.index=4
	end.position=ORIGIN
	end.pressed=false
	field._input(end)
	for i in 12:await physics_frame
	return reached

# These transitions model a *hypothetically* already paid shell; no native
# receipt type exists here. Do not replay an old purchase or move an actor.
var mount_requested := false
var mounts := 0

func reconcile_owned_shell(receipt_verified:bool, footprint_clear:bool) -> String:
	if mount_requested: return "mount_requested"
	if not receipt_verified: return "unverified"
	if not footprint_clear: return "waiting_for_clear_ground"
	mount_requested=true
	mounts+=1
	return "mount_requested"

func player_clear() -> bool:
	return not intersects_disk(field.actor.global_position,float(field.layout.actor_radius)+.07)

func durable_subset() -> Dictionary:
	return {"paid":field.inventory.build_order.duplicate(true),"ledger":field.inventory.settlement.duplicate(true),"stock":field.inventory.stored.duplicate(true),"carry":field.inventory.carried.duplicate(true)}

func run() -> void:
	var q = QA.Profile.new()
	if not q.configure(OS.get_cmdline_user_args()) or change_scene_to_file("res://field_opening.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	field=current_scene
	var path:String=q._dir.path_join(field.FieldSave.PRIMARY)
	var entering := "--enter" in OS.get_cmdline_user_args()
	checks["current native paid camp reopened without persistence error"] = not field.persist_blocked and field.inventory.complete("expansion_2") and field.survivor.can_defend()
	var loc := str(field.actor.global_position)
	var extra := {}
	if entering:
		var route := []
		for point in [Vector3(4.7,0,1.82),Vector3(4.7,0,2.8),Vector3(2.4,0,2.8),Vector3(-1.45,0,2.8),Vector3(-3.45,0,2.82)]:
			route.append(await walk_touch(point))
			if not route.back():break
		checks["normal touch walked to proposed closed hull interior"] = route.size()==5 and not route.has(false) and not player_clear()
		var durable := durable_subset()
		field._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		var payload = JSON.parse_string(JSON.parse_string(FileAccess.get_file_as_string(path)).payload)
		var ps:Dictionary=payload.world.player
		checks["native pause wrote the overlapping location and no debit"] = absf(float(ps.x)-field.actor.position.x)<.001 and absf(float(ps.z)-field.actor.position.z)<.001 and durable_subset()==durable and not field.persist_blocked
		extra={"saved_position":[ps.x,ps.z],"save_digest":FileAccess.get_sha256(path),"route":route}
	else:
		var before := FileAccess.get_file_as_bytes(path)
		var prior := durable_subset()
		var original_pos:Vector3=field.actor.global_position
		var saved = JSON.parse_string(JSON.parse_string(FileAccess.get_file_as_string(path)).payload).world.player
		var graph=field.camp_layout
		var native_nav=field.settlement_loop.conveyors.network.aisles
		checks["new process restores overlapping player at saved location"] = not player_clear() and Vector2(original_pos.x,original_pos.z).distance_to(Vector2(saved.x,saved.z))<.001
		checks["missing verified receipt never requests a mount"] = reconcile_owned_shell(false,true)=="unverified" and mounts==0
		checks["repeated reconcile keeps occupied return playable without teleport"] = reconcile_owned_shell(true,player_clear())=="waiting_for_clear_ground" and reconcile_owned_shell(true,player_clear())=="waiting_for_clear_ground" and mounts==0 and field.actor.global_position==original_pos
		checks["overlap hold does not touch stock, journal, routes or saved bytes"] = durable_subset()==prior and field.camp_layout==graph and field.settlement_loop.conveyors.network.aisles==native_nav and FileAccess.get_file_as_bytes(path)==before
		var exited := await walk_touch(Vector3(-1.45,0,2.8))
		checks["restored player leaves footprint under ordinary touch control"] = exited and player_clear()
		prior=durable_subset()
		var clear_bytes := FileAccess.get_file_as_bytes(path)
		var auth := reconcile_owned_shell(true,player_clear())
		checks["only one post-clear mount request; no authorization replay"] = auth=="mount_requested" and reconcile_owned_shell(true,player_clear())=="mount_requested" and mounts==1
		checks["post-clear reconciliation also does not charge or write"] = durable_subset()==prior and FileAccess.get_file_as_bytes(path)==clear_bytes
		extra={"exit_position":str(field.actor.global_position),"mount_requests":mounts,"real_collision_installed":false,"reopened_digest":FileAccess.get_sha256(path)}
	print("T11_SHELTER_COLD ",JSON.stringify({"pid":OS.get_process_id(),"checks":checks,"boot_position":loc,"details":extra}))
	await QA.drain_field_audio(self,field)
	field.queue_free()
	for i in 8:await process_frame
	quit(1 if checks.values().has(false) else 0)
