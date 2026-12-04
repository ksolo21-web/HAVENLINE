extends "res://tests/qa_storage_stream.gd"

const SELF := "res://tests/qa_t11_basic_placement.gd"
const COOKER := "camp_cooker"
const DEST := Vector2(4.75, 2.75)

var layout
var report := {}

func key(code: Key, shift := false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	e.shift_pressed = shift
	root.push_input(e, true)

func tap(at: Vector2, index := 5) -> void:
	touch(index, at, true)
	touch(index, at, false)

func cancel_touch(at: Vector2, index: int) -> void:
	var e := InputEventScreenTouch.new()
	e.position = at
	e.index = index
	e.canceled = true
	root.push_input(e, true)

func select_cooker_by_keys() -> bool:
	for i in layout.NAMES.size():
		key(KEY_TAB)
		if layout.chosen == COOKER: return true
	return false

func preview_cooker() -> bool:
	if layout.chosen != COOKER and not select_cooker_by_keys(): return false
	tap(layout.map_camera.unproject_position(layout.on_ground(DEST)))
	return layout.preview_set and layout.candidate.is_equal_approx(DEST) and layout.candidate_reason.is_empty()

func ledger() -> Dictionary:
	return {
		"paid": field.inventory.paid.duplicate(true),
		"carried": field.inventory.carried.duplicate(),
		"stored": field.inventory.stored.duplicate(),
		"order": field.inventory.build_order.duplicate(),
	}

func writer(profile: String) -> void:
	# Stage only predecessor ownership and gathered stock. The subject pays
	# through native movement and physical tender landing, not fixture grants.
	for id in ["center_hearth", "expansion_1", "storage_wood", "storage_stone", "storage_meat", "expansion_2"]:
		open_site(id)
	var start := layout.center(COOKER) as Vector2
	verify("unowned cooker rejects placement and has no receipt", not layout.relocate(COOKER, DEST) and layout.center(COOKER) == start and not field.inventory.complete(COOKER))
	field.actor.global_position = Vector3(.65, 0, -3.20)
	var bill: Dictionary = field.inventory.remaining(COOKER).duplicate()
	for k: String in bill:
		supply(k, bill[k])
	field.carry.sync()
	field._persist_world()
	var plot: Node3D = field.offer_floors[COOKER]
	for i in 250:
		if field.Reach.plot_distance(plot, field.actor.global_position) <= .10: break
		move_to([plot.global_position.x, plot.global_position.z], .18)
		await physics_frame
	steer(Vector2.ZERO)
	var reached: bool = field.Reach.plot_distance(plot, field.actor.global_position) <= .10
	for i in 150:
		await physics_frame
		if field.inventory.complete(COOKER) and field.lakeshore.available: break
	field.flush_saves()
	verify("native touch route builds cooker with one exact receipt", reached and not field.persist_blocked and field.lakeshore.available and field.inventory.paid[COOKER] == bill and field.inventory.build_order.count(COOKER) == 1)
	if checks.values().has(false): return
	field.actor.global_position = Vector3(-.60, 0, 1.8)
	key(KEY_M)
	verify("existing M binding opens World Map, not Camp Move", field.world_map.expanded and not layout.active)
	key(KEY_ESCAPE)
	# Deliberately do not wait for HUD visibility to refresh between
	# opening Camp Move and tapping the old World Map hitbox.
	var mini_at: Vector2 = field.world_map.mini.get_global_rect().get_center()
	verify("World Map hitbox is live before opening Camp Move", field.world_map.mini.visible and field.world_map._can_open_at(mini_at))
	touch(7, mini_at, true)
	verify("test has an in-flight Map gesture", field.world_map.captured == 7)
	key(KEY_L)
	verify("L opens placement without capturing movement joystick", layout.active and field.touch_id < 0)
	touch(7, mini_at, false)
	verify("opening Camp Move clears the previous Map capture", field.world_map.captured == -2 and not field.world_map.expanded)
	tap(mini_at, 8)
	verify("same-frame tap on old Map hitbox cannot open it over Camp Move", not field.world_map.expanded and layout.active)
	key(KEY_M)
	verify("World Map cannot stack over open Camp Move", not field.world_map.expanded and layout.active)
	verify("Tab targets an owned paid cooker in the live scene", select_cooker_by_keys())
	if checks.values().has(false): return
	key(KEY_TAB, true)
	verify("Shift+Tab selects the previous owned building", layout.chosen != COOKER and layout.owned(layout.chosen))
	key(KEY_TAB)
	# Let the 0.32 s purchase reveal finish before capturing socket position.
	for frame in 42: await physics_frame
	var before := ledger()
	var old_input: Vector3 = field.lakeshore.cooker_input.global_position
	key(KEY_RIGHT)
	verify("arrow key changes only a preview with an accessible hint", layout.preview_set and layout.center(COOKER) == start and layout.overlay.hint.accessibility_name == layout.overlay.hint.text)
	verify("on-map target previews the safe cooker location", preview_cooker())
	if checks.values().has(false): return
	var button: Vector2 = layout.overlay.place.get_global_rect().get_center()
	touch(5, button, true)
	verify("touch down never commits", layout.center(COOKER) == start and layout.preview_set and ledger() == before)
	touch(6, button, false)
	verify("different pointer cannot place the building", layout.center(COOKER) == start)
	touch(5, Vector2(1,1), false)
	verify("release outside does not place", layout.center(COOKER) == start)
	touch(5, button, true)
	cancel_touch(button, 5)
	touch(5, button, false)
	verify("touch cancellation clears preview and cannot place", layout.center(COOKER) == start and not layout.preview_set)
	verify("second preview is still non-mutating", preview_cooker() and layout.center(COOKER) == start)
	touch(5, button, true)
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	touch(5, button, false)
	verify("application pause disarms stale release and clears preview", layout.center(COOKER) == start and not layout.preview_set)
	verify("can preview again after interruption", preview_cooker())
	field.flush_saves()
	var exact_start := layout.center(COOKER) as Vector2
	var disk := profile.path_join(field.FieldSave.PRIMARY)
	var disk_sha := FileAccess.get_sha256(disk)
	var control := "--no-lock-control" in OS.get_cmdline_user_args()
	var revision: int = layout.route_revision
	var lock_path: String = profile.path_join(field.FieldSave.LOCK)
	var owner_path := lock_path.path_join("owner-" + str(OS.get_process_id()))
	if not control:
		verify("fixture takes lock", DirAccess.make_dir_absolute(lock_path) == OK)
		var owner := FileAccess.open(owner_path,FileAccess.WRITE)
		verify("fixture holds a live owner marker", owner != null)
		if checks.values().has(false): return
		owner.close()
	tap(button)
	verify("native release queues move without moving cooker or input", layout.placement_pending() and layout.center(COOKER).is_equal_approx(exact_start) and field.lakeshore.cooker_input.global_position.is_equal_approx(old_input) and layout.route_revision == revision)
	var started := Time.get_ticks_msec()
	while layout.placement_pending() and not field.save_scheduler.busy() and Time.get_ticks_msec()-started<4000:
		OS.delay_msec(6)
		await physics_frame
	var since := Time.get_ticks_msec()
	var worker_reached: bool = layout.placement_pending() and field.save_scheduler.busy()
	verify("pause checkpoint worker_reached an in-flight save with unchanged live position and input", worker_reached and layout.center(COOKER).is_equal_approx(exact_start) and field.lakeshore.cooker_input.global_position.is_equal_approx(old_input))
	touch(6,button,true)
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var pause_ms := Time.get_ticks_msec()-since
	field.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	touch(6,button,false)
	key(KEY_ENTER)
	verify("resumed stale pointer and key leave no second preview or pending placement", not layout.placement_pending() and not layout.preview_set)

	var after_live := layout.center(COOKER) as Vector2
	var after_input: Vector3 = field.lakeshore.cooker_input.global_position
	var after_sha := FileAccess.get_sha256(disk)
	if not control:
		verify("lock refusal keeps old live cooker and input and leaves journal untouched", FileAccess.file_exists(owner_path) and field.persist_blocked and not layout.placement_pending() and after_live.is_equal_approx(exact_start) and after_input.is_equal_approx(old_input) and after_sha == disk_sha and layout.route_revision == revision)
		DirAccess.remove_absolute(owner_path)
		DirAccess.remove_absolute(lock_path)
	else:
		var shift: Vector3 = layout.on_ground(DEST-exact_start)
		verify("successful save moves cooker and input once and publishes a new checkpoint", not field.persist_blocked and not layout.placement_pending() and after_live.is_equal_approx(DEST) and after_input.distance_to(old_input+shift) < .001 and after_sha != disk_sha and layout.route_revision == revision+1)
		field.flush_saves()
		verify("second flush cannot move or republish again", layout.route_revision == revision+1 and FileAccess.get_sha256(disk) == after_sha)
	verify("placement never spends or duplicates cooker receipt", ledger() == before and field.inventory.build_order.count(COOKER) == 1)
	var wanted: Vector2 = DEST if control else exact_start
	report={"sha":after_sha,"xy":[wanted.x,wanted.y],"bill":bill,"control":control,"pause_ms":pause_ms,"reached_worker_checkpoint":worker_reached,"live_after_result":str(after_live),"input_shift":after_input.distance_to(old_input),"route_revision_delta":layout.route_revision-revision,"persist_error":field.persist_error}

	var out := FileAccess.open(profile.path_join("t11-placement-witness.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify(report))
	out.close()

func placement_cold(profile: String) -> void:
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(profile.path_join("t11-placement-witness.json")))
	var wanted := Vector2(saved.xy[0], saved.xy[1])
	verify("cold process restores expected building and exactly one receipt", not field.persist_blocked and FileAccess.get_sha256(profile.path_join(field.FieldSave.PRIMARY)) == saved.sha and field.lakeshore.available and field.inventory.build_order.count(COOKER) == 1 and layout.center(COOKER).is_equal_approx(wanted) and saved.bill.keys().all(func(k):return int(saved.bill[k]) == int(field.inventory.paid[COOKER][k])))
	report=saved

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--t11-place-write" in args and not "--t11-place-read" in args:
		var work := Session.make_directory()
		if work.is_empty():
			quit(2)
			return
		var rc := Session.child(SELF,work,"--t11-place-write")
		if rc == 0: rc=Session.child(SELF,work,"--t11-place-read")
		Session.remove_owned(work)
		quit(rc)
		return
	var profile := Session.Profile.new()
	if not profile.configure(args):
		quit(2)
		return
	field=Scene.instantiate()
	root.add_child(field)
	current_scene=field
	camera=field.camera
	layout=field.camp_layout
	await physics_frame
	if "--t11-place-read" in args: placement_cold(profile._dir)
	else: await writer(profile._dir)
	field.set_physics_process(false)
	field.carry.set_physics_process(false)
	await Session.drain_field_audio(self,field)
	field.queue_free()
	for i in 4: await process_frame
	print("T11_BASIC_PLACEMENT ", JSON.stringify({"pid":OS.get_process_id(),"checks":checks,"checkpoint":report}))
	quit(1 if checks.is_empty() or checks.values().has(false) else 0)
