extends SceneTree
## Capture / --write-movie runs must abort (push_error, exit 3) when the field
## save directory is unavailable. Normal player runs keep the old behaviour.
const Field = preload("res://field_opening.gd")
const Scene = preload("res://field_opening.tscn")
const Profile = preload("res://opening_save.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--child" in args:
		await child()
		return
	# predicate
	check(not Field.capture_run_requires_save(PackedStringArray(), ""), "player run is not a capture run")
	check(not Field.capture_run_requires_save(PackedStringArray(["--l1-disposable-profile=/tmp/havenline-l1-v3-x"]), ""), "a disposable profile alone is not a capture run")
	check(Field.capture_run_requires_save(PackedStringArray(["--l1-capture"]), ""), "--l1-capture marks a capture run")
	check(Field.capture_run_requires_save(PackedStringArray(), "/tmp/movie.png"), "--write-movie marks a capture run")
	# child processes: unavailable save dir = no disposable profile passed and native profile rejected
	var bad := ["--l1-disposable-profile=/tmp/havenline-l1-v3-nosuchdir"]
	var good_dir := "/tmp/havenline-l1-v3-capsaveguard%d" % OS.get_process_id()
	DirAccess.make_dir_absolute(good_dir)
	var marker := FileAccess.open(good_dir.path_join(Profile.SENTINEL), FileAccess.WRITE)
	marker.store_string(Profile.MARK)
	marker.close()
	var good := [Profile.FLAG + good_dir]
	var cases := [
		["player, save unavailable", bad, [], false],
		["capture flag, save unavailable", bad, ["--l1-capture"], true],
		["capture flag, save available", good, ["--l1-capture"], false],
	]
	for c in cases:
		var out := []
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://")] + ["--script", "res://tests/test_capture_save_guard.gd", "--", "--child"] + c[1] + c[2], out, true)
		var text := "\n".join(out)
		var aborted := "Capture run aborted" in text
		if c[3]:
			check(code == 3 and aborted, "%s: exits 3 with an error (exit %d)" % [c[0], code])
		elif c[0].ends_with("save available"):
			check(code == 0 and not aborted and "CHILD persist_blocked=false" in text, "%s: continues with a usable save, exit 0 (exit %d)" % [c[0], code])
		else:
			check(code == 0 and not aborted and "CHILD persist_blocked=true" in text, "%s: continues, save blocked, exit 0 (exit %d)" % [c[0], code])
	DirAccess.remove_absolute(good_dir.path_join(Profile.SENTINEL))
	DirAccess.remove_absolute(good_dir)
	print("CAPTURE_SAVE_GUARD checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)

func child() -> void:
	var world = Scene.instantiate()
	root.add_child(world)
	for i in 10: await process_frame
	print("CHILD persist_blocked=", world.persist_blocked, " error=", world.persist_error)
	quit(0)
