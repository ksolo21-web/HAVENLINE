extends SceneTree
## Warden #192: a wing attached at L11 must survive a save and a reload in a
## fresh Godot process. The parent launches two children against one
## disposable profile: "buy" attaches mill_bay (PN) and flushes the save,
## "reload" boots the field from that file and checks the wing is rebuilt.

const Scene := preload("res://field_opening.tscn")
const Session := preload("res://tests/lifecycle_test_profile.gd")
const TEST := "res://tests/qa_wing_save_reload.gd"
const WING := "mill_bay"
const PORT := "PN"

var failures := PackedStringArray()

func check(ok: bool, label: String) -> void:
	if not ok: failures.append(label)

func _initialize() -> void:
	Session.prepare_headless_fields(self)
	var args := OS.get_cmdline_user_args()
	if "--wing-step=buy" in args: _buy.call_deferred()
	elif "--wing-step=reload" in args: _reload.call_deferred()
	else: _parent()

func _parent() -> void:
	var directory := Session.make_directory()
	if directory.is_empty():
		quit(2)
		return
	var bought := Session.child(TEST, directory, "--wing-step=buy")
	var reloaded := Session.child(TEST, directory, "--wing-step=reload") if bought == 0 else 1
	Session.remove_owned(directory)
	print("WING_SAVE_RELOAD buy=%d reload=%d" % [bought, reloaded])
	quit(0 if bought == 0 and reloaded == 0 else 1)

func _boot():
	var world = Scene.instantiate()
	root.add_child(world)
	world.set_physics_process(false)
	world.carry.set_physics_process(false)
	while not world.get_node("BootWarmup").finished: await process_frame
	return world

func _finish(world, tag: String) -> void:
	print(tag, " ", failures)
	await Session.drain_field_audio(self, world)
	world.queue_free()
	await process_frame
	quit(int(not failures.is_empty()))

## No earned L11 fixture exists and the store rejects a hand-raised L11
## journal (it must prove the L10 exit receipts). Like qa_wing_ports, raise the
## level in memory to buy the wing with saving paused, then return to the
## earned L10 journal and save through the shipping path. The reload raises
## the level the same way, so only the saved purchase can bring the wing back.
func _raise_to_l11(world) -> void:
	world.inventory.settlement.level = 11
	world._sync_camp_plan(false)
	world._refresh_field()

func _buy() -> void:
	if not preload("res://tests/qa_workshop_profile.gd").install_earned_start(OS.get_cmdline_user_args(), 10):
		quit(2)
		return
	var world = await _boot()
	var env = world.field_env
	check(world.persist_requested and not world.persist_blocked, "disposable save attached")
	world.persist_requested = false
	_raise_to_l11(world)
	check(env.wing_ports != null and not env.wing_ports.active.has(PORT), "north port starts free at L11")
	check(env.attach_wing(WING) == "", "attach " + WING)
	check(env.wing_ports.active.has(PORT), "wing active before save")
	world.inventory.settlement.level = 10
	world.persist_requested = true
	world._persist_world()
	world.flush_saves()
	check(not world.persist_blocked, "save not blocked: %s" % world.persist_error)
	await _finish(world, "WING_BUY")

func _reload() -> void:
	var world = await _boot()
	var env = world.field_env
	var belts = world.settlement_loop.conveyors
	check(not world.persist_blocked, "reload not blocked: %s" % world.persist_error)
	check(int(world.inventory.settlement.level) == 10, "earned L10 journal restored")
	world.persist_requested = false
	_raise_to_l11(world)
	check(env.wing_ports != null and env.wing_ports.active.has(PORT), "bought wing restored after fresh-process reload")
	check(env.wing_ports != null and env.wing_ports.active.has("PW"), "automatic west wing still present")
	belts.refresh_paths()
	check(belts.network.wing_tracks.has(PORT), "bought wing conveyor branch rebuilt")
	await _finish(world, "WING_RELOAD")
